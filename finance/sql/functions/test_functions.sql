SELECT COUNT(*) AS loans,
       ROUND(AVG(ABS(fn_monthly_payment(funded_amnt, int_rate_pct, term_months) - installment)), 4) AS avg_abs_diff,
       COUNT(*) FILTER (WHERE ABS(fn_monthly_payment(funded_amnt, int_rate_pct, term_months) - installment) > 1) AS off_by_over_1
FROM loans;