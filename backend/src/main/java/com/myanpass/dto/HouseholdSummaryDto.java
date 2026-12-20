package com.myanpass.dto;

import com.myanpass.domain.HouseholdRecordStatus;

import java.time.Instant;

public record HouseholdSummaryDto(
        Long id,
        String serialNumber,
        String headName,
        String ward,
        String town,
        String township,
        String stateDivision,
        Integer totalMaleReported,
        Integer totalFemaleReported,
        long memberCount,
        HouseholdRecordStatus recordStatus,
        Instant createdAt,
        Instant updatedAt
) {
    /** Backward-compatible constructor used by existing JPQL summary query. */
    public HouseholdSummaryDto(
            Long id,
            String serialNumber,
            String ward,
            String township,
            String stateDivision,
            Integer totalMaleReported,
            Integer totalFemaleReported,
            long memberCount
    ) {
        this(
                id,
                serialNumber,
                null,
                ward,
                null,
                township,
                stateDivision,
                totalMaleReported,
                totalFemaleReported,
                memberCount,
                HouseholdRecordStatus.ACTIVE,
                null,
                null
        );
    }
}
