-- One row per loan_status change on loans, written by trg_loans_status_audit.
-- No foreign key to loans on purpose: the audit trail must outlive the loan rows
-- (and the loader drops and recreates loans).
CREATE TABLE IF NOT EXISTS loan_status_audit (
    audit_id    BIGINT       GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    loan_id     BIGINT       NOT NULL,
    old_status  VARCHAR(32),
    new_status  VARCHAR(32),
    changed_at  TIMESTAMPTZ  NOT NULL DEFAULT clock_timestamp(),
    changed_by  TEXT         NOT NULL DEFAULT current_user
);
CREATE INDEX IF NOT EXISTS idx_loan_status_audit_loan_id ON loan_status_audit (loan_id);