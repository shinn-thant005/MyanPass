package com.myanpass.dto;

import com.myanpass.domain.ViewMode;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;

public record CrossCheckRequestDto(
        String nrc,
        String uid,
        String serialNumber,
        @Min(value = 1, message = "degree must be between 1 and 2")
        @Max(value = 2, message = "degree must be between 1 and 2")
        Integer degree,
        ViewMode viewMode
) {
}
