package com.myanpass.service;

import com.myanpass.domain.AuditLog;
import com.myanpass.repository.AuditLogRepository;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class AuditService {

    private static final String DEFAULT_ACTOR = "station-operator";

    private final AuditLogRepository auditLogRepository;

    public AuditService(AuditLogRepository auditLogRepository) {
        this.auditLogRepository = auditLogRepository;
    }

    @Transactional
    public void record(String actor, String action, String targetRef) {
        String safeActor = (actor != null && !actor.isBlank()) ? truncate(actor.trim(), 128) : DEFAULT_ACTOR;
        String safeAction = truncate(action, 64);
        String safeTarget = targetRef == null ? null : truncate(targetRef, 255);
        auditLogRepository.save(new AuditLog(safeActor, safeAction, safeTarget));
    }

    private String truncate(String value, int maxLen) {
        return value.length() <= maxLen ? value : value.substring(0, maxLen);
    }
}
