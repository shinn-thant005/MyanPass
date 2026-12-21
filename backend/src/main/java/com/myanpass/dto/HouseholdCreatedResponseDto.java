package com.myanpass.dto;

import java.util.List;

public record HouseholdCreatedResponseDto(
        HouseholdHeaderDto household,
        List<MemberNodeDto> members
) {
}
