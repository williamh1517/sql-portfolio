-- FICO score band, using FICO's published ranges.
-- NULL in → NULL out; a score outside 300–850 is an error, not a silent wrong label.
CREATE OR REPLACE FUNCTION fn_fico_band(p_score INT)
RETURNS TEXT
LANGUAGE plpgsql
IMMUTABLE
AS $$
BEGIN
    IF p_score IS NULL THEN
        RETURN NULL;
    END IF;

    IF p_score < 300 OR p_score > 850 THEN
        RAISE EXCEPTION 'FICO score % is outside 300-850', p_score;
    END IF;

    RETURN CASE
        -- five bands: 300–579 'Poor' · 580–669 'Fair' · 670–739 'Good' · 740–799 'Very Good' · 800–850 'Exceptional'
        WHEN p_score BETWEEN 300 AND 579 THEN 'Poor'
        WHEN p_score BETWEEN 580 AND 669 THEN 'Fair'
        WHEN p_score BETWEEN 670 AND 739 THEN 'Good'
        WHEN p_score BETWEEN 740 AND 799 THEN 'Very Good'
        WHEN p_score BETWEEN 800 AND 850 THEN 'Exceptional'
    END;
END;
$$;