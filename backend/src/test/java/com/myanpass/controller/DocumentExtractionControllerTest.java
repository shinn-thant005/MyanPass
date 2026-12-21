package com.myanpass.controller;

import com.myanpass.config.AiProperties;
import com.myanpass.domain.DocumentType;
import com.myanpass.dto.DocumentExtractionResponseDto;
import com.myanpass.exception.GlobalExceptionHandler;
import com.myanpass.service.AuditService;
import com.myanpass.service.DocumentExtractionService;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.context.annotation.Import;
import org.springframework.http.MediaType;
import org.springframework.mock.web.MockMultipartFile;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.client.MockRestServiceServer;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.web.client.RestClient;

import java.util.List;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.contains;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.client.match.MockRestRequestMatchers.requestTo;
import static org.springframework.test.web.client.response.MockRestResponseCreators.withServerError;
import static org.springframework.test.web.client.response.MockRestResponseCreators.withSuccess;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.multipart;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@WebMvcTest(controllers = DocumentExtractionController.class)
@Import(GlobalExceptionHandler.class)
class DocumentExtractionControllerTest {

    @Autowired
    private MockMvc mockMvc;

    @MockitoBean
    private DocumentExtractionService extractionService;

    @Test
    void extractEndpoint_acceptsMultipartAndReturnsDraft() throws Exception {
        DocumentExtractionResponseDto dto = new DocumentExtractionResponseDto(
                DocumentType.FORM_66_6,
                new DocumentExtractionResponseDto.ExtractedHouseholdDto(
                        "HH-205", null, null, "2026-12-20", "42", "62nd St",
                        "Ward 1", "Mandalay", "Chanayethazan", "Mandalay Region", null
                ),
                List.of(),
                "Draft ready",
                List.of("Mock mode"),
                DocumentExtractionService.STATUS_DEGRADED_MOCK,
                0.5
        );
        when(extractionService.extract(any(), eq(DocumentType.FORM_66_6), any())).thenReturn(dto);

        MockMultipartFile file = new MockMultipartFile(
                "file", "sample.png", MediaType.IMAGE_PNG_VALUE, new byte[]{1, 2, 3, 4}
        );

        mockMvc.perform(multipart("/api/v1/documents/extract")
                        .file(file)
                        .param("docType", "FORM_66_6"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.docType").value("FORM_66_6"))
                .andExpect(jsonPath("$.aiStatus").value("DEGRADED_MOCK"))
                .andExpect(jsonPath("$.household.serialNumber").value("HH-205"));
    }

    @Test
    void extractionService_forwardsInHttpModeAndLogsAudit() {
        RestClient.Builder builder = RestClient.builder().baseUrl("http://localhost:8000");
        MockRestServiceServer server = MockRestServiceServer.bindTo(builder).build();
        AuditService audit = mock(AuditService.class);
        AiProperties props = new AiProperties("http", "http://localhost:8000", "http://localhost:8000", 5000, 120000, null);
        DocumentExtractionService service = new DocumentExtractionService(props, builder.build(), audit);

        server.expect(requestTo("http://localhost:8000/api/ai/extract-document"))
                .andRespond(withSuccess("""
                        {
                          "docType": "NRC",
                          "household": null,
                          "members": [
                            {
                              "fullNameEn": "Daw Su Mon",
                              "fullNameMm": "ဒေါ်စုမွန်",
                              "sex": "F",
                              "nrcNumber": "9/MaYaMa(N)104218"
                            }
                          ],
                          "rawSummary": "Extracted NRC",
                          "warnings": [],
                          "aiStatus": "FASTAPI_AI_CONNECTED",
                          "confidence": 0.94
                        }
                        """, MediaType.APPLICATION_JSON));

        MockMultipartFile file = new MockMultipartFile("file", "nrc.jpg", "image/jpeg", new byte[]{10, 20, 30});
        DocumentExtractionResponseDto result = service.extract(file, DocumentType.NRC, "officer-1");

        assertThat(result.aiStatus()).isEqualTo("FASTAPI_AI_CONNECTED");
        assertThat(result.members()).hasSize(1);
        assertThat(result.members().get(0).nrcNumber()).isEqualTo("9/MaYaMa(N)104218");
        verify(audit).record(eq("officer-1"), eq("DOCUMENT_EXTRACT"), contains("status=FASTAPI_AI_CONNECTED"));
        server.verify();
    }

    @Test
    void extractionService_fallsBackToDegradedMockWhenFastApiFails() {
        RestClient.Builder builder = RestClient.builder().baseUrl("http://localhost:8000");
        MockRestServiceServer server = MockRestServiceServer.bindTo(builder).build();
        AuditService audit = mock(AuditService.class);
        AiProperties props = new AiProperties("http", "http://localhost:8000", "http://localhost:8000", 5000, 120000, null);
        DocumentExtractionService service = new DocumentExtractionService(props, builder.build(), audit);

        server.expect(requestTo("http://localhost:8000/api/ai/extract-document"))
                .andRespond(withServerError());

        MockMultipartFile file = new MockMultipartFile("file", "form.png", "image/png", new byte[]{1, 2, 3});
        DocumentExtractionResponseDto result = service.extract(file, DocumentType.FORM_66_6, "officer-1");

        assertThat(result.aiStatus()).isEqualTo("DEGRADED_MOCK");
        assertThat(result.warnings()).isNotEmpty();
        verify(audit).record(eq("officer-1"), eq("DOCUMENT_EXTRACT"), contains("status=DEGRADED_MOCK"));
        server.verify();
    }
}
