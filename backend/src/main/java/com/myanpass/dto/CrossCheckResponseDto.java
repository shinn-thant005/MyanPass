package com.myanpass.dto;

import com.myanpass.domain.AiStatus;
import com.myanpass.domain.Severity;

import java.time.Instant;
import java.util.List;

public record CrossCheckResponseDto(
        String targetRef,
        int riskScore,
        Severity severity,
        String summary,
        List<CrossCheckFindingDto> findings,
        AiStatus aiStatus,
        int checkedNodeCount,
        Instant checkedAt
) {
}
