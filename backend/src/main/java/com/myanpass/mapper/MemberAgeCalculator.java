package com.myanpass.mapper;

import com.myanpass.domain.RecordStatus;

import java.time.LocalDate;
import java.time.Period;

public final class MemberAgeCalculator {

    private MemberAgeCalculator() {
    }

    public record AgeInfo(Integer age, String display) {
    }

    public static AgeInfo compute(
            LocalDate dateOfBirth,
            Short dobYear,
            RecordStatus status,
            LocalDate dateOfDeath,
            LocalDate today
    ) {
        boolean isDeceased = status == RecordStatus.DECEASED;
        Integer birthYear = null;
        if (dateOfBirth != null) {
            birthYear = dateOfBirth.getYear();
        } else if (dobYear != null) {
            birthYear = dobYear.intValue();
        }

        if (isDeceased) {
            if (dateOfDeath != null) {
                int deathYear = dateOfDeath.getYear();
                if (dateOfBirth != null) {
                    int years = Math.max(0, Period.between(dateOfBirth, dateOfDeath).getYears());
                    return new AgeInfo(years, "Age " + years + " (" + dateOfBirth.getYear() + "–" + deathYear + ")");
                }
                if (dobYear != null) {
                    int years = Math.max(0, deathYear - dobYear);
                    return new AgeInfo(years, "~Age " + years + " (" + dobYear + "–" + deathYear + ")");
                }
                return new AgeInfo(null, "Deceased (" + deathYear + ")");
            }
            if (birthYear != null) {
                return new AgeInfo(null, "Deceased (b. " + birthYear + ")");
            }
            return new AgeInfo(null, "Deceased");
        }

        if (dateOfBirth != null) {
            int years = Math.max(0, Period.between(dateOfBirth, today).getYears());
            return new AgeInfo(years, years + " yrs");
        }
        if (dobYear != null) {
            int years = Math.max(0, today.getYear() - dobYear);
            return new AgeInfo(years, "~" + years + " yrs");
        }
        return new AgeInfo(null, "Age unknown");
    }
}
