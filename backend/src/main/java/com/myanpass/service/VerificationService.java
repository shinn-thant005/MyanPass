package com.myanpass.service;

import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.myanpass.ai.AiClientPort;
import com.myanpass.domain.AiStatus;
import com.myanpass.domain.Severity;
import com.myanpass.domain.VerificationHistory;
import com.myanpass.domain.VerificationStatus;
import com.myanpass.domain.ViewMode;
import com.myanpass.dto.CrossCheckFindingDto;
import com.myanpass.dto.CrossCheckRequestDto;
import com.myanpass.dto.CrossCheckResponseDto;
import com.myanpass.dto.GraphResponseDto;
import com.myanpass.dto.MemberNodeDto;
import com.myanpass.dto.PageResponseDto;
import com.myanpass.dto.VerificationHistoryDetailDto;
import com.myanpass.dto.VerificationHistorySummaryDto;
import com.myanpass.exception.ResourceNotFoundException;
import com.myanpass.repository.VerificationHistoryRepository;
import com.myanpass.repository.spec.VerificationHistorySpecifications;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Pageable;
import org.springframework.data.domain.Sort;
import org.springframework.data.jpa.domain.Specification;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.time.LocalDate;
import java.util.List;

@Service
public class VerificationService {

    private static final Logger log = LoggerFactory.getLogger(VerificationService.class);
    private static final int DEFAULT_PAGE_SIZE = 20;
    private static final int MAX_PAGE_SIZE = 100;
    private static final TypeReference<List<CrossCheckFindingDto>> FINDINGS_LIST_TYPE = new TypeReference<>() {};

    private final HouseholdGraphService graphService;
    private final AiClientPort aiClient;
    private final AuditService auditService;
    private final VerificationHistoryRepository historyRepository;
    private final ObjectMapper objectMapper;

    public VerificationService(
            HouseholdGraphService graphService,
            AiClientPort aiClient,
            AuditService auditService,
            VerificationHistoryRepository historyRepository,
            ObjectMapper objectMapper
    ) {
        this.graphService = graphService;
        this.aiClient = aiClient;
        this.auditService = auditService;
        this.historyRepository = historyRepository;
        this.objectMapper = objectMapper;
    }

    @Transactional
    public CrossCheckResponseDto runCrossCheck(CrossCheckRequestDto request, String actor) {
        int degree = request.degree() == null ? 2 : request.degree();
        ViewMode viewMode = request.viewMode() == null ? ViewMode.STANDARD : request.viewMode();

        GraphResponseDto subgraph = graphService.getHouseholdTree(
                request.nrc(),
                request.uid(),
                request.serialNumber(),
                degree,
                viewMode,
                actor,
                false
        );

        CrossCheckResponseDto report = aiClient.crossCheck(subgraph);
        String targetRef = HouseholdGraphService.redactTargetRef(
                request.nrc(), request.uid(), request.serialNumber()
        );
        String householdSerial = cleanOrNull(request.serialNumber());
        String nrcMasked = maskNrc(request.nrc());
        String subjectSummary = buildSubjectSummary(subgraph, householdSerial, targetRef);
        int findingCount = report.findings() == null ? 0 : report.findings().size();
        VerificationStatus runStatus = report.aiStatus() == AiStatus.DEGRADED
                ? VerificationStatus.DEGRADED
                : VerificationStatus.COMPLETED;

        VerificationHistory saved = historyRepository.save(new VerificationHistory(
                targetRef,
                householdSerial != null ? householdSerial : firstSerialFromGraph(subgraph),
                nrcMasked,
                subjectSummary,
                degree,
                viewMode,
                report.riskScore(),
                report.severity(),
                findingCount,
                report.checkedNodeCount(),
                report.aiStatus(),
                runStatus,
                report.summary(),
                serializeFindings(report.findings()),
                actor == null || actor.isBlank() ? "system" : actor.trim(),
                report.checkedAt() == null ? Instant.now() : report.checkedAt()
        ));

        auditService.record(actor, "CROSS_CHECK",
                targetRef + ",historyId=" + saved.getId()
                        + ",degree=" + degree + ",risk=" + report.riskScore()
                        + ",severity=" + report.severity().name() + ",ai=" + report.aiStatus().name());
        return report.withHistoryId(saved.getId());
    }

