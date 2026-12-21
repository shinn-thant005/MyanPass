package com.myanpass.dto;

import com.myanpass.domain.RecordStatus;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;

import java.time.LocalDate;

public record CreateMemberRequestDto(
        Long householdId,
        @Min(1) Integer srNo,
        @Size(max = 200) String fullNameMm,
        @NotBlank(message = "fullNameEn is required") @Size(max = 200) String fullNameEn,
        String aliases,
        @Min(1) @Max(31) Short dobDay,
        @Min(1) @Max(12) Short dobMonth,
        @Min(1850) @Max(2100) Short dobYear,
        LocalDate dateOfBirth,
        @NotBlank(message = "sex is required")
        @Pattern(regexp = "M|F", flags = Pattern.Flag.CASE_INSENSITIVE, message = "sex must be M or F")
        String sex,
        @Size(max = 200) String fatherNameRaw,
        Long fatherId,
        @Size(max = 200) String motherNameRaw,
        Long motherId,
        Long spouseId,
        @Size(max = 64) String relationshipToHead,
        @Size(max = 128) String occupation,
        @Size(max = 32) String nrcTownshipCode,
        @Size(max = 16) String nrcSymbol,
        @Size(max = 16) String nrcSerial,
        @Size(max = 64) String nrcNumber,
        @Size(max = 128) String race,
        @Size(max = 64) String nationality,
        @Size(max = 64) String religion,
        String remark,
        @Size(max = 64) String uidNumber,
        @Size(max = 128) String currentCity,
        @Size(max = 128) String originCity,
        RecordStatus recordStatus,
        LocalDate dateOfDeath,
        @Size(max = 500) String deathRemark
) {
    public CreateMemberRequestDto(
            Long householdId, Integer srNo, String fullNameMm, String fullNameEn, String aliases,
            Short dobDay, Short dobMonth, Short dobYear, LocalDate dateOfBirth, String sex,
            String fatherNameRaw, Long fatherId, String motherNameRaw, Long motherId, Long spouseId,
            String relationshipToHead, String occupation, String nrcTownshipCode, String nrcSymbol,
            String nrcSerial, String nrcNumber, String race, String nationality, String religion,
            String remark, String uidNumber, String currentCity, String originCity, RecordStatus recordStatus
    ) {
        this(
                householdId, srNo, fullNameMm, fullNameEn, aliases, dobDay, dobMonth, dobYear,
                dateOfBirth, sex, fatherNameRaw, fatherId, motherNameRaw, motherId, spouseId,
                relationshipToHead, occupation, nrcTownshipCode, nrcSymbol, nrcSerial, nrcNumber,
                race, nationality, religion, remark, uidNumber, currentCity, originCity, recordStatus,
                null, null
        );
    }
}
