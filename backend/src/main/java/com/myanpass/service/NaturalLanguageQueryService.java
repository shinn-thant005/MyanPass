package com.myanpass.service;

import com.myanpass.ai.AiClientPort;
import com.myanpass.dto.GraphResponseDto;
import com.myanpass.dto.NlQueryResponseDto;
import com.myanpass.dto.ParsedIntentDto;
import com.myanpass.exception.InvalidQueryException;
import org.springframework.stereotype.Service;

@Service
public class NaturalLanguageQueryService {

    private final AiClientPort aiClient;
    private final HouseholdGraphService graphService;
    private final AuditService auditService;

    public NaturalLanguageQueryService(
            AiClientPort aiClient,
            HouseholdGraphService graphService,
            AuditService auditService
    ) {
        this.aiClient = aiClient;
        this.graphService = graphService;
        this.auditService = auditService;
    }

    public NlQueryResponseDto executeNaturalLanguageQuery(String prompt, String actor) {
        ParsedIntentDto intent = aiClient.parseIntent(prompt);

        boolean hasTarget = (intent.nrcNumber() != null && !intent.nrcNumber().isBlank())
                || (intent.uidNumber() != null && !intent.uidNumber().isBlank())
                || (intent.serialNumber() != null && !intent.serialNumber().isBlank());
        if (!hasTarget) {
            throw new InvalidQueryException(
                    "Could not identify a target NRC, UID, or Household Serial (e.g., HH-101) in your prompt. "
                            + intent.explanation()
            );
        }

        int boundedDegree = Math.max(1, Math.min(3, intent.degree()));
        GraphResponseDto graph = graphService.getHouseholdTree(
                intent.nrcNumber(),
                intent.uidNumber(),
                intent.serialNumber(),
                boundedDegree,
                intent.viewMode(),
                actor,
                false
        );

        String targetRef = HouseholdGraphService.redactTargetRef(
                intent.nrcNumber(), intent.uidNumber(), intent.serialNumber()
        );
        auditService.record(actor, "NL_QUERY",
                targetRef + ",degree=" + boundedDegree + ",view=" + intent.viewMode().name()
                        + ",ai=" + intent.aiStatus().name());

        return new NlQueryResponseDto(
                graph,
                intent.viewMode(),
                boundedDegree,
                intent.explanation(),
                intent.aiStatus(),
                intent
        );
    }
}
