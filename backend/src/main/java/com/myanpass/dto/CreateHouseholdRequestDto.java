package com.myanpass.dto;

import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.Size;

import java.time.LocalDate;
import java.util.List;

public record CreateHouseholdRequestDto(
        @Size(max = 64) String serialNumber,
        @Size(max = 64) String thaKaSaBlock,
        @Size(max = 64) String laWaSheetNo,
        LocalDate dateOfEntry,
        @Size(max = 32) String houseNo,
        @Size(max = 16) String floorNo,
        @Size(max = 16) String roomNo,
        @Size(max = 32) String buildingNo,
        @Size(max = 128) String street,
        @Size(max = 128) String ward,
        @Size(max = 128) String villageTract,
        @Size(max = 128) String village,
        @Size(max = 128) String town,
        @Size(max = 128) String township,
        @Size(max = 128) String policeStation,
        @Size(max = 128) String stateDivision,
        @Min(0) Integer totalMaleReported,
        @Min(0) Integer totalFemaleReported,
        LocalDate lastInspectedDate,
        List<Long> existingMemberIds
) {
}
