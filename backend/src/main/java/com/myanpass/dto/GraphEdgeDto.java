package com.myanpass.dto;

import com.myanpass.domain.EdgeType;

import java.time.LocalDate;

public record GraphEdgeDto(
        Long sourceId,
        Long targetId,
        EdgeType edgeType,
        String label,
        boolean crossHousehold,
        String status,
        LocalDate endDate,
        String reason
) {
    public GraphEdgeDto(
            Long sourceId,
            Long targetId,
            EdgeType edgeType,
            String label,
            boolean crossHousehold
    ) {
        this(sourceId, targetId, edgeType, label, crossHousehold, null, null, null);
    }
}
