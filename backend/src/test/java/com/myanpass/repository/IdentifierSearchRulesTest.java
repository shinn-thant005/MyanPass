package com.myanpass.repository;

import com.myanpass.domain.Household;
import com.myanpass.domain.HouseholdMember;
import com.myanpass.domain.VerificationHistory;
import com.myanpass.repository.spec.HouseholdMemberSpecifications;
import com.myanpass.repository.spec.HouseholdSpecifications;
import com.myanpass.repository.spec.VerificationHistorySpecifications;
import jakarta.persistence.criteria.CriteriaBuilder;
import jakarta.persistence.criteria.CriteriaQuery;
import jakarta.persistence.criteria.Expression;
import jakarta.persistence.criteria.Join;
import jakarta.persistence.criteria.JoinType;
import jakarta.persistence.criteria.Path;
import jakarta.persistence.criteria.Predicate;
import jakarta.persistence.criteria.Root;
import jakarta.persistence.criteria.Subquery;
import org.junit.jupiter.api.Test;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.Query;

import java.lang.reflect.Method;
import java.util.ArrayList;
import java.util.List;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

class IdentifierSearchRulesTest {

    @Test
    void searchLookupJpql_matchesOnlyNrcAndSerialNumberAndRejectsEmpty() throws Exception {
        Method method = HouseholdMemberRepository.class.getMethod("searchLookup", String.class, Pageable.class);
        Query query = method.getAnnotation(Query.class);
        assertThat(query).isNotNull();
        String jpql = query.value();

        String whereClause = jpql.substring(jpql.indexOf("WHERE"));
        assertThat(whereClause).contains(":q <> ''");
        assertThat(whereClause).contains("m.nrcNumber");
        assertThat(whereClause).contains("h.serialNumber");
        assertThat(whereClause).doesNotContain("m.fullNameEn");
        assertThat(whereClause).doesNotContain("m.fullNameMm");
        assertThat(whereClause).doesNotContain("m.uidNumber");
    }

    @Test
    void forPickerSearch_returnsDisjunctionForBlankQuery() {
        @SuppressWarnings("unchecked")
        Root<Household> root = mock(Root.class);
        CriteriaQuery<?> query = mock(CriteriaQuery.class);
        CriteriaBuilder cb = mock(CriteriaBuilder.class);
        Predicate disjunction = mock(Predicate.class);
        when(cb.disjunction()).thenReturn(disjunction);

        assertThat(HouseholdSpecifications.forPickerSearch("   ").toPredicate(root, query, cb))
                .isSameAs(disjunction);
        assertThat(HouseholdSpecifications.forPickerSearch(null).toPredicate(root, query, cb))
                .isSameAs(disjunction);
    }

    @Test
    @SuppressWarnings({"unchecked", "rawtypes"})
    void forPickerSearch_normalizesSerialAndNrcAndNeverReferencesNameOrTownship() {
        List<String> householdFields = new ArrayList<>();
        List<String> memberFields = new ArrayList<>();
        List<String> likePatterns = new ArrayList<>();

        Root<Household> root = mock(Root.class);
        CriteriaQuery<?> query = mock(CriteriaQuery.class);
        CriteriaBuilder cb = mock(CriteriaBuilder.class);
        Subquery<Long> subquery = mock(Subquery.class);
        Root<HouseholdMember> memberRoot = mock(Root.class);

        when(query.subquery(Long.class)).thenReturn(subquery);
        when(subquery.from(HouseholdMember.class)).thenReturn(memberRoot);
        when(subquery.select(any())).thenReturn(subquery);
        when(subquery.where(any(Predicate[].class))).thenReturn(subquery);

        when(root.get(anyString())).thenAnswer(inv -> {
            householdFields.add(inv.getArgument(0));
            return mock(Path.class);
        });
        when(memberRoot.get(anyString())).thenAnswer(inv -> {
            memberFields.add(inv.getArgument(0));
            return mock(Path.class);
        });
        when(cb.coalesce(any(Expression.class), anyString())).thenReturn(mock(Expression.class));
        when(cb.lower(any(Expression.class))).thenReturn(mock(Expression.class));
        when(cb.like(any(Expression.class), anyString())).thenAnswer(inv -> {
            likePatterns.add(inv.getArgument(1));
            return mock(Predicate.class);
        });
        when(cb.equal(any(Expression.class), any())).thenReturn(mock(Predicate.class));
        when(cb.exists(any(Subquery.class))).thenReturn(mock(Predicate.class));
        when(cb.or(any(Predicate.class), any(Predicate.class))).thenReturn(mock(Predicate.class));

        HouseholdSpecifications.forPickerSearch("တမန-014825").toPredicate(root, query, cb);
        assertThat(householdFields).containsExactly("serialNumber");
        assertThat(memberFields).containsExactlyInAnyOrder("id", "household", "nrcNumber");
        assertThat(memberFields).doesNotContain("fullNameEn", "fullNameMm", "relationshipToHead");
        assertThat(likePatterns).contains("%တမန-၀၁၄၈၂၅%");

        likePatterns.clear();
        HouseholdSpecifications.forPickerSearch("12/TaMaNa(Naing)142856").toPredicate(root, query, cb);
        assertThat(likePatterns).contains("%12/tamana(n)142856%");
    }

