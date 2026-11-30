-- Test 1: normal run
CALL sp_refresh_monthly_summary();

-- 1a. The log: one row, status 'success'
SELECT run_id, status, rows_written, finished_at - started_at AS duration, error_message
FROM procedure_log ORDER BY run_id;

-- 1b. The summary should reconcile with the loans table
SELECT COUNT(*) AS months, MIN(month), MAX(month), SUM(loans) AS total_loans, SUM(volume) AS total_volume
FROM monthly_portfolio_summary;
-- expect: 139 months (Jun 2007–Dec 2018), total_loans = 2,260,668,
--         total_volume = SELECT SUM(loan_amnt) FROM loans

-- 1c. Spot-check one month against your step 2 output
SELECT * FROM monthly_portfolio_summary WHERE month = DATE '2012-01-01';
-- expect: loans 2,602, volume 34,220,475.00 (same as query 02's January 2012 row)

-- 2a. Before: remember this timestamp
SELECT MAX(refreshed_at) FROM monthly_portfolio_summary;

-- 2b. Simulated failure
CALL sp_refresh_monthly_summary(p_simulate_failure => true);

-- 2c. The log: a second row, status 'failed', with the error message
SELECT run_id, status, rows_written, error_message FROM procedure_log ORDER BY run_id;

-- 2d. The summary: still 139 rows, and refreshed_at UNCHANGED from 2a
SELECT COUNT(*) AS months, MAX(refreshed_at) FROM monthly_portfolio_summary;