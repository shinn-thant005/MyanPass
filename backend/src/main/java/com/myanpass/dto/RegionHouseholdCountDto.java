package com.myanpass.dto;

public record RegionHouseholdCountDto(
        String regionNameMm,
        String regionNameEn,
        long householdCount
) {
}
