package com.myanpass.dto;

public record MemberLookupDto(
        Long id,
        String fullNameEn,
        String fullNameMm,
        String nrcNumber,
        Long householdId,
        String serialNumber,
        String township,
        String relationshipToHead,
        String sex
) {
}
