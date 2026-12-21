package com.myanpass.service;

import com.myanpass.ai.AiClientPort;
import com.myanpass.domain.AiStatus;
import com.myanpass.domain.RecordStatus;
import com.myanpass.domain.Severity;
import com.myanpass.domain.ViewMode;
import com.myanpass.dto.CrossCheckRequestDto;
import com.myanpass.dto.CrossCheckResponseDto;
import com.myanpass.dto.GraphResponseDto;
import com.myanpass.dto.MemberNodeDto;
import com.myanpass.dto.NlQueryResponseDto;
import com.myanpass.dto.ParsedIntentDto;
import com.myanpass.dto.QueryFilterDto;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;

import java.time.Instant;
import java.time.LocalDate;
import java.util.List;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

class NaturalLanguageQueryServiceTest {

    @Test
    void executeNaturalLanguageQuery_keepsFullConnectingTreeAndReturnsMatchedNodeIds() {
        AiClientPort aiClient = mock(AiClientPort.class);
        HouseholdGraphService graphService = mock(HouseholdGraphService.class);
        AuditService auditService = mock(AuditService.class);
        VerificationService verificationService = mock(VerificationService.class);

        ParsedIntentDto intent = new ParsedIntentDto(
                "12/TaMaNa(N)142856",
                null,
                null,
                2,
                ViewMode.PROFESSION,
                "Parsed teacher filter",
                0.92,
                AiStatus.FASTAPI_AI_CONNECTED,
                new QueryFilterDto("teacher", null, null, null, null),
                "attribute_hierarchy",
                List.of("profession")
        );
        when(aiClient.parseIntent(any())).thenReturn(intent);

        MemberNodeDto engineerFather = node(1L, "U Kyaw Zin", "Electrical Engineer", "Mandalay");
        MemberNodeDto teacherMother = node(2L, "Daw Khin Mar", "School Teacher", "Mandalay");
        MemberNodeDto teacherAunt = node(3L, "Daw Su Mon", "Teacher", "Yangon");
        GraphResponseDto fullGraph = new GraphResponseDto(
                "nrc=12/TaMaNa(N)142856",
                ViewMode.PROFESSION,
                2,
                2,
                List.of(engineerFather, teacherMother, teacherAunt),
                List.of()
        );
        when(graphService.getHouseholdTree(
                eq("12/TaMaNa(N)142856"), eq(null), eq(null), eq(2), eq(ViewMode.PROFESSION),
                eq(false), eq("tester"), eq(false), eq(List.of("profession"))
        )).thenReturn(fullGraph);

        NaturalLanguageQueryService service = new NaturalLanguageQueryService(
                aiClient, graphService, auditService, verificationService
        );
        NlQueryResponseDto response = service.executeNaturalLanguageQuery(
                "Find all relatives with profession 'teacher' for NRC 12/TaMaNa(N)142856",
                "tester"
        );

        // Full connecting tree stays intact (3 nodes including non-matching engineer father).
        assertThat(response.graph().nodes()).hasSize(3);
        assertThat(response.matchedNodeIds()).containsExactly(2L, 3L);
        assertThat(response.filterSummary()).isEqualTo("Matched 2 relative(s) for profession: 'teacher'");
        assertThat(response.crossCheck()).isNull();
        verify(verificationService, never()).runCrossCheck(any(), any());
        verify(auditService).record(eq("tester"), eq("NL_QUERY"), any());
    }

    @Test
    void executeNaturalLanguageQuery_routesCrossCheckActionToVerificationService() {
        AiClientPort aiClient = mock(AiClientPort.class);
        HouseholdGraphService graphService = mock(HouseholdGraphService.class);
        AuditService auditService = mock(AuditService.class);
        VerificationService verificationService = mock(VerificationService.class);

        ParsedIntentDto intent = new ParsedIntentDto(
                null,
                null,
                "HH-101",
                3,
                ViewMode.CITY,
                "Cross-check requested",
                0.92,
                AiStatus.FASTAPI_AI_CONNECTED,
                null,
                "cross_check",
                List.of("city", "origin_city")
        );
        when(aiClient.parseIntent(any())).thenReturn(intent);

        GraphResponseDto graph = new GraphResponseDto(
                "serial=HH-101", ViewMode.CITY, 3, 2, List.of(), List.of()
        );
        when(graphService.getHouseholdTree(
                eq(null), eq(null), eq("HH-101"), eq(3), eq(ViewMode.CITY),
                eq(false), eq("tester"), eq(false), eq(List.of("city", "origin_city"))
        )).thenReturn(graph);

        CrossCheckResponseDto report = new CrossCheckResponseDto(
                "serial=HH-101", 64, Severity.HIGH, "Detected 2 findings",
                List.of(), AiStatus.FASTAPI_AI_CONNECTED, 5, Instant.now()
        );
        when(verificationService.runCrossCheck(any(), eq("tester"))).thenReturn(report);

        NaturalLanguageQueryService service = new NaturalLanguageQueryService(
                aiClient, graphService, auditService, verificationService
        );
        NlQueryResponseDto response = service.executeNaturalLanguageQuery(
                "Cross-check HH-101 3-degree city and origin",
                "tester"
        );

        ArgumentCaptor<CrossCheckRequestDto> reqCaptor = ArgumentCaptor.forClass(CrossCheckRequestDto.class);
        verify(verificationService).runCrossCheck(reqCaptor.capture(), eq("tester"));
        assertThat(reqCaptor.getValue().serialNumber()).isEqualTo("HH-101");
        assertThat(reqCaptor.getValue().degree()).isEqualTo(2);
        assertThat(reqCaptor.getValue().viewMode()).isEqualTo(ViewMode.CITY);
        assertThat(response.crossCheck()).isEqualTo(report);
        assertThat(response.parsedIntent().displayFields()).containsExactly("city", "origin_city");
    }

    private MemberNodeDto node(Long id, String name, String occupation, String city) {
        return new MemberNodeDto(
                id, 1L, "HH-101", id.intValue(), 1, occupation, name,
                null, name, null, null, null, null, LocalDate.of(1985, 1, 1), "F",
                null, null, null, null, null, "Member", occupation,
                null, null, null, null, null, null, null, null,
                null, city, city, RecordStatus.ACTIVE, null, null
        );
    }
}
