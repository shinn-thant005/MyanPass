package com.myanpass.dto;

import java.time.LocalDate;
import java.util.List;

public record CitizenHistoryDto(
        Long memberId,
        List<PreviousHouseholdItem> previousHouseholds,
        List<FormerSpouseItem> formerSpouses
) {
    public record PreviousHouseholdItem(
            Long householdId,
            String serialNumber,
            String township,
            String stateDivision,
            String relationshipToHead,
            LocalDate startDate,
            LocalDate endDate,
            String reason
    ) {
    }

    public record FormerSpouseItem(
            Long memberId,
            String fullNameEn,
            String fullNameMm,
            String nrcNumber,
            String status,
            LocalDate startDate,
            LocalDate endDate,
            String note
    ) {
    }
}
