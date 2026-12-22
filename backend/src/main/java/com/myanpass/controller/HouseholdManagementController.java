package com.myanpass.controller;

import com.myanpass.domain.HouseholdRecordStatus;
import com.myanpass.dto.HouseholdSummaryDto;
import com.myanpass.dto.PageResponseDto;
import com.myanpass.service.Form66ExcelExportService;
import com.myanpass.service.HouseholdManagementService;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.net.URLEncoder;
import java.nio.charset.StandardCharsets;
import java.time.LocalDate;

/**
 * Strictly read-only household search, records query, and Form 66/6 Excel export API.
 */
@RestController
@RequestMapping("/api/v1/households")
public class HouseholdManagementController {

    private static final MediaType XLSX_MEDIA_TYPE = MediaType.parseMediaType(
            "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"
    );

    private final HouseholdManagementService householdService;
    private final Form66ExcelExportService excelExportService;

    public HouseholdManagementController(
            HouseholdManagementService householdService,
            Form66ExcelExportService excelExportService
    ) {
        this.householdService = householdService;
        this.excelExportService = excelExportService;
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

    @GetMapping("/{id}/export/excel")
    public ResponseEntity<byte[]> exportHouseholdExcel(
            @PathVariable Long id,
            @RequestHeader(value = "X-Actor-Id", required = false) String actor
    ) {
        Form66ExcelExportService.ExcelExportPayload payload = excelExportService.exportHousehold(id, actor);
        String rawSerial = (payload.serialNumber() != null && !payload.serialNumber().isBlank())
                ? payload.serialNumber().trim().replaceAll("[\\\\/:*?\"<>|\\s]+", "_")
                : "HH_" + id;
        String utf8FileName = "Form66_6_" + rawSerial + ".xlsx";
        String asciiSlug = rawSerial.replaceAll("[^A-Za-z0-9_-]+", "")
                .replaceAll("^[-_]+|[-_]+$", "");
        String asciiFileName = asciiSlug.isBlank()
                ? "Form66_6_HH_" + id + ".xlsx"
                : "Form66_6_" + asciiSlug + ".xlsx";
        String encodedUtf8 = URLEncoder.encode(utf8FileName, StandardCharsets.UTF_8).replace("+", "%20");
        String contentDisposition = "attachment; filename=\"" + asciiFileName
                + "\"; filename*=UTF-8''" + encodedUtf8;

        return ResponseEntity.ok()
                .contentType(XLSX_MEDIA_TYPE)
                .header(HttpHeaders.CONTENT_DISPOSITION, contentDisposition)
                .header(HttpHeaders.CACHE_CONTROL, "no-store")
                .body(payload.bytes());
    }
}
