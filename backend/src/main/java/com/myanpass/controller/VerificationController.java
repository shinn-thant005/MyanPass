package com.myanpass.controller;

import com.myanpass.dto.CrossCheckRequestDto;
import com.myanpass.dto.CrossCheckResponseDto;
import com.myanpass.service.VerificationService;
import jakarta.validation.Valid;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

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
}
