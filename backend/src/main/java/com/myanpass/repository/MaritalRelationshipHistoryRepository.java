package com.myanpass.repository;

import com.myanpass.domain.MaritalRelationshipHistory;
import com.myanpass.domain.MaritalStatus;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.Collection;
import java.util.List;
import java.util.Optional;

public interface MaritalRelationshipHistoryRepository extends JpaRepository<MaritalRelationshipHistory, Long> {

    @Query("""
            SELECT r FROM MaritalRelationshipHistory r
            WHERE r.memberAId = :a AND r.memberBId = :b AND r.status = :status
            """)
    Optional<MaritalRelationshipHistory> findByPairAndStatus(
            @Param("a") Long memberAId,
            @Param("b") Long memberBId,
            @Param("status") MaritalStatus status
    );

    @Query("""
            SELECT r FROM MaritalRelationshipHistory r
            WHERE (r.memberAId = :memberId OR r.memberBId = :memberId)
              AND r.status <> 'CURRENT'
            ORDER BY r.endDate DESC NULLS LAST, r.id DESC
            """)
    List<MaritalRelationshipHistory> findFormerByMemberId(@Param("memberId") Long memberId);

    @Query("""
            SELECT r FROM MaritalRelationshipHistory r
            WHERE (r.memberAId IN :memberIds OR r.memberBId IN :memberIds)
              AND r.status <> 'CURRENT'
            ORDER BY r.id DESC
            """)
    List<MaritalRelationshipHistory> findFormerByMemberIds(@Param("memberIds") Collection<Long> memberIds);
}