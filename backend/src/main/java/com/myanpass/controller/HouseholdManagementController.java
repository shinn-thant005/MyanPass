package com.myanpass.controller;

import com.myanpass.domain.HouseholdRecordStatus;
import com.myanpass.dto.CreateHouseholdRequestDto;
import com.myanpass.dto.HouseholdCreatedResponseDto;
import com.myanpass.dto.HouseholdHeaderDto;
import com.myanpass.dto.HouseholdSummaryDto;
import com.myanpass.dto.PageResponseDto;
import com.myanpass.dto.UpdateHouseholdRequestDto;
import com.myanpass.service.HouseholdManagementService;
import jakarta.validation.Valid;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

import java.time.LocalDate;

@RestController
@RequestMapping("/api/v1/households")
public class HouseholdManagementController {

    private final HouseholdManagementService householdService;

    public HouseholdManagementController(HouseholdManagementService householdService) {
        this.householdService = householdService;
    }

    @GetMapping("/search")
    public PageResponseDto<HouseholdSummaryDto> searchHouseholds(
            @RequestParam(name = "q", defaultValue = "") String query,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size
    ) {
        return householdService.searchHouseholds(query, page, size);
    }

    @GetMapping("/records")
    public PageResponseDto<HouseholdSummaryDto> listRecords(
            @RequestParam(name = "q", required = false) String query,
            @RequestParam(required = false) String region,
            @RequestParam(required = false) String city,
            @RequestParam(required = false) String township,
            @RequestParam(required = false) HouseholdRecordStatus recordStatus,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate createdFrom,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate createdTo,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate updatedFrom,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate updatedTo,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size,
            @RequestParam(defaultValue = "serialNumber") String sortBy,
            @RequestParam(defaultValue = "asc") String sortDir
    ) {
        return householdService.listHouseholdRecords(
                query, region, city, township, recordStatus,
                createdFrom, createdTo, updatedFrom, updatedTo,
                page, size, sortBy, sortDir
        );
    }

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    public HouseholdCreatedResponseDto createHousehold(
            @Valid @RequestBody CreateHouseholdRequestDto request,
            @RequestHeader(value = "X-Actor-Id", required = false) String actor
    ) {
        return householdService.createHousehold(request, actor);
    }

    @PutMapping("/{id}")
    public HouseholdHeaderDto updateHousehold(
            @PathVariable Long id,
            @Valid @RequestBody UpdateHouseholdRequestDto request,
            @RequestHeader(value = "X-Actor-Id", required = false) String actor
    ) {
        return householdService.updateHousehold(id, request, actor);
    }
}
