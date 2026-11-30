# sql-portfolio

SQL analysis of the Lending Club loan book (2007 – 2018Q4), against Postgres 17 running locally in
Docker. The repo holds the schema, a loader that turns the raw Kaggle export into a clean typed
table, and the analysis queries built on top of it.

## Prerequisites

- Docker (for Postgres 17)
- Python 3.14 with the virtualenv at `.venv` — `pip install -r requirements.txt`

## Setup

**1. Credentials.** Create `.env` in the repo root (it is gitignored — never commit it):

```sh
POSTGRES_USER=your_user
POSTGRES_PASSWORD=your_password
POSTGRES_DB=lendingclub
```

`POSTGRES_HOST` and `POSTGRES_PORT` are optional and default to `localhost:5432`.

**2. Start the database.**

```sh
docker compose up -d
docker compose ps          # wait for "healthy"
```

**3. Get the data.** Download *All Lending Club loan data* from Kaggle
(`wordsforthewise/lending-club`) and put the accepted-loans file at:

```
data/raw/accepted_2007_to_2018Q4.csv.gz
```

`data/` is gitignored — the 392 MB archive stays out of the repo.

## Loading

```sh
.venv/bin/python finance/scripts/load_loans.py              # full load, ~25s
.venv/bin/python finance/scripts/load_loans.py --sample 1000  # quick smoke test
.venv/bin/python finance/scripts/load_loans.py --file path/to/other.csv.gz
```

The loader reads the gzipped CSV in 200k-row chunks, keeps 22 of the 151 columns, cleans each
chunk, and streams it into Postgres with `COPY`. The whole run — `DROP`/`CREATE`
(`finance/sql/01_create_loans.sql`), `COPY`, indexes (`finance/sql/02_index_loans.sql`),
verification — happens in **one transaction**, so it is safe to re-run and a failure anywhere
leaves the previous table untouched and exits non-zero.

It finishes with a load report:

```
==================================================================
LOAD REPORT  public.loans
==================================================================
rows read               2,260,701
rows dropped                   33
  id not numeric               33
  loan_amnt null                0
rows loaded             2,260,668

SELECT COUNT(*)         2,260,668   [PASS]
issue_d range        2007-06-01 .. 2018-12-01

null counts
  emp_length_years          146,907  (6.498%)
  annual_inc                      4  (0.000%)
  dti                         1,711  (0.076%)
  revol_util_pct              1,802  (0.080%)
  last_pymnt_d                2,427  (0.107%)

loan_status distribution
  Fully Paid              1,076,751  (47.630%)
  Current                   878,317  (38.852%)
  Charged Off               268,559  (11.880%)
  ...
  Fully Paid                  1,988  (0.088%)   (does not meet credit policy)
  Charged Off                   761  (0.034%)   (does not meet credit policy)

elapsed                      22.1 s
==================================================================
```

The 33 dropped rows are the summary trailer the source file ends with
(`Total amount funded in policy code 1: …`), identified by a non-numeric `id`.

## `public.loans`

2,260,668 rows. Derived columns are named for what they hold, so no query has to re-do the
cleaning.

| Column | Type | Notes |
|---|---|---|
| `id` | `BIGINT` | primary key |
| `issue_d` | `DATE` | `Dec-2015` → `2015-12-01` |
| `loan_amnt`, `funded_amnt`, `installment`, `total_pymnt` | `NUMERIC(12,2)` | |
| `term_months` | `SMALLINT` | from `" 36 months"`; 36 or 60 |
| `int_rate_pct` | `NUMERIC(6,2)` | a **percent**, not a fraction: `13.99` = 13.99% |
| `grade`, `sub_grade` | `VARCHAR` | `A`–`G`, `A1`–`G5` |
| `emp_length_years` | `SMALLINT` | `< 1 year` → 0, `10+ years` → 10, NULL = not reported |
| `home_ownership`, `verification_status`, `purpose`, `addr_state` | `VARCHAR` | as reported |
| `annual_inc` | `NUMERIC(12,2)` | |
| `dti` | `NUMERIC(7,2)` | source sentinels kept: `-1` and `999` occur |
| `fico_range_low`, `fico_range_high` | `SMALLINT` | |
| `revol_util_pct` | `NUMERIC(6,2)` | a percent; can exceed 100 |
| `loan_status` | `VARCHAR(32)` | `"Does not meet the credit policy. Status:"` prefix stripped |
| `meets_credit_policy` | `BOOLEAN` | `false` where that prefix was present (2,749 rows) |
| `last_pymnt_d` | `DATE` | NULL = no payment recorded |

