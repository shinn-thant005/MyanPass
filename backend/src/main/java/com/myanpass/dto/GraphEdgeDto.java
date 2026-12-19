package com.myanpass.dto;

import com.myanpass.domain.EdgeType;

public record GraphEdgeDto(
        Long sourceId,
        Long targetId,
        EdgeType edgeType,
        String label,
        boolean crossHousehold
) {
}
