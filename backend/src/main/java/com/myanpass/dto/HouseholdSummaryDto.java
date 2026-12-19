package com.myanpass.dto;

public record HouseholdSummaryDto(
        Long id,
        String serialNumber,
        String ward,
        String township,
        String stateDivision,
        Integer totalMaleReported,
        Integer totalFemaleReported,
        long memberCount
) {
}