    @Transactional(readOnly = true)
    public PageResponseDto<VerificationHistorySummaryDto> listHistory(
            Severity severity,
            String query,
            LocalDate fromDate,
            LocalDate toDate,
            int page,
            int size
    ) {
        int safePage = Math.max(0, page);
        int safeSize = clampSize(size);
        Pageable pageable = PageRequest.of(safePage, safeSize, Sort.by(Sort.Direction.DESC, "createdAt"));
        Specification<VerificationHistory> spec = VerificationHistorySpecifications.withFilters(
                severity, query, fromDate, toDate
        );
        Page<VerificationHistory> result = historyRepository.findAll(spec, pageable);
        List<VerificationHistorySummaryDto> items = result.getContent().stream()
                .map(this::toSummaryDto)
                .toList();
        return PageResponseDto.from(result, items);
    }

    @Transactional(readOnly = true)
    public VerificationHistoryDetailDto getHistoryDetail(Long id) {
        VerificationHistory h = historyRepository.findById(id)
                .orElseThrow(() -> new ResourceNotFoundException("No verification history record found with id " + id + "."));
        return new VerificationHistoryDetailDto(
                h.getId(),
                h.getTargetRef(),
                h.getHouseholdSerial(),
                h.getNrcMasked(),
                h.getSubjectSummary(),
                h.getDegree(),
                h.getViewMode(),
                h.getRiskScore(),
                h.getHighestSeverity(),
                h.getFindingCount(),
                h.getCheckedNodeCount(),
                h.getAiStatus(),
                h.getStatus(),
                h.getSummary(),
                h.getActor(),
                h.getCreatedAt(),
                deserializeFindings(h.getFindingsJson())
        );
    }

    private VerificationHistorySummaryDto toSummaryDto(VerificationHistory h) {
        return new VerificationHistorySummaryDto(
                h.getId(),
                h.getTargetRef(),
                h.getHouseholdSerial(),
                h.getNrcMasked(),
                h.getSubjectSummary(),
                h.getDegree(),
                h.getViewMode(),
                h.getRiskScore(),
                h.getHighestSeverity(),
                h.getFindingCount(),
                h.getCheckedNodeCount(),
                h.getAiStatus(),
                h.getStatus(),
                h.getSummary(),
                h.getCreatedAt()
        );
    }

    private String serializeFindings(List<CrossCheckFindingDto> findings) {
        try {
            return objectMapper.writeValueAsString(findings == null ? List.of() : findings);
        } catch (Exception e) {
            log.warn("Failed to serialize cross-check findings snapshot: {}", e.getMessage());
            return "[]";
        }
    }

    private List<CrossCheckFindingDto> deserializeFindings(String json) {
        if (json == null || json.isBlank()) {
            return List.of();
        }
        try {
            return objectMapper.readValue(json, FINDINGS_LIST_TYPE);
        } catch (Exception e) {
            log.warn("Failed to deserialize cross-check findings snapshot: {}", e.getMessage());
            return List.of();
        }
    }

    private String buildSubjectSummary(GraphResponseDto subgraph, String householdSerial, String fallbackRef) {
        if (subgraph != null && subgraph.nodes() != null && !subgraph.nodes().isEmpty()) {
            MemberNodeDto lead = null;
            if (householdSerial != null) {
                lead = subgraph.nodes().stream()
                        .filter(n -> householdSerial.equalsIgnoreCase(n.serialNumber())
                                && ("Head".equalsIgnoreCase(n.relationshipToHead())
                                    || "အိမ်ထောင်ဦးစီး".equals(n.relationshipToHead())))
                        .findFirst()
                        .orElse(null);
            }
            if (lead == null) {
                lead = subgraph.nodes().get(0);
            }
            String serial = householdSerial != null ? householdSerial : lead.serialNumber();
            String leadName = (lead.fullNameMm() != null && !lead.fullNameMm().isBlank())
                    ? lead.fullNameMm().trim()
                    : lead.fullNameEn();
            if (serial != null && !serial.isBlank()) {
                return serial + " · " + leadName;
            }
            return leadName;
        }
        return fallbackRef;
    }

    private String firstSerialFromGraph(GraphResponseDto subgraph) {
        if (subgraph == null || subgraph.nodes() == null) {
            return null;
        }
        return subgraph.nodes().stream()
                .map(MemberNodeDto::serialNumber)
                .filter(s -> s != null && !s.isBlank())
                .findFirst()
                .orElse(null);
    }

    private String maskNrc(String nrc) {
        String clean = cleanOrNull(nrc);
        if (clean == null) {
            return null;
        }
        String suffix = clean.length() > 4 ? clean.substring(clean.length() - 4) : clean;
        return "***" + suffix;
    }

    private String cleanOrNull(String value) {
        return (value == null || value.isBlank()) ? null : value.trim();
    }

    private int clampSize(int size) {
        if (size <= 0) {
            return DEFAULT_PAGE_SIZE;
        }
        return Math.min(size, MAX_PAGE_SIZE);
    }
}
