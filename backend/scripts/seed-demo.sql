\set ON_ERROR_STOP on

\if :{?seed_demo_confirm}
\else
  \echo 'Refusing to seed: pass -v seed_demo_confirm=LOCAL_ONLY explicitly.'
  \quit 3
\endif

\if :{?seed_demo_db}
\else
  \echo 'Refusing to seed: pass -v seed_demo_db=<expected local database name>.'
  \quit 3
\endif

SELECT (
    :'seed_demo_confirm' = 'LOCAL_ONLY'
    AND current_database() = :'seed_demo_db'
    AND current_setting('pocketbudget.environment', TRUE) = 'local'
) AS seed_allowed \gset
\if :seed_allowed
\else
  \echo 'Refusing to seed: local database marker, confirmation token, or expected database name did not match.'
  \quit 3
\endif

\echo 'Seeding local demo data in database:'
SELECT current_database();

BEGIN;

INSERT INTO users (identifier, password, full_name, verification_required, email)
VALUES (
    'demo@pocketbudget.local',
    '$2a$10$cDedxEM8bMDwB3/rEdEKPuMEqGKWZt6EbZt51U66QNLUFnAYvKypm',
    'PocketBudget Demo',
    FALSE,
    'demo@pocketbudget.local'
)
ON CONFLICT (identifier) DO UPDATE
SET password = EXCLUDED.password,
    full_name = EXCLUDED.full_name,
    verification_required = FALSE,
    email = EXCLUDED.email
RETURNING id AS demo_user_id \gset

-- Reapply the existing idempotent initializer in case the demo account predates the seed script.
SELECT initialize_wallet_for_user(:demo_user_id);

-- The note prefix scopes repeatable cleanup to rows created by this script.
DELETE FROM transactions
WHERE user_id = :demo_user_id
  AND note LIKE 'seed-demo:%';

WITH category_sets AS (
    SELECT
        array_agg(id ORDER BY id) FILTER (WHERE type = 'INCOME') AS income_ids,
        array_agg(id ORDER BY id) FILTER (WHERE type = 'EXPENSE') AS expense_ids
    FROM categories
    WHERE user_id = :demo_user_id
), generated AS (
    SELECT
        seq_no,
        CASE WHEN seq_no % 5 = 0 THEN 'INCOME' ELSE 'EXPENSE' END AS type,
        CURRENT_DATE - ((seq_no - 1) % 365) AS transaction_date,
        ((1000 + ((seq_no * 7919) % 500000))::numeric / 100)::numeric(15, 2) AS amount
    FROM generate_series(1, 10000) AS series(seq_no)
)
INSERT INTO transactions (user_id, category_id, transaction_date, amount, note)
SELECT
    :demo_user_id,
    CASE
        WHEN generated.type = 'INCOME'
            THEN category_sets.income_ids[((generated.seq_no - 1) % cardinality(category_sets.income_ids)) + 1]
        ELSE category_sets.expense_ids[((generated.seq_no - 1) % cardinality(category_sets.expense_ids)) + 1]
    END,
    generated.transaction_date,
    generated.amount,
    'seed-demo:' || generated.seq_no
FROM generated
CROSS JOIN category_sets;

DO $$
DECLARE
    seeded_count INTEGER;
BEGIN
    SELECT COUNT(*) INTO seeded_count
    FROM transactions
    WHERE user_id = (SELECT id FROM users WHERE identifier = 'demo@pocketbudget.local')
      AND note LIKE 'seed-demo:%'
      AND is_deleted = FALSE;

    IF seeded_count <> 10000 THEN
        RAISE EXCEPTION 'Expected 10000 active demo transactions, found %', seeded_count;
    END IF;
END;
$$;

COMMIT;

SELECT 'demo@pocketbudget.local' AS demo_login,
       'PocketBudget-Demo-2026!' AS local_only_password,
       COUNT(*) AS active_seeded_transactions
FROM transactions
WHERE user_id = :demo_user_id
  AND note LIKE 'seed-demo:%'
  AND is_deleted = FALSE;
