package com.myanpass.dto;

import com.fasterxml.jackson.annotation.JsonIgnoreProperties;

import java.util.ArrayList;
import java.util.List;

/**
 * Optional attribute-value filters parsed from natural-language AI Chat queries.
 * When applied, Spring Boot still returns the full connecting family tree and marks
 * matching citizens via {@code matchedNodeIds} so lineage edges never break.
 */
@JsonIgnoreProperties(ignoreUnknown = true)
public record QueryFilterDto(
        String profession,
        String currentCity,
        String originCity,
        String sex,
        String recordStatus
) {
    public boolean hasAnyFilter() {
        return isNonBlank(profession)
                || isNonBlank(currentCity)
                || isNonBlank(originCity)
                || isNonBlank(sex)
                || isNonBlank(recordStatus);
    }

    public String describe() {
        List<String> parts = new ArrayList<>();
        if (isNonBlank(profession)) {
            parts.add("profession: '" + profession.trim() + "'");
        }
        if (isNonBlank(currentCity)) {
            parts.add("city: '" + currentCity.trim() + "'");
        }
        if (isNonBlank(originCity)) {
            parts.add("origin: '" + originCity.trim() + "'");
        }
        if (isNonBlank(sex)) {
            parts.add("sex: " + sex.trim().toUpperCase());
        }
        if (isNonBlank(recordStatus)) {
            parts.add("status: " + recordStatus.trim().toUpperCase());
        }
        return String.join(", ", parts);
    }

    private static boolean isNonBlank(String value) {
        return value != null && !value.isBlank();
    }
}
