SELECT id, loan_status FROM loans WHERE loan_status = 'Current' ORDER BY id LIMIT 1;

UPDATE loans SET loan_status = 'Late (16-30 days)' WHERE id = 66128;
SELECT * FROM loan_status_audit ORDER BY audit_id;
-- expect 1 row: <ID>, Current → Late (16-30 days), a timestamp, and changed_by = william

UPDATE loans SET loan_status = 'Late (16-30 days)' WHERE id = 66128;
SELECT COUNT(*) FROM loan_status_audit;
-- expect still 1: the WHEN (… IS DISTINCT FROM …) condition skipped it

UPDATE loans SET loan_status = 'Current' WHERE id = 66128;
SELECT * FROM loan_status_audit ORDER BY audit_id;
-- expect 2 rows: Current → Late, then Late → Current. The loan is back to its original status.

SELECT id FROM loans WHERE loan_status = 'Current' ORDER BY id LIMIT 3 OFFSET 1;   -- note the 3 ids
UPDATE loans SET loan_status = 'In Grace Period' WHERE id IN (288279, 302598, 352554);
SELECT COUNT(*) FROM loan_status_audit;    -- expect 5 (2 + 3)
UPDATE loans SET loan_status = 'Current'   WHERE id IN (288279, 302598, 352554);
SELECT COUNT(*) FROM loan_status_audit;    -- expect 8

SELECT COUNT(*) FROM loans WHERE loan_status = 'Current';   -- same as before your tests

SELECT * FROM loan_status_audit ORDER BY audit_id;