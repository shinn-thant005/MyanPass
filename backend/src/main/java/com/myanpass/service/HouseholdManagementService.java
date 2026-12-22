package com.myanpass.service;

import com.myanpass.domain.Household;
import com.myanpass.domain.HouseholdRecordStatus;
import com.myanpass.dto.HouseholdSummaryDto;
import com.myanpass.dto.PageResponseDto;
import com.myanpass.repository.HouseholdMemberRepository;
import com.myanpass.repository.HouseholdRepository;
import com.myanpass.repository.spec.HouseholdSpecifications;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Pageable;
import org.springframework.data.domain.Sort;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDate;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

/**
 * Read-only service for household search and filtered records pagination.
 */
@Service
public class HouseholdManagementService {

    private static final int DEFAULT_PAGE_SIZE = 20;
    private static final int MAX_PAGE_SIZE = 100;
    private static final Map<String, String> SORT_WHITELIST = Map.of(
            "serialNumber", "serialNumber",
            "township", "township",
            "stateDivision", "stateDivision",
            "town", "town",
            "dateOfEntry", "dateOfEntry",
            "createdAt", "createdAt",
            "updatedAt", "updatedAt"
    );

    private final HouseholdRepository householdRepository;
    private final HouseholdMemberRepository memberRepository;

    public HouseholdManagementService(
            HouseholdRepository householdRepository,
            HouseholdMemberRepository memberRepository
    ) {
        this.householdRepository = householdRepository;
        this.memberRepository = memberRepository;
    }

    @Transactional(readOnly = true)
    public PageResponseDto<HouseholdSummaryDto> searchHouseholds(String query, int page, int size) {
        Pageable pageable = PageRequest.of(
                Math.max(0, page),
                clampSize(size),
                Sort.by(Sort.Direction.ASC, "serialNumber")
        );
        Page<Household> result = householdRepository.findAll(
                HouseholdSpecifications.forPickerSearch(query),
                pageable
        );
        return PageResponseDto.from(result, mapSummariesWithAggregates(result.getContent()));
    }

    @Transactional(readOnly = true)
    public PageResponseDto<HouseholdSummaryDto> listHouseholdRecords(
            String query,
            String region,
            String city,
            String township,
            HouseholdRecordStatus recordStatus,
            LocalDate createdFrom,
            LocalDate createdTo,
            LocalDate updatedFrom,
            LocalDate updatedTo,
            int page,
            int size,
            String sortBy,
            String sortDir
    ) {
        String safeSortField = SORT_WHITELIST.getOrDefault(
                sortBy == null ? "" : sortBy.trim(),
                "serialNumber"
        );
        Sort.Direction direction = "desc".equalsIgnoreCase(sortDir) ? Sort.Direction.DESC : Sort.Direction.ASC;
        Pageable pageable = PageRequest.of(
                Math.max(0, page),
                clampSize(size),
                Sort.by(direction, safeSortField)
        );
        Page<Household> result = householdRepository.findAll(
                HouseholdSpecifications.withFilters(
                        query, region, city, township, recordStatus,
                        createdFrom, createdTo, updatedFrom, updatedTo
                ),
                pageable
        );
        return PageResponseDto.from(result, mapSummariesWithAggregates(result.getContent()));
    }

    private List<HouseholdSummaryDto> mapSummariesWithAggregates(List<Household> households) {
        if (households.isEmpty()) {
            return List.of();
        }
        List<Long> ids = households.stream().map(Household::getId).toList();
        Map<Long, Long> counts = new HashMap<>();
        for (Object[] row : memberRepository.countMembersByHouseholdIds(ids)) {
            counts.put((Long) row[0], (Long) row[1]);
        }
        Map<Long, String> headNames = new HashMap<>();
        for (Object[] row : memberRepository.findHeadNamesByHouseholdIds(ids)) {
            headNames.putIfAbsent((Long) row[0], (String) row[1]);
        }
        return households.stream()
                .map(h -> new HouseholdSummaryDto(
                        h.getId(),
                        h.getSerialNumber(),
                        headNames.get(h.getId()),
                        h.getWard(),
                        h.getTown(),
                        h.getTownship(),
                        h.getStateDivision(),
                        h.getTotalMaleReported(),
                        h.getTotalFemaleReported(),
                        counts.getOrDefault(h.getId(), 0L),
                        h.getRecordStatus(),
                        h.getCreatedAt(),
                        h.getUpdatedAt()
                ))
                .toList();
    }

    private int clampSize(int size) {
        if (size <= 0) {
            return DEFAULT_PAGE_SIZE;
        }
        return Math.min(size, MAX_PAGE_SIZE);
    }
}
