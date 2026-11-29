package com.example.backend.auth;

import jakarta.persistence.LockModeType;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;

import java.time.LocalDateTime;
import java.util.Optional;

public interface OtpTokenRepository extends JpaRepository<OtpToken, Integer> {

    Optional<OtpToken> findTopByUserIdentifierAndPurposeAndUsedFalseOrderByCreatedAtDesc(
            String identifier,
            OtpToken.Purpose purpose
    );

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    Optional<OtpToken> findTopByUserIdentifierAndPurposeOrderByCreatedAtDescIdDesc(
            String identifier,
            OtpToken.Purpose purpose
    );

    boolean existsByUserIdentifierAndPurposeAndCreatedAtAfter(
            String identifier,
            OtpToken.Purpose purpose,
            LocalDateTime createdAt
    );
}
