package com.myanpass.dto;

import java.time.Instant;
import java.util.List;

public record ApiErrorResponse(
        String errorCode,
        String message,
        int status,
        String path,
        Instant timestamp,
        List<String> details
) {
}
