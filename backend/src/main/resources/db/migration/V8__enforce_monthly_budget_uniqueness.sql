-- Budgets are calendar months, including leap-year February.
-- Preserve existing records: invalid legacy periods or duplicates must be resolved
-- explicitly before applying these constraints, rather than silently losing data.
ALTER TABLE budgets ADD CONSTRAINT chk_budget_calendar_month CHECK (
    EXTRACT(DAY FROM start_date) = 1
    AND end_date = (start_date + INTERVAL '1 month' - INTERVAL '1 day')::date
);

CREATE UNIQUE INDEX uq_budget_user_category_month
    ON budgets (user_id, category_id, start_date);
