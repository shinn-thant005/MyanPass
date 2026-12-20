package com.myanpass.mapper;

import com.myanpass.domain.Household;
import com.myanpass.domain.HouseholdMember;
import com.myanpass.domain.RecordStatus;
import com.myanpass.domain.ViewMode;
import com.myanpass.dto.HouseholdHeaderDto;
import com.myanpass.dto.MemberNodeDto;
import org.springframework.stereotype.Component;

import java.time.LocalDate;

@Component
public class HouseholdGraphMapper {

    public HouseholdHeaderDto toHeaderDto(Household household) {
        return new HouseholdHeaderDto(
                household.getId(),
                household.getSerialNumber(),
                household.getThaKaSaBlock(),
                household.getLaWaSheetNo(),
                household.getDateOfEntry(),
                household.getHouseNo(),
                household.getFloorNo(),
                household.getRoomNo(),
                household.getBuildingNo(),
                household.getStreet(),
                household.getWard(),
                household.getVillageTract(),
                household.getVillage(),
                household.getTown(),
                household.getTownship(),
                household.getPoliceStation(),
                household.getStateDivision(),
                household.getTotalMaleReported(),
                household.getTotalFemaleReported(),
                household.getLastInspectedDate()
        );
    }

    public MemberNodeDto toNodeDto(HouseholdMember member, int degree, ViewMode viewMode) {
        String primaryLabel = projectPrimaryLabel(member, viewMode);
        String secondaryLabel = projectSecondaryLabel(member, viewMode);
        Household hh = member.getHousehold();
        MemberAgeCalculator.AgeInfo ageInfo = MemberAgeCalculator.compute(
                member.getDateOfBirth(),
                member.getDobYear(),
                member.getRecordStatus(),
                member.getDateOfDeath(),
                LocalDate.now()
        );
        return new MemberNodeDto(
                member.getId(),
                hh == null ? null : hh.getId(),
                hh == null ? null : hh.getSerialNumber(),
                member.getSrNo(),
                degree,
                primaryLabel,
                secondaryLabel,
                member.getFullNameMm(),
                member.getFullNameEn(),
                member.getAliases(),
                member.getDobDay(),
                member.getDobMonth(),
                member.getDobYear(),
                member.getDateOfBirth(),
                member.getSex(),
                member.getFatherNameRaw(),
                member.getFatherId(),
                member.getMotherNameRaw(),
                member.getMotherId(),
                member.getSpouseId(),
                member.getRelationshipToHead(),
                member.getOccupation(),
                member.getNrcTownshipCode(),
                member.getNrcSymbol(),
                member.getNrcSerial(),
                member.getNrcNumber(),
                member.getRace(),
                member.getNationality(),
                member.getReligion(),
                member.getRemark(),
                member.getUidNumber(),
                member.getCurrentCity(),
                member.getOriginCity(),
                member.getRecordStatus(),
                member.getRawSourceJson(),
                hh == null ? null : toHeaderDto(hh),
                member.getDateOfDeath(),
                member.getDeathRemark(),
                member.getRecordStatus() == RecordStatus.DECEASED,
                ageInfo.age(),
                ageInfo.display()
        );
    }

    private String projectPrimaryLabel(HouseholdMember member, ViewMode viewMode) {
        return switch (viewMode) {
            case STANDARD -> nonBlankOr(member.getFullNameEn(), "Unnamed Citizen");
            case PROFESSION -> nonBlankOr(member.getOccupation(), "Unlisted Occupation");
            case CITY -> nonBlankOr(member.getCurrentCity(), "Unknown City");
            case ORIGIN_CITY -> nonBlankOr(member.getOriginCity(), "Unknown Origin");
        };
    }

    private String projectSecondaryLabel(HouseholdMember member, ViewMode viewMode) {
        return switch (viewMode) {
            case STANDARD -> nonBlankOr(member.getFullNameMm(), member.getRelationshipToHead());
            case PROFESSION, CITY, ORIGIN_CITY -> nonBlankOr(member.getFullNameEn(), member.getFullNameMm());
        };
    }

    private String nonBlankOr(String value, String fallback) {
        return (value != null && !value.isBlank()) ? value.trim() : fallback;
    }
}
