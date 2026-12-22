package com.myanpass.service;

import com.myanpass.ai.IdentifierNormalizer;
import com.myanpass.domain.HouseholdMember;
import com.myanpass.domain.HouseholdMembershipHistory;
import com.myanpass.domain.MaritalRelationshipHistory;
import com.myanpass.domain.MaritalStatus;
import com.myanpass.domain.MembershipStatus;
import com.myanpass.domain.RecordStatus;
import com.myanpass.domain.ViewMode;
import com.myanpass.dto.CitizenHistoryDto;
import com.myanpass.dto.MemberLookupDto;
import com.myanpass.dto.MemberNodeDto;
import com.myanpass.dto.PageResponseDto;
import com.myanpass.exception.ResourceNotFoundException;
import com.myanpass.mapper.HouseholdGraphMapper;
import com.myanpass.repository.HouseholdMemberRepository;
import com.myanpass.repository.HouseholdMembershipHistoryRepository;
import com.myanpass.repository.MaritalRelationshipHistoryRepository;
import com.myanpass.repository.spec.HouseholdMemberSpecifications;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Pageable;
import org.springframework.data.domain.Sort;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDate;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

/**
 * Read-only service for citizen lookup, filtered records pagination, and historical lineage views.
 */
@Service
public class CitizenManagementService {

    private static final int DEFAULT_PAGE_SIZE = 20;
    private static final int MAX_PAGE_SIZE = 100;
    private static final Map<String, String> SORT_WHITELIST = Map.of(
            "fullNameEn", "fullNameEn",
            "nrcNumber", "nrcNumber",
            "dateOfBirth", "dateOfBirth",
            "occupation", "occupation",
            "currentCity", "currentCity",
            "recordStatus", "recordStatus",
            "createdAt", "createdAt",
            "updatedAt", "updatedAt"
    );

    private final HouseholdMemberRepository memberRepository;
    private final HouseholdMembershipHistoryRepository membershipHistoryRepository;
    private final MaritalRelationshipHistoryRepository maritalHistoryRepository;
    private final HouseholdGraphMapper mapper;

    public CitizenManagementService(
            HouseholdMemberRepository memberRepository,
            HouseholdMembershipHistoryRepository membershipHistoryRepository,
            MaritalRelationshipHistoryRepository maritalHistoryRepository,
            HouseholdGraphMapper mapper
    ) {
        this.memberRepository = memberRepository;
        this.membershipHistoryRepository = membershipHistoryRepository;
        this.maritalHistoryRepository = maritalHistoryRepository;
        this.mapper = mapper;
    }

    @Transactional(readOnly = true)
    public List<MemberLookupDto> lookup(String query) {
        String safeQuery = query == null ? "" : query.trim();
        if (safeQuery.isEmpty()) {
            return List.of();
        }
        if (IdentifierNormalizer.isNrcLike(safeQuery)) {
            safeQuery = IdentifierNormalizer.normalizeNrc(safeQuery);
        } else if (IdentifierNormalizer.isHouseholdSerialLike(safeQuery)) {
            safeQuery = IdentifierNormalizer.normalizeHouseholdSerial(safeQuery);
        }
        return memberRepository.searchLookup(safeQuery, PageRequest.of(0, 20));
    }

    @Transactional(readOnly = true)
    public PageResponseDto<MemberNodeDto> listCitizenRecords(
            String query,
            String householdSerial,
            String region,
            String city,
            String township,
            MaritalStatus maritalStatus,
            MembershipStatus membershipStatus,
            RecordStatus recordStatus,
            Boolean hasNrc,
            String sex,
            String occupation,
            LocalDate dobFrom,
            LocalDate dobTo,
            Integer minAge,
            Integer maxAge,
            int page,
            int size,
            String sortBy,
            String sortDir
    ) {
        String safeSortField = SORT_WHITELIST.getOrDefault(
                sortBy == null ? "" : sortBy.trim(),
                "fullNameEn"
        );
        Sort.Direction direction = "desc".equalsIgnoreCase(sortDir) ? Sort.Direction.DESC : Sort.Direction.ASC;
        int safeSize = size <= 0 ? DEFAULT_PAGE_SIZE : Math.min(size, MAX_PAGE_SIZE);
        Pageable pageable = PageRequest.of(Math.max(0, page), safeSize, Sort.by(direction, safeSortField));

        Page<HouseholdMember> result = memberRepository.findAll(
                HouseholdMemberSpecifications.withFilters(
                        query, householdSerial, region, city, township,
                        maritalStatus, membershipStatus, recordStatus,
                        hasNrc, sex, occupation, dobFrom, dobTo, minAge, maxAge
                ),
                pageable
        );
        List<MemberNodeDto> content = result.getContent().stream()
                .map(m -> mapper.toNodeDto(m, 0, ViewMode.STANDARD))
                .toList();
        return PageResponseDto.from(result, content);
    }

    @Transactional(readOnly = true)
    public CitizenHistoryDto getHistory(Long memberId) {
        requireMember(memberId, "id");

        List<HouseholdMembershipHistory> prevHouseholds = membershipHistoryRepository.findPreviousByMemberId(memberId);
        List<CitizenHistoryDto.PreviousHouseholdItem> prevHhItems = prevHouseholds.stream()
                .map(h -> new CitizenHistoryDto.PreviousHouseholdItem(
                        h.getHousehold().getId(),
                        h.getHousehold().getSerialNumber(),
                        h.getHousehold().getTownship(),
                        h.getHousehold().getStateDivision(),
                        h.getRelationshipToHead(),
                        h.getStartDate(),
                        h.getEndDate(),
                        h.getReason()
                ))
                .toList();

        List<MaritalRelationshipHistory> formerMarriages = maritalHistoryRepository.findFormerByMemberId(memberId);
        List<Long> otherIds = formerMarriages.stream().map(r -> r.otherMemberId(memberId)).distinct().toList();
        Map<Long, HouseholdMember> othersById = new HashMap<>();
        if (!otherIds.isEmpty()) {
            for (HouseholdMember m : memberRepository.findAllByIdInWithHousehold(otherIds)) {
                othersById.put(m.getId(), m);
            }
        }

        List<CitizenHistoryDto.FormerSpouseItem> formerSpouseItems = new ArrayList<>();
        for (MaritalRelationshipHistory rel : formerMarriages) {
            Long otherId = rel.otherMemberId(memberId);
            HouseholdMember other = othersById.get(otherId);
            formerSpouseItems.add(new CitizenHistoryDto.FormerSpouseItem(
                    otherId,
                    other == null ? "Citizen #" + otherId : other.getFullNameEn(),
                    other == null ? null : other.getFullNameMm(),
                    other == null ? null : other.getNrcNumber(),
                    rel.getStatus().name(),
                    rel.getStartDate(),
                    rel.getEndDate(),
                    rel.getNote()
            ));
        }

        return new CitizenHistoryDto(memberId, prevHhItems, formerSpouseItems);
    }

    private HouseholdMember requireMember(Long id, String field) {
        return memberRepository.findByIdWithHousehold(id)
                .orElseThrow(() -> new ResourceNotFoundException("No citizen found for " + field + "=" + id + "."));
    }
}
