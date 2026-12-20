package com.myanpass.controller;

import com.myanpass.config.AiProperties;
import com.myanpass.domain.AiStatus;
import com.myanpass.domain.ViewMode;
import com.myanpass.dto.GraphResponseDto;
import com.myanpass.dto.HouseholdSummaryDto;
import com.myanpass.dto.SystemStatusDto;
import com.myanpass.repository.HouseholdMemberRepository;
import com.myanpass.repository.HouseholdRepository;
import com.myanpass.service.HouseholdGraphService;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import org.springframework.validation.annotation.Validated;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;

@Validated
@RestController
@RequestMapping("/api/v1")
public class HouseholdTreeController {

    private final HouseholdGraphService graphService;
    private final HouseholdRepository householdRepository;
    private final HouseholdMemberRepository memberRepository;
    private final AiProperties aiProperties;

    public HouseholdTreeController(
            HouseholdGraphService graphService,
            HouseholdRepository householdRepository,
            HouseholdMemberRepository memberRepository,
            AiProperties aiProperties
    ) {
        this.graphService = graphService;
        this.householdRepository = householdRepository;
        this.memberRepository = memberRepository;
        this.aiProperties = aiProperties;
    }

    @GetMapping("/households/tree")
    public GraphResponseDto getHouseholdTree(
            @RequestParam(required = false) String nrc,
            @RequestParam(required = false) String uid,
            @RequestParam(required = false) String serialNumber,
            @RequestParam(defaultValue = "2")
            @Min(value = 0, message = "degree must be between 0 and 3")
            @Max(value = 3, message = "degree must be between 0 and 3")
            int degree,
            @RequestParam(defaultValue = "STANDARD") ViewMode viewMode,
            @RequestParam(defaultValue = "false") boolean includeHistory,
            @RequestHeader(value = "X-Actor-Id", required = false) String actor
    ) {
        return graphService.getHouseholdTree(nrc, uid, serialNumber, degree, viewMode, includeHistory, actor, true);
    }

    @GetMapping("/households")
    public List<HouseholdSummaryDto> listHouseholds() {
        return graphService.listHouseholds();
    }

    @GetMapping("/health")
    public SystemStatusDto health() {
        AiStatus defaultStatus = aiProperties.isHttpMode()
                ? AiStatus.FASTAPI_AI_CONNECTED
                : AiStatus.LOCAL_RULE_ENGINE;
        return new SystemStatusDto(
                "UP",
                aiProperties.mode(),
                defaultStatus,
                aiProperties.effectiveFastApiBaseUrl(),
                householdRepository.count(),
                memberRepository.count()
        );
    }
}
