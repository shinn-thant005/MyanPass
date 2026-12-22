package com.myanpass.mapper;

import com.myanpass.domain.Household;
import com.myanpass.domain.HouseholdMember;
import com.myanpass.domain.RecordStatus;
import com.myanpass.domain.ViewMode;
import com.myanpass.dto.HouseholdHeaderDto;
import com.myanpass.dto.MemberNodeDto;
import org.springframework.stereotype.Component;

import java.time.LocalDate;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;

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
                household.getLastInspectedDate(),
                household.getFormEdition(),
                household.getOfficerTitle(),
                household.getOfficerSignedDate(),
                household.getFormSlipNo()
        );
    }

    public MemberNodeDto toNodeDto(HouseholdMember member, int degree, ViewMode viewMode) {
        return toNodeDto(member, degree, viewMode, null);
    }

    public MemberNodeDto toNodeDto(
            HouseholdMember member,
            int degree,
            ViewMode viewMode,
            List<String> displayFields
    ) {
        Household hh = member.getHousehold();
        MemberAgeCalculator.AgeInfo ageInfo = MemberAgeCalculator.compute(
                member.getDateOfBirth(),
                member.getDobYear(),
                member.getRecordStatus(),
                member.getDateOfDeath(),
                LocalDate.now()
        );
        List<String> projected = resolveDisplayValues(member, ageInfo, displayFields);
        String primaryLabel;
        String secondaryLabel;
        if (projected.isEmpty()) {
            primaryLabel = projectPrimaryLabel(member, viewMode);
            secondaryLabel = projectSecondaryLabel(member, viewMode);
        } else if (projected.size() == 1) {
            primaryLabel = projected.get(0);
            secondaryLabel = nonBlankOr(member.getFullNameMm(), member.getFullNameEn());
        } else {
            primaryLabel = projected.get(0);
            secondaryLabel = String.join(" · ", projected.subList(1, projected.size()));
        }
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
                ageInfo.display(),
                member.getNrcForeignerNo()
        );
    }

    private List<String> resolveDisplayValues(
            HouseholdMember member,
            MemberAgeCalculator.AgeInfo ageInfo,
            List<String> displayFields
    ) {
        if (displayFields == null || displayFields.isEmpty()) {
            return List.of();
        }
        Map<String, String> slots = new LinkedHashMap<>();
        for (String rawKey : displayFields) {
            if (rawKey == null || rawKey.isBlank()) {
                continue;
            }
            String key = rawKey.trim().toLowerCase(Locale.ROOT).replace('-', '_').replace(' ', '_');
            switch (key) {
                case "profession", "occupation" ->
                        slots.putIfAbsent("occupation", nonBlankOr(member.getOccupation(), "Unlisted Occupation"));
                case "city", "current_city" ->
                        slots.putIfAbsent("current_city", nonBlankOr(member.getCurrentCity(), "Unknown City"));
                case "origin_city" ->
                        slots.putIfAbsent("origin_city", nonBlankOr(member.getOriginCity(), "Unknown Origin"));
                case "race" ->
                        slots.putIfAbsent("race", nonBlankOr(member.getRace(), "Unknown Race"));
                case "religion" ->
                        slots.putIfAbsent("religion", nonBlankOr(member.getReligion(), "Unknown Religion"));
                case "nationality" ->
                        slots.putIfAbsent("nationality", nonBlankOr(member.getNationality(), "Unknown Nationality"));
                case "nrc", "nrc_number" ->
                        slots.putIfAbsent("nrc", nonBlankOr(member.getNrcNumber(), "No NRC"));
                case "dob", "date_of_birth" -> slots.putIfAbsent("dob", formatDob(member));
                case "age" -> slots.putIfAbsent("age", nonBlankOr(ageInfo.display(), "Unknown Age"));
                case "relationship", "relationship_to_head" ->
                        slots.putIfAbsent("relationship", nonBlankOr(member.getRelationshipToHead(), "Member"));
                case "status", "record_status" ->
                        slots.putIfAbsent("status", member.getRecordStatus() != null ? member.getRecordStatus().name() : "UNKNOWN");
                case "remark" ->
                        slots.putIfAbsent("remark", nonBlankOr(member.getRemark(), "No Remark"));
                default -> {
                    // Ignore unrecognized display_fields keys so fallback works cleanly.
                }
            }
        }
        return new ArrayList<>(slots.values());
    }

    private String formatDob(HouseholdMember member) {
        if (member.getDateOfBirth() != null) {
            return member.getDateOfBirth().toString();
        }
        if (member.getDobYear() != null) {
            return String.valueOf(member.getDobYear());
        }
        return "Unknown DOB";
    }

    private String projectPrimaryLabel(HouseholdMember member, ViewMode viewMode) {
        return switch (viewMode) {
            case STANDARD -> nonBlankOr(member.getFullNameMm(), nonBlankOr(member.getFullNameEn(), "Unnamed Citizen"));
            case PROFESSION -> nonBlankOr(member.getOccupation(), "Unlisted Occupation");
            case CITY -> nonBlankOr(member.getCurrentCity(), "Unknown City");
            case ORIGIN_CITY -> nonBlankOr(member.getOriginCity(), "Unknown Origin");
            case RACE -> nonBlankOr(member.getRace(), "Unknown Race");
            case NATIONALITY -> nonBlankOr(member.getNationality(), "Unknown Nationality");
            case RELIGION -> nonBlankOr(member.getReligion(), "Unknown Religion");
        };
    }

    private String projectSecondaryLabel(HouseholdMember member, ViewMode viewMode) {
        return switch (viewMode) {
            case STANDARD -> nonBlankOr(member.getFullNameEn(), member.getRelationshipToHead());
            case PROFESSION, CITY, ORIGIN_CITY, RACE, NATIONALITY, RELIGION ->
                    nonBlankOr(member.getFullNameMm(), member.getFullNameEn());
        };
    }

    private String nonBlankOr(String value, String fallback) {
        return (value != null && !value.isBlank()) ? value.trim() : fallback;
    }
}
