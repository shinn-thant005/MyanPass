package com.myanpass.controller;

import com.myanpass.domain.MaritalStatus;
import com.myanpass.domain.MembershipStatus;
import com.myanpass.domain.RecordStatus;
import com.myanpass.dto.CitizenHistoryDto;
import com.myanpass.dto.MemberLookupDto;
import com.myanpass.dto.MemberNodeDto;
import com.myanpass.dto.PageResponseDto;
import com.myanpass.service.CitizenManagementService;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.time.LocalDate;
import java.util.List;

/**
 * Strictly read-only citizen lookup, records query, and historical lineage API.
 * Official e-ID / Form 66/6 data mutations are intentionally disallowed at this layer.
 */
@RestController
@RequestMapping("/api/v1/citizens")
public class CitizenManagementController {

    private final CitizenManagementService citizenService;

    public CitizenManagementController(CitizenManagementService citizenService) {
        this.citizenService = citizenService;
    }

    @GetMapping("/lookup")
    public List<MemberLookupDto> lookup(@RequestParam(name = "q", defaultValue = "") String query) {
        return citizenService.lookup(query);
    }

    @GetMapping("/records")
    public PageResponseDto<MemberNodeDto> listRecords(
            @RequestParam(name = "q", required = false) String query,
            @RequestParam(required = false) String householdSerial,
            @RequestParam(required = false) String region,
            @RequestParam(required = false) String city,
            @RequestParam(required = false) String township,
            @RequestParam(required = false) MaritalStatus maritalStatus,
            @RequestParam(required = false) MembershipStatus membershipStatus,
            @RequestParam(required = false) RecordStatus recordStatus,
            @RequestParam(required = false) Boolean hasNrc,
            @RequestParam(required = false) String sex,
            @RequestParam(required = false) String occupation,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate dobFrom,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate dobTo,
            @RequestParam(required = false) Integer minAge,
            @RequestParam(required = false) Integer maxAge,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size,
            @RequestParam(defaultValue = "fullNameEn") String sortBy,
            @RequestParam(defaultValue = "asc") String sortDir
    ) {
        return citizenService.listCitizenRecords(
                query, householdSerial, region, city, township,
                maritalStatus, membershipStatus, recordStatus,
                hasNrc, sex, occupation, dobFrom, dobTo, minAge, maxAge,
                page, size, sortBy, sortDir
        );
    }

    @GetMapping("/{id}/history")
    public CitizenHistoryDto getHistory(@PathVariable Long id) {
        return citizenService.getHistory(id);
    }
}
