package com.myanpass.repository;

import com.myanpass.domain.HouseholdMember;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.time.LocalDate;
import java.util.Collection;
import java.util.List;
import java.util.Optional;

public interface HouseholdMemberRepository extends JpaRepository<HouseholdMember, Long> {

    @Query("SELECT m FROM HouseholdMember m JOIN FETCH m.household WHERE m.id = :id")
    Optional<HouseholdMember> findByIdWithHousehold(@Param("id") Long id);

    @Query("SELECT m FROM HouseholdMember m JOIN FETCH m.household WHERE LOWER(m.nrcNumber) = LOWER(:nrcNumber)")
    Optional<HouseholdMember> findByNrcNumberIgnoreCase(@Param("nrcNumber") String nrcNumber);

    @Query("SELECT m FROM HouseholdMember m JOIN FETCH m.household WHERE LOWER(m.uidNumber) = LOWER(:uidNumber)")
    Optional<HouseholdMember> findByUidNumberIgnoreCase(@Param("uidNumber") String uidNumber);

    @Query("SELECT m FROM HouseholdMember m JOIN FETCH m.household WHERE m.id IN :ids")
    List<HouseholdMember> findAllByIdInWithHousehold(@Param("ids") Collection<Long> ids);

    @Query("SELECT m FROM HouseholdMember m JOIN FETCH m.household WHERE m.fatherId = :parentId OR m.motherId = :parentId")
    List<HouseholdMember> findChildrenByParentId(@Param("parentId") Long parentId);

    @Query("SELECT m FROM HouseholdMember m JOIN FETCH m.household WHERE m.spouseId = :memberId")
    List<HouseholdMember> findSpouseBacklinks(@Param("memberId") Long memberId);

    @Query("""
            SELECT m FROM HouseholdMember m JOIN FETCH m.household
            WHERE m.id <> :memberId
              AND ((:fatherId IS NOT NULL AND m.fatherId = :fatherId)
                   OR (:motherId IS NOT NULL AND m.motherId = :motherId))
            """)
    List<HouseholdMember> findSiblings(
            @Param("memberId") Long memberId,
            @Param("fatherId") Long fatherId,
            @Param("motherId") Long motherId
    );

    @Query("SELECT m FROM HouseholdMember m JOIN FETCH m.household WHERE m.household.id = :householdId AND m.id <> :excludeId")
    List<HouseholdMember> findHouseholdPeers(@Param("householdId") Long householdId, @Param("excludeId") Long excludeId);

    @Query("""
            SELECT m FROM HouseholdMember m JOIN FETCH m.household
            WHERE m.id <> :memberId
              AND m.household.id <> :householdId
              AND m.sex = :sex
              AND m.dateOfBirth = :dateOfBirth
              AND ((:fatherId IS NOT NULL AND m.fatherId = :fatherId)
                   OR (:motherId IS NOT NULL AND m.motherId = :motherId))
            """)
    List<HouseholdMember> findTransferCandidates(
            @Param("memberId") Long memberId,
            @Param("householdId") Long householdId,
            @Param("sex") String sex,
            @Param("dateOfBirth") LocalDate dateOfBirth,
            @Param("fatherId") Long fatherId,
            @Param("motherId") Long motherId
    );
}
