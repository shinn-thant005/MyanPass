package com.myanpass.domain;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Index;
import jakarta.persistence.PrePersist;
import jakarta.persistence.Table;
import org.hibernate.annotations.JdbcTypeCode;
import org.hibernate.type.SqlTypes;

import java.time.Instant;

/**
 * Immutable verification run snapshot (distinct from generic {@link AuditLog}).
 * Serializes cross-check findings to JSONB so historical cases stay accurate
 * even after household/citizen records are subsequently edited.
 */
@Entity
@Table(
        name = "verification_history",
        indexes = {
                @Index(name = "idx_vh_created_at", columnList = "created_at"),
                @Index(name = "idx_vh_severity_created", columnList = "highest_severity, created_at"),
                @Index(name = "idx_vh_household_serial", columnList = "household_serial"),
                @Index(name = "idx_vh_status", columnList = "status")
        }
)
public class VerificationHistory {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(name = "target_ref", nullable = false, length = 255)
    private String targetRef;

    @Column(name = "household_serial", length = 64)
    private String householdSerial;

    @Column(name = "nrc_masked", length = 64)
    private String nrcMasked;

    @Column(name = "subject_summary", nullable = false, length = 255)
    private String subjectSummary;

    @Column(name = "degree", nullable = false)
    private int degree;

    @Enumerated(EnumType.STRING)
    @Column(name = "view_mode", nullable = false, length = 32)
    private ViewMode viewMode;

    @Column(name = "risk_score", nullable = false)
    private int riskScore;

    @Enumerated(EnumType.STRING)
    @Column(name = "highest_severity", nullable = false, length = 20)
    private Severity highestSeverity;

    @Column(name = "finding_count", nullable = false)
    private int findingCount;

    @Column(name = "checked_node_count", nullable = false)
    private int checkedNodeCount;

    @Enumerated(EnumType.STRING)
    @Column(name = "ai_status", nullable = false, length = 32)
    private AiStatus aiStatus;

    @Enumerated(EnumType.STRING)
    @Column(name = "status", nullable = false, length = 24)
    private VerificationStatus status = VerificationStatus.COMPLETED;

    @Column(name = "summary", columnDefinition = "text")
    private String summary;

    @JdbcTypeCode(SqlTypes.JSON)
    @Column(name = "findings_json", nullable = false, columnDefinition = "jsonb")
    private String findingsJson;

    @Column(name = "actor", length = 128)
    private String actor;

    @Column(name = "created_at", nullable = false, updatable = false)
    private Instant createdAt;

    public VerificationHistory() {
    }

    public VerificationHistory(
            String targetRef,
            String householdSerial,
            String nrcMasked,
            String subjectSummary,
            int degree,
            ViewMode viewMode,
            int riskScore,
            Severity highestSeverity,
            int findingCount,
            int checkedNodeCount,
            AiStatus aiStatus,
            VerificationStatus status,
            String summary,
            String findingsJson,
            String actor,
            Instant createdAt
    ) {
        this.targetRef = targetRef;
        this.householdSerial = householdSerial;
        this.nrcMasked = nrcMasked;
        this.subjectSummary = subjectSummary;
        this.degree = degree;
        this.viewMode = viewMode;
        this.riskScore = riskScore;
        this.highestSeverity = highestSeverity;
        this.findingCount = findingCount;
        this.checkedNodeCount = checkedNodeCount;
        this.aiStatus = aiStatus;
        this.status = status == null ? VerificationStatus.COMPLETED : status;
        this.summary = summary;
        this.findingsJson = findingsJson == null ? "[]" : findingsJson;
        this.actor = actor;
        this.createdAt = createdAt;
    }

    @PrePersist
    protected void onCreate() {
        if (createdAt == null) {
            createdAt = Instant.now();
        }
        if (status == null) {
            status = VerificationStatus.COMPLETED;
        }
        if (findingsJson == null) {
            findingsJson = "[]";
        }
    }

    public Long getId() {
        return id;
    }

    public String getTargetRef() {
        return targetRef;
    }

    public String getHouseholdSerial() {
        return householdSerial;
    }

    public String getNrcMasked() {
        return nrcMasked;
    }

    public String getSubjectSummary() {
        return subjectSummary;
    }

    public int getDegree() {
        return degree;
    }

    public ViewMode getViewMode() {
        return viewMode;
    }

    public int getRiskScore() {
        return riskScore;
    }

    public Severity getHighestSeverity() {
        return highestSeverity;
    }

    public int getFindingCount() {
        return findingCount;
    }

    public int getCheckedNodeCount() {
        return checkedNodeCount;
    }

    public AiStatus getAiStatus() {
        return aiStatus;
    }

    public VerificationStatus getStatus() {
        return status;
    }

    public String getSummary() {
        return summary;
    }

    public String getFindingsJson() {
        return findingsJson;
    }

    public String getActor() {
        return actor;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }
}
