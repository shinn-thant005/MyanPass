package com.myanpass.config;

import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.validation.annotation.Validated;

@Validated
@ConfigurationProperties(prefix = "app.ai")
public record AiProperties(
        @NotBlank @Pattern(regexp = "mock|http", flags = Pattern.Flag.CASE_INSENSITIVE) String mode,
        @NotBlank String baseUrl,
        String fastapiBaseUrl,
        @Min(500) int timeoutMs,
        @Min(1000) Integer extractTimeoutMs,
        String internalServiceKey
) {
    public boolean isHttpMode() {
        return "http".equalsIgnoreCase(mode);
    }

    public String effectiveFastApiBaseUrl() {
        return (fastapiBaseUrl != null && !fastapiBaseUrl.isBlank())
                ? fastapiBaseUrl.trim()
                : baseUrl.trim();
    }

    public int effectiveExtractTimeoutMs() {
        return (extractTimeoutMs == null || extractTimeoutMs < 1000)
                ? 120_000
                : extractTimeoutMs;
    }
}
