package com.myanpass.controller;

import com.myanpass.dto.NlQueryRequestDto;
import com.myanpass.dto.NlQueryResponseDto;
import com.myanpass.service.NaturalLanguageQueryService;
import jakarta.validation.Valid;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/query")
public class NaturalLanguageQueryController {

    private final NaturalLanguageQueryService nlQueryService;

    public NaturalLanguageQueryController(NaturalLanguageQueryService nlQueryService) {
        this.nlQueryService = nlQueryService;
    }

    @PostMapping("/nl")
    public NlQueryResponseDto queryNaturalLanguage(
            @Valid @RequestBody NlQueryRequestDto request,
            @RequestHeader(value = "X-Actor-Id", required = false) String actor
    ) {
        return nlQueryService.executeNaturalLanguageQuery(request.prompt(), actor);
    }
}
