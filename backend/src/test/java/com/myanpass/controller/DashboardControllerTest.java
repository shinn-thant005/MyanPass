package com.myanpass.controller;

import com.myanpass.dto.DashboardStatsDto;
import com.myanpass.exception.GlobalExceptionHandler;
import com.myanpass.repository.HouseholdMemberRepository;
import com.myanpass.repository.HouseholdRepository;
import com.myanpass.service.DashboardService;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.context.annotation.Import;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;

import java.util.List;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@WebMvcTest(controllers = DashboardController.class)
@Import({DashboardService.class, GlobalExceptionHandler.class})
class DashboardControllerTest {

    @Autowired
    private MockMvc mockMvc;

    @MockitoBean
    private HouseholdRepository householdRepository;

    @MockitoBean
    private HouseholdMemberRepository memberRepository;

    @Test
    void getStats_returnsTotalsAndAll15OfficialRegionsInCanonicalOrder() throws Exception {
        when(householdRepository.count()).thenReturn(6L);
        when(memberRepository.count()).thenReturn(28L);
        when(householdRepository.countHouseholdsByRegion()).thenReturn(List.of(
                new Object[]{"ရန်ကုန်တိုင်းဒေသကြီး", 1L},
                new Object[]{"မန္တလေးတိုင်းဒေသကြီး", 1L},
                new Object[]{"နေပြည်တော်ပြည်ထောင်စုနယ်မြေ", 1L},
                new Object[]{"ရှမ်းပြည်နယ်", 1L},
                new Object[]{"ပဲခူးတိုင်းဒေသကြီး", 1L},
                new Object[]{"မွန်ပြည်နယ်", 1L}
        ));

        mockMvc.perform(get("/api/v1/dashboard/stats"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.totalHouseholds").value(6))
                .andExpect(jsonPath("$.totalCitizens").value(28))
                .andExpect(jsonPath("$.householdsByRegion.length()").value(15))
                .andExpect(jsonPath("$.householdsByRegion[0].regionNameMm").value("နေပြည်တော်ပြည်ထောင်စုနယ်မြေ"))
                .andExpect(jsonPath("$.householdsByRegion[0].regionNameEn").value("Naypyitaw Union Territory"))
                .andExpect(jsonPath("$.householdsByRegion[0].householdCount").value(1))
                .andExpect(jsonPath("$.householdsByRegion[1].regionNameMm").value("ရန်ကုန်တိုင်းဒေသကြီး"))
                .andExpect(jsonPath("$.householdsByRegion[1].householdCount").value(1))
                .andExpect(jsonPath("$.householdsByRegion[4].regionNameMm").value("စစ်ကိုင်းတိုင်းဒေသကြီး"))
                .andExpect(jsonPath("$.householdsByRegion[4].householdCount").value(0))
                .andExpect(jsonPath("$.householdsByRegion[14].regionNameMm").value("ရခိုင်ပြည်နယ်"))
                .andExpect(jsonPath("$.householdsByRegion[14].householdCount").value(0));
    }

    @Test
    void dashboardService_normalizesEnglishAndAliasRegionNames() {
        HouseholdRepository hhRepo = mock(HouseholdRepository.class);
        HouseholdMemberRepository memberRepo = mock(HouseholdMemberRepository.class);
        when(hhRepo.count()).thenReturn(3L);
        when(memberRepo.count()).thenReturn(12L);
        when(hhRepo.countHouseholdsByRegion()).thenReturn(List.of(
                new Object[]{"Yangon Region", 2L},
                new Object[]{"Naypyitaw", 1L}
        ));

        DashboardService service = new DashboardService(hhRepo, memberRepo);
        DashboardStatsDto stats = service.getStats();

        assertThat(stats.totalHouseholds()).isEqualTo(3L);
        assertThat(stats.totalCitizens()).isEqualTo(12L);
        assertThat(stats.householdsByRegion()).hasSize(15);
        assertThat(stats.householdsByRegion().get(0).householdCount()).isEqualTo(1L);
        assertThat(stats.householdsByRegion().get(1).householdCount()).isEqualTo(2L);
        assertThat(stats.householdsByRegion().get(2).householdCount()).isZero();
    }
}
