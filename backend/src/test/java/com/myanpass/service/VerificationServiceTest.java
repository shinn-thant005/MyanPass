package com.myanpass.service;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.myanpass.ai.AiClientPort;
import com.myanpass.domain.AiStatus;
import com.myanpass.domain.RecordStatus;
import com.myanpass.domain.Severity;
import com.myanpass.domain.VerificationHistory;
import com.myanpass.domain.ViewMode;
import com.myanpass.dto.CrossCheckRequestDto;
import com.myanpass.dto.CrossCheckResponseDto;
import com.myanpass.dto.GraphResponseDto;
import com.myanpass.dto.HouseholdHeaderDto;
import com.myanpass.dto.MemberNodeDto;
import com.myanpass.repository.VerificationHistoryRepository;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;

import java.lang.reflect.Field;
import java.time.Instant;
import java.time.LocalDate;
import java.util.List;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyBoolean;
import static org.mockito.ArgumentMatchers.anyInt;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

class VerificationServiceTest {

    @Test
    void runCrossCheck_prefersBurmeseNameInSubjectSummary() throws Exception {
        HouseholdGraphService graphService = mock(HouseholdGraphService.class);
        AiClientPort aiClient = mock(AiClientPort.class);
        AuditService auditService = mock(AuditService.class);
        VerificationHistoryRepository historyRepo = mock(VerificationHistoryRepository.class);

        VerificationService service = new VerificationService(
                graphService, aiClient, auditService, historyRepo, new ObjectMapper()
        );

        HouseholdHeaderDto hh = new HouseholdHeaderDto(
                1L, "တမန-၀၁၄၈၂၅", "TKS", "LWK", LocalDate.of(2020, 1, 1),
                "10", null, null, null, "Street", "Ward", null, null, "Yangon",
                "Tamwe", "PS", "Yangon Region", 1, 1, LocalDate.of(2025, 1, 1)
        );
        MemberNodeDto head = new MemberNodeDto(
                1L, 1L, "တမန-၀၁၄၈၂၅", 1, 0,
                "ဦးအောင်မင်း", "U Aung Min", "ဦးအောင်မင်း", "U Aung Min", null,
                (short) 12, (short) 4, (short) 1958, LocalDate.of(1958, 4, 12), "M",
                "ဦးဘရွှေ", null, null, null, null,
                "အိမ်ထောင်ဦးစီး", "အင်ဂျင်နီယာ", null, null, null, null,
                "ဗမာ", "မြန်မာ", "ဗုဒ္ဓ", null,
                null, "ရန်ကုန်", "ပဲခူး", RecordStatus.ACTIVE, null, hh
        );
        GraphResponseDto graph = new GraphResponseDto(
                "serial=တမန-၀၁၄၈၂၅", ViewMode.STANDARD, 2, 1, List.of(head), List.of()
        );

        when(graphService.getHouseholdTree(any(), any(), any(), anyInt(), any(), any(), anyBoolean()))
                .thenReturn(graph);
        when(aiClient.crossCheck(graph)).thenReturn(new CrossCheckResponseDto(
                "serial=တမန-၀၁၄၈၂၅", 0, Severity.LOW, "ကွဲလွဲချက် မတွေ့ရှိပါ။",
                List.of(), AiStatus.LOCAL_RULE_ENGINE, 1, Instant.now()
        ));
        when(historyRepo.save(any(VerificationHistory.class))).thenAnswer(inv -> {
            VerificationHistory h = inv.getArgument(0);
            Field idField = VerificationHistory.class.getDeclaredField("id");
            idField.setAccessible(true);
            idField.set(h, 7L);
            return h;
        });

        CrossCheckResponseDto result = service.runCrossCheck(
                new CrossCheckRequestDto(null, null, "တမန-၀၁၄၈၂၅", 2, ViewMode.STANDARD),
                "officer"
        );

        ArgumentCaptor<VerificationHistory> captor = ArgumentCaptor.forClass(VerificationHistory.class);
        verify(historyRepo).save(captor.capture());
        assertThat(captor.getValue().getSubjectSummary()).isEqualTo("တမန-၀၁၄၈၂၅ · ဦးအောင်မင်း");
        assertThat(result.historyId()).isEqualTo(7L);
    }

    @Test
    void runCrossCheck_fallsBackToEnglishNameWhenBurmeseNameBlank() throws Exception {
        HouseholdGraphService graphService = mock(HouseholdGraphService.class);
        AiClientPort aiClient = mock(AiClientPort.class);
        AuditService auditService = mock(AuditService.class);
        VerificationHistoryRepository historyRepo = mock(VerificationHistoryRepository.class);

        VerificationService service = new VerificationService(
                graphService, aiClient, auditService, historyRepo, new ObjectMapper()
        );

        HouseholdHeaderDto hh = new HouseholdHeaderDto(
                1L, "HH-101", "TKS", "LWK", LocalDate.of(2020, 1, 1),
                "10", null, null, null, "Street", "Ward", null, null, "Yangon",
                "Tamwe", "PS", "Yangon Region", 1, 1, LocalDate.of(2025, 1, 1)
        );
        MemberNodeDto head = new MemberNodeDto(
                1L, 1L, "HH-101", 1, 0,
                "U Aung Min", "U Aung Min", "   ", "U Aung Min", null,
                (short) 12, (short) 4, (short) 1958, LocalDate.of(1958, 4, 12), "M",
                null, null, null, null, null,
                "Head", "Engineer", null, null, null, null,
                "Bamar", "Myanmar", "Buddhism", null,
                null, "Yangon", "Bago", RecordStatus.ACTIVE, null, hh
        );
        GraphResponseDto graph = new GraphResponseDto(
                "serial=HH-101", ViewMode.STANDARD, 2, 1, List.of(head), List.of()
        );

        when(graphService.getHouseholdTree(any(), any(), any(), anyInt(), any(), any(), anyBoolean()))
                .thenReturn(graph);
        when(aiClient.crossCheck(graph)).thenReturn(new CrossCheckResponseDto(
                "serial=HH-101", 0, Severity.LOW, "ကွဲလွဲချက် မတွေ့ရှိပါ။",
                List.of(), AiStatus.LOCAL_RULE_ENGINE, 1, Instant.now()
        ));
        when(historyRepo.save(any(VerificationHistory.class))).thenAnswer(inv -> {
            VerificationHistory h = inv.getArgument(0);
            Field idField = VerificationHistory.class.getDeclaredField("id");
            idField.setAccessible(true);
            idField.set(h, 8L);
            return h;
        });

        service.runCrossCheck(
                new CrossCheckRequestDto(null, null, "HH-101", 2, ViewMode.STANDARD),
                "officer"
        );

        ArgumentCaptor<VerificationHistory> captor = ArgumentCaptor.forClass(VerificationHistory.class);
        verify(historyRepo).save(captor.capture());
        assertThat(captor.getValue().getSubjectSummary()).isEqualTo("HH-101 · U Aung Min");
    }
}
