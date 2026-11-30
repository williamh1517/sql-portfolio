-- WITH yearly AS (
--     SELECT EXTRACT(YEAR FROM issue_d)::int AS yr,
--            COUNT(*)                         AS loans,
--            SUM(loan_amnt)                   AS volume
--     FROM loans
--     GROUP BY 1
-- )
-- SELECT yr, loans,
--        ROUND(volume / 1e6, 0)                                  AS volume_m,
--        ROUND(100 * (volume / LAG(volume) OVER (ORDER BY yr) - 1), 1) AS yoy_growth_pct
-- FROM yearly
-- ORDER BY yr;

SELECT EXTRACT(YEAR FROM issue_d)::int AS yr,
       COUNT(*) AS loans,
       ROUND(SUM(loan_amnt) / 1e6, 0)  AS volume_m,
       ROUND(100 * (SUM(loan_amnt)
             / LAG(SUM(loan_amnt)) OVER (ORDER BY EXTRACT(YEAR FROM issue_d)::int) - 1), 1) AS yoy_growth_pct
FROM loans
GROUP BY 1
ORDER BY 1;