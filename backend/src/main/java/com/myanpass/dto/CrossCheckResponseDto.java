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
        Instant checkedAt,
        Long historyId
) {
    /** Backward-compatible 8-arg constructor for AI client ports and existing tests. */
    public CrossCheckResponseDto(
            String targetRef,
            int riskScore,
            Severity severity,
            String summary,
            List<CrossCheckFindingDto> findings,
            AiStatus aiStatus,
            int checkedNodeCount,
            Instant checkedAt
    ) {
        this(targetRef, riskScore, severity, summary, findings, aiStatus, checkedNodeCount, checkedAt, null);
    }

    public CrossCheckResponseDto withHistoryId(Long id) {
        return new CrossCheckResponseDto(
                targetRef, riskScore, severity, summary, findings, aiStatus, checkedNodeCount, checkedAt, id
        );
    }
}
