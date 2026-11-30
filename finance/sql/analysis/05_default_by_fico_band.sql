-- Business question: Does credit score predict default, and how heavy is the payment burden in each band?
-- Scope: matured 36-month loans issued before 2016 (same as queries 01 and 04).
-- Uses fn_fico_band() and fn_monthly_payment() from finance/sql/functions/.
WITH completed AS (
    SELECT fn_fico_band(fico_range_low)  AS fico_band,
           fico_range_low,
           int_rate_pct,
           fn_monthly_payment(funded_amnt, int_rate_pct, term_months)
               / NULLIF(annual_inc / 12, 0)  AS payment_to_income,   -- share of monthly income
           (loan_status IN ('Charged Off', 'Default'))::int AS is_default
    FROM loans
    WHERE loan_status IN ('Fully Paid', 'Charged Off', 'Default')
      AND term_months = 36
      AND issue_d < DATE '2016-01-01'
)
SELECT fico_band,
       COUNT(*)                        AS loans,
       ROUND(100 * AVG(is_default), 2) AS default_rate_pct,
       ROUND(AVG(int_rate_pct), 2)     AS avg_int_rate_pct,
       -- the MEDIAN payment-to-income, as a percent → median_pti_pct
       ROUND(100*percentile_cont(0.5) WITHIN GROUP (ORDER BY payment_to_income)::numeric,2) AS median_pti_pct
FROM completed
GROUP BY fico_band
ORDER BY MIN(fico_range_low) -- lowest score band first
;