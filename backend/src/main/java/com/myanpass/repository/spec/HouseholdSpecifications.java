package com.myanpass.repository.spec;

import com.myanpass.domain.Household;
import com.myanpass.domain.HouseholdMember;
import com.myanpass.domain.HouseholdRecordStatus;
import jakarta.persistence.criteria.Predicate;
import jakarta.persistence.criteria.Root;
import jakarta.persistence.criteria.Subquery;
import org.springframework.data.jpa.domain.Specification;

import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneOffset;
import java.util.ArrayList;
import java.util.List;

public final class HouseholdSpecifications {

    private HouseholdSpecifications() {
    }

    /**
     * Lightweight specification for the reusable HouseholdSearchPicker.
     * Uses EXISTS subquery so pagination counts never duplicate households.
     */
    public static Specification<Household> forPickerSearch(String rawQuery) {
        return (root, query, cb) -> {
            String q = normalize(rawQuery);
            if (q == null) {
                return cb.conjunction();
            }
            String pattern = "%" + q.toLowerCase() + "%";
            Predicate serialMatch = cb.like(cb.lower(cb.coalesce(root.get("serialNumber"), "")), pattern);
            Predicate townshipMatch = cb.like(cb.lower(cb.coalesce(root.get("township"), "")), pattern);
            Predicate townMatch = cb.like(cb.lower(cb.coalesce(root.get("town"), "")), pattern);

            Subquery<Long> memberSub = query.subquery(Long.class);
            Root<HouseholdMember> m = memberSub.from(HouseholdMember.class);
            memberSub.select(m.get("id"))
                    .where(
                            cb.equal(m.get("household"), root),
                            cb.or(
                                    cb.like(cb.lower(cb.coalesce(m.get("nrcNumber"), "")), pattern),
                                    cb.and(
                                            cb.or(
                                                    cb.equal(cb.lower(m.get("relationshipToHead")), "head"),
                                                    cb.equal(m.get("relationshipToHead"), "အိမ်ထောင်ဦးစီး")
                                            ),
                                            cb.or(
                                                    cb.like(cb.lower(cb.coalesce(m.get("fullNameEn"), "")), pattern),
                                                    cb.like(cb.lower(cb.coalesce(m.get("fullNameMm"), "")), pattern)
                                            )
                                    )
                            )
                    );

            return cb.or(serialMatch, townshipMatch, townMatch, cb.exists(memberSub));
        };
    }

    public static Specification<Household> withFilters(
            String rawQuery,
            String rawRegion,
            String rawCity,
            String rawTownship,
            HouseholdRecordStatus recordStatus,
            LocalDate createdFrom,
            LocalDate createdTo,
            LocalDate updatedFrom,
            LocalDate updatedTo
    ) {
        return (root, query, cb) -> {
            List<Predicate> predicates = new ArrayList<>();

            String q = normalize(rawQuery);
            if (q != null) {
                String pattern = "%" + q.toLowerCase() + "%";
                predicates.add(cb.or(
                        cb.like(cb.lower(cb.coalesce(root.get("serialNumber"), "")), pattern),
                        cb.like(cb.lower(cb.coalesce(root.get("houseNo"), "")), pattern),
                        cb.like(cb.lower(cb.coalesce(root.get("street"), "")), pattern),
                        cb.like(cb.lower(cb.coalesce(root.get("ward"), "")), pattern),
                        cb.like(cb.lower(cb.coalesce(root.get("town"), "")), pattern),
                        cb.like(cb.lower(cb.coalesce(root.get("township"), "")), pattern),
                        cb.like(cb.lower(cb.coalesce(root.get("stateDivision"), "")), pattern)
                ));
            }

            String region = normalize(rawRegion);
            if (region != null) {
                predicates.add(cb.like(cb.lower(cb.coalesce(root.get("stateDivision"), "")), "%" + region.toLowerCase() + "%"));
            }

            String city = normalize(rawCity);
            if (city != null) {
                predicates.add(cb.or(
                        cb.like(cb.lower(cb.coalesce(root.get("town"), "")), "%" + city.toLowerCase() + "%"),
                        cb.like(cb.lower(cb.coalesce(root.get("stateDivision"), "")), "%" + city.toLowerCase() + "%")
                ));
            }

            String township = normalize(rawTownship);
            if (township != null) {
                predicates.add(cb.like(cb.lower(cb.coalesce(root.get("township"), "")), "%" + township.toLowerCase() + "%"));
            }

            if (recordStatus != null) {
                predicates.add(cb.equal(root.get("recordStatus"), recordStatus));
            }

            if (createdFrom != null) {
                Instant start = createdFrom.atStartOfDay(ZoneOffset.UTC).toInstant();
                predicates.add(cb.greaterThanOrEqualTo(root.get("createdAt"), start));
            }
            if (createdTo != null) {
                Instant endExclusive = createdTo.plusDays(1).atStartOfDay(ZoneOffset.UTC).toInstant();
                predicates.add(cb.lessThan(root.get("createdAt"), endExclusive));
            }

            if (updatedFrom != null) {
                Instant start = updatedFrom.atStartOfDay(ZoneOffset.UTC).toInstant();
                predicates.add(cb.greaterThanOrEqualTo(root.get("updatedAt"), start));
            }
            if (updatedTo != null) {
                Instant endExclusive = updatedTo.plusDays(1).atStartOfDay(ZoneOffset.UTC).toInstant();
                predicates.add(cb.lessThan(root.get("updatedAt"), endExclusive));
            }

            return predicates.isEmpty() ? cb.conjunction() : cb.and(predicates.toArray(Predicate[]::new));
        };
    }

    private static String normalize(String s) {
        return (s == null || s.isBlank()) ? null : s.trim();
    }
}
