package com.myanpass.controller;

import com.myanpass.config.AiProperties;
import com.myanpass.domain.AiStatus;
import com.myanpass.domain.RelationDirection;
import com.myanpass.domain.Severity;
import com.myanpass.domain.ViewMode;
import com.myanpass.dto.CrossCheckResponseDto;
import com.myanpass.dto.GraphResponseDto;
import com.myanpass.dto.NlQueryResponseDto;
import com.myanpass.dto.ParsedIntentDto;
import com.myanpass.exception.GlobalExceptionHandler;
import com.myanpass.repository.HouseholdMemberRepository;
import com.myanpass.repository.HouseholdRepository;
import com.myanpass.service.HouseholdGraphService;
import com.myanpass.service.NaturalLanguageQueryService;
import com.myanpass.service.VerificationService;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.context.annotation.Import;
import org.springframework.http.MediaType;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;

import java.time.Instant;
import java.util.List;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@WebMvcTest(controllers = {
        HouseholdTreeController.class,
        CitizenRelationsController.class,
        NaturalLanguageQueryController.class,
        VerificationController.class
})
@Import(GlobalExceptionHandler.class)
class ApiControllersTest {

    @Autowired
    private MockMvc mockMvc;

    @MockitoBean
    private HouseholdGraphService graphService;

    @MockitoBean
    private NaturalLanguageQueryService nlQueryService;

    @MockitoBean
    private VerificationService verificationService;

    @MockitoBean
    private HouseholdRepository householdRepository;

    @MockitoBean
    private HouseholdMemberRepository memberRepository;

    @MockitoBean
    private AiProperties aiProperties;

