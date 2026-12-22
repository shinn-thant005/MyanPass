package com.myanpass.domain;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.FetchType;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Index;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.ManyToOne;
import jakarta.persistence.PrePersist;
import jakarta.persistence.PreUpdate;
import jakarta.persistence.Table;
import org.hibernate.annotations.JdbcTypeCode;
import org.hibernate.type.SqlTypes;

import java.time.Instant;
import java.time.LocalDate;

@Entity
@Table(
        name = "household_members",
        indexes = {
                @Index(name = "idx_members_household_id", columnList = "household_id"),
                @Index(name = "idx_members_full_name_en", columnList = "full_name_en"),
                @Index(name = "idx_members_status_occupation", columnList = "record_status, occupation"),
                @Index(name = "idx_members_sex_dob", columnList = "sex, date_of_birth"),
                @Index(name = "idx_members_created_at", columnList = "created_at"),
                @Index(name = "idx_members_record_status", columnList = "record_status"),
                @Index(name = "idx_members_occupation", columnList = "occupation"),
                @Index(name = "idx_members_current_city", columnList = "current_city")
        }
)
public class HouseholdMember {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @ManyToOne(fetch = FetchType.LAZY, optional = true)
    @JoinColumn(name = "household_id", nullable = true)
    private Household household;

    @Column(name = "sr_no", nullable = false)
    private Integer srNo;

    @Column(name = "full_name_mm", length = 200)
    private String fullNameMm;

    @Column(name = "full_name_en", nullable = false, length = 200)
    private String fullNameEn;

    @Column(name = "aliases", columnDefinition = "text")
    private String aliases;

    @Column(name = "dob_day")
    private Short dobDay;

    @Column(name = "dob_month")
    private Short dobMonth;

    @Column(name = "dob_year")
    private Short dobYear;

    @Column(name = "date_of_birth")
    private LocalDate dateOfBirth;

    @JdbcTypeCode(SqlTypes.CHAR)
    @Column(name = "sex", nullable = false, length = 1)
    private String sex;

    @Column(name = "father_name_raw", length = 200)
    private String fatherNameRaw;

    @Column(name = "father_id")
    private Long fatherId;

    @Column(name = "mother_name_raw", length = 200)
    private String motherNameRaw;

    @Column(name = "mother_id")
    private Long motherId;

    @Column(name = "spouse_id")
    private Long spouseId;

    @Column(name = "relationship_to_head", nullable = false, length = 64)
    private String relationshipToHead;

    @Column(name = "occupation", length = 128)
    private String occupation;

    @Column(name = "nrc_township_code", length = 32)
    private String nrcTownshipCode;

    @Column(name = "nrc_symbol", length = 16)
    private String nrcSymbol;

    @Column(name = "nrc_serial", length = 16)
    private String nrcSerial;

    @Column(name = "nrc_number", unique = true, length = 64)
    private String nrcNumber;

    @Column(name = "nrc_foreigner_no", length = 64)
    private String nrcForeignerNo;

    @Column(name = "race", length = 128)
    private String race;

    @Column(name = "nationality", length = 64)
    private String nationality;

    @Column(name = "religion", length = 64)
    private String religion;

    @Column(name = "remark", columnDefinition = "text")
    private String remark;

    @Column(name = "uid_number", unique = true, length = 64)
    private String uidNumber;

    @Column(name = "current_city", length = 128)
    private String currentCity;

    @Column(name = "origin_city", length = 128)
    private String originCity;

    @Enumerated(EnumType.STRING)
    @Column(name = "record_status", nullable = false, length = 20)
    private RecordStatus recordStatus = RecordStatus.ACTIVE;

    @Column(name = "date_of_death")
    private LocalDate dateOfDeath;

    @Column(name = "death_remark", columnDefinition = "text")
    private String deathRemark;

    @JdbcTypeCode(SqlTypes.JSON)
    @Column(name = "raw_source_json", columnDefinition = "jsonb")
    private String rawSourceJson;

    @Column(name = "created_at", nullable = false, updatable = false)
    private Instant createdAt;

    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt;

    public HouseholdMember() {
    }

    @PrePersist
    protected void onCreate() {
        Instant now = Instant.now();
        if (createdAt == null) {
            createdAt = now;
        }
        updatedAt = now;
        if (recordStatus == null) {
            recordStatus = RecordStatus.ACTIVE;
        }
        if (relationshipToHead == null || relationshipToHead.isBlank()) {
            relationshipToHead = household == null ? "Unassigned" : "Member";
        }
    }

    @PreUpdate
    protected void onUpdate() {
        updatedAt = Instant.now();
    }

    public void assignHousehold(Household household, int srNo, String relationshipToHead) {
        this.household = household;
        this.srNo = srNo;
        this.relationshipToHead = (relationshipToHead == null || relationshipToHead.isBlank())
                ? (household == null ? "Unassigned" : "Member")
                : relationshipToHead.trim();
    }

