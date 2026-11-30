-- Monthly payment for a fixed-rate amortizing loan.
-- p_annual_rate_pct is a percent (13.99 = 13.99%), matching loans.int_rate_pct.
CREATE OR REPLACE FUNCTION fn_monthly_payment(
    p_amount          NUMERIC,
    p_annual_rate_pct NUMERIC,
    p_term_months     INT
)
RETURNS NUMERIC
LANGUAGE sql
IMMUTABLE
AS $$
    SELECT ROUND(
        -- TODO: the formula above. Hint: a CASE for a 0% rate (the formula divides by zero),
        --       where the payment is simply amount / months.
        CASE WHEN p_annual_rate_pct = 0 THEN p_amount / p_term_months
        ELSE p_amount * p_annual_rate_pct/1200 / (1 - POWER((1+p_annual_rate_pct/1200), - p_term_months))
        END
    , 2)
$$;
