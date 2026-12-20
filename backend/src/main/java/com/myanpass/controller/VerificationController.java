package com.myanpass.controller;

import com.myanpass.domain.Severity;
import com.myanpass.dto.CrossCheckRequestDto;
import com.myanpass.dto.CrossCheckResponseDto;
import com.myanpass.dto.PageResponseDto;
import com.myanpass.dto.VerificationHistoryDetailDto;
import com.myanpass.dto.VerificationHistorySummaryDto;
import com.myanpass.service.VerificationService;
import jakarta.validation.Valid;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.time.LocalDate;

@RestController
@RequestMapping("/api/v1/verify")
public class VerificationController {

    private final VerificationService verificationService;

    public VerificationController(VerificationService verificationService) {
        this.verificationService = verificationService;
    }

    @PostMapping("/cross-check")
    public CrossCheckResponseDto crossCheck(
            @Valid @RequestBody CrossCheckRequestDto request,
            @RequestHeader(value = "X-Actor-Id", required = false) String actor
    ) {
        return verificationService.runCrossCheck(request, actor);
    }

    @GetMapping("/history")
    public PageResponseDto<VerificationHistorySummaryDto> listHistory(
            @RequestParam(required = false) Severity severity,
            @RequestParam(name = "q", required = false) String query,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate fromDate,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate toDate,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size
    ) {
        return verificationService.listHistory(severity, query, fromDate, toDate, page, size);
    }

    @GetMapping("/history/{id}")
    public VerificationHistoryDetailDto getHistoryDetail(@PathVariable Long id) {
        return verificationService.getHistoryDetail(id);
    }
}
