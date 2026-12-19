package com.myanpass.dto;

import java.time.LocalDate;

public record HouseholdHeaderDto(
        Long id,
        String serialNumber,
        String thaKaSaBlock,
        String laWaSheetNo,
        LocalDate dateOfEntry,
        String houseNo,
        String floorNo,
        String roomNo,
        String buildingNo,
        String street,
        String ward,
        String villageTract,
        String village,
        String town,
        String township,
        String policeStation,
        String stateDivision,
        Integer totalMaleReported,
        Integer totalFemaleReported,
        LocalDate lastInspectedDate
) {
}
