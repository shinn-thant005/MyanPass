package com.myanpass.domain;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.PrePersist;
import jakarta.persistence.Table;

import java.time.Instant;
import java.time.LocalDate;

@Entity
@Table(name = "marital_relationship_history")
public class MaritalRelationshipHistory {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(name = "member_a_id", nullable = false)
    private Long memberAId;

    @Column(name = "member_b_id", nullable = false)
    private Long memberBId;

    @Enumerated(EnumType.STRING)
    @Column(name = "status", nullable = false, length = 20)
    private MaritalStatus status;

    @Column(name = "start_date")
    private LocalDate startDate;

    @Column(name = "end_date")
    private LocalDate endDate;

    @Column(name = "note", columnDefinition = "text")
    private String note;

    @Column(name = "created_at", nullable = false, updatable = false)
    private Instant createdAt;

    public MaritalRelationshipHistory() {
    }

    public MaritalRelationshipHistory(
            Long firstId,
            Long secondId,
            MaritalStatus status,
            LocalDate startDate,
            LocalDate endDate,
            String note
    ) {
        this.memberAId = Math.min(firstId, secondId);
        this.memberBId = Math.max(firstId, secondId);
        this.status = status;
        this.startDate = startDate;
        this.endDate = endDate;
        this.note = note;
    }

    @PrePersist
    protected void onCreate() {
        if (createdAt == null) {
            createdAt = Instant.now();
        }
    }

    public void markEnded(MaritalStatus newStatus, LocalDate endDate, String note) {
        this.status = newStatus;
        this.endDate = endDate == null ? LocalDate.now() : endDate;
        if (note != null && !note.isBlank()) {
            this.note = note.trim();
        }
    }

    public Long otherMemberId(Long memberId) {
        return memberAId.equals(memberId) ? memberBId : memberAId;
    }

    public Long getId() {
        return id;
    }

    public Long getMemberAId() {
        return memberAId;
    }

    public Long getMemberBId() {
        return memberBId;
    }

    public MaritalStatus getStatus() {
        return status;
    }

    public LocalDate getStartDate() {
        return startDate;
    }

    public LocalDate getEndDate() {
        return endDate;
    }

    public String getNote() {
        return note;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }
}
