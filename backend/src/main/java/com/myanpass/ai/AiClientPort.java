package com.myanpass.ai;

import com.myanpass.dto.CrossCheckResponseDto;
import com.myanpass.dto.GraphResponseDto;
import com.myanpass.dto.ParsedIntentDto;

/**
 * Pluggable AI adapter boundary isolating natural-language intent parsing
 * and subgraph cross-check verification from core Spring Boot services.
 *
 * <p>Controlled via {@code app.ai.mode=mock|http}. When FastAPI is deployed,
 * switching configuration requires zero refactoring to Flutter or core services.
 */
public interface AiClientPort {

    ParsedIntentDto parseIntent(String prompt);

    CrossCheckResponseDto crossCheck(GraphResponseDto subgraph);
}