    public void updateDetails(
            String fullNameMm,
            String fullNameEn,
            String aliases,
            Short dobDay,
            Short dobMonth,
            Short dobYear,
            LocalDate dateOfBirth,
            String sex,
            String fatherNameRaw,
            String motherNameRaw,
            String relationshipToHead,
            String occupation,
            String nrcTownshipCode,
            String nrcSymbol,
            String nrcSerial,
            String nrcNumber,
            String race,
            String nationality,
            String religion,
            String remark,
            String uidNumber,
            String currentCity,
            String originCity,
            RecordStatus recordStatus
    ) {
        this.fullNameMm = fullNameMm;
        this.fullNameEn = fullNameEn;
        this.aliases = aliases;
        this.dobDay = dobDay;
        this.dobMonth = dobMonth;
        this.dobYear = dobYear;
        this.dateOfBirth = dateOfBirth;
        this.sex = sex;
        this.fatherNameRaw = fatherNameRaw;
        this.motherNameRaw = motherNameRaw;
        if (relationshipToHead != null && !relationshipToHead.isBlank()) {
            this.relationshipToHead = relationshipToHead.trim();
        }
        this.occupation = occupation;
        this.nrcTownshipCode = nrcTownshipCode;
        this.nrcSymbol = nrcSymbol;
        this.nrcSerial = nrcSerial;
        this.nrcNumber = nrcNumber;
        this.race = race;
        this.nationality = nationality;
        this.religion = religion;
        this.remark = remark;
        this.uidNumber = uidNumber;
        this.currentCity = currentCity;
        this.originCity = originCity;
        if (recordStatus != null) {
            this.recordStatus = recordStatus;
        }
    }

    public void updateVitalStatus(boolean isDeceased, LocalDate dateOfDeath, String deathRemark, boolean clearDateOfDeath) {
        if (isDeceased) {
            this.recordStatus = RecordStatus.DECEASED;
            this.dateOfDeath = dateOfDeath;
            this.deathRemark = deathRemark;
        } else {
            this.recordStatus = RecordStatus.ACTIVE;
            if (clearDateOfDeath) {
                this.dateOfDeath = null;
            }
            if (deathRemark != null) {
                this.deathRemark = deathRemark;
            }
        }
    }

    public void setDeathInfo(LocalDate dateOfDeath, String deathRemark) {
        this.dateOfDeath = dateOfDeath;
        this.deathRemark = deathRemark;
    }

    public LocalDate getDateOfDeath() {
        return dateOfDeath;
    }

    public String getDeathRemark() {
        return deathRemark;
    }

    public void setFatherId(Long fatherId) {
        this.fatherId = fatherId;
    }

    public void setMotherId(Long motherId) {
        this.motherId = motherId;
    }

    public void setSpouseId(Long spouseId) {
        this.spouseId = spouseId;
    }

    public void setCurrentCity(String currentCity) {
        this.currentCity = currentCity;
    }

    public void setFatherNameRaw(String fatherNameRaw) {
        this.fatherNameRaw = fatherNameRaw;
    }

    public void setMotherNameRaw(String motherNameRaw) {
        this.motherNameRaw = motherNameRaw;
    }

    public void setRawSourceJson(String rawSourceJson) {
        this.rawSourceJson = rawSourceJson;
    }

    public Long getId() {
        return id;
    }

    public Household getHousehold() {
        return household;
    }

    public Integer getSrNo() {
        return srNo;
    }

    public String getFullNameMm() {
        return fullNameMm;
    }

    public String getFullNameEn() {
        return fullNameEn;
    }

    public String getAliases() {
        return aliases;
    }

    public Short getDobDay() {
        return dobDay;
    }

    public Short getDobMonth() {
        return dobMonth;
    }

    public Short getDobYear() {
        return dobYear;
    }

    public LocalDate getDateOfBirth() {
        return dateOfBirth;
    }

    public String getSex() {
        return sex;
    }

    public String getFatherNameRaw() {
        return fatherNameRaw;
    }

    public Long getFatherId() {
        return fatherId;
    }

    public String getMotherNameRaw() {
        return motherNameRaw;
    }

    public Long getMotherId() {
        return motherId;
    }

    public Long getSpouseId() {
        return spouseId;
    }

    public String getRelationshipToHead() {
        return relationshipToHead;
    }

    public String getOccupation() {
        return occupation;
    }

    public String getNrcTownshipCode() {
        return nrcTownshipCode;
    }

    public String getNrcSymbol() {
        return nrcSymbol;
    }

    public String getNrcSerial() {
        return nrcSerial;
    }

    public void setNrcForeignerNo(String nrcForeignerNo) {
        this.nrcForeignerNo = nrcForeignerNo;
    }

    public String getNrcNumber() {
        return nrcNumber;
    }

    public String getNrcForeignerNo() {
        return nrcForeignerNo;
    }

    public String getRace() {
        return race;
    }

    public String getNationality() {
        return nationality;
    }

    public String getReligion() {
        return religion;
    }

    public String getRemark() {
        return remark;
    }

    public String getUidNumber() {
        return uidNumber;
    }

    public String getCurrentCity() {
        return currentCity;
    }

    public String getOriginCity() {
        return originCity;
    }

    public RecordStatus getRecordStatus() {
        return recordStatus;
    }

    public String getRawSourceJson() {
        return rawSourceJson;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }

    public Instant getUpdatedAt() {
        return updatedAt;
    }
}
