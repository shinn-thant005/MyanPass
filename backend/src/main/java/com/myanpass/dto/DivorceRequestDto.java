package com.myanpass.dto;

import jakarta.validation.constraints.Size;

import java.time.LocalDate;

public record DivorceRequestDto(
        LocalDate endDate,
        @Size(max = 255) String reason
) {
}
