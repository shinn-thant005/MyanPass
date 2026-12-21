package com.myanpass.service;

import com.myanpass.domain.Household;
import com.myanpass.domain.HouseholdMember;
import com.myanpass.domain.HouseholdMembershipHistory;
import com.myanpass.domain.MaritalRelationshipHistory;
import com.myanpass.domain.MaritalStatus;
import com.myanpass.domain.MembershipStatus;
import com.myanpass.domain.RecordStatus;
import com.myanpass.domain.RelationType;
import com.myanpass.dto.AssignHouseholdRequestDto;
import com.myanpass.dto.CreateMemberRequestDto;
import com.myanpass.dto.DivorceRequestDto;
import com.myanpass.dto.LinkRelationRequestDto;
import com.myanpass.dto.MemberNodeDto;
import com.myanpass.dto.VitalStatusRequestDto;
import com.myanpass.exception.InvalidQueryException;
import com.myanpass.mapper.HouseholdGraphMapper;
import com.myanpass.repository.HouseholdMemberRepository;
import com.myanpass.repository.HouseholdMembershipHistoryRepository;
import com.myanpass.repository.HouseholdRepository;
import com.myanpass.repository.MaritalRelationshipHistoryRepository;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.Spy;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.test.util.ReflectionTestUtils;

import java.time.LocalDate;
import java.util.Optional;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.contains;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class CitizenManagementServiceTest {

    @Mock
    private HouseholdMemberRepository memberRepository;
    @Mock
    private HouseholdRepository householdRepository;
    @Mock
    private HouseholdMembershipHistoryRepository membershipHistoryRepository;
    @Mock
    private MaritalRelationshipHistoryRepository maritalHistoryRepository;
    @Spy
    private HouseholdGraphMapper mapper = new HouseholdGraphMapper();
    @Mock
    private AuditService auditService;

    @InjectMocks
    private CitizenManagementService service;

    @Test
    void createMember_allowsMinorWithoutNrcAndAssignsNextSrNo() {
        Household hh = household(1L, "HH-101", "Yangon", "Tamwe");
        when(householdRepository.findById(1L)).thenReturn(Optional.of(hh));
        when(memberRepository.findMaxSrNoByHouseholdId(1L)).thenReturn(5);
        when(memberRepository.save(any(HouseholdMember.class))).thenAnswer(inv -> {
            HouseholdMember m = inv.getArgument(0);
            ReflectionTestUtils.setField(m, "id", 19L);
            return m;
        });

        CreateMemberRequestDto req = new CreateMemberRequestDto(
                1L, null, "မောင်သော်ဇင်", "Maung Thaw Zin", null,
                (short) 10, (short) 5, (short) 2022, LocalDate.of(2022, 5, 10), "M",
                null, null, null, null, null, "Grandson", "Infant",
                null, null, null, "   ", "Bamar", "Myanmar", "Buddhism",
                "Minor without NRC", "", "Yangon", "Yangon", RecordStatus.ACTIVE
        );

        MemberNodeDto created = service.createMember(req, "tester");

        assertThat(created.id()).isEqualTo(19L);
        assertThat(created.nrcNumber()).isNull();
        assertThat(created.uidNumber()).isNull();
        assertThat(created.srNo()).isEqualTo(6);
        assertThat(created.householdId()).isEqualTo(1L);
        verify(auditService).record(eq("tester"), eq("CREATE_CITIZEN"), contains("hasNrc=false"));
    }

    @Test
    void linkRelation_updatesSpouseSymmetricallyAndUnlinksBothSides() {
        HouseholdMember a = member(1L, "U Aung Min", "M", null);
        HouseholdMember b = member(2L, "Daw Khin Marlar", "F", null);
        when(memberRepository.findByIdWithHousehold(1L)).thenReturn(Optional.of(a));
        when(memberRepository.findByIdWithHousehold(2L)).thenReturn(Optional.of(b));
        when(memberRepository.save(any(HouseholdMember.class))).thenAnswer(inv -> inv.getArgument(0));

        service.linkRelation(new LinkRelationRequestDto(1L, 2L, RelationType.SPOUSE), "tester");

        assertThat(a.getSpouseId()).isEqualTo(2L);
        assertThat(b.getSpouseId()).isEqualTo(1L);
        verify(auditService).record(eq("tester"), eq("LINK_RELATION"), contains("type=SPOUSE"));

        service.unlinkRelation(1L, RelationType.SPOUSE, "tester");

        assertThat(a.getSpouseId()).isNull();
        assertThat(b.getSpouseId()).isNull();
        verify(auditService).record(eq("tester"), eq("UNLINK_RELATION"), contains("type=SPOUSE"));
    }

    @Test
    void linkRelation_rejectsSelfLinkAndConflictingFather() {
        assertThatThrownBy(() -> service.linkRelation(new LinkRelationRequestDto(1L, 1L, RelationType.SPOUSE), "tester"))
                .isInstanceOf(InvalidQueryException.class)
                .hasMessageContaining("themselves");

        HouseholdMember newFather = member(10L, "U Ba", "M", null);
        HouseholdMember child = member(11L, "Maung Kyaw", "M", null);
        child.setFatherId(1L);
        when(memberRepository.findByIdWithHousehold(10L)).thenReturn(Optional.of(newFather));
        when(memberRepository.findByIdWithHousehold(11L)).thenReturn(Optional.of(child));

        assertThatThrownBy(() -> service.linkRelation(new LinkRelationRequestDto(10L, 11L, RelationType.FATHER), "tester"))
                .isInstanceOf(InvalidQueryException.class)
                .hasMessageContaining("different father");
    }

    @Test
    void moveHousehold_updatesHouseholdSrNoCityHistoryAndAuditLog() {
        Household oldHh = household(1L, "HH-101", "Yangon", "Tamwe");
        Household newHh = household(2L, "HH-102", "Mandalay", "Mahaaungmye");
        HouseholdMember m = member(3L, "Maung Kyaw Zin", "M", oldHh);
        HouseholdMembershipHistory currentHist = new HouseholdMembershipHistory(
                3L, oldHh, "Son", MembershipStatus.CURRENT, LocalDate.of(2021, 3, 15), "Initial");
        when(memberRepository.findByIdWithHousehold(3L)).thenReturn(Optional.of(m));
        when(householdRepository.findById(2L)).thenReturn(Optional.of(newHh));
        when(memberRepository.findMaxSrNoByHouseholdId(2L)).thenReturn(5);
        when(membershipHistoryRepository.findByMemberIdAndStatus(3L, MembershipStatus.CURRENT))
                .thenReturn(Optional.of(currentHist));
        when(memberRepository.save(any(HouseholdMember.class))).thenAnswer(inv -> inv.getArgument(0));

        MemberNodeDto moved = service.moveHousehold(
                3L, new AssignHouseholdRequestDto(3L, 2L, "Son", "Married & moved"), "tester"
        );

        assertThat(moved.householdId()).isEqualTo(2L);
        assertThat(moved.srNo()).isEqualTo(6);
        assertThat(moved.currentCity()).isEqualTo("Mandalay");
        assertThat(moved.relationshipToHead()).isEqualTo("Son");
        assertThat(currentHist.getStatus()).isEqualTo(MembershipStatus.PREVIOUS);
        assertThat(currentHist.getReason()).isEqualTo("Married & moved");
        assertThat(currentHist.getEndDate()).isNotNull();
        verify(membershipHistoryRepository).save(any(HouseholdMembershipHistory.class));
        verify(auditService).record(eq("tester"), eq("MOVE_HOUSEHOLD"), contains("toHh=2"));
    }

    @Test
    void divorce_clearsSpouseSymmetricallyPreservesChildrenAndRecordsHistory() {
        Household hh = household(1L, "HH-101", "Yangon", "Tamwe");
        HouseholdMember father = member(1L, "U Aung Min", "M", hh);
        HouseholdMember mother = member(2L, "Daw Khin Marlar", "F", hh);
        HouseholdMember child = member(3L, "Maung Kyaw Zin", "M", hh);
        father.setSpouseId(2L);
        mother.setSpouseId(1L);
        child.setFatherId(1L);
        child.setMotherId(2L);

        MaritalRelationshipHistory currentMarriage = new MaritalRelationshipHistory(
                1L, 2L, MaritalStatus.CURRENT, LocalDate.of(1986, 1, 1), null, "Married"
        );
        when(memberRepository.findByIdWithHousehold(1L)).thenReturn(Optional.of(father));
        when(memberRepository.findByIdWithHousehold(2L)).thenReturn(Optional.of(mother));
        when(maritalHistoryRepository.findByPairAndStatus(1L, 2L, MaritalStatus.CURRENT))
                .thenReturn(Optional.of(currentMarriage));
        when(memberRepository.save(any(HouseholdMember.class))).thenAnswer(inv -> inv.getArgument(0));

        MemberNodeDto result = service.divorce(1L, new DivorceRequestDto(LocalDate.of(2026, 2, 14), "Mutual"), "tester");

        assertThat(result.spouseId()).isNull();
        assertThat(father.getSpouseId()).isNull();
        assertThat(mother.getSpouseId()).isNull();
        // Parent-child links remain completely untouched!
        assertThat(child.getFatherId()).isEqualTo(1L);
        assertThat(child.getMotherId()).isEqualTo(2L);
        assertThat(currentMarriage.getStatus()).isEqualTo(MaritalStatus.DIVORCED);
        assertThat(currentMarriage.getEndDate()).isEqualTo(LocalDate.of(2026, 2, 14));
        assertThat(currentMarriage.getNote()).isEqualTo("Mutual");
        verify(maritalHistoryRepository).save(currentMarriage);
        verify(auditService).record(eq("tester"), eq("DIVORCE_SPOUSE"), contains("memberA=1,memberB=2"));
    }

    @Test
    void updateVitalStatus_marksDeceasedAndRestoresAliveWithAudit() {
        Household hh = household(1L, "HH-101", "Yangon", "Tamwe");
        HouseholdMember m = member(5L, "Daw Mya Yin", "F", hh);
        when(memberRepository.findByIdWithHousehold(5L)).thenReturn(Optional.of(m));
        when(memberRepository.save(any(HouseholdMember.class))).thenAnswer(inv -> inv.getArgument(0));

        MemberNodeDto deceased = service.updateVitalStatus(
                5L, new VitalStatusRequestDto(true, LocalDate.of(2021, 8, 19), "Natural causes", false), "tester");

        assertThat(deceased.isDeceased()).isTrue();
        assertThat(deceased.recordStatus()).isEqualTo(RecordStatus.DECEASED);
        assertThat(deceased.dateOfDeath()).isEqualTo(LocalDate.of(2021, 8, 19));
        verify(auditService).record(eq("tester"), eq("MARK_DECEASED"), contains("citizenId=5"));

        MemberNodeDto alive = service.updateVitalStatus(
                5L, new VitalStatusRequestDto(false, null, null, true), "tester");

        assertThat(alive.isDeceased()).isFalse();
        assertThat(alive.recordStatus()).isEqualTo(RecordStatus.ACTIVE);
        assertThat(alive.dateOfDeath()).isNull();
        verify(auditService).record(eq("tester"), eq("MARK_ALIVE"), contains("citizenId=5"));
    }

    private Household household(long id, String serial, String town, String township) {
        Household h = new Household();
        ReflectionTestUtils.setField(h, "id", id);
        h.updateHeader(serial, null, null, null, null, null, null, null, null, null,
                null, null, town, township, null, null, null, null, null);
        return h;
    }

    private HouseholdMember member(long id, String name, String sex, Household hh) {
        HouseholdMember m = new HouseholdMember();
        ReflectionTestUtils.setField(m, "id", id);
        m.assignHousehold(hh, 1, "Head");
        m.updateDetails(null, name, null, null, null, null, null, sex,
                null, null, "Head", null, null, null, null, null,
                null, null, null, null, null, null, null, RecordStatus.ACTIVE);
        return m;
    }
}
