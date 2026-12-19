package com.myanpass.ai;

import com.myanpass.domain.AiStatus;
import com.myanpass.domain.Severity;
import com.myanpass.domain.ViewMode;
import com.myanpass.dto.CrossCheckFindingDto;
import com.myanpass.dto.CrossCheckResponseDto;
import com.myanpass.dto.GraphResponseDto;
import com.myanpass.dto.ParsedIntentDto;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.MediaType;
import org.springframework.web.client.RestClient;
import org.springframework.web.client.RestClientException;

import java.time.Instant;
import java.util.List;

/**
 * HTTP adapter implementing {@code contracts/ai-contract.json} against the upcoming
 * Python FastAPI + local LLM microservice. Automatically degrades to
 * {@link MockRuleBasedAiClient} with {@link AiStatus#DEGRADED} on error or timeout.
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
            ParseIntentWireRequest request = new ParseIntentWireRequest(prompt, 2, ViewMode.STANDARD);
            ParsedIntentDto response = restClient.post()
                    .uri("/ai/v1/parse-intent")
                    .contentType(MediaType.APPLICATION_JSON)
                    .body(request)
                    .retrieve()
                    .body(ParsedIntentDto.class);
            if (response == null || response.viewMode() == null || response.explanation() == null) {
                throw new RestClientException("Incomplete parse-intent response from FastAPI service");
            }
            int boundedDegree = Math.max(1, Math.min(3, response.degree() <= 0 ? 2 : response.degree()));
            return new ParsedIntentDto(
                    response.nrcNumber(),
                    response.uidNumber(),
                    response.serialNumber(),
                    boundedDegree,
                    response.viewMode(),
                    response.explanation(),
                    response.confidence(),
                    AiStatus.FASTAPI_AI_CONNECTED
            );
        } catch (RestClientException ex) {
            log.warn("FastAPI /ai/v1/parse-intent unavailable ({}); falling back to local rule engine [DEGRADED].",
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
                    AiStatus.DEGRADED
            );
        }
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
                    fallback.summary() + " (FastAPI unreachable — degraded fallback active.)",
                    fallback.findings(),
                    AiStatus.DEGRADED,
                    fallback.checkedNodeCount(),
                    fallback.checkedAt()
            );
        }
    }

    private record ParseIntentWireRequest(String prompt, int defaultDegree, ViewMode defaultViewMode) {
    }

    private record FastApiCrossCheckResponse(
            int riskScore,
            Severity severity,
            String summary,
            List<CrossCheckFindingDto> findings,
            AiStatus aiStatus
    ) {
    }
}
