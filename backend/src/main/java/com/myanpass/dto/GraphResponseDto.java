package com.myanpass.dto;

import com.myanpass.domain.ViewMode;

import java.util.List;

public record GraphResponseDto(
        String rootRef,
        ViewMode viewMode,
        int degree,
        int householdCount,
        List<MemberNodeDto> nodes,
        List<GraphEdgeDto> edges
) {
}
