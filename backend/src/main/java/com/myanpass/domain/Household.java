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
import jakarta.persistence.PreUpdate;
import jakarta.persistence.Table;

import java.time.Instant;
import java.time.LocalDate;

@Entity
@Table(
        name = "households",
        indexes = {
                @Index(name = "idx_households_region_township", columnList = "state_division, township"),
                @Index(name = "idx_households_town_township", columnList = "town, township"),
                @Index(name = "idx_households_record_status", columnList = "record_status"),
                @Index(name = "idx_households_created_at", columnList = "created_at"),
                @Index(name = "idx_households_updated_at", columnList = "updated_at")
        }
)
public class Household {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(name = "serial_number", unique = true, length = 64)
    private String serialNumber;

    @Column(name = "tha_ka_sa_block", length = 64)
    private String thaKaSaBlock;

    @Column(name = "la_wa_sheet_no", length = 64)
    private String laWaSheetNo;

    @Column(name = "date_of_entry")
    private LocalDate dateOfEntry;

    @Column(name = "house_no", length = 32)
    private String houseNo;

    @Column(name = "floor_no", length = 16)
    private String floorNo;

    @Column(name = "room_no", length = 16)
    private String roomNo;

    @Column(name = "building_no", length = 32)
    private String buildingNo;

    @Column(name = "street", length = 128)
    private String street;

    @Column(name = "ward", length = 128)
    private String ward;

    @Column(name = "village_tract", length = 128)
    private String villageTract;

    @Column(name = "village", length = 128)
    private String village;

    @Column(name = "town", length = 128)
    private String town;

    @Column(name = "township", length = 128)
    private String township;

    @Column(name = "police_station", length = 128)
    private String policeStation;

    @Column(name = "state_division", length = 128)
    private String stateDivision;

    @Column(name = "total_male_reported")
    private Integer totalMaleReported;

    @Column(name = "total_female_reported")
    private Integer totalFemaleReported;

    @Column(name = "last_inspected_date")
    private LocalDate lastInspectedDate;

    @Column(name = "form_edition", length = 64)
    private String formEdition = DEFAULT_FORM_EDITION;

    @Column(name = "officer_title", length = 128)
    private String officerTitle;

    @Column(name = "officer_signed_date")
    private LocalDate officerSignedDate;

    @Column(name = "form_slip_no", length = 64)
    private String formSlipNo;

    public static final String DEFAULT_FORM_EDITION = "ပုံစံ ၆၆/၆ (တတိယပုံစံ)";

    @Enumerated(EnumType.STRING)
    @Column(name = "record_status", nullable = false, length = 20)
    private HouseholdRecordStatus recordStatus = HouseholdRecordStatus.ACTIVE;

    @Column(name = "created_at", nullable = false, updatable = false)
    private Instant createdAt;

    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt;

    public Household() {
    }

    @PrePersist
    protected void onCreate() {
        Instant now = Instant.now();
        if (createdAt == null) {
            createdAt = now;
        }
        if (recordStatus == null) {
            recordStatus = HouseholdRecordStatus.ACTIVE;
        }
        if (formEdition == null || formEdition.isBlank()) {
            formEdition = DEFAULT_FORM_EDITION;
        }
        updatedAt = now;
    }

    @PreUpdate
    protected void onUpdate() {
        updatedAt = Instant.now();
    }

    public void updateHeader(
            String serialNumber,
            String thaKaSaBlock,
            String laWaSheetNo,
            LocalDate dateOfEntry,
            String houseNo,
            String floorNo,
            String roomNo,
            String buildingNo,
            String street,
            String ward,
            String villageTract,
            String village,
            String town,
            String township,
            String policeStation,
            String stateDivision,
            Integer totalMaleReported,
            Integer totalFemaleReported,
            LocalDate lastInspectedDate
    ) {
        updateHeader(
                serialNumber, thaKaSaBlock, laWaSheetNo, dateOfEntry,
                houseNo, floorNo, roomNo, buildingNo, street, ward,
                villageTract, village, town, township, policeStation, stateDivision,
                totalMaleReported, totalFemaleReported, lastInspectedDate,
                this.formEdition, this.officerTitle, this.officerSignedDate, this.formSlipNo
        );
    }

    public void updateHeader(
            String serialNumber,
            String thaKaSaBlock,
            String laWaSheetNo,
            LocalDate dateOfEntry,
            String houseNo,
            String floorNo,
            String roomNo,
            String buildingNo,
            String street,
            String ward,
            String villageTract,
            String village,
            String town,
            String township,
            String policeStation,
            String stateDivision,
            Integer totalMaleReported,
            Integer totalFemaleReported,
            LocalDate lastInspectedDate,
            String formEdition,
            String officerTitle,
            LocalDate officerSignedDate,
            String formSlipNo
    ) {
        this.serialNumber = serialNumber;
        this.thaKaSaBlock = thaKaSaBlock;
        this.laWaSheetNo = laWaSheetNo;
        this.dateOfEntry = dateOfEntry;
        this.houseNo = houseNo;
        this.floorNo = floorNo;
        this.roomNo = roomNo;
        this.buildingNo = buildingNo;
        this.street = street;
        this.ward = ward;
        this.villageTract = villageTract;
        this.village = village;
        this.town = town;
        this.township = township;
        this.policeStation = policeStation;
        this.stateDivision = stateDivision;
        this.totalMaleReported = totalMaleReported;
        this.totalFemaleReported = totalFemaleReported;
        this.lastInspectedDate = lastInspectedDate;
        this.formEdition = (formEdition == null || formEdition.isBlank()) ? DEFAULT_FORM_EDITION : formEdition;
        this.officerTitle = officerTitle;
        this.officerSignedDate = officerSignedDate;
        this.formSlipNo = formSlipNo;
    }

    public Long getId() {
        return id;
    }

    public String getSerialNumber() {
        return serialNumber;
    }

    public String getThaKaSaBlock() {
        return thaKaSaBlock;
    }

    public String getLaWaSheetNo() {
        return laWaSheetNo;
    }

    public LocalDate getDateOfEntry() {
        return dateOfEntry;
    }

    public String getHouseNo() {
        return houseNo;
    }

    public String getFloorNo() {
        return floorNo;
    }

    public String getRoomNo() {
        return roomNo;
    }

    public String getBuildingNo() {
        return buildingNo;
    }

    public String getStreet() {
        return street;
    }

    public String getWard() {
        return ward;
    }

    public String getVillageTract() {
        return villageTract;
    }

    public String getVillage() {
        return village;
    }

    public String getTown() {
        return town;
    }

    public String getTownship() {
        return township;
    }

    public String getPoliceStation() {
        return policeStation;
    }

    public String getStateDivision() {
        return stateDivision;
    }

    public Integer getTotalMaleReported() {
        return totalMaleReported;
    }

    public Integer getTotalFemaleReported() {
        return totalFemaleReported;
    }

    public LocalDate getLastInspectedDate() {
        return lastInspectedDate;
    }

    public String getFormEdition() {
        return formEdition;
    }

    public String getOfficerTitle() {
        return officerTitle;
    }

    public LocalDate getOfficerSignedDate() {
        return officerSignedDate;
    }

    public String getFormSlipNo() {
        return formSlipNo;
    }

    public HouseholdRecordStatus getRecordStatus() {
        return recordStatus;
    }

    public void setRecordStatus(HouseholdRecordStatus recordStatus) {
        this.recordStatus = recordStatus == null ? HouseholdRecordStatus.ACTIVE : recordStatus;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }

    public Instant getUpdatedAt() {
        return updatedAt;
    }
}
