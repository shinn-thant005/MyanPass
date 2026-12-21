package com.myanpass.controller;

import com.myanpass.domain.DocumentType;
import com.myanpass.dto.DocumentExtractionResponseDto;
import com.myanpass.service.DocumentExtractionService;
import org.springframework.http.MediaType;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RequestPart;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.multipart.MultipartFile;

@RestController
@RequestMapping("/api/v1/documents")
public class DocumentExtractionController {

    private final DocumentExtractionService extractionService;

    public DocumentExtractionController(DocumentExtractionService extractionService) {
        this.extractionService = extractionService;
    }

    @PostMapping(value = "/extract", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    public DocumentExtractionResponseDto extractDocument(
            @RequestPart("file") MultipartFile file,
            @RequestParam(value = "docType", defaultValue = "AUTO") DocumentType docType,
            @RequestHeader(value = "X-Actor-Id", required = false) String actor
    ) {
        return extractionService.extract(file, docType, actor);
    }
}
