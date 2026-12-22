package com.myanpass.ai;

import com.fasterxml.jackson.annotation.JsonIgnoreProperties;
import com.fasterxml.jackson.annotation.JsonProperty;
import com.myanpass.domain.AiStatus;
import com.myanpass.domain.Severity;
import com.myanpass.domain.ViewMode;
import com.myanpass.dto.CrossCheckFindingDto;
import com.myanpass.dto.CrossCheckResponseDto;
import com.myanpass.dto.GraphResponseDto;
import com.myanpass.dto.ParsedIntentDto;
import com.myanpass.dto.QueryFilterDto;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.MediaType;
import org.springframework.web.client.RestClient;
import org.springframework.web.client.RestClientException;

import java.time.Instant;
import java.util.List;
import java.util.Locale;

/**
 * HTTP adapter for the teammate's Local AI Module (FastAPI + Ollama qwen3:8b).
 * <ul>
 *   <li>NL Intent Parsing: {@code POST /api/ai/query}</li>
 *   <li>Cross-Check Verification: {@code POST /ai/v1/cross-check}</li>
 * </ul>
 * Automatically degrades to {@link MockRuleBasedAiClient} with {@link AiStatus#DEGRADED}
 * on connection error, 5xx, timeout, or invalid payload.
 */
public class FastApiHttpAiClient implements AiClientPort {

    private static final Logger log = LoggerFactory.getLogger(FastApiHttpAiClient.class);

    private final RestClient restClient;
    private final MockRuleBasedAiClient fallbackClient;

    public FastApiHttpAiClient(RestClient restClient, MockRuleBasedAiClient fallbackClient) {
        this.restClient = restClient;
        this.fallbackClient = fallbackClient;
    }

    @Override
    public ParsedIntentDto parseIntent(String prompt) {
        try {
            TeammateQueryRequest request = new TeammateQueryRequest(prompt);
            TeammateQueryResponse response = restClient.post()
                    .uri("/api/ai/query")
                    .contentType(MediaType.APPLICATION_JSON)
                    .body(request)
                    .retrieve()
                    .body(TeammateQueryResponse.class);
            if (response == null) {
                throw new RestClientException("Empty response from FastAPI /api/ai/query");
            }
            return mapTeammateResponse(prompt, response);
        } catch (RestClientException ex) {
            log.warn("FastAPI /api/ai/query unavailable ({}); falling back to local rule engine [DEGRADED].",
                    ex.getClass().getSimpleName());
            ParsedIntentDto fallback = fallbackClient.parseIntent(prompt);
            return new ParsedIntentDto(
                    fallback.nrcNumber(),
                    fallback.uidNumber(),
                    fallback.serialNumber(),
                    fallback.degree(),
                    fallback.viewMode(),
                    fallback.explanation() + " (FastAPI unreachable — degraded fallback active.)",
                    fallback.confidence(),
                    AiStatus.DEGRADED,
                    fallback.filters(),
                    fallback.action(),
                    fallback.displayFields()
            );
        }
    }

    private ParsedIntentDto mapTeammateResponse(String originalPrompt, TeammateQueryResponse response) {
        String nrcNumber = null;
        String uidNumber = null;
        String serialNumber = null;

        String targetType = normalize(response.targetType());
        String targetValue = clean(response.targetValue());

        if (targetValue != null) {
            String translatedTarget = IdentifierNormalizer.translateMyanmarDigits(targetValue);
            if (IdentifierNormalizer.isNrcLike(targetValue)) {
                nrcNumber = IdentifierNormalizer.normalizeNrc(targetValue);
            } else {
                switch (targetType) {
                    case "household", "hh", "serial", "serial_number" ->
                            serialNumber = IdentifierNormalizer.normalizeHouseholdSerial(targetValue);
                    case "nrc", "nrc_number" -> nrcNumber = IdentifierNormalizer.normalizeNrc(targetValue);
                    case "uid", "uid_number" -> uidNumber = targetValue.replaceAll("\\s+", "");
                    case "citizen", "person", "member" -> {
                        if (translatedTarget.contains("/")) {
                            nrcNumber = IdentifierNormalizer.normalizeNrc(targetValue);
                        } else if (translatedTarget.toUpperCase(Locale.ROOT).startsWith("UID")) {
                            uidNumber = targetValue.replaceAll("\\s+", "");
                        }
                    }
                    default -> {
                        if (IdentifierNormalizer.isHouseholdSerialLike(targetValue)) {
                            serialNumber = IdentifierNormalizer.normalizeHouseholdSerial(targetValue);
                        } else if (translatedTarget.contains("/")) {
                            nrcNumber = IdentifierNormalizer.normalizeNrc(targetValue);
                        }
                    }
                }
            }
        }

        // If FastAPI returned no usable target value, try deterministic regex fallback to keep query useful.
        boolean needsClarification = clean(response.clarificationReason()) != null;
        if (nrcNumber == null && uidNumber == null && serialNumber == null && !needsClarification) {
            ParsedIntentDto local = fallbackClient.parseIntent(originalPrompt);
            nrcNumber = local.nrcNumber();
            uidNumber = local.uidNumber();
            serialNumber = local.serialNumber();
        }

        List<String> displayFields = response.displayFields() == null
                ? List.of()
                : response.displayFields().stream()
                        .filter(f -> f != null && !f.isBlank())
                        .map(String::trim)
                        .toList();
        String action = clean(response.action()) != null ? clean(response.action()) : "family_tree";
        ViewMode viewMode = resolveViewMode(displayFields);
        int boundedDegree = response.degree() == null
                ? 2
                : Math.max(1, Math.min(3, response.degree()));

        String explanation;
        double confidence;
        if (needsClarification) {
            explanation = clean(response.clarificationReason());
            confidence = 0.45;
        } else {
            String targetLabel = serialNumber != null
                    ? serialNumber
                    : (nrcNumber != null ? nrcNumber : (uidNumber != null ? uidNumber : "unspecified target"));
            explanation = "Local AI parsed '" + action + "' for " + targetLabel
                    + " (" + viewMode.name() + ", " + boundedDegree + "°).";
            confidence = 0.92;
        }

        QueryFilterDto filters = mapFilters(response.filters());

        return new ParsedIntentDto(
                nrcNumber,
                uidNumber,
                serialNumber,
                boundedDegree,
                viewMode,
                explanation,
                confidence,
                AiStatus.FASTAPI_AI_CONNECTED,
                filters,
                action,
                displayFields
        );
    }

