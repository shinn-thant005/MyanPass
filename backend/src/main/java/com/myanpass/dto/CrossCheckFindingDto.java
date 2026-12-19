package com.myanpass.dto;

import com.myanpass.domain.Severity;

import java.util.List;

public record CrossCheckFindingDto(
        String code,
        Severity severity,
        String title,
        String description,
        List<Long> affectedNodeIds,
        String fieldName,
        String expectedValue,
        String actualValue,
        String recommendation
) {
}
