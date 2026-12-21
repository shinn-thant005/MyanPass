package com.myanpass.repository.spec;

import com.myanpass.domain.Severity;
import com.myanpass.domain.VerificationHistory;
import jakarta.persistence.criteria.Predicate;
import org.springframework.data.jpa.domain.Specification;

import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneOffset;
import java.util.ArrayList;
import java.util.List;

public final class VerificationHistorySpecifications {

    private VerificationHistorySpecifications() {
    }

    public static Specification<VerificationHistory> withFilters(
            Severity severity,
            String rawQuery,
            LocalDate fromDate,
            LocalDate toDate
    ) {
        return (root, query, cb) -> {
            List<Predicate> predicates = new ArrayList<>();

            if (severity != null) {
                predicates.add(cb.equal(root.get("highestSeverity"), severity));
            }

            String q = (rawQuery == null || rawQuery.isBlank()) ? null : rawQuery.trim().toLowerCase();
            if (q != null) {
                String pattern = "%" + q + "%";
                predicates.add(cb.or(
                        cb.like(cb.lower(cb.coalesce(root.get("householdSerial"), "")), pattern),
                        cb.like(cb.lower(cb.coalesce(root.get("targetRef"), "")), pattern),
                        cb.like(cb.lower(cb.coalesce(root.get("subjectSummary"), "")), pattern),
                        cb.like(cb.lower(cb.coalesce(root.get("nrcMasked"), "")), pattern)
                ));
            }

            if (fromDate != null) {
                Instant start = fromDate.atStartOfDay(ZoneOffset.UTC).toInstant();
                predicates.add(cb.greaterThanOrEqualTo(root.get("createdAt"), start));
            }
            if (toDate != null) {
                Instant endExclusive = toDate.plusDays(1).atStartOfDay(ZoneOffset.UTC).toInstant();
                predicates.add(cb.lessThan(root.get("createdAt"), endExclusive));
            }

            return predicates.isEmpty() ? cb.conjunction() : cb.and(predicates.toArray(Predicate[]::new));
        };
    }
}