    private QueryFilterDto mapFilters(TeammateQueryFilters raw) {
        if (raw == null) {
            return null;
        }
        QueryFilterDto dto = new QueryFilterDto(
                clean(raw.profession()),
                clean(raw.currentCity()),
                clean(raw.originCity()),
                clean(raw.sex()),
                clean(raw.recordStatus())
        );
        return dto.hasAnyFilter() ? dto : null;
    }

    private ViewMode resolveViewMode(List<String> displayFields) {
        if (displayFields == null || displayFields.isEmpty()) {
            return ViewMode.STANDARD;
        }
        for (String field : displayFields) {
            String norm = normalize(field);
            if (norm.contains("profession") || norm.contains("occupation") || norm.contains("job")
                    || norm.contains("အလုပ်အကိုင်")) {
                return ViewMode.PROFESSION;
            }
            if (norm.contains("race") || norm.contains("ethnicity") || norm.contains("ethnic")
                    || norm.contains("လူမျိုး")) {
                return ViewMode.RACE;
            }
            if (norm.contains("nationality") || norm.contains("citizenship") || norm.contains("နိုင်ငံသား")) {
                return ViewMode.NATIONALITY;
            }
            if (norm.contains("religion") || norm.contains("faith") || norm.contains("ဘာသာ")) {
                return ViewMode.RELIGION;
            }
            if (norm.contains("origin_city") || norm.contains("origin") || norm.contains("hometown")
                    || norm.contains("မူလ") || norm.contains("ဇာတိ")) {
                return ViewMode.ORIGIN_CITY;
            }
            if (norm.equals("city") || norm.contains("current_city") || norm.contains("town")
                    || norm.contains("location") || norm.contains("မြို့")) {
                return ViewMode.CITY;
            }
        }
        return ViewMode.STANDARD;
    }

    private String normalize(String value) {
        return value == null ? "" : value.trim().toLowerCase(Locale.ROOT);
    }

    private String clean(String value) {
        return (value == null || value.isBlank()) ? null : value.trim();
    }

    @Override
    public CrossCheckResponseDto crossCheck(GraphResponseDto subgraph) {
        try {
            FastApiCrossCheckResponse response = restClient.post()
                    .uri("/ai/v1/cross-check")
                    .contentType(MediaType.APPLICATION_JSON)
                    .body(subgraph)
                    .retrieve()
                    .body(FastApiCrossCheckResponse.class);
            if (response == null || response.severity() == null || response.findings() == null) {
                throw new RestClientException("Incomplete cross-check response from FastAPI service");
            }
            int clampedScore = Math.max(0, Math.min(100, response.riskScore()));
            int nodeCount = subgraph.nodes() == null ? 0 : subgraph.nodes().size();
            return new CrossCheckResponseDto(
                    subgraph.rootRef(),
                    clampedScore,
                    response.severity(),
                    response.summary(),
                    response.findings(),
                    AiStatus.FASTAPI_AI_CONNECTED,
                    nodeCount,
                    Instant.now()
            );
        } catch (RestClientException ex) {
            log.warn("FastAPI /ai/v1/cross-check unavailable ({}); falling back to local rule engine [DEGRADED].",
                    ex.getClass().getSimpleName());
            CrossCheckResponseDto fallback = fallbackClient.crossCheck(subgraph);
            return new CrossCheckResponseDto(
                    fallback.targetRef(),
                    fallback.riskScore(),
                    fallback.severity(),
                    fallback.summary() + " (FastAPI AI ဝန်ဆောင်မှုသို့ မချိတ်ဆက်နိုင်သဖြင့် စည်းမျဉ်းအခြေခံ စစ်ဆေးမှုကို အသုံးပြုထားပါသည်။)",
                    fallback.findings(),
                    AiStatus.DEGRADED,
                    fallback.checkedNodeCount(),
                    fallback.checkedAt()
            );
        }
    }

    private record TeammateQueryRequest(String query) {
    }

    @JsonIgnoreProperties(ignoreUnknown = true)
    private record TeammateQueryFilters(
            String profession,
            @JsonProperty("current_city") String currentCity,
            @JsonProperty("origin_city") String originCity,
            String sex,
            @JsonProperty("record_status") String recordStatus
    ) {
    }

    @JsonIgnoreProperties(ignoreUnknown = true)
    private record TeammateQueryResponse(
            String action,
            @JsonProperty("target_type") String targetType,
            @JsonProperty("target_value") String targetValue,
            Integer degree,
            @JsonProperty("display_fields") List<String> displayFields,
            @JsonProperty("clarification_reason") String clarificationReason,
            TeammateQueryFilters filters
    ) {
    }

    @JsonIgnoreProperties(ignoreUnknown = true)
    private record FastApiCrossCheckResponse(
            int riskScore,
            Severity severity,
            String summary,
            List<CrossCheckFindingDto> findings,
            AiStatus aiStatus
    ) {
    }
}
