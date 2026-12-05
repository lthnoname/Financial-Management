package com.example.backend.auth;

import jakarta.persistence.LockModeType;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.time.LocalDateTime;
import java.util.Optional;

public interface PendingRegistrationRepository
        extends JpaRepository<PendingRegistration, Integer> {

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select pending from PendingRegistration pending where pending.identifier = :identifier")
    Optional<PendingRegistration> findByIdentifierForUpdate(
            @Param("identifier") String identifier
    );

    void deleteAllByExpiresAtBefore(LocalDateTime expiresAt);
}
