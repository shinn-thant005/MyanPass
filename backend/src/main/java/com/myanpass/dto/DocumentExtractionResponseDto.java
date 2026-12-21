package com.myanpass.dto;

import com.fasterxml.jackson.annotation.JsonIgnoreProperties;
import com.myanpass.domain.DocumentType;

import java.util.List;

@JsonIgnoreProperties(ignoreUnknown = true)
public record DocumentExtractionResponseDto(
        DocumentType docType,
        ExtractedHouseholdDto household,
        List<ExtractedMemberDto> members,
        String rawSummary,
        List<String> warnings,
        String aiStatus,
        Double confidence
) {
    @JsonIgnoreProperties(ignoreUnknown = true)
    public record ExtractedHouseholdDto(
            String serialNumber,
            String thaKaSaBlock,
            String laWaSheetNo,
            String dateOfEntry,
            String houseNo,
            String street,
            String ward,
            String town,
            String township,
            String stateDivision,
            String policeStation
    ) {
    }

    @JsonIgnoreProperties(ignoreUnknown = true)
    public record ExtractedMemberDto(
            String fullNameEn,
            String fullNameMm,
            String sex,
            String dateOfBirth,
            String nrcNumber,
            String occupation,
            String currentCity,
            String originCity,
            String relationshipToHead,
            String race,
            String religion,
            String nationality,
            String fatherNameRaw,
            String motherNameRaw,
            String uidNumber,
            String remark
    ) {
    }
}