    @Test
    @SuppressWarnings({"unchecked", "rawtypes"})
    void memberAndHouseholdAndHistoryFilters_excludeNameAliasUidAndAddressFromRawQuery() {
        List<String> hhFields = new ArrayList<>();
        Root<Household> hhRoot = mock(Root.class);
        CriteriaQuery<?> hhQuery = mock(CriteriaQuery.class);
        CriteriaBuilder hhCb = mock(CriteriaBuilder.class);
        when(hhRoot.get(anyString())).thenAnswer(inv -> {
            hhFields.add(inv.getArgument(0));
            return mock(Path.class);
        });
        when(hhCb.coalesce(any(Expression.class), anyString())).thenReturn(mock(Expression.class));
        when(hhCb.lower(any(Expression.class))).thenReturn(mock(Expression.class));
        when(hhCb.like(any(Expression.class), anyString())).thenReturn(mock(Predicate.class));
        when(hhCb.and(any(Predicate[].class))).thenReturn(mock(Predicate.class));

        HouseholdSpecifications.withFilters("Aung", null, null, null, null, null, null, null, null)
                .toPredicate(hhRoot, hhQuery, hhCb);
        assertThat(hhFields).containsExactly("serialNumber");

        List<String> memFields = new ArrayList<>();
        List<String> memHhFields = new ArrayList<>();
        Root<HouseholdMember> memRoot = mock(Root.class);
        Join<HouseholdMember, Household> hhJoin = mock(Join.class);
        CriteriaQuery<?> memQuery = mock(CriteriaQuery.class);
        CriteriaBuilder memCb = mock(CriteriaBuilder.class);
        when(memRoot.join("household", JoinType.LEFT)).thenReturn((Join) hhJoin);
        when(memRoot.get(anyString())).thenAnswer(inv -> {
            memFields.add(inv.getArgument(0));
            return mock(Path.class);
        });
        when(hhJoin.get(anyString())).thenAnswer(inv -> {
            memHhFields.add(inv.getArgument(0));
            return mock(Path.class);
        });
        when(memCb.coalesce(any(Expression.class), anyString())).thenReturn(mock(Expression.class));
        when(memCb.lower(any(Expression.class))).thenReturn(mock(Expression.class));
        when(memCb.like(any(Expression.class), anyString())).thenReturn(mock(Predicate.class));
        when(memCb.or(any(Predicate.class), any(Predicate.class))).thenReturn(mock(Predicate.class));
        when(memCb.and(any(Predicate[].class))).thenReturn(mock(Predicate.class));

        HouseholdMemberSpecifications.withFilters("ဦးအောင်မင်း", null, null, null, null,
                        null, null, null, null, null, null, null, null, null, null)
                .toPredicate(memRoot, memQuery, memCb);
        assertThat(memFields).containsExactly("nrcNumber");
        assertThat(memHhFields).containsExactly("serialNumber");

        List<String> histFields = new ArrayList<>();
        Root<VerificationHistory> histRoot = mock(Root.class);
        CriteriaQuery<?> histQuery = mock(CriteriaQuery.class);
        CriteriaBuilder histCb = mock(CriteriaBuilder.class);
        when(histRoot.get(anyString())).thenAnswer(inv -> {
            histFields.add(inv.getArgument(0));
            return mock(Path.class);
        });
        when(histCb.coalesce(any(Expression.class), anyString())).thenReturn(mock(Expression.class));
        when(histCb.lower(any(Expression.class))).thenReturn(mock(Expression.class));
        when(histCb.like(any(Expression.class), anyString())).thenReturn(mock(Predicate.class));
        when(histCb.or(any(Predicate.class), any(Predicate.class), any(Predicate.class)))
                .thenReturn(mock(Predicate.class));
        when(histCb.and(any(Predicate[].class))).thenReturn(mock(Predicate.class));

        VerificationHistorySpecifications.withFilters(null, "Aung", null, null)
                .toPredicate(histRoot, histQuery, histCb);
        assertThat(histFields).containsExactlyInAnyOrder("householdSerial", "targetRef", "nrcMasked");
        assertThat(histFields).doesNotContain("subjectSummary");
        verify(histRoot, never()).get("subjectSummary");
    }
}
