package com.myanpass.repository.spec;

import com.myanpass.ai.IdentifierNormalizer;
import com.myanpass.domain.Household;
import com.myanpass.domain.HouseholdMember;
import com.myanpass.domain.HouseholdMembershipHistory;
import com.myanpass.domain.MaritalRelationshipHistory;
import com.myanpass.domain.MaritalStatus;
import com.myanpass.domain.MembershipStatus;
import com.myanpass.domain.RecordStatus;
import jakarta.persistence.criteria.Join;
import jakarta.persistence.criteria.JoinType;
import jakarta.persistence.criteria.Predicate;
import jakarta.persistence.criteria.Root;
import jakarta.persistence.criteria.Subquery;
import org.springframework.data.jpa.domain.Specification;

import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;

public final class HouseholdMemberSpecifications {

    private HouseholdMemberSpecifications() {
    }

    public static Specification<HouseholdMember> withFilters(
            String rawQuery,
            String rawHouseholdSerial,
            String rawRegion,
            String rawCity,
            String rawTownship,
            MaritalStatus maritalStatus,
            MembershipStatus membershipStatus,
            RecordStatus recordStatus,
            Boolean hasNrc,
            String rawSex,
            String rawOccupation,
            LocalDate dobFrom,
            LocalDate dobTo,
            Integer minAge,
            Integer maxAge
    ) {
        return (root, query, cb) -> {
            List<Predicate> predicates = new ArrayList<>();
            Join<HouseholdMember, Household> hh = root.join("household", JoinType.LEFT);

            String q = normalizeIdentifierQuery(rawQuery);
            if (q != null) {
                String pattern = "%" + q.toLowerCase() + "%";
                predicates.add(cb.or(
                        cb.like(cb.lower(cb.coalesce(root.get("nrcNumber"), "")), pattern),
                        cb.like(cb.lower(cb.coalesce(hh.get("serialNumber"), "")), pattern)
                ));
            }

            String serial = normalize(rawHouseholdSerial);
            if (serial != null) {
                predicates.add(cb.equal(cb.lower(hh.get("serialNumber")), serial.toLowerCase()));
            }

            String region = normalize(rawRegion);
            if (region != null) {
                predicates.add(cb.like(cb.lower(cb.coalesce(hh.get("stateDivision"), "")), "%" + region.toLowerCase() + "%"));
            }

            String city = normalize(rawCity);
            if (city != null) {
                String pattern = "%" + city.toLowerCase() + "%";
                predicates.add(cb.or(
                        cb.like(cb.lower(cb.coalesce(root.get("currentCity"), "")), pattern),
                        cb.like(cb.lower(cb.coalesce(root.get("originCity"), "")), pattern),
                        cb.like(cb.lower(cb.coalesce(hh.get("town"), "")), pattern)
                ));
            }

            String township = normalize(rawTownship);
            if (township != null) {
                predicates.add(cb.like(cb.lower(cb.coalesce(hh.get("township"), "")), "%" + township.toLowerCase() + "%"));
            }

            if (recordStatus != null) {
                predicates.add(cb.equal(root.get("recordStatus"), recordStatus));
            }

            if (hasNrc != null) {
                if (hasNrc) {
                    predicates.add(cb.and(
                            cb.isNotNull(root.get("nrcNumber")),
                            cb.notEqual(cb.trim(root.get("nrcNumber")), "")
                    ));
                } else {
                    predicates.add(cb.or(
                            cb.isNull(root.get("nrcNumber")),
                            cb.equal(cb.trim(root.get("nrcNumber")), "")
                    ));
                }
            }

            String sex = normalize(rawSex);
            if (sex != null && ("M".equalsIgnoreCase(sex) || "F".equalsIgnoreCase(sex))) {
                predicates.add(cb.equal(cb.upper(root.get("sex")), sex.toUpperCase()));
            }

            String occupation = normalize(rawOccupation);
            if (occupation != null) {
                predicates.add(cb.like(cb.lower(cb.coalesce(root.get("occupation"), "")), "%" + occupation.toLowerCase() + "%"));
            }

            // Age range mapped to date_of_birth bounds (when exact DOB is recorded).
            LocalDate today = LocalDate.now();
            if (minAge != null && minAge >= 0) {
                LocalDate maxDobForMinAge = today.minusYears(minAge);
                predicates.add(cb.lessThanOrEqualTo(root.get("dateOfBirth"), maxDobForMinAge));
            }
            if (maxAge != null && maxAge >= 0) {
                LocalDate minDobForMaxAge = today.minusYears(maxAge + 1L).plusDays(1);
                predicates.add(cb.greaterThanOrEqualTo(root.get("dateOfBirth"), minDobForMaxAge));
            }

            if (dobFrom != null) {
                predicates.add(cb.greaterThanOrEqualTo(root.get("dateOfBirth"), dobFrom));
            }
            if (dobTo != null) {
                predicates.add(cb.lessThanOrEqualTo(root.get("dateOfBirth"), dobTo));
            }

            // Marital status filtered cleanly against V4 marital_relationship_history table (no duplicated columns).
            if (maritalStatus != null) {
                Subquery<Long> maritalSub = query.subquery(Long.class);
                Root<MaritalRelationshipHistory> mr = maritalSub.from(MaritalRelationshipHistory.class);
                maritalSub.select(mr.get("id"))
                        .where(
                                cb.equal(mr.get("status"), maritalStatus),
                                cb.or(
                                        cb.equal(mr.get("memberAId"), root.get("id")),
                                        cb.equal(mr.get("memberBId"), root.get("id"))
                                )
                        );
                if (maritalStatus == MaritalStatus.CURRENT) {
                    predicates.add(cb.or(cb.isNotNull(root.get("spouseId")), cb.exists(maritalSub)));
                } else {
                    predicates.add(cb.exists(maritalSub));
                }
            }

            // Membership status filtered cleanly against V4 household_membership_history table.
            if (membershipStatus != null) {
                Subquery<Long> memSub = query.subquery(Long.class);
                Root<HouseholdMembershipHistory> hmh = memSub.from(HouseholdMembershipHistory.class);
                memSub.select(hmh.get("id"))
                        .where(
                                cb.equal(hmh.get("memberId"), root.get("id")),
                                cb.equal(hmh.get("status"), membershipStatus)
                        );
                if (membershipStatus == MembershipStatus.CURRENT) {
                    predicates.add(cb.or(cb.isNotNull(root.get("household")), cb.exists(memSub)));
                } else {
                    predicates.add(cb.exists(memSub));
                }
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
