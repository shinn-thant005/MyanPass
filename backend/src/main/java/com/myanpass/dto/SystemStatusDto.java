package com.myanpass.dto;

import com.myanpass.domain.AiStatus;

public record SystemStatusDto(
        String status,
        String aiModeConfigured,
        AiStatus defaultAiStatus,
        String fastApiBaseUrl,
        long householdCount,
        long memberCount
) {
}
