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
        AiStatus aiStatus
) {
}
