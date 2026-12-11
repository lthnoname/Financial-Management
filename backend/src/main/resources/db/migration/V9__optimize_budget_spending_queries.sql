-- Optimize Budget spending aggregation queries (Sprint 4 - TV6 Khoa).
-- 1. Covering partial index for single-budget and multi-month LATERAL spending lookups
--    (enables Index-Only Scans for SUM(amount) without heap fetches).
CREATE INDEX idx_transactions_budget_spending_cover
    ON transactions (user_id, category_id, transaction_date)
    INCLUDE (amount)
    WHERE is_deleted = FALSE;

-- 2. Covering partial index for single-month batch aggregation (GET /api/v1/budgets?month=YYYY-MM):
--    scans one month's active transactions for a user once and groups by category_id.
CREATE INDEX idx_transactions_monthly_spending_cover
    ON transactions (user_id, transaction_date, category_id)
    INCLUDE (amount)
    WHERE is_deleted = FALSE;

-- 3. Covering index for listing a user's budgets by month or ordered by newest month first
--    (uq_budget_user_category_month has category_id before start_date, so month filters cannot seek start_date).
CREATE INDEX idx_budgets_user_start_date
    ON budgets (user_id, start_date DESC, category_id)
    INCLUDE (amount, end_date);
