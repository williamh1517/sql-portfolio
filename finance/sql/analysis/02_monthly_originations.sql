-- Business question: How fast did Lending Club's lending grow, and how seasonal was it?
WITH monthly AS (
    SELECT issue_d        AS month,
           COUNT(*)       AS loans,
           SUM(loan_amnt) AS volume
    FROM loans
    GROUP BY issue_d
)
SELECT month, loans, volume,
       -- running total of volume since the first month        → cumulative_volume
       SUM(volume) OVER (ORDER BY month) AS cumulative_volume,
       -- 12-month moving average of volume (this + 11 before) → volume_12m_avg
       ROUND(AVG(volume) OVER (ORDER BY month ROWS BETWEEN 11 PRECEDING AND CURRENT ROW),0) AS volume_12m_avg,
       ROUND(AVG(volume) OVER (ORDER BY month ROWS BETWEEN 11 PRECEDING AND CURRENT ROW) / 1e6, 1) AS volume_12m_avg_m,
       -- year-to-date volume that restarts every January      → ytd_volume
       SUM(volume) OVER (PARTITION BY EXTRACT(YEAR FROM month) ORDER BY month) AS ytd_volume
FROM monthly
ORDER BY month;