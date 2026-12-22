package com.myanpass.controller;

import com.myanpass.dto.CitizenHistoryDto;
import com.myanpass.dto.HouseholdSummaryDto;
import com.myanpass.dto.MemberLookupDto;
import com.myanpass.dto.PageResponseDto;
import com.myanpass.exception.GlobalExceptionHandler;
import com.myanpass.service.CitizenManagementService;
import com.myanpass.service.Form66ExcelExportService;
import com.myanpass.service.HouseholdManagementService;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.context.annotation.Import;
import org.springframework.http.MediaType;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;

import java.util.List;

import static org.hamcrest.Matchers.containsString;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.patch;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.header;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@WebMvcTest(controllers = {
        HouseholdManagementController.class,
        CitizenManagementController.class
})
@Import(GlobalExceptionHandler.class)
class ManagementControllersTest {

    @Autowired
    private MockMvc mockMvc;

    @MockitoBean
    private HouseholdManagementService householdService;

    @MockitoBean
    private Form66ExcelExportService excelExportService;

    @MockitoBean
    private CitizenManagementService citizenService;

    @Test
    void lookupCitizens_andGetHistory_returnReadOnlyData() throws Exception {
        when(citizenService.lookup("Aung"))
                .thenReturn(List.of(new MemberLookupDto(
                        1L, "U Aung Min", "ဦးအောင်မင်း", "12/TaMaNa(N)084211",
                        1L, "တမန-၀၁၄၈၂၅", "တာမွေ", "အိမ်ထောင်ဦးစီး", "M")));

        mockMvc.perform(get("/api/v1/citizens/lookup").param("q", "Aung"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$[0].fullNameEn").value("U Aung Min"))
                .andExpect(jsonPath("$[0].serialNumber").value("တမန-၀၁၄၈၂၅"));

        when(citizenService.getHistory(19L))
                .thenReturn(new CitizenHistoryDto(19L, List.of(), List.of()));
        mockMvc.perform(get("/api/v1/citizens/19/history"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.memberId").value(19));
    }

    @Test
    void searchHouseholds_returnsPagedReadOnlyResults() throws Exception {
        HouseholdSummaryDto summary = new HouseholdSummaryDto(
                1L, "တမန-၀၁၄၈၂၅", "ကျောက်မြောင်းအရှေ့", "တာမွေ",
                "ရန်ကုန်တိုင်းဒေသကြီး", 2, 1, 7
        );
        when(householdService.searchHouseholds("တမန", 0, 10))
                .thenReturn(new PageResponseDto<>(List.of(summary), 0, 10, 1, 1));

        mockMvc.perform(get("/api/v1/households/search")
                        .param("q", "တမန")
                        .param("page", "0")
                        .param("size", "10"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.content[0].serialNumber").value("တမန-၀၁၄၈၂၅"));
    }

    @Test
    void writeAndMutateEndpoints_areRemovedForReadOnlyLayer() throws Exception {
        mockMvc.perform(post("/api/v1/households")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"serialNumber\":\"HH-999\"}"))
                .andExpect(status().isNotFound());

        mockMvc.perform(put("/api/v1/households/1")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"serialNumber\":\"HH-999\"}"))
                .andExpect(status().isNotFound());

        mockMvc.perform(post("/api/v1/citizens")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"fullNameEn\":\"Test\",\"sex\":\"M\"}"))
                .andExpect(status().isNotFound());

        mockMvc.perform(put("/api/v1/citizens/1")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"fullNameEn\":\"Test\",\"sex\":\"M\"}"))
                .andExpect(status().isNotFound());

        mockMvc.perform(post("/api/v1/citizens/link")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"sourceMemberId\":1,\"targetMemberId\":2,\"relationType\":\"SPOUSE\"}"))
                .andExpect(status().isNotFound());

        mockMvc.perform(delete("/api/v1/citizens/1/link").param("relationType", "FATHER"))
                .andExpect(status().isNotFound());

        mockMvc.perform(post("/api/v1/citizens/1/move-household")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"targetHouseholdId\":2}"))
                .andExpect(status().isNotFound());

        mockMvc.perform(post("/api/v1/citizens/1/divorce")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{}"))
                .andExpect(status().isNotFound());

        mockMvc.perform(patch("/api/v1/citizens/1/vital-status")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"isDeceased\":true}"))
                .andExpect(status().isNotFound());
    }

    @Test
    void exportHouseholdExcel_returnsXlsxAttachmentWithUtf8Disposition() throws Exception {
        byte[] fakeXlsx = new byte[]{0x50, 0x4B, 0x03, 0x04};
        when(excelExportService.exportHousehold(eq(1L), any()))
                .thenReturn(new Form66ExcelExportService.ExcelExportPayload("တမန-၀၁၄၈၂၅", fakeXlsx));

        mockMvc.perform(get("/api/v1/households/1/export/excel"))
                .andExpect(status().isOk())
                .andExpect(header().string("Content-Type",
                        "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"))
                .andExpect(header().string("Content-Disposition",
                        containsString("filename=\"Form66_6_HH_1.xlsx\"")))
                .andExpect(header().string("Content-Disposition",
                        containsString("filename*=UTF-8''Form66_6_")));
    }
}
