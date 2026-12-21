package com.myanpass.dto;

import com.myanpass.domain.RelationType;
import jakarta.validation.constraints.NotNull;

/**
 * Links sourceMemberId as [FATHER | MOTHER | SPOUSE] of targetMemberId.
 * Example: sourceMemberId=1 (U Aung Min), targetMemberId=6 (U Kyaw Zin), relationType=FATHER
 * sets target.fatherId = source.id. For SPOUSE, both records are updated symmetrically.
 */
public record LinkRelationRequestDto(
        @NotNull(message = "sourceMemberId is required") Long sourceMemberId,
        @NotNull(message = "targetMemberId is required") Long targetMemberId,
        @NotNull(message = "relationType is required") RelationType relationType
) {
}
