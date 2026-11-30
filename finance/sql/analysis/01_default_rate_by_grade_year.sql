-- Business question: How does default risk differ by grade, and is it changing over time?
WITH completed AS (
    SELECT grade,
           EXTRACT(YEAR FROM issue_d)::int AS issue_year,
           (loan_status IN ('Charged Off', 'Default'))::int AS is_default
    FROM loans
    WHERE loan_status IN ('Fully Paid', 'Charged Off', 'Default')
    AND term_months = 36
    AND issue_d < DATE('2016-01-01')
),
by_grade_year AS (
    SELECT issue_year, grade,
           COUNT(*)        AS loans,
           AVG(is_default) AS default_rate
    FROM completed
    GROUP BY issue_year, grade
)
SELECT issue_year, grade, loans,
       ROUND(100 * default_rate, 2) AS default_rate_pct,
       -- TODO 1: rank the grades within each year, riskiest = 1
    --    RANK() OVER (PARTITION BY issue_year ORDER BY grade DESC) AS risk,
       RANK() OVER (PARTITION BY issue_year ORDER BY default_rate DESC) AS risk,
       loans < 100 AS small_sample,
       -- TODO 2: change in default_rate_pct vs the SAME grade the year before
       ROUND(100*(default_rate - LAG(default_rate) OVER (PARTITION BY grade ORDER BY issue_year)),2) AS pct_change
FROM by_grade_year
-- WINDOW w AS (PARTITION BY grade ORDER BY issue_year)
ORDER BY issue_year, grade;