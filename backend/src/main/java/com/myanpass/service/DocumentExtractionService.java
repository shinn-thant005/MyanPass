package com.myanpass.service;

import com.myanpass.config.AiProperties;
import com.myanpass.domain.DocumentType;
import com.myanpass.dto.DocumentExtractionResponseDto;
import com.myanpass.dto.DocumentExtractionResponseDto.ExtractedHouseholdDto;
import com.myanpass.dto.DocumentExtractionResponseDto.ExtractedMemberDto;
import com.myanpass.exception.InvalidQueryException;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Qualifier;
import org.springframework.core.io.ByteArrayResource;
import org.springframework.http.MediaType;
import org.springframework.stereotype.Service;
import org.springframework.util.LinkedMultiValueMap;
import org.springframework.util.MultiValueMap;
import org.springframework.web.client.RestClient;
import org.springframework.web.client.RestClientException;
import org.springframework.web.multipart.MultipartFile;

import java.io.IOException;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;

/**
 * Proxies uploaded Form 66/6 or NRC images to FastAPI {@code /api/ai/extract-document}
 * when {@code app.ai.mode=http}, and falls back to a clearly labeled {@code DEGRADED_MOCK}
 * draft in mock mode or when FastAPI/Ollama is unreachable.
 * Never auto-saves extracted drafts to PostgreSQL.
 */
@Service
public class DocumentExtractionService {

    private static final Logger log = LoggerFactory.getLogger(DocumentExtractionService.class);
    public static final String STATUS_DEGRADED_MOCK = "DEGRADED_MOCK";

    private final AiProperties aiProperties;
    private final RestClient extractRestClient;
    private final AuditService auditService;

    public DocumentExtractionService(
            AiProperties aiProperties,
            @Qualifier("documentExtractRestClient") RestClient extractRestClient,
            AuditService auditService
    ) {
        this.aiProperties = aiProperties;
        this.extractRestClient = extractRestClient;
        this.auditService = auditService;
    }

    public DocumentExtractionResponseDto extract(MultipartFile file, DocumentType requestedDocType, String actor) {
        if (file == null || file.isEmpty()) {
            throw new InvalidQueryException("Please attach a non-empty image file.");
        }
        DocumentType docType = requestedDocType == null ? DocumentType.AUTO : requestedDocType;
        String safeFileName = sanitizeFileName(file.getOriginalFilename());
        byte[] bytes;
        try {
            bytes = file.getBytes();
        } catch (IOException e) {
            throw new InvalidQueryException("Could not read uploaded image bytes.");
        }

        DocumentExtractionResponseDto response;
        if (!aiProperties.isHttpMode()) {
            response = buildMockDraft(
                    docType,
                    safeFileName,
                    "APP_AI_MODE is set to 'mock'; returning a simulated draft for review."
            );
        } else {
            response = forwardToFastApi(bytes, safeFileName, docType);
        }

        auditService.record(
                actor,
                "DOCUMENT_EXTRACT",
                "docType=" + docType.name()
                        + ",status=" + response.aiStatus()
                        + ",bytes=" + bytes.length
                        + ",file=" + safeFileName
        );
        return response;
    }

    private DocumentExtractionResponseDto forwardToFastApi(byte[] bytes, String fileName, DocumentType docType) {
        try {
            ByteArrayResource fileResource = new ByteArrayResource(bytes) {
                @Override
                public String getFilename() {
                    return fileName;
                }
            };

            MultiValueMap<String, Object> body = new LinkedMultiValueMap<>();
            body.add("file", fileResource);
            body.add("docType", docType.name());

            DocumentExtractionResponseDto remote = extractRestClient.post()
                    .uri("/api/ai/extract-document")
                    .contentType(MediaType.MULTIPART_FORM_DATA)
                    .body(body)
                    .retrieve()
                    .body(DocumentExtractionResponseDto.class);

            if (remote == null) {
                throw new RestClientException("Empty response from FastAPI /api/ai/extract-document");
            }

            List<String> warnings = remote.warnings() == null ? List.of() : remote.warnings();
            List<ExtractedMemberDto> members = remote.members() == null ? List.of() : remote.members();
            String aiStatus = (remote.aiStatus() == null || remote.aiStatus().isBlank())
                    ? "FASTAPI_AI_CONNECTED"
                    : remote.aiStatus().trim();
            double confidence = remote.confidence() == null
                    ? (STATUS_DEGRADED_MOCK.equalsIgnoreCase(aiStatus) ? 0.0 : 0.85)
                    : Math.max(0.0, Math.min(1.0, remote.confidence()));

            return new DocumentExtractionResponseDto(
                    remote.docType() == null ? docType : remote.docType(),
                    remote.household(),
                    members,
                    remote.rawSummary(),
                    warnings,
                    aiStatus,
                    confidence
            );
        } catch (RestClientException ex) {
            log.warn("FastAPI /api/ai/extract-document unavailable ({}); returning DEGRADED_MOCK draft.",
                    ex.getClass().getSimpleName());
            return buildMockDraft(
                    docType,
                    fileName,
                    "FastAPI document extraction service unreachable (" + ex.getClass().getSimpleName()
                            + ") — returned DEGRADED_MOCK draft. Please verify all fields manually."
            );
        }
    }

    private DocumentExtractionResponseDto buildMockDraft(DocumentType docType, String fileName, String warning) {
        DocumentType effectiveType = docType == DocumentType.AUTO ? DocumentType.FORM_66_6 : docType;
        List<String> warnings = new ArrayList<>();
        warnings.add(warning);
        warnings.add("Mock draft only — nothing has been saved to PostgreSQL yet.");

        if (effectiveType == DocumentType.NRC) {
            return new DocumentExtractionResponseDto(
                    DocumentType.NRC,
                    new ExtractedHouseholdDto(null, null, null, null, null, null, null, null, null, null, null),
                    List.of(new ExtractedMemberDto(
                            "U Zaw Min Htike",
                            "ဦးဇော်မင်းထိုက်",
                            "M",
                            "1984-06-11",
                            "9/MaYaMa(N)098412",
                            "Civil Engineer",
                            "Mandalay",
                            "Sagaing",
                            "Member",
                            "Bamar",
                            "Buddhist",
                            "Myanmar",
                            "U Tun Lin",
                            null,
                            null,
                            "Mock NRC extraction from " + fileName
                    )),
                    "Simulated NRC card extraction (DEGRADED_MOCK) for " + fileName,
                    warnings,
                    STATUS_DEGRADED_MOCK,
                    0.50
            );
        }

        return new DocumentExtractionResponseDto(
                DocumentType.FORM_66_6,
                new ExtractedHouseholdDto(
                        "HH-205",
                        "TKS-4B",
                        "LW-019",
                        LocalDate.now().toString(),
                        "42",
                        "62nd Street",
                        "Chanayethazan",
                        "Mandalay",
                        "Chanayethazan",
                        "Mandalay Region",
                        "No. 8 Police Station"
                ),
                List.of(
                        new ExtractedMemberDto(
                                "U Zaw Min Htike",
                                "ဦးဇော်မင်းထိုက်",
                                "M",
                                "1984-06-11",
                                "9/MaYaMa(N)098412",
                                "Civil Engineer",
                                "Mandalay",
                                "Sagaing",
                                "Head",
                                "Bamar",
                                "Buddhist",
                                "Myanmar",
                                "U Tun Lin",
                                "Daw Hlaing",
                                null,
                                "Mock extraction from " + fileName
                        ),
                        new ExtractedMemberDto(
                                "Daw Su Mon",
                                "ဒေါ်စုမွန်",
                                "F",
                                "1987-09-24",
                                "9/MaYaMa(N)104218",
                                "School Teacher",
                                "Mandalay",
                                "Mandalay",
                                "Wife",
                                "Bamar",
                                "Buddhist",
                                "Myanmar",
                                "U Myint Swe",
                                "Daw Aye",
                                null,
                                null
                        ),
                        new ExtractedMemberDto(
                                "Maung Khant Nyi",
                                "မောင်ခန့်ညီ",
                                "M",
                                "2016-03-08",
                                "",
                                "Student",
                                "Mandalay",
                                "Mandalay",
                                "Son",
                                "Bamar",
                                "Buddhist",
                                "Myanmar",
                                "U Zaw Min Htike",
                                "Daw Su Mon",
                                null,
                                "Minor without NRC"
                        )
                ),
                "Simulated Form 66/6 extraction (DEGRADED_MOCK) for " + fileName,
                warnings,
                STATUS_DEGRADED_MOCK,
                0.50
        );
    }

    private String sanitizeFileName(String raw) {
        if (raw == null || raw.isBlank()) {
            return "document.jpg";
        }
        String clean = raw.replaceAll("[^a-zA-Z0-9._-]", "_");
        return clean.length() > 80 ? clean.substring(clean.length() - 80) : clean;
    }
}