Indexed on `issue_d`, `grade`, `loan_status`, `purpose`, `addr_state`. Run `\d+ public.loans` in
psql for the column comments and check constraints.

## Querying

```sh
docker exec -it lendingclub-pg psql -U "$POSTGRES_USER" -d "$POSTGRES_DB"
```

**Credit performance by grade** (completed loans only):

```sql
SELECT grade,
       COUNT(*)                                   AS loans,
       ROUND(AVG(int_rate_pct), 2)                AS avg_rate_pct,
       ROUND(100.0 * COUNT(*) FILTER (WHERE loan_status = 'Charged Off')
             / COUNT(*), 2)                       AS charged_off_pct
  FROM public.loans
 WHERE loan_status IN ('Fully Paid', 'Charged Off')
 GROUP BY grade
 ORDER BY grade;
```

```
 grade | loans  | avg_rate_pct | charged_off_pct
-------+--------+--------------+-----------------
 A     | 235188 |         7.11 |            6.04
 B     | 393095 |        10.68 |           13.39
 C     | 382315 |        14.02 |           22.44
 D     | 201644 |        17.71 |           30.38
 E     |  94186 |        21.11 |           38.43
 F     |  32305 |        24.88 |           45.14
 G     |   9326 |        27.54 |           49.67
```

**Origination volume by year:**

```sql
SELECT date_trunc('year', issue_d)::date AS issue_year,
       COUNT(*)                          AS loans,
       SUM(loan_amnt)                    AS originated
  FROM public.loans
 GROUP BY issue_year
 ORDER BY issue_year;
```

## Findings — window functions (P2A step 2)

Default = `Charged Off` or `Default`, measured over completed loans. Queries 01 and 04 use
**matured vintages only** (36-month loans issued before 2016, all due by end-2018), so every
year has had time to finish; later vintages are mostly still running in this snapshot.

| # | Query | Business answer |
|---|---|---|
| 01 | [`default_rate_by_grade_year`](finance/sql/analysis/01_default_rate_by_grade_year.sql) — `RANK`, `LAG`, named `WINDOW` | Grades ranked risk well: default rates rose from about 5–7% for grade A to 30–40% for grade G. The years where observed risk broke grade order (2008, 2012) were mostly grade-year groups under 100 loans. |
| 02 | [`monthly_originations`](finance/sql/analysis/02_monthly_originations.sql) — running total, 12-month moving average (`ROWS BETWEEN`), YTD | Monthly lending grew about 11x from 2012 to 2018: the 12-month average rose from $60M to $661M. |
| 03 | [`yearly_total_growth`](finance/sql/analysis/03_yearly_total_growth.sql) — `LAG` over an aggregate | Growth was explosive through 2015 (+176% in 2013, about +80% a year in 2014–15), stalled in 2016–17 (−0.3%, +2.9%), and recovered to +20.5% in 2018. Average loan size rose from about $13.5k to $16.0k. |
| 04 | [`purpose_risk_rank`](finance/sql/analysis/04_purpose_risk_rank.sql) — `DENSE_RANK`, `NTILE`, loan-weighted `SUM() OVER ()` | Small-business loans were the riskiest purpose (22.8% default, about 8.9 points above the 13.9% overall rate) but were priced no higher than moving loans that defaulted 3.6 points less. Pricing broadly tracked risk; small business looks underpriced and weddings overpriced. |

**Caveats:** purpose-level rates also reflect each purpose's grade mix and issue years, so a fair
pricing comparison would compare purposes within the same grade (planned for P4A). The overall
rate in query 04 covers purposes with at least 1,000 matured loans.

## Functions (P2A step 3)

