package com.myanpass.dto;

import java.util.List;

public record DashboardStatsDto(
        long totalHouseholds,
        long totalCitizens,
        List<RegionHouseholdCountDto> householdsByRegion
) {
}
