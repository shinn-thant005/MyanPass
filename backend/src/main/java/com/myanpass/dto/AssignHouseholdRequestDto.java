package com.myanpass.dto;

import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;

public record AssignHouseholdRequestDto(
        Long memberId,
        @NotNull(message = "targetHouseholdId is required") Long targetHouseholdId,
        @Size(max = 64) String relationshipToHead,
        @Size(max = 255) String reason
) {
    public AssignHouseholdRequestDto(Long memberId, Long targetHouseholdId, String relationshipToHead) {
        this(memberId, targetHouseholdId, relationshipToHead, null);
    }
}
