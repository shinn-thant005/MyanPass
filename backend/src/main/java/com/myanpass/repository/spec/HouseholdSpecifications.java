package com.myanpass.repository.spec;

import com.myanpass.ai.IdentifierNormalizer;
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
     * Strict identifier-only specification matching Household Serial Number and
     * linked citizen NRC numbers only (no name, town, or township matching).
     * Uses EXISTS subquery so pagination counts never duplicate households.
     */
    public static Specification<Household> forPickerSearch(String rawQuery) {
        return (root, query, cb) -> {
            String q = normalizeIdentifierQuery(rawQuery);
            if (q == null) {
                return cb.disjunction();
            }
            String pattern = "%" + q.toLowerCase() + "%";
            Predicate serialMatch = cb.like(cb.lower(cb.coalesce(root.get("serialNumber"), "")), pattern);

            Subquery<Long> memberSub = query.subquery(Long.class);
            Root<HouseholdMember> m = memberSub.from(HouseholdMember.class);
            memberSub.select(m.get("id"))
                    .where(
                            cb.equal(m.get("household"), root),
                            cb.like(cb.lower(cb.coalesce(m.get("nrcNumber"), "")), pattern)
                    );

            return cb.or(serialMatch, cb.exists(memberSub));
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

            String q = normalizeIdentifierQuery(rawQuery);
            if (q != null) {
                String pattern = "%" + q.toLowerCase() + "%";
                predicates.add(cb.like(cb.lower(cb.coalesce(root.get("serialNumber"), "")), pattern));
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

    private static String normalizeIdentifierQuery(String s) {
        String trimmed = normalize(s);
        if (trimmed == null) {
            return null;
        }
        if (IdentifierNormalizer.isNrcLike(trimmed)) {
            return IdentifierNormalizer.normalizeNrc(trimmed);
        }
        if (IdentifierNormalizer.isHouseholdSerialLike(trimmed)) {
            return IdentifierNormalizer.normalizeHouseholdSerial(trimmed);
        }
        return trimmed;
    }
}
