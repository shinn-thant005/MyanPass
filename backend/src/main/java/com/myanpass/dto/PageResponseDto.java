package com.myanpass.dto;

import org.springframework.data.domain.Page;

import java.util.List;

/**
 * Clean stable pagination envelope for API responses.
 */
public record PageResponseDto<T>(
        List<T> content,
        int page,
        int size,
        long totalElements,
        int totalPages
) {
    public static <T> PageResponseDto<T> from(Page<?> pageObj, List<T> content) {
        return new PageResponseDto<>(
                content,
                pageObj.getNumber(),
                pageObj.getSize(),
                pageObj.getTotalElements(),
                pageObj.getTotalPages()
        );
    }
}
