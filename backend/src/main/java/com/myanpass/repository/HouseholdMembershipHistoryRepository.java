package com.myanpass.repository;

import com.myanpass.domain.HouseholdMembershipHistory;
import com.myanpass.domain.MembershipStatus;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.Collection;
import java.util.List;
import java.util.Optional;

public interface HouseholdMembershipHistoryRepository extends JpaRepository<HouseholdMembershipHistory, Long> {

    @Query("""
            SELECT h FROM HouseholdMembershipHistory h
            JOIN FETCH h.household
            WHERE h.memberId = :memberId AND h.status = :status
            """)
    Optional<HouseholdMembershipHistory> findByMemberIdAndStatus(
            @Param("memberId") Long memberId,
            @Param("status") MembershipStatus status
    );

    @Query("""
            SELECT h FROM HouseholdMembershipHistory h
            JOIN FETCH h.household
            WHERE h.memberId = :memberId AND h.status = 'PREVIOUS'
            ORDER BY h.endDate DESC NULLS LAST, h.id DESC
            """)
    List<HouseholdMembershipHistory> findPreviousByMemberId(@Param("memberId") Long memberId);

    @Query("""
            SELECT h FROM HouseholdMembershipHistory h
            JOIN FETCH h.household
            WHERE h.memberId IN :memberIds AND h.status = 'PREVIOUS'
            ORDER BY h.id DESC
            """)
    List<HouseholdMembershipHistory> findPreviousByMemberIds(@Param("memberIds") Collection<Long> memberIds);
}