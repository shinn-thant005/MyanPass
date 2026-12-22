package com.myanpass.dto;

import com.myanpass.domain.RecordStatus;

import java.time.LocalDate;

public record MemberNodeDto(
        Long id,
        Long householdId,
        String serialNumber,
        Integer srNo,
        int degree,
        String primaryLabel,
        String secondaryLabel,
        String fullNameMm,
        String fullNameEn,
        String aliases,
        Short dobDay,
        Short dobMonth,
        Short dobYear,
        LocalDate dateOfBirth,
        String sex,
        String fatherNameRaw,
        Long fatherId,
        String motherNameRaw,
        Long motherId,
        Long spouseId,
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
        RecordStatus recordStatus,
        String rawSourceJson,
        HouseholdHeaderDto household,
        LocalDate dateOfDeath,
        String deathRemark,
        boolean isDeceased,
        Integer age,
        String ageDisplay,
        String nrcForeignerNo
) {
    public MemberNodeDto(
            Long id, Long householdId, String serialNumber, Integer srNo, int degree,
            String primaryLabel, String secondaryLabel, String fullNameMm, String fullNameEn,
            String aliases, Short dobDay, Short dobMonth, Short dobYear, LocalDate dateOfBirth,
            String sex, String fatherNameRaw, Long fatherId, String motherNameRaw, Long motherId,
            Long spouseId, String relationshipToHead, String occupation, String nrcTownshipCode,
            String nrcSymbol, String nrcSerial, String nrcNumber, String race, String nationality,
            String religion, String remark, String uidNumber, String currentCity, String originCity,
            RecordStatus recordStatus, String rawSourceJson, HouseholdHeaderDto household,
            LocalDate dateOfDeath, String deathRemark, boolean isDeceased, Integer age, String ageDisplay
    ) {
        this(
                id, householdId, serialNumber, srNo, degree, primaryLabel, secondaryLabel,
                fullNameMm, fullNameEn, aliases, dobDay, dobMonth, dobYear, dateOfBirth,
                sex, fatherNameRaw, fatherId, motherNameRaw, motherId, spouseId,
                relationshipToHead, occupation, nrcTownshipCode, nrcSymbol, nrcSerial,
                nrcNumber, race, nationality, religion, remark, uidNumber, currentCity,
                originCity, recordStatus, rawSourceJson, household,
                dateOfDeath, deathRemark, isDeceased, age, ageDisplay, null
        );
    }

    public MemberNodeDto(
            Long id, Long householdId, String serialNumber, Integer srNo, int degree,
            String primaryLabel, String secondaryLabel, String fullNameMm, String fullNameEn,
            String aliases, Short dobDay, Short dobMonth, Short dobYear, LocalDate dateOfBirth,
            String sex, String fatherNameRaw, Long fatherId, String motherNameRaw, Long motherId,
            Long spouseId, String relationshipToHead, String occupation, String nrcTownshipCode,
            String nrcSymbol, String nrcSerial, String nrcNumber, String race, String nationality,
            String religion, String remark, String uidNumber, String currentCity, String originCity,
            RecordStatus recordStatus, String rawSourceJson, HouseholdHeaderDto household
    ) {
        this(
                id, householdId, serialNumber, srNo, degree, primaryLabel, secondaryLabel,
                fullNameMm, fullNameEn, aliases, dobDay, dobMonth, dobYear, dateOfBirth,
                sex, fatherNameRaw, fatherId, motherNameRaw, motherId, spouseId,
                relationshipToHead, occupation, nrcTownshipCode, nrcSymbol, nrcSerial,
                nrcNumber, race, nationality, religion, remark, uidNumber, currentCity,
                originCity, recordStatus, rawSourceJson, household,
                null, null, recordStatus == RecordStatus.DECEASED, null, null, null
        );
    }
}