    @Test
    void getHouseholdTree_returnsGraphDto() throws Exception {
        GraphResponseDto graph = new GraphResponseDto("serial=HH-101", ViewMode.PROFESSION, 2, 4, List.of(), List.of());
        when(graphService.getHouseholdTree(eq(null), eq(null), eq("HH-101"), eq(2), eq(ViewMode.PROFESSION), eq(false), any(), eq(true)))
                .thenReturn(graph);

        mockMvc.perform(get("/api/v1/households/tree")
                        .param("serialNumber", "HH-101")
                        .param("degree", "2")
                        .param("viewMode", "PROFESSION"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.rootRef").value("serial=HH-101"))
                .andExpect(jsonPath("$.viewMode").value("PROFESSION"))
                .andExpect(jsonPath("$.degree").value(2));
    }

    @Test
    void getHouseholdTree_rejectsInvalidDegreeWithEnvelope() throws Exception {
        mockMvc.perform(get("/api/v1/households/tree")
                        .param("serialNumber", "HH-101")
                        .param("degree", "5"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.errorCode").value("VALIDATION_FAILED"));
    }

    @Test
    void nlQuery_returnsAiStatusAndExplanation() throws Exception {
        GraphResponseDto graph = new GraphResponseDto("serial=HH-101", ViewMode.PROFESSION, 2, 4, List.of(), List.of());
        ParsedIntentDto parsed = new ParsedIntentDto(null, null, "HH-101", 2, ViewMode.PROFESSION,
                "Matched HH-101", 0.9, AiStatus.LOCAL_RULE_ENGINE);
        when(nlQueryService.executeNaturalLanguageQuery(eq("Show profession hierarchy for HH-101"), any()))
                .thenReturn(new NlQueryResponseDto(graph, ViewMode.PROFESSION, 2, "Matched HH-101",
                        AiStatus.LOCAL_RULE_ENGINE, parsed));

        mockMvc.perform(post("/api/v1/query/nl")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"prompt": "Show profession hierarchy for HH-101"}
                                """))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.viewMode").value("PROFESSION"))
                .andExpect(jsonPath("$.aiStatus").value("LOCAL_RULE_ENGINE"));
    }

    @Test
    void getHouseholdTree_allowsDegreeZeroForSingleNodeOrHouseholdOnly() throws Exception {
        GraphResponseDto graph = new GraphResponseDto("nrc=12/TaMaNa(N)142856", ViewMode.STANDARD, 0, 1, List.of(), List.of());
        when(graphService.getHouseholdTree(eq("12/TaMaNa(N)142856"), eq(null), eq(null), eq(0), eq(ViewMode.STANDARD), eq(false), any(), eq(true)))
                .thenReturn(graph);

        mockMvc.perform(get("/api/v1/households/tree")
                        .param("nrc", "12/TaMaNa(N)142856")
                        .param("degree", "0")
                        .param("viewMode", "STANDARD"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.rootRef").value("nrc=12/TaMaNa(N)142856"))
                .andExpect(jsonPath("$.degree").value(0));
    }

    @Test
    void getCitizenRelations_returnsDirectionalSubgraph() throws Exception {
        GraphResponseDto graph = new GraphResponseDto("citizen=6,dir=UP", ViewMode.STANDARD, 1, 2, List.of(), List.of());
        when(graphService.getCitizenRelations(eq(6L), eq(RelationDirection.UP), eq(ViewMode.STANDARD), eq(false), any()))
                .thenReturn(graph);

        mockMvc.perform(get("/api/v1/citizens/6/relations")
                        .param("direction", "UP")
                        .param("viewMode", "STANDARD"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.rootRef").value("citizen=6,dir=UP"))
                .andExpect(jsonPath("$.householdCount").value(2));
    }

    @Test
    void getCitizenRelations_passesIncludeHistoryFlag() throws Exception {
        GraphResponseDto graph = new GraphResponseDto("citizen=1,dir=ALL", ViewMode.STANDARD, 1, 2, List.of(), List.of());
        when(graphService.getCitizenRelations(eq(1L), eq(RelationDirection.ALL), eq(ViewMode.STANDARD), eq(true), any()))
                .thenReturn(graph);

        mockMvc.perform(get("/api/v1/citizens/1/relations")
                        .param("direction", "ALL")
                        .param("includeHistory", "true"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.rootRef").value("citizen=1,dir=ALL"));
    }

    @Test
    void crossCheck_returnsRiskScoreAndFindings() throws Exception {
        when(verificationService.runCrossCheck(any(), any()))
                .thenReturn(new CrossCheckResponseDto("serial=HH-101", 72, Severity.HIGH, "Summary",
                        List.of(), AiStatus.LOCAL_RULE_ENGINE, 16, Instant.now()));

        mockMvc.perform(post("/api/v1/verify/cross-check")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"serialNumber": "HH-101", "degree": 2, "viewMode": "STANDARD"}
                                """))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.riskScore").value(72))
                .andExpect(jsonPath("$.severity").value("HIGH"))
                .andExpect(jsonPath("$.aiStatus").value("LOCAL_RULE_ENGINE"));
    }

    @Test
    void nlQuery_returnsAttachedCrossCheckAndDisplayFieldsWhenPresent() throws Exception {
        GraphResponseDto graph = new GraphResponseDto("serial=HH-101", ViewMode.CITY, 2, 2, List.of(), List.of());
        ParsedIntentDto parsed = new ParsedIntentDto(
                null, null, "HH-101", 2, ViewMode.CITY, "Cross-check requested",
                0.92, AiStatus.FASTAPI_AI_CONNECTED, null, "cross_check", List.of("city", "origin_city")
        );
        CrossCheckResponseDto report = new CrossCheckResponseDto(
                "serial=HH-101", 48, Severity.MEDIUM, "Found 1 issue",
                List.of(), AiStatus.FASTAPI_AI_CONNECTED, 4, Instant.now()
        );
        when(nlQueryService.executeNaturalLanguageQuery(eq("Verify HH-101 city and origin"), any()))
                .thenReturn(new NlQueryResponseDto(
                        graph, ViewMode.CITY, 2, "Cross-check requested",
                        AiStatus.FASTAPI_AI_CONNECTED, parsed, List.of(), null, report
                ));

        mockMvc.perform(post("/api/v1/query/nl")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"prompt": "Verify HH-101 city and origin"}
                                """))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.parsedIntent.action").value("cross_check"))
                .andExpect(jsonPath("$.parsedIntent.displayFields[0]").value("city"))
                .andExpect(jsonPath("$.parsedIntent.displayFields[1]").value("origin_city"))
                .andExpect(jsonPath("$.crossCheck.riskScore").value(48))
                .andExpect(jsonPath("$.crossCheck.severity").value("MEDIUM"));
    }

    @Test
    void missingStaticResource_returns404Envelope() throws Exception {
        mockMvc.perform(get("/favicon.ico"))
                .andExpect(status().isNotFound())
                .andExpect(jsonPath("$.errorCode").value("NOT_FOUND"))
                .andExpect(jsonPath("$.status").value(404));
    }

    @Test
    void crossCheckGet_returns405MethodNotAllowedEnvelope() throws Exception {
        mockMvc.perform(get("/api/v1/verify/cross-check"))
                .andExpect(status().isMethodNotAllowed())
                .andExpect(jsonPath("$.errorCode").value("METHOD_NOT_ALLOWED"))
                .andExpect(jsonPath("$.status").value(405));
    }
}
