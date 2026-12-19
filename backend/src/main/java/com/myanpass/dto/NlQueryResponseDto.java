package com.myanpass.dto;

import com.myanpass.domain.AiStatus;
import com.myanpass.domain.ViewMode;

public record NlQueryResponseDto(
        GraphResponseDto graph,
        ViewMode viewMode,
        int degree,
        String explanation,
        AiStatus aiStatus,
        ParsedIntentDto parsedIntent
) {
}
