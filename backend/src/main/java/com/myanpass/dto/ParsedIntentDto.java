package com.myanpass.dto;

import com.myanpass.domain.AiStatus;
import com.myanpass.domain.ViewMode;

public record ParsedIntentDto(
        String nrcNumber,
        String uidNumber,
        String serialNumber,
        int degree,
        ViewMode viewMode,
        String explanation,
        double confidence,
        AiStatus aiStatus,
        QueryFilterDto filters
) {
    /** Backward-compatible 8-arg constructor when no attribute filters are present. */
    public ParsedIntentDto(
            String nrcNumber,
            String uidNumber,
            String serialNumber,
            int degree,
            ViewMode viewMode,
            String explanation,
            double confidence,
            AiStatus aiStatus
    ) {
        this(nrcNumber, uidNumber, serialNumber, degree, viewMode, explanation, confidence, aiStatus, null);
    }
}
