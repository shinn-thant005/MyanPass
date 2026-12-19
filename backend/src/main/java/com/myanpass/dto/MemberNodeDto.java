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
        HouseholdHeaderDto household
) {
}
