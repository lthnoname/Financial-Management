CREATE TABLE pending_registrations (
    id SERIAL PRIMARY KEY,
    identifier VARCHAR(100) NOT NULL UNIQUE,
    password VARCHAR(255) NOT NULL,
    full_name VARCHAR(100) NOT NULL,
    email VARCHAR(254) NOT NULL,
    otp_hash VARCHAR(100) NOT NULL,
    attempt_count INTEGER NOT NULL DEFAULT 0,
    otp_sent_at TIMESTAMP NOT NULL,
    expires_at TIMESTAMP NOT NULL,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT chk_pending_registration_attempt_count CHECK (attempt_count >= 0)
);

CREATE INDEX idx_pending_registrations_expires_at
    ON pending_registrations (expires_at);
