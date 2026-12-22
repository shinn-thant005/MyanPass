package com.myanpass.service;

import com.myanpass.domain.Household;
import com.myanpass.domain.HouseholdMember;
import com.myanpass.domain.HouseholdMembershipHistory;
import com.myanpass.domain.MaritalRelationshipHistory;
import com.myanpass.domain.MaritalStatus;
import com.myanpass.domain.MembershipStatus;
import com.myanpass.domain.RecordStatus;
import com.myanpass.dto.CitizenHistoryDto;
import com.myanpass.dto.MemberLookupDto;
import com.myanpass.exception.ResourceNotFoundException;
import com.myanpass.mapper.HouseholdGraphMapper;
import com.myanpass.repository.HouseholdMemberRepository;
import com.myanpass.repository.HouseholdMembershipHistoryRepository;
import com.myanpass.repository.MaritalRelationshipHistoryRepository;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.Spy;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.data.domain.PageRequest;
import org.springframework.test.util.ReflectionTestUtils;

import java.time.LocalDate;
import java.util.List;
import java.util.Optional;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class CitizenManagementServiceTest {

    @Mock
    private HouseholdMemberRepository memberRepository;
    @Mock
    private HouseholdMembershipHistoryRepository membershipHistoryRepository;
    @Mock
    private MaritalRelationshipHistoryRepository maritalHistoryRepository;
    @Spy
    private HouseholdGraphMapper mapper = new HouseholdGraphMapper();

    @InjectMocks
    private CitizenManagementService service;

    @Test
    void lookup_normalizesIdentifiersAndSkipsEmptyQuery() {
        MemberLookupDto row = new MemberLookupDto(
                1L, "U Aung Min", "ဦးအောင်မင်း", "12/TaMaNa(N)084211",
                1L, "တမန-၀၁၄၈၂၅", "တာမွေ", "အိမ်ထောင်ဦးစီး", "M"
        );
        when(memberRepository.searchLookup("တမန-၀၁၄၈၂၅", PageRequest.of(0, 20))).thenReturn(List.of(row));
        when(memberRepository.searchLookup("12/TaMaNa(N)142856", PageRequest.of(0, 20))).thenReturn(List.of(row));

        assertThat(service.lookup("   ")).isEmpty();
        assertThat(service.lookup(null)).isEmpty();
        org.mockito.Mockito.verifyNoInteractions(memberRepository);

        List<MemberLookupDto> serialResults = service.lookup("  တမန-014825  ");
        assertThat(serialResults).hasSize(1);
        assertThat(serialResults.get(0).serialNumber()).isEqualTo("တမန-၀၁၄၈၂၅");

        List<MemberLookupDto> nrcResults = service.lookup("12/TaMaNa(Naing)142856");
        assertThat(nrcResults).hasSize(1);

        when(memberRepository.searchLookup("Aung Min", PageRequest.of(0, 20))).thenReturn(List.of());
        when(memberRepository.searchLookup("ဦးအောင်မင်း", PageRequest.of(0, 20))).thenReturn(List.of());
        assertThat(service.lookup("Aung Min")).isEmpty();
        assertThat(service.lookup("ဦးအောင်မင်း")).isEmpty();
    }

    @Test
    void getHistory_returnsPreviousHouseholdsAndFormerSpouses() {
        Household oldHh = new Household();
        ReflectionTestUtils.setField(oldHh, "id", 1L);
        oldHh.updateHeader("တမန-၀၁၄၈၂၅", null, null, null, null, null, null, null, null, null,
                null, null, "ရန်ကုန်", "တာမွေ", null, "ရန်ကုန်တိုင်းဒေသကြီး", null, null, null);

        HouseholdMember subject = new HouseholdMember();
        ReflectionTestUtils.setField(subject, "id", 13L);
        subject.assignHousehold(oldHh, 1, "အိမ်ထောင်ဦးစီး");
        subject.updateDetails("ဒေါ်စုမြတ်နိုး", "Daw Su Myat Noe", null, null, null, null, null, "F",
                null, null, "အိမ်ထောင်ဦးစီး", null, null, null, null, null,
                null, null, null, null, null, null, null, RecordStatus.ACTIVE);

        HouseholdMember former = new HouseholdMember();
        ReflectionTestUtils.setField(former, "id", 16L);
        former.assignHousehold(oldHh, 4, "အိမ်ထောင်ဖက်ဟောင်း");
        former.updateDetails("ဦးဇော်မျိုး", "U Zaw Myo", null, null, null, null, null, "M",
                null, null, "အိမ်ထောင်ဖက်ဟောင်း", null, null, null, null, "15/PaMaNa(N)118765",
                null, null, null, null, null, null, null, RecordStatus.MOVED_OUT);

        HouseholdMembershipHistory prev = new HouseholdMembershipHistory(
                13L, oldHh, "သမီး", MembershipStatus.PREVIOUS, LocalDate.of(2019, 3, 10), "Transferred"
        );
        MaritalRelationshipHistory divorced = new MaritalRelationshipHistory(
                13L, 16L, MaritalStatus.DIVORCED, LocalDate.of(2015, 2, 14), LocalDate.of(2018, 5, 10), "Divorced"
        );

        when(memberRepository.findByIdWithHousehold(13L)).thenReturn(Optional.of(subject));
        when(membershipHistoryRepository.findPreviousByMemberId(13L)).thenReturn(List.of(prev));
        when(maritalHistoryRepository.findFormerByMemberId(13L)).thenReturn(List.of(divorced));
        when(memberRepository.findAllByIdInWithHousehold(List.of(16L))).thenReturn(List.of(former));

        CitizenHistoryDto history = service.getHistory(13L);
        assertThat(history.memberId()).isEqualTo(13L);
        assertThat(history.previousHouseholds()).hasSize(1);
        assertThat(history.previousHouseholds().get(0).serialNumber()).isEqualTo("တမန-၀၁၄၈၂၅");
        assertThat(history.formerSpouses()).hasSize(1);
        assertThat(history.formerSpouses().get(0).fullNameMm()).isEqualTo("ဦးဇော်မျိုး");
        assertThat(history.formerSpouses().get(0).status()).isEqualTo("DIVORCED");
    }

    @Test
    void getHistory_throwsNotFoundForUnknownCitizen() {
        when(memberRepository.findByIdWithHousehold(999L)).thenReturn(Optional.empty());
        assertThatThrownBy(() -> service.getHistory(999L))
                .isInstanceOf(ResourceNotFoundException.class);
    }
}
