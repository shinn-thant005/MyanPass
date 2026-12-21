package com.myanpass.controller;

import com.myanpass.domain.MaritalStatus;
import com.myanpass.domain.MembershipStatus;
import com.myanpass.domain.RecordStatus;
import com.myanpass.domain.RelationType;
import com.myanpass.dto.AssignHouseholdRequestDto;
import com.myanpass.dto.CitizenHistoryDto;
import com.myanpass.dto.CreateMemberRequestDto;
import com.myanpass.dto.DivorceRequestDto;
import com.myanpass.dto.LinkRelationRequestDto;
import com.myanpass.dto.MemberLookupDto;
import com.myanpass.dto.MemberNodeDto;
import com.myanpass.dto.PageResponseDto;
import com.myanpass.dto.UpdateMemberRequestDto;
import com.myanpass.dto.VitalStatusRequestDto;
import com.myanpass.service.CitizenManagementService;
import jakarta.validation.Valid;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PatchMapping;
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
import java.util.List;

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

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    public MemberNodeDto createMember(
            @Valid @RequestBody CreateMemberRequestDto request,
            @RequestHeader(value = "X-Actor-Id", required = false) String actor
    ) {
        return citizenService.createMember(request, actor);
    }

    @PutMapping("/{id}")
    public MemberNodeDto updateMember(
            @PathVariable Long id,
            @Valid @RequestBody UpdateMemberRequestDto request,
            @RequestHeader(value = "X-Actor-Id", required = false) String actor
    ) {
        return citizenService.updateMember(id, request, actor);
    }

    @PostMapping("/link")
    public MemberNodeDto linkRelation(
            @Valid @RequestBody LinkRelationRequestDto request,
            @RequestHeader(value = "X-Actor-Id", required = false) String actor
    ) {
        return citizenService.linkRelation(request, actor);
    }

    @DeleteMapping("/{id}/link")
    public MemberNodeDto unlinkRelation(
            @PathVariable Long id,
            @RequestParam RelationType relationType,
            @RequestHeader(value = "X-Actor-Id", required = false) String actor
    ) {
        return citizenService.unlinkRelation(id, relationType, actor);
    }

    @PostMapping("/{id}/move-household")
    public MemberNodeDto moveHousehold(
            @PathVariable Long id,
            @Valid @RequestBody AssignHouseholdRequestDto request,
            @RequestHeader(value = "X-Actor-Id", required = false) String actor
    ) {
        return citizenService.moveHousehold(id, request, actor);
    }

    @PostMapping("/{id}/divorce")
    public MemberNodeDto divorce(
            @PathVariable Long id,
            @RequestBody(required = false) @Valid DivorceRequestDto request,
            @RequestHeader(value = "X-Actor-Id", required = false) String actor
    ) {
        return citizenService.divorce(id, request, actor);
    }

    @GetMapping("/{id}/history")
    public CitizenHistoryDto getHistory(@PathVariable Long id) {
        return citizenService.getHistory(id);
    }

    @PatchMapping("/{id}/vital-status")
    public MemberNodeDto updateVitalStatus(
            @PathVariable Long id,
            @Valid @RequestBody VitalStatusRequestDto request,
            @RequestHeader(value = "X-Actor-Id", required = false) String actor
    ) {
        return citizenService.updateVitalStatus(id, request, actor);
    }
}
