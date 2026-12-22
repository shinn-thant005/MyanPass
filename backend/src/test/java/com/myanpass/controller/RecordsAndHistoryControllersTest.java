package com.myanpass.controller;

import com.myanpass.domain.AiStatus;
import com.myanpass.domain.HouseholdRecordStatus;
import com.myanpass.domain.RecordStatus;
import com.myanpass.domain.Severity;
import com.myanpass.domain.VerificationStatus;
import com.myanpass.domain.ViewMode;
import com.myanpass.dto.CrossCheckFindingDto;
import com.myanpass.dto.HouseholdSummaryDto;
import com.myanpass.dto.MemberNodeDto;
import com.myanpass.dto.PageResponseDto;
import com.myanpass.dto.VerificationHistoryDetailDto;
import com.myanpass.dto.VerificationHistorySummaryDto;
import com.myanpass.exception.GlobalExceptionHandler;
import com.myanpass.service.CitizenManagementService;
import com.myanpass.service.Form66ExcelExportService;
import com.myanpass.service.HouseholdManagementService;
import com.myanpass.service.VerificationService;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.context.annotation.Import;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;

import java.time.Instant;
import java.time.LocalDate;
import java.util.List;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@WebMvcTest(controllers = {
        VerificationController.class,
        HouseholdManagementController.class,
        CitizenManagementController.class
})
@Import(GlobalExceptionHandler.class)
class RecordsAndHistoryControllersTest {

    @Autowired
    private MockMvc mockMvc;

    @MockitoBean
    private VerificationService verificationService;

    @MockitoBean
    private HouseholdManagementService householdService;

    @MockitoBean
    private Form66ExcelExportService excelExportService;

    @MockitoBean
    private CitizenManagementService citizenService;

    @Test
    void listHistoryAndDetail_returnPaginatedSnapshot() throws Exception {
        Instant now = Instant.parse("2026-12-20T08:00:00Z");
        VerificationHistorySummaryDto summary = new VerificationHistorySummaryDto(
                42L, "serial=HH-102", "HH-102", null, "HH-102 · U Kyaw Zin",
                2, ViewMode.STANDARD, 68, Severity.HIGH, 2, 6,
                AiStatus.LOCAL_RULE_ENGINE, VerificationStatus.COMPLETED, "2 anomalies", now
        );
        when(verificationService.listHistory(eq(Severity.HIGH), eq("HH-102"), any(), any(), eq(0), eq(10)))
                .thenReturn(new PageResponseDto<>(List.of(summary), 0, 10, 1, 1));

        mockMvc.perform(get("/api/v1/verify/history")
                        .param("severity", "HIGH")
                        .param("q", "HH-102")
                        .param("fromDate", "2026-12-01")
                        .param("toDate", "2026-12-31")
                        .param("page", "0")
                        .param("size", "10"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.totalElements").value(1))
                .andExpect(jsonPath("$.content[0].id").value(42))
                .andExpect(jsonPath("$.content[0].severity").value("HIGH"))
                .andExpect(jsonPath("$.content[0].findingCount").value(2));

        VerificationHistoryDetailDto detail = new VerificationHistoryDetailDto(
                42L, "serial=HH-102", "HH-102", null, "HH-102 · U Kyaw Zin",
                2, ViewMode.STANDARD, 68, Severity.HIGH, 1, 6,
                AiStatus.LOCAL_RULE_ENGINE, VerificationStatus.COMPLETED, "Summary",
                "flutter-workstation", now,
                List.of(new CrossCheckFindingDto("FATHER_NAME_CONFLICT", Severity.HIGH,
                        "Father name mismatch", "Desc", List.of(1L), "fatherNameRaw",
                        "U Aung", "Maung Aung", "Verify Form 66/6"))
        );
        when(verificationService.getHistoryDetail(42L)).thenReturn(detail);

        mockMvc.perform(get("/api/v1/verify/history/42"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.id").value(42))
                .andExpect(jsonPath("$.findings[0].code").value("FATHER_NAME_CONFLICT"));
    }

    @Test
    void searchHouseholds_andListRecords_returnPagedDto() throws Exception {
        HouseholdSummaryDto hh = new HouseholdSummaryDto(
                2L, "HH-102", "U Kyaw Zin", "Ward 4", "Mandalay",
                "Mahaaungmye", "Mandalay Region", 2, 2, 4,
                HouseholdRecordStatus.ACTIVE, Instant.now(), Instant.now()
        );
        when(householdService.searchHouseholds("Kyaw", 0, 20))
                .thenReturn(new PageResponseDto<>(List.of(hh), 0, 20, 1, 1));

        mockMvc.perform(get("/api/v1/households/search")
                        .param("q", "Kyaw")
                        .param("page", "0")
                        .param("size", "20"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.content[0].serialNumber").value("HH-102"))
                .andExpect(jsonPath("$.content[0].headName").value("U Kyaw Zin"));

        when(householdService.listHouseholdRecords(
                eq("HH-102"), eq("Mandalay Region"), any(), eq("Mahaaungmye"),
                eq(HouseholdRecordStatus.ACTIVE), any(), any(), any(), any(),
                eq(0), eq(20), eq("serialNumber"), eq("desc")
        )).thenReturn(new PageResponseDto<>(List.of(hh), 0, 20, 1, 1));

        mockMvc.perform(get("/api/v1/households/records")
                        .param("q", "HH-102")
                        .param("region", "Mandalay Region")
                        .param("township", "Mahaaungmye")
                        .param("recordStatus", "ACTIVE")
                        .param("sortBy", "serialNumber")
                        .param("sortDir", "desc"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.totalPages").value(1));
    }

    @Test
    void listCitizenRecords_forwardsDynamicSpecificationFilters() throws Exception {
        MemberNodeDto member = new MemberNodeDto(
                8L, 2L, "HH-102", 3, 0, "Maung Min Khant", "Maung Min Khant",
                null, "Maung Min Khant", null, null, null, null, LocalDate.of(2018, 8, 14), "M",
                null, null, null, null, null, "Son", "Student",
                null, null, null, null, null, null, null, null,
                null, "Mandalay", "Mandalay", RecordStatus.ACTIVE, null, null
        );
        when(citizenService.listCitizenRecords(
                eq("Min"), eq("HH-102"), any(), any(), any(),
                any(), any(), eq(RecordStatus.ACTIVE), eq(false), eq("M"), eq("Student"),
                any(), any(), any(), any(), eq(0), eq(20), eq("fullNameEn"), eq("asc")
        )).thenReturn(new PageResponseDto<>(List.of(member), 0, 20, 1, 1));

        mockMvc.perform(get("/api/v1/citizens/records")
                        .param("q", "Min")
                        .param("householdSerial", "HH-102")
                        .param("recordStatus", "ACTIVE")
                        .param("hasNrc", "false")
                        .param("sex", "M")
                        .param("occupation", "Student"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.content[0].fullNameEn").value("Maung Min Khant"))
                .andExpect(jsonPath("$.totalElements").value(1));
    }
}
