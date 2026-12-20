package com.myanpass.dto;

import com.myanpass.domain.AiStatus;
import com.myanpass.domain.ViewMode;

import java.util.List;

public record NlQueryResponseDto(
        GraphResponseDto graph,
        ViewMode viewMode,
        int degree,
        String explanation,
        AiStatus aiStatus,
        ParsedIntentDto parsedIntent,
        List<Long> matchedNodeIds,
        String filterSummary,
        CrossCheckResponseDto crossCheck
) {
    /** Backward-compatible 6-arg constructor for existing callers and tests. */
    public NlQueryResponseDto(
            GraphResponseDto graph,
            ViewMode viewMode,
            int degree,
            String explanation,
            AiStatus aiStatus,
            ParsedIntentDto parsedIntent
    ) {
        this(graph, viewMode, degree, explanation, aiStatus, parsedIntent, List.of(), null, null);
    }

    /** Backward-compatible 8-arg constructor when no cross-check report is attached. */
    public NlQueryResponseDto(
            GraphResponseDto graph,
            ViewMode viewMode,
            int degree,
            String explanation,
            AiStatus aiStatus,
            ParsedIntentDto parsedIntent,
            List<Long> matchedNodeIds,
            String filterSummary
    ) {
        this(graph, viewMode, degree, explanation, aiStatus, parsedIntent, matchedNodeIds, filterSummary, null);
    }
}
