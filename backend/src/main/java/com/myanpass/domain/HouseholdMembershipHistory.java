package com.myanpass.domain;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.FetchType;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.ManyToOne;
import jakarta.persistence.PrePersist;
import jakarta.persistence.Table;

import java.time.Instant;
import java.time.LocalDate;

@Entity
@Table(name = "household_membership_history")
public class HouseholdMembershipHistory {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(name = "member_id", nullable = false)
    private Long memberId;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "household_id", nullable = false)
    private Household household;

    @Column(name = "relationship_to_head", nullable = false, length = 64)
    private String relationshipToHead;

    @Enumerated(EnumType.STRING)
    @Column(name = "status", nullable = false, length = 20)
    private MembershipStatus status;

    @Column(name = "start_date")
    private LocalDate startDate;

    @Column(name = "end_date")
    private LocalDate endDate;

    @Column(name = "reason", columnDefinition = "text")
    private String reason;

    @Column(name = "created_at", nullable = false, updatable = false)
    private Instant createdAt;

    public HouseholdMembershipHistory() {
    }

    public HouseholdMembershipHistory(
            Long memberId,
            Household household,
            String relationshipToHead,
            MembershipStatus status,
            LocalDate startDate,
            String reason
    ) {
        this.memberId = memberId;
        this.household = household;
        this.relationshipToHead = (relationshipToHead == null || relationshipToHead.isBlank())
                ? "Member"
                : relationshipToHead.trim();
        this.status = status;
        this.startDate = startDate;
        this.reason = reason;
    }

    @PrePersist
    protected void onCreate() {
        if (createdAt == null) {
            createdAt = Instant.now();
        }
    }

    public void markPrevious(LocalDate endDate, String reason) {
        this.status = MembershipStatus.PREVIOUS;
        this.endDate = endDate == null ? LocalDate.now() : endDate;
        if (reason != null && !reason.isBlank()) {
            this.reason = reason.trim();
        }
    }

    public Long getId() {
        return id;
    }

    public Long getMemberId() {
        return memberId;
    }

    public Household getHousehold() {
        return household;
    }

    public String getRelationshipToHead() {
        return relationshipToHead;
    }

    public MembershipStatus getStatus() {
        return status;
    }

    public LocalDate getStartDate() {
        return startDate;
    }

    public LocalDate getEndDate() {
        return endDate;
    }

    public String getReason() {
        return reason;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }
}
