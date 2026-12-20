package com.myanpass.service;

import com.myanpass.ai.AiClientPort;
import com.myanpass.dto.CrossCheckRequestDto;
import com.myanpass.dto.CrossCheckResponseDto;
import com.myanpass.dto.GraphResponseDto;
import com.myanpass.dto.MemberNodeDto;
import com.myanpass.dto.NlQueryResponseDto;
import com.myanpass.dto.ParsedIntentDto;
import com.myanpass.dto.QueryFilterDto;
import com.myanpass.exception.InvalidQueryException;
import org.springframework.stereotype.Service;

import java.util.ArrayList;
import java.util.List;
import java.util.Locale;

@Service
public class NaturalLanguageQueryService {

    private final AiClientPort aiClient;
    private final HouseholdGraphService graphService;
    private final AuditService auditService;
    private final VerificationService verificationService;

    public NaturalLanguageQueryService(
            AiClientPort aiClient,
            HouseholdGraphService graphService,
            AuditService auditService,
            VerificationService verificationService
    ) {
        this.aiClient = aiClient;
        this.graphService = graphService;
        this.auditService = auditService;
        this.verificationService = verificationService;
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
        // Always fetch the full connecting family tree so intermediate non-matching relatives stay intact.
        GraphResponseDto graph = graphService.getHouseholdTree(
                intent.nrcNumber(),
                intent.uidNumber(),
                intent.serialNumber(),
                boundedDegree,
                intent.viewMode(),
                false,
                actor,
                false,
                intent.displayFields()
        );

        QueryFilterDto filters = intent.filters();
        List<Long> matchedNodeIds = List.of();
        String filterSummary = null;
        if (filters != null && filters.hasAnyFilter()) {
            matchedNodeIds = computeMatchedNodeIds(graph.nodes(), filters);
            filterSummary = "Matched " + matchedNodeIds.size() + " relative(s) for " + filters.describe();
        }

        CrossCheckResponseDto crossCheck = null;
        if ("cross_check".equalsIgnoreCase(intent.action())) {
            int crossCheckDegree = Math.min(2, boundedDegree);
            crossCheck = verificationService.runCrossCheck(
                    new CrossCheckRequestDto(
                            intent.nrcNumber(),
                            intent.uidNumber(),
                            intent.serialNumber(),
                            crossCheckDegree,
                            intent.viewMode()
                    ),
                    actor
            );
        }

        String targetRef = HouseholdGraphService.redactTargetRef(
                intent.nrcNumber(), intent.uidNumber(), intent.serialNumber()
        );
        auditService.record(actor, "NL_QUERY",
                targetRef + ",action=" + intent.action()
                        + ",degree=" + boundedDegree + ",view=" + intent.viewMode().name()
                        + ",matches=" + matchedNodeIds.size()
                        + ",crossCheck=" + (crossCheck != null)
                        + ",ai=" + intent.aiStatus().name());

        return new NlQueryResponseDto(
                graph,
                intent.viewMode(),
                boundedDegree,
                intent.explanation(),
                intent.aiStatus(),
                intent,
                matchedNodeIds,
                filterSummary,
                crossCheck
        );
    }

    private List<Long> computeMatchedNodeIds(List<MemberNodeDto> nodes, QueryFilterDto filters) {
        if (nodes == null || nodes.isEmpty()) {
            return List.of();
        }
        List<Long> matched = new ArrayList<>();
        for (MemberNodeDto node : nodes) {
            if (matchesFilter(node, filters)) {
                matched.add(node.id());
            }
        }
        return matched;
    }

    private boolean matchesFilter(MemberNodeDto node, QueryFilterDto f) {
        if (isNonBlank(f.profession())) {
            String occ = node.occupation() == null ? "" : node.occupation().toLowerCase(Locale.ROOT);
            if (!occ.contains(f.profession().trim().toLowerCase(Locale.ROOT))) {
                return false;
            }
        }
        if (isNonBlank(f.currentCity())) {
            String city = node.currentCity() == null ? "" : node.currentCity().toLowerCase(Locale.ROOT);
            if (!city.contains(f.currentCity().trim().toLowerCase(Locale.ROOT))) {
                return false;
            }
        }
        if (isNonBlank(f.originCity())) {
            String origin = node.originCity() == null ? "" : node.originCity().toLowerCase(Locale.ROOT);
            if (!origin.contains(f.originCity().trim().toLowerCase(Locale.ROOT))) {
                return false;
            }
        }
        if (isNonBlank(f.sex())) {
            String sex = node.sex() == null ? "" : node.sex().trim();
            if (!sex.equalsIgnoreCase(f.sex().trim())) {
                return false;
            }
        }
        if (isNonBlank(f.recordStatus())) {
            String status = node.recordStatus() == null ? "" : node.recordStatus().name();
            if (!status.equalsIgnoreCase(f.recordStatus().trim())) {
                return false;
            }
        }
        return true;
    }

    private boolean isNonBlank(String value) {
        return value != null && !value.isBlank();
    }
}