| Function | What it does | Tested by |
|---|---|---|
| [`fn_monthly_payment(amount, annual_rate_pct, term_months)`](finance/sql/functions/01_fn_monthly_payment.sql) | Fixed-rate amortizing payment, `SQL`, `IMMUTABLE`; handles a 0% rate | Matches Lending Club's `installment` on 2,260,668 loans: average miss $0.018, only 861 (0.04%) off by more than $1 |
| [`fn_fico_band(score)`](finance/sql/functions/02_fn_fico_band.sql) | FICO's published bands, `PL/pgSQL`; NULL → NULL, a score outside 300–850 raises an error | Edge tests at every band boundary ([`test_functions.sql`](finance/sql/functions/test_functions.sql)) |

**Query 05 — [`default_by_fico_band`](finance/sql/analysis/05_default_by_fico_band.sql)** (matured 36-month loans, pre-2016):
Credit score strongly predicted default: loans in the Fair band (660–669, Lending Club's minimum) defaulted
at 19.2% vs 3.5% for Exceptional (800+), about 5.5x, and interest rates followed the same order. Median payment-to-income
was nearly flat across bands (5.5–7.3%), so the risk gap reflects credit history rather than payment burden.

## Stored procedure (P2A step 4)

[`sp_refresh_monthly_summary()`](finance/sql/procedures/02_sp_refresh_monthly_summary.sql) rebuilds
[`monthly_portfolio_summary`](finance/sql/procedures/01_create_summary_tables.sql) (one row per issue month:
loans, volume, average rate, completed loans, default rate) and records every run in `procedure_log`.

Design:
- **Log first, commit, then work.** The "running" log row is committed before the refresh, so it survives a failure.
- **The refresh runs in a block with an `EXCEPTION` handler.** Any error undoes the uncommitted `DELETE` and
  `INSERT`, so the summary keeps its last good version; the handler marks the run `failed` with the error message.
- **Sanity check:** an empty result raises an error instead of publishing an empty summary.
- **`p_simulate_failure => true`** forces an error after the insert, to test the rollback.

Tested ([`test_procedures.sql`](finance/sql/procedures/test_procedures.sql)): a normal run wrote 139 months
(Jun 2007–Dec 2018) that reconcile with `loans` (2,260,668 loans; January 2012 matches query 02). After a simulated
failure the summary still had 139 rows with the previous `refreshed_at`, and the log showed the run as `failed`.

## Trigger (P2A step 5)

[`trg_loans_status_audit`](finance/sql/triggers/02_trg_loan_status_audit.sql) writes one row to
[`loan_status_audit`](finance/sql/triggers/01_create_loan_status_audit.sql) for every change to `loans.loan_status`:
loan id, old and new status, time and database user. It is an `AFTER UPDATE OF loan_status … FOR EACH ROW` trigger
with `WHEN (OLD.loan_status IS DISTINCT FROM NEW.loan_status)`, so updates that don't change the status are skipped.

Tested ([`test_triggers.sql`](finance/sql/triggers/test_triggers.sql)): a real change is logged; a same-value update is
not; a rolled-back update leaves no audit row (the trigger runs inside the caller's transaction); a 3-row update writes
3 audit rows. All test loans were restored (878,317 `Current` loans before and after).

Notes: the audit table has no foreign key to `loans`, so the history outlives the loan rows. Reloading with the loader
drops and recreates `loans`, which **drops the trigger with it**, so rerun `02_trg_loan_status_audit.sql` after a reload.

## Layout

```
docker-compose.yml           Postgres 17, port 5432, named volume
finance/sql/
  00_smoke_test.sql          connection check
  01_create_loans.sql        public.loans DDL, constraints, column comments
  02_index_loans.sql         secondary indexes, run after COPY
  analysis/                  window-function queries (01–04), see Findings (step 2)
  functions/                 reusable SQL functions + tests (step 3)
  procedures/                monthly summary procedure, its tables and tests (step 4)
  triggers/                  loan-status audit table, trigger and tests (step 5)
finance/scripts/
  load_loans.py              the loader
data/raw/                    source archives (gitignored)
```
