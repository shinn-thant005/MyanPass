package com.myanpass.service;

import com.myanpass.ai.AiClientPort;
import com.myanpass.domain.ViewMode;
import com.myanpass.dto.CrossCheckRequestDto;
import com.myanpass.dto.CrossCheckResponseDto;
import com.myanpass.dto.GraphResponseDto;
import org.springframework.stereotype.Service;

@Service
public class VerificationService {

    private final HouseholdGraphService graphService;
    private final AiClientPort aiClient;
    private final AuditService auditService;

    public VerificationService(
            HouseholdGraphService graphService,
            AiClientPort aiClient,
            AuditService auditService
    ) {
        this.graphService = graphService;
        this.aiClient = aiClient;
        this.auditService = auditService;
    }

    public CrossCheckResponseDto runCrossCheck(CrossCheckRequestDto request, String actor) {
        int degree = request.degree() == null ? 2 : request.degree();
        ViewMode viewMode = request.viewMode() == null ? ViewMode.STANDARD : request.viewMode();

        GraphResponseDto subgraph = graphService.getHouseholdTree(
                request.nrc(),
                request.uid(),
                request.serialNumber(),
                degree,
                viewMode,
                actor,
                false
        );

        CrossCheckResponseDto report = aiClient.crossCheck(subgraph);
        String targetRef = HouseholdGraphService.redactTargetRef(
                request.nrc(), request.uid(), request.serialNumber()
        );
        auditService.record(actor, "CROSS_CHECK",
                targetRef + ",degree=" + degree + ",risk=" + report.riskScore()
                        + ",severity=" + report.severity().name() + ",ai=" + report.aiStatus().name());
        return report;
    }
}
