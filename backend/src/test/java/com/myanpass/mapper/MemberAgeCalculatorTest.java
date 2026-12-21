package com.myanpass.mapper;

import com.myanpass.domain.RecordStatus;
import org.junit.jupiter.api.Test;

import java.time.LocalDate;

import static org.assertj.core.api.Assertions.assertThat;

class MemberAgeCalculatorTest {

    private final LocalDate today = LocalDate.of(2026, 12, 20);

    @Test
    void computesExactAndApproximateAliveAge() {
        var exact = MemberAgeCalculator.compute(LocalDate.of(1995, 4, 9), (short) 1995, RecordStatus.ACTIVE, null, today);
        assertThat(exact.age()).isEqualTo(31);
        assertThat(exact.display()).isEqualTo("31 yrs");

        var yearOnly = MemberAgeCalculator.compute(null, (short) 1995, RecordStatus.ACTIVE, null, today);
        assertThat(yearOnly.age()).isEqualTo(31);
        assertThat(yearOnly.display()).isEqualTo("~31 yrs");
    }

    @Test
    void computesDeceasedAgeAtDeathAndFallbacks() {
        var full = MemberAgeCalculator.compute(
                LocalDate.of(1940, 2, 14), (short) 1940, RecordStatus.DECEASED, LocalDate.of(2021, 8, 19), today);
        assertThat(full.age()).isEqualTo(81);
        assertThat(full.display()).isEqualTo("Age 81 (1940–2021)");

        var yearOnly = MemberAgeCalculator.compute(
                null, (short) 1945, RecordStatus.DECEASED, LocalDate.of(2019, 6, 1), today);
        assertThat(yearOnly.age()).isEqualTo(74);
        assertThat(yearOnly.display()).isEqualTo("~Age 74 (1945–2019)");

        var noDod = MemberAgeCalculator.compute(null, (short) 1945, RecordStatus.DECEASED, null, today);
        assertThat(noDod.age()).isNull();
        assertThat(noDod.display()).isEqualTo("Deceased (b. 1945)");

        var unknown = MemberAgeCalculator.compute(null, null, RecordStatus.DECEASED, null, today);
        assertThat(unknown.display()).isEqualTo("Deceased");
    }
}
