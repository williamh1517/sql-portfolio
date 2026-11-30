-- Rebuilds monthly_portfolio_summary from loans and logs every run in procedure_log.
-- On failure the summary keeps its previous contents and the log records the error.
-- p_simulate_failure => true forces an error after the insert (for testing the rollback).
CREATE OR REPLACE PROCEDURE sp_refresh_monthly_summary(p_simulate_failure BOOLEAN DEFAULT false)
LANGUAGE plpgsql
AS $$
DECLARE
    v_run_id BIGINT;
    v_rows   INT;
BEGIN
    -- Phase 1: log the start and commit, so this row survives a failure
    INSERT INTO procedure_log (procedure_name, status)
    VALUES ('sp_refresh_monthly_summary', 'running')
    RETURNING run_id INTO v_run_id;
    COMMIT;

    -- Phase 2: the refresh, protected by an exception handler
    BEGIN
        DELETE FROM monthly_portfolio_summary;

        INSERT INTO monthly_portfolio_summary
               (month, loans, volume, avg_int_rate_pct, completed_loans, default_rate_pct)
        SELECT issue_d,
               COUNT(*) AS loans,
               SUM(loan_amnt) AS volume,
               ROUND(AVG(int_rate_pct),2) AS avg_int_rate_pct,
               COUNT(*) FILTER (WHERE loan_status IN ('Charged Off','Default','Fully Paid'))AS completed_loans,
               ROUND(100.0 * COUNT(*) FILTER (WHERE loan_status IN ('Charged Off','Default'))/NULLIF(COUNT(*) FILTER (WHERE loan_status IN ('Charged Off','Default','Fully Paid')),0),2) AS default_rate_pct

        FROM loans
        GROUP BY issue_d;

        GET DIAGNOSTICS v_rows = ROW_COUNT;      -- how many rows the INSERT wrote

        IF p_simulate_failure THEN
            RAISE EXCEPTION 'Simulated failure after writing % rows', v_rows;
        END IF;

        -- if v_rows = 0, raise an exception: an empty summary means something is wrong
        IF v_rows = 0 THEN
            RAISE EXCEPTION 'Summary refresh wrote % rows; expect at least 1', v_rows;
        END IF;

        UPDATE procedure_log
           SET status = 'success', finished_at = clock_timestamp(), rows_written = v_rows
         WHERE run_id = v_run_id;

    EXCEPTION WHEN OTHERS THEN                  -- any error inside this block lands here
        UPDATE procedure_log
           SET status = 'failed', finished_at = clock_timestamp(), error_message = SQLERRM
         WHERE run_id = v_run_id;
        RAISE WARNING 'sp_refresh_monthly_summary failed: %', SQLERRM;
    END;

    -- Phase 3: save the outcome
    COMMIT;
END;
$$;