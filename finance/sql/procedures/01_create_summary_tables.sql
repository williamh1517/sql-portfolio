-- Output table: one row per issue month, rebuilt by sp_refresh_monthly_summary().
CREATE TABLE IF NOT EXISTS monthly_portfolio_summary (
    month             DATE          PRIMARY KEY,
    loans             INT           NOT NULL,
    volume            NUMERIC(16,2) NOT NULL,
    avg_int_rate_pct  NUMERIC(6,2),
    completed_loans   INT           NOT NULL,
    default_rate_pct  NUMERIC(6,2),            -- NULL when a month has no completed loans
    refreshed_at      TIMESTAMPTZ   NOT NULL DEFAULT now()
);

-- Job log: one row per procedure run, success or failure.
CREATE TABLE IF NOT EXISTS procedure_log (
    run_id          BIGINT      GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    procedure_name  TEXT        NOT NULL,
    started_at      TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    finished_at     TIMESTAMPTZ,
    status          TEXT        NOT NULL CHECK (status IN ('running', 'success', 'failed')),
    rows_written    INT,
    error_message   TEXT
);