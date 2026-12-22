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
        LocalDate lastInspectedDate,
        String formEdition,
        String officerTitle,
        LocalDate officerSignedDate,
        String formSlipNo
) {
    public HouseholdHeaderDto(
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
        this(
                id, serialNumber, thaKaSaBlock, laWaSheetNo, dateOfEntry,
                houseNo, floorNo, roomNo, buildingNo, street, ward,
                villageTract, village, town, township, policeStation, stateDivision,
                totalMaleReported, totalFemaleReported, lastInspectedDate,
                "ပုံစံ ၆၆/၆ (တတိယပုံစံ)", null, null, null
        );
    }
}
