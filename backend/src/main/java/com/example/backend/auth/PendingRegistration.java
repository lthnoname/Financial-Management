package com.example.backend.auth;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.PrePersist;
import jakarta.persistence.Table;

import java.time.LocalDateTime;

@Entity
@Table(name = "pending_registrations")
public class PendingRegistration {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Integer id;

    @Column(nullable = false, unique = true, length = 100)
    private String identifier;

    @Column(nullable = false, length = 255)
    private String password;

    @Column(name = "full_name", nullable = false, length = 100)
    private String fullName;

    @Column(nullable = false, length = 254)
    private String email;

    @Column(name = "otp_hash", nullable = false, length = 100)
    private String otpHash;

    @Column(name = "attempt_count", nullable = false)
    private int attemptCount;

    @Column(name = "otp_sent_at", nullable = false)
    private LocalDateTime otpSentAt;

    @Column(name = "expires_at", nullable = false)
    private LocalDateTime expiresAt;

    @Column(name = "created_at", nullable = false, updatable = false)
    private LocalDateTime createdAt;

    protected PendingRegistration() {
    }

    public PendingRegistration(
            String identifier,
            String password,
            String fullName,
            String email,
            String otpHash,
            LocalDateTime otpSentAt,
            LocalDateTime expiresAt
    ) {
        this.identifier = identifier;
        this.password = password;
        this.fullName = fullName;
        this.email = email;
        this.otpHash = otpHash;
        this.otpSentAt = otpSentAt;
        this.expiresAt = expiresAt;
    }

    @PrePersist
    void onCreate() {
        createdAt = LocalDateTime.now();
    }

    public void renew(
            String password,
            String fullName,
            String email,
            String otpHash,
            LocalDateTime otpSentAt,
            LocalDateTime expiresAt
    ) {
        this.password = password;
        this.fullName = fullName;
        this.email = email;
        this.otpHash = otpHash;
        this.otpSentAt = otpSentAt;
        this.expiresAt = expiresAt;
        this.attemptCount = 0;
    }

    public void increaseAttempt() {
        attemptCount++;
    }

    public boolean isExpired() {
        return LocalDateTime.now().isAfter(expiresAt);
    }

    public String getIdentifier() {
        return identifier;
    }

    public String getPassword() {
        return password;
    }

    public String getFullName() {
        return fullName;
    }

    public String getEmail() {
        return email;
    }

    public String getOtpHash() {
        return otpHash;
    }

    public int getAttemptCount() {
        return attemptCount;
    }

    public LocalDateTime getOtpSentAt() {
        return otpSentAt;
    }
}
