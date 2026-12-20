package com.myanpass.dto;

import com.myanpass.domain.AiStatus;
import com.myanpass.domain.ViewMode;

import java.util.List;

public record ParsedIntentDto(
        String nrcNumber,
        String uidNumber,
        String serialNumber,
        int degree,
        ViewMode viewMode,
        String explanation,
        double confidence,
        AiStatus aiStatus,
        QueryFilterDto filters,
        String action,
        List<String> displayFields
) {
    public ParsedIntentDto {
        action = (action == null || action.isBlank()) ? "family_tree" : action.trim();
        displayFields = displayFields == null
                ? List.of()
                : displayFields.stream()
                        .filter(f -> f != null && !f.isBlank())
                        .map(String::trim)
                        .toList();
    }

    /** Backward-compatible 8-arg constructor when no filters, action, or displayFields are present. */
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
        this(nrcNumber, uidNumber, serialNumber, degree, viewMode, explanation, confidence, aiStatus,
                null, "family_tree", List.of());
    }

    /** Backward-compatible 9-arg constructor when filters are present without explicit action or displayFields. */
    public ParsedIntentDto(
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
        this(nrcNumber, uidNumber, serialNumber, degree, viewMode, explanation, confidence, aiStatus,
                filters, "family_tree", List.of());
    }
}
