package com.myanpass.repository;

import com.myanpass.domain.VerificationHistory;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.JpaSpecificationExecutor;

public interface VerificationHistoryRepository
        extends JpaRepository<VerificationHistory, Long>, JpaSpecificationExecutor<VerificationHistory> {
}
