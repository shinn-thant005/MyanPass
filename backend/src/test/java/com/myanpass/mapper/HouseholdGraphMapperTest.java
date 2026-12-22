package com.myanpass.mapper;

import com.myanpass.domain.HouseholdMember;
import com.myanpass.domain.RecordStatus;
import com.myanpass.domain.ViewMode;
import com.myanpass.dto.MemberNodeDto;
import org.junit.jupiter.api.Test;

import java.lang.reflect.Field;
import java.time.LocalDate;
import java.util.List;

import static org.assertj.core.api.Assertions.assertThat;

class HouseholdGraphMapperTest {

    private final HouseholdGraphMapper mapper = new HouseholdGraphMapper();

    @Test
    void toNodeDto_projectsPairedDisplayFieldsAndDeduplicatesAliases() throws Exception {
        HouseholdMember member = buildSampleMember();

        MemberNodeDto paired = mapper.toNodeDto(member, 0, ViewMode.CITY, List.of("city", "origin_city"));
        assertThat(paired.primaryLabel()).isEqualTo("Naypyitaw");
        assertThat(paired.secondaryLabel()).isEqualTo("Taunggyi");

        MemberNodeDto deduped = mapper.toNodeDto(member, 0, ViewMode.STANDARD, List.of("city", "current_city"));
        assertThat(deduped.primaryLabel()).isEqualTo("Naypyitaw");
        assertThat(deduped.secondaryLabel()).isEqualTo("ဦးကျော်ဇင်");

        MemberNodeDto threeFields = mapper.toNodeDto(
                member, 0, ViewMode.STANDARD, List.of("profession", "religion", "nationality")
        );
        assertThat(threeFields.primaryLabel()).isEqualTo("Electrical Engineer");
        assertThat(threeFields.secondaryLabel()).isEqualTo("Buddhism · Myanmar");
    }

    @Test
    void toNodeDto_fallsBackToViewModeWhenDisplayFieldsEmptyOrUnrecognized() throws Exception {
        HouseholdMember member = buildSampleMember();

        MemberNodeDto fallback = mapper.toNodeDto(member, 1, ViewMode.PROFESSION, List.of("unknown_key"));
        assertThat(fallback.primaryLabel()).isEqualTo("Electrical Engineer");
        assertThat(fallback.secondaryLabel()).isEqualTo("ဦးကျော်ဇင်");

        MemberNodeDto standard = mapper.toNodeDto(member, 0, ViewMode.STANDARD, null);
        assertThat(standard.primaryLabel()).isEqualTo("ဦးကျော်ဇင်");
        assertThat(standard.secondaryLabel()).isEqualTo("U Kyaw Zin");

        MemberNodeDto race = mapper.toNodeDto(member, 0, ViewMode.RACE, null);
        assertThat(race.primaryLabel()).isEqualTo("Bamar");
        assertThat(race.secondaryLabel()).isEqualTo("ဦးကျော်ဇင်");

        MemberNodeDto nationality = mapper.toNodeDto(member, 0, ViewMode.NATIONALITY, null);
        assertThat(nationality.primaryLabel()).isEqualTo("Myanmar");
        assertThat(nationality.secondaryLabel()).isEqualTo("ဦးကျော်ဇင်");

        MemberNodeDto religion = mapper.toNodeDto(member, 0, ViewMode.RELIGION, null);
        assertThat(religion.primaryLabel()).isEqualTo("Buddhism");
        assertThat(religion.secondaryLabel()).isEqualTo("ဦးကျော်ဇင်");
    }

    private HouseholdMember buildSampleMember() throws Exception {
        HouseholdMember m = new HouseholdMember();
        set(m, "id", 42L);
        set(m, "srNo", 1);
        set(m, "fullNameEn", "U Kyaw Zin");
        set(m, "fullNameMm", "ဦးကျော်ဇင်");
        set(m, "dateOfBirth", LocalDate.of(1988, 1, 19));
        set(m, "dobYear", (short) 1988);
        set(m, "sex", "M");
        set(m, "relationshipToHead", "Head");
        set(m, "occupation", "Electrical Engineer");
        set(m, "nrcNumber", "12/TaMaNa(N)142856");
        set(m, "race", "Bamar");
        set(m, "religion", "Buddhism");
        set(m, "nationality", "Myanmar");
        set(m, "currentCity", "Naypyitaw");
        set(m, "originCity", "Taunggyi");
        set(m, "recordStatus", RecordStatus.ACTIVE);
        set(m, "remark", "Add");
        return m;
    }

    private void set(Object target, String fieldName, Object value) throws Exception {
        Field field = target.getClass().getDeclaredField(fieldName);
        field.setAccessible(true);
        field.set(target, value);
    }
}
