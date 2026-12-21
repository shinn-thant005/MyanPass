package com.myanpass.service;

import com.myanpass.domain.Household;
import com.myanpass.domain.HouseholdMember;
import com.myanpass.domain.HouseholdMembershipHistory;
import com.myanpass.domain.HouseholdRecordStatus;
import com.myanpass.domain.MembershipStatus;
import com.myanpass.domain.ViewMode;
import com.myanpass.dto.CreateHouseholdRequestDto;
import com.myanpass.dto.HouseholdCreatedResponseDto;
import com.myanpass.dto.HouseholdHeaderDto;
import com.myanpass.dto.HouseholdSummaryDto;
import com.myanpass.dto.MemberNodeDto;
import com.myanpass.dto.PageResponseDto;
import com.myanpass.dto.UpdateHouseholdRequestDto;
import com.myanpass.exception.InvalidQueryException;
import com.myanpass.exception.ResourceNotFoundException;
import com.myanpass.mapper.HouseholdGraphMapper;
import com.myanpass.repository.HouseholdMemberRepository;
import com.myanpass.repository.HouseholdMembershipHistoryRepository;
import com.myanpass.repository.HouseholdRepository;
import com.myanpass.repository.spec.HouseholdSpecifications;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Pageable;
import org.springframework.data.domain.Sort;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDate;

import java.util.ArrayList;
import java.util.HashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;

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
    private final HouseholdMembershipHistoryRepository membershipHistoryRepository;
    private final HouseholdGraphMapper mapper;
    private final AuditService auditService;

    public HouseholdManagementService(
            HouseholdRepository householdRepository,
            HouseholdMemberRepository memberRepository,
            HouseholdMembershipHistoryRepository membershipHistoryRepository,
            HouseholdGraphMapper mapper,
            AuditService auditService
    ) {
        this.householdRepository = householdRepository;
        this.memberRepository = memberRepository;
        this.membershipHistoryRepository = membershipHistoryRepository;
        this.mapper = mapper;
        this.auditService = auditService;
    }

    @Transactional
    public HouseholdCreatedResponseDto createHousehold(CreateHouseholdRequestDto req, String actor) {
        String serial = clean(req.serialNumber());
        if (serial != null && householdRepository.existsBySerialNumberIgnoreCase(serial)) {
            throw new InvalidQueryException("Household serialNumber '" + serial + "' already exists.");
        }

        Household household = new Household();
        household.updateHeader(
                serial,
                clean(req.thaKaSaBlock()),
                clean(req.laWaSheetNo()),
                req.dateOfEntry(),
                clean(req.houseNo()),
                clean(req.floorNo()),
                clean(req.roomNo()),
                clean(req.buildingNo()),
                clean(req.street()),
                clean(req.ward()),
                clean(req.villageTract()),
                clean(req.village()),
                clean(req.town()),
                clean(req.township()),
                clean(req.policeStation()),
                clean(req.stateDivision()),
                req.totalMaleReported(),
                req.totalFemaleReported(),
                req.lastInspectedDate()
        );

        Household saved = householdRepository.save(household);

        List<MemberNodeDto> attachedMembers = new ArrayList<>();
        if (req.existingMemberIds() != null && !req.existingMemberIds().isEmpty()) {
            Set<Long> uniqueIds = new LinkedHashSet<>(req.existingMemberIds());
            int srNo = 0;
            String city = firstNonBlank(saved.getTown(), saved.getTownship());
            for (Long memberId : uniqueIds) {
                if (memberId == null) {
                    continue;
                }
                HouseholdMember member = memberRepository.findByIdWithHousehold(memberId)
                        .orElseThrow(() -> new ResourceNotFoundException("No citizen found with id " + memberId + "."));
                srNo++;
                String rel = (member.getRelationshipToHead() == null
                        || member.getRelationshipToHead().isBlank()
                        || "Unassigned".equalsIgnoreCase(member.getRelationshipToHead()))
                        ? (srNo == 1 ? "Head" : "Member")
                        : member.getRelationshipToHead();
                LocalDate today = LocalDate.now();
                membershipHistoryRepository.findByMemberIdAndStatus(member.getId(), MembershipStatus.CURRENT)
                        .ifPresent(current -> {
                            current.markPrevious(today, "Moved to " + (saved.getSerialNumber() == null ? "new household" : saved.getSerialNumber()));
                            membershipHistoryRepository.saveAndFlush(current);
                        });
                membershipHistoryRepository.save(new HouseholdMembershipHistory(
                        member.getId(),
                        saved,
                        rel,
                        MembershipStatus.CURRENT,
                        today,
                        "Assigned during household creation"
                ));

                member.assignHousehold(saved, srNo, rel);
                if (city != null) {
                    member.setCurrentCity(city);
                }
                HouseholdMember updated = memberRepository.save(member);
                attachedMembers.add(mapper.toNodeDto(updated, 0, ViewMode.STANDARD));
                auditService.record(actor, "MOVE_HOUSEHOLD",
                        "citizenId=" + updated.getId() + ",toHh=" + saved.getId());
            }
        }

        auditService.record(actor, "CREATE_HOUSEHOLD",
                "householdId=" + saved.getId() + ",serial=" + (saved.getSerialNumber() == null ? "none" : saved.getSerialNumber()));

        return new HouseholdCreatedResponseDto(mapper.toHeaderDto(saved), attachedMembers);
    }

    @Transactional
    public HouseholdHeaderDto updateHousehold(Long householdId, UpdateHouseholdRequestDto req, String actor) {
        Household household = householdRepository.findById(householdId)
                .orElseThrow(() -> new ResourceNotFoundException("No household found with id " + householdId + "."));

        String serial = clean(req.serialNumber());
        if (serial != null && householdRepository.existsBySerialNumberIgnoreCaseAndIdNot(serial, householdId)) {
            throw new InvalidQueryException("Household serialNumber '" + serial + "' is already used by another household.");
        }

        household.updateHeader(
                serial,
                clean(req.thaKaSaBlock()),
                clean(req.laWaSheetNo()),
                req.dateOfEntry(),
                clean(req.houseNo()),
                clean(req.floorNo()),
                clean(req.roomNo()),
                clean(req.buildingNo()),
                clean(req.street()),
                clean(req.ward()),
                clean(req.villageTract()),
                clean(req.village()),
                clean(req.town()),
                clean(req.township()),
                clean(req.policeStation()),
                clean(req.stateDivision()),
                req.totalMaleReported(),
                req.totalFemaleReported(),
                req.lastInspectedDate()
        );

        Household saved = householdRepository.save(household);
        auditService.record(actor, "UPDATE_HOUSEHOLD",
                "householdId=" + saved.getId() + ",serial=" + (saved.getSerialNumber() == null ? "none" : saved.getSerialNumber()));

        return mapper.toHeaderDto(saved);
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

    private String clean(String value) {
        return (value != null && !value.isBlank()) ? value.trim() : null;
    }

    private String firstNonBlank(String a, String b) {
        if (a != null && !a.isBlank()) {
            return a.trim();
        }
        if (b != null && !b.isBlank()) {
            return b.trim();
        }
        return null;
    }
}
