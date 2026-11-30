ALTER TABLE transactions
    ADD COLUMN is_deleted BOOLEAN NOT NULL DEFAULT FALSE,
    ADD COLUMN deleted_at TIMESTAMP;

CREATE INDEX idx_transactions_user_date_active
    ON transactions (user_id, transaction_date DESC, id DESC)
    WHERE is_deleted = FALSE;

CREATE INDEX idx_transactions_user_category_date_active
    ON transactions (user_id, category_id, transaction_date DESC, id DESC)
    WHERE is_deleted = FALSE;
