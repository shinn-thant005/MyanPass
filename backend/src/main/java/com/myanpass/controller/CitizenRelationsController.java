package com.myanpass.controller;

import com.myanpass.domain.RelationDirection;
import com.myanpass.domain.ViewMode;
import com.myanpass.dto.GraphResponseDto;
import com.myanpass.service.HouseholdGraphService;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/citizens")
public class CitizenRelationsController {

    private final HouseholdGraphService graphService;

    public CitizenRelationsController(HouseholdGraphService graphService) {
        this.graphService = graphService;
    }

    @GetMapping("/{id}/relations")
    public GraphResponseDto getCitizenRelations(
            @PathVariable Long id,
            @RequestParam(defaultValue = "ALL") RelationDirection direction,
            @RequestParam(defaultValue = "STANDARD") ViewMode viewMode,
            @RequestParam(defaultValue = "false") boolean includeHistory,
            @RequestHeader(value = "X-Actor-Id", required = false) String actor
    ) {
        return graphService.getCitizenRelations(id, direction, viewMode, includeHistory, actor);
    }
}
