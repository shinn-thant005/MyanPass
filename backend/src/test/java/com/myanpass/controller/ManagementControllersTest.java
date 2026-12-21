package com.myanpass.controller;

import com.myanpass.domain.RecordStatus;
import com.myanpass.domain.RelationType;
import com.myanpass.dto.CitizenHistoryDto;
import com.myanpass.dto.HouseholdCreatedResponseDto;
import com.myanpass.dto.HouseholdHeaderDto;
import com.myanpass.dto.MemberLookupDto;
import com.myanpass.dto.MemberNodeDto;
import com.myanpass.exception.GlobalExceptionHandler;
import com.myanpass.service.CitizenManagementService;
import com.myanpass.service.HouseholdManagementService;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.context.annotation.Import;
import org.springframework.http.MediaType;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;

import java.time.LocalDate;
import java.util.List;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.patch;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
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
    private CitizenManagementService citizenService;

    @Test
    void createHousehold_returns201() throws Exception {
        HouseholdHeaderDto header = new HouseholdHeaderDto(
                5L, "HH-105", null, null, LocalDate.of(2026, 1, 1),
                "12", null, null, null, "Main St", "Ward 1", null, null,
                "Yangon", "Kamayut", null, "Yangon Region", null, null, null
        );
        when(householdService.createHousehold(any(), any()))
                .thenReturn(new HouseholdCreatedResponseDto(header, List.of()));

        mockMvc.perform(post("/api/v1/households")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"serialNumber": "HH-105", "township": "Kamayut", "existingMemberIds": [1]}
                                """))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.household.serialNumber").value("HH-105"));
    }

    @Test
    void lookupCitizens_returnsMatches() throws Exception {
        when(citizenService.lookup("Aung"))
                .thenReturn(List.of(new MemberLookupDto(
                        1L, "U Aung Min", "ဦးအောင်မင်း", "12/TaMaNa(N)041208",
                        1L, "HH-101", "Tamwe", "Head", "M")));

        mockMvc.perform(get("/api/v1/citizens/lookup").param("q", "Aung"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$[0].fullNameEn").value("U Aung Min"));
    }

    @Test
    void createUpdateLinkUnlinkMoveCitizen_endpointsWork() throws Exception {
        MemberNodeDto node = new MemberNodeDto(
                19L, 1L, "HH-101", 6, 0, "Maung Min", "Maung Min",
                null, "Maung Min", null, null, null, null, null, "M",
                null, null, null, null, null, "Son", "Student",
                null, null, null, null, null, null, null, null,
                null, "Yangon", "Yangon", RecordStatus.ACTIVE, null, null
        );
        when(citizenService.createMember(any(), any())).thenReturn(node);
        when(citizenService.updateMember(eq(19L), any(), any())).thenReturn(node);
        when(citizenService.linkRelation(any(), any())).thenReturn(node);
        when(citizenService.unlinkRelation(eq(19L), eq(RelationType.FATHER), any())).thenReturn(node);
        when(citizenService.moveHousehold(eq(19L), any(), any())).thenReturn(node);

        mockMvc.perform(post("/api/v1/citizens")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"fullNameEn": "Maung Min", "sex": "M", "householdId": 1}
                                """))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.id").value(19));

        mockMvc.perform(put("/api/v1/citizens/19")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"fullNameEn": "Maung Min", "sex": "M"}
                                """))
                .andExpect(status().isOk());

        mockMvc.perform(post("/api/v1/citizens/link")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"sourceMemberId": 1, "targetMemberId": 19, "relationType": "FATHER"}
                                """))
                .andExpect(status().isOk());

        mockMvc.perform(delete("/api/v1/citizens/19/link")
                        .param("relationType", "FATHER"))
                .andExpect(status().isOk());

        mockMvc.perform(post("/api/v1/citizens/19/move-household")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"targetHouseholdId": 2, "relationshipToHead": "Son", "reason": "Married"}
                                """))
                .andExpect(status().isOk());

        when(citizenService.divorce(eq(19L), any(), any())).thenReturn(node);
        mockMvc.perform(post("/api/v1/citizens/19/divorce")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"endDate": "2026-02-14", "reason": "Divorced"}
                                """))
                .andExpect(status().isOk());

        when(citizenService.getHistory(19L))
                .thenReturn(new CitizenHistoryDto(19L, List.of(), List.of()));
        mockMvc.perform(get("/api/v1/citizens/19/history"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.memberId").value(19));

        when(citizenService.updateVitalStatus(eq(19L), any(), any())).thenReturn(node);
        mockMvc.perform(patch("/api/v1/citizens/19/vital-status")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"isDeceased": true, "dateOfDeath": "2024-05-01", "deathRemark": "Natural causes"}
                                """))
                .andExpect(status().isOk());
    }
}
