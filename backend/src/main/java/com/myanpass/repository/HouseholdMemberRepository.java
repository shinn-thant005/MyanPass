package com.myanpass.repository;

import com.myanpass.domain.HouseholdMember;
import com.myanpass.dto.MemberLookupDto;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.domain.Specification;
import org.springframework.data.jpa.repository.EntityGraph;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.JpaSpecificationExecutor;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.time.LocalDate;
import java.util.Collection;
import java.util.List;
import java.util.Optional;

public interface HouseholdMemberRepository
        extends JpaRepository<HouseholdMember, Long>, JpaSpecificationExecutor<HouseholdMember> {

    /** Prevents N+1 lazy loading of Household when fetching paginated Records pages. */
    @Override
    @EntityGraph(attributePaths = "household")
    Page<HouseholdMember> findAll(Specification<HouseholdMember> spec, Pageable pageable);

    @Query("""
            SELECT m.household.id, COUNT(m.id)
            FROM HouseholdMember m
            WHERE m.household.id IN :householdIds
            GROUP BY m.household.id
            """)
    List<Object[]> countMembersByHouseholdIds(@Param("householdIds") Collection<Long> householdIds);

    @Query("""
            SELECT m.household.id, COALESCE(NULLIF(TRIM(m.fullNameMm), ''), m.fullNameEn)
            FROM HouseholdMember m
            WHERE m.household.id IN :householdIds
              AND (LOWER(m.relationshipToHead) = 'head' OR m.relationshipToHead = 'အိမ်ထောင်ဦးစီး')
            ORDER BY m.srNo ASC
            """)
    List<Object[]> findHeadNamesByHouseholdIds(@Param("householdIds") Collection<Long> householdIds);

    @Query("SELECT m FROM HouseholdMember m LEFT JOIN FETCH m.household WHERE m.id = :id")
    Optional<HouseholdMember> findByIdWithHousehold(@Param("id") Long id);

    @Query("SELECT m FROM HouseholdMember m LEFT JOIN FETCH m.household WHERE LOWER(m.nrcNumber) = LOWER(:nrcNumber)")
    Optional<HouseholdMember> findByNrcNumberIgnoreCase(@Param("nrcNumber") String nrcNumber);

    @Query("SELECT m FROM HouseholdMember m LEFT JOIN FETCH m.household WHERE LOWER(m.uidNumber) = LOWER(:uidNumber)")
    Optional<HouseholdMember> findByUidNumberIgnoreCase(@Param("uidNumber") String uidNumber);

    @Query("SELECT m FROM HouseholdMember m LEFT JOIN FETCH m.household WHERE m.id IN :ids")
    List<HouseholdMember> findAllByIdInWithHousehold(@Param("ids") Collection<Long> ids);

    @Query("SELECT m FROM HouseholdMember m LEFT JOIN FETCH m.household WHERE m.fatherId = :parentId OR m.motherId = :parentId")
    List<HouseholdMember> findChildrenByParentId(@Param("parentId") Long parentId);

    @Query("SELECT m FROM HouseholdMember m LEFT JOIN FETCH m.household WHERE m.spouseId = :memberId")
    List<HouseholdMember> findSpouseBacklinks(@Param("memberId") Long memberId);

    @Query("""
            SELECT m FROM HouseholdMember m LEFT JOIN FETCH m.household
            WHERE m.id <> :memberId
              AND ((:fatherId IS NOT NULL AND m.fatherId = :fatherId)
                   OR (:motherId IS NOT NULL AND m.motherId = :motherId))
            """)
    List<HouseholdMember> findSiblings(
            @Param("memberId") Long memberId,
            @Param("fatherId") Long fatherId,
            @Param("motherId") Long motherId
    );

    @Query("SELECT m FROM HouseholdMember m LEFT JOIN FETCH m.household WHERE m.household.id = :householdId AND m.id <> :excludeId")
    List<HouseholdMember> findHouseholdPeers(@Param("householdId") Long householdId, @Param("excludeId") Long excludeId);

    @Query("""
            SELECT m FROM HouseholdMember m LEFT JOIN FETCH m.household
            WHERE m.id <> :memberId
              AND m.household IS NOT NULL
              AND (:householdId IS NULL OR m.household.id <> :householdId)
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

    @Query("SELECT m FROM HouseholdMember m LEFT JOIN FETCH m.household WHERE m.household.id = :householdId ORDER BY m.srNo ASC")
    List<HouseholdMember> findByHouseholdIdOrderBySrNoAsc(@Param("householdId") Long householdId);

    @Query("SELECT COALESCE(MAX(m.srNo), 0) FROM HouseholdMember m WHERE m.household.id = :householdId")
    int findMaxSrNoByHouseholdId(@Param("householdId") Long householdId);

    boolean existsByNrcNumberIgnoreCase(String nrcNumber);

    boolean existsByNrcNumberIgnoreCaseAndIdNot(String nrcNumber, Long id);

    boolean existsByUidNumberIgnoreCase(String uidNumber);

    boolean existsByUidNumberIgnoreCaseAndIdNot(String uidNumber, Long id);

    @Query("""
            SELECT new com.myanpass.dto.MemberLookupDto(
                m.id,
                m.fullNameEn,
                m.fullNameMm,
                m.nrcNumber,
                h.id,
                h.serialNumber,
                h.township,
                m.relationshipToHead,
                m.sex
            )
            FROM HouseholdMember m
            LEFT JOIN m.household h
            WHERE :q = ''
               OR LOWER(m.fullNameEn) LIKE LOWER(CONCAT('%', :q, '%'))
               OR (m.fullNameMm IS NOT NULL AND LOWER(m.fullNameMm) LIKE LOWER(CONCAT('%', :q, '%')))
               OR (m.nrcNumber IS NOT NULL AND LOWER(m.nrcNumber) LIKE LOWER(CONCAT('%', :q, '%')))
               OR (h.serialNumber IS NOT NULL AND LOWER(h.serialNumber) LIKE LOWER(CONCAT('%', :q, '%')))
            ORDER BY m.fullNameEn ASC
            """)
    List<MemberLookupDto> searchLookup(@Param("q") String query, Pageable pageable);
}
