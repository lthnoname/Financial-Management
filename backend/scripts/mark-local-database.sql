-- Mark this database only when the local Docker Compose volume is initialized.
-- The demo seed script requires this server-side setting before it changes data.
DO $$
BEGIN
    EXECUTE format(
        'ALTER DATABASE %I SET pocketbudget.environment = %L',
        current_database(),
        'local'
    );
END;
$$;
