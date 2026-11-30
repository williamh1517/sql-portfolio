-- Trigger function: records one loan_status change.
CREATE OR REPLACE FUNCTION fn_log_loan_status_change()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    -- insert one row into loan_status_audit with the loan's id, its old status and its new status
    --       (changed_at and changed_by fill themselves in from their DEFAULTs)
    INSERT INTO loan_status_audit (loan_id, old_status, new_status) VALUES (NEW.id, OLD.loan_status, NEW.loan_status);
    RETURN NEW;
END;
$$;

-- The trigger: after any UPDATE of loan_status on loans, once per changed row,
-- and only when the status actually changed.
CREATE OR REPLACE TRIGGER trg_loans_status_audit
AFTER UPDATE OF loan_status ON loans
FOR EACH ROW
WHEN (OLD.loan_status IS DISTINCT FROM NEW.loan_status)
EXECUTE FUNCTION fn_log_loan_status_change();