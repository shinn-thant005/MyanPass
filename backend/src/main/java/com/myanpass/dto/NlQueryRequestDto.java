package com.myanpass.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

public record NlQueryRequestDto(
        @NotBlank(message = "prompt must not be blank")
        @Size(max = 500, message = "prompt must not exceed 500 characters")
        String prompt
) {
}
