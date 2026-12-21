package com.myanpass.dto;

import com.myanpass.domain.AiStatus;
import com.myanpass.domain.Severity;
import com.myanpass.domain.VerificationStatus;
import com.myanpass.domain.ViewMode;

import java.time.Instant;
import java.util.List;

public record VerificationHistoryDetailDto(
        Long id,
        String targetRef,
        String householdSerial,
        String nrcMasked,
        String subjectSummary,
        int degree,
        ViewMode viewMode,
        int riskScore,
        Severity severity,
        int findingCount,
        int checkedNodeCount,
        AiStatus aiStatus,
        VerificationStatus status,
        String summary,
        String actor,
        Instant createdAt,
        List<CrossCheckFindingDto> findings
) {
}
