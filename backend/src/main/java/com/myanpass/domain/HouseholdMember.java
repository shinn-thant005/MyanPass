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
import jakarta.persistence.Table;
import org.hibernate.annotations.JdbcTypeCode;
import org.hibernate.type.SqlTypes;

import java.time.Instant;
import java.time.LocalDate;

@Entity
@Table(name = "household_members")
public class HouseholdMember {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "household_id", nullable = false)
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

    @JdbcTypeCode(SqlTypes.JSON)
    @Column(name = "raw_source_json", columnDefinition = "jsonb")
    private String rawSourceJson;

    @Column(name = "created_at", nullable = false, updatable = false)
    private Instant createdAt;

    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt;

    protected HouseholdMember() {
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

    public String getNrcNumber() {
        return nrcNumber;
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
