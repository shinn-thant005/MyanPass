package com.myanpass.dto;

import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;

import java.time.LocalDate;

public record VitalStatusRequestDto(
        @NotNull(message = "isDeceased is required") Boolean isDeceased,
        LocalDate dateOfDeath,
        @Size(max = 500) String deathRemark,
        Boolean clearDateOfDeath
) {
}
