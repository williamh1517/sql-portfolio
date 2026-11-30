-- Business question: Which loan purposes carry the most default risk, and are they priced for it?
-- Scope: matured 36-month loans issued before 2016 (same as query 01); purposes with >= 1,000 loans.
WITH completed AS (
    SELECT purpose,
           int_rate_pct,
           (loan_status IN ('Charged Off', 'Default'))::int AS is_default
    FROM loans
    WHERE loan_status IN ('Fully Paid', 'Charged Off', 'Default')
      AND term_months = 36
      AND issue_d < DATE '2016-01-01'
),
by_purpose AS (
    SELECT purpose,
           COUNT(*)          AS loans,
           AVG(is_default)   AS default_rate,
           AVG(int_rate_pct) AS avg_int_rate_pct
    FROM completed
    GROUP BY purpose
    HAVING COUNT(*) >= 1000
)
SELECT purpose, loans,
       ROUND(100 * default_rate, 2)     AS default_rate_pct,
       ROUND(avg_int_rate_pct, 2)       AS avg_int_rate_pct,
       -- rank purposes by default rate, riskiest = 1, ties share a rank, no gaps → risk_rank
       DENSE_RANK() OVER (ORDER BY default_rate DESC) AS risk_rank,
       -- split purposes into 4 risk quartiles, 1 = riskiest                      → risk_quartile
       NTILE(4) OVER (ORDER BY default_rate DESC) AS risk_quartile,
       -- this purpose's default rate minus the overall unweighted rate, in points           → vs_overall_pp
       ROUND(100*(default_rate - AVG(default_rate) OVER()),2) AS vs_overall_uw_pp,
       -- this purpose's default rate minus the overall weighted rate, in points           → vs_overall_pp
       ROUND(100 * (default_rate
             - SUM(default_rate * loans) OVER () / SUM(loans) OVER ()), 2) AS vs_overall_pp
FROM by_purpose
ORDER BY risk_rank;