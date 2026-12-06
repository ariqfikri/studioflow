# Submission — ariq fikri abdillah

**Active time spent:** 12 hours

**Recorded demo link or delivery method:** [private link, attachment name, or delivery method]

## 1. What I built

I built a pipeline using Postgres as the data store, DBT as the data transformation tool, and Airflow as the orchestrator.

## 2. How to reproduce the core result

Start from a clean clone. Replace the examples below with the exact commands a
reviewer should run. You may use any appropriate approach, such as Airflow, dbt,
Docker Compose, Makefile, Python, or SQL.

**Prerequisites**

docker and git

**Setup command(s)**

```bash
 docker compose up -d
 docker compose --profile airflow up -d
```

**First end-to-end pipeline run**

```bash
python -m ingestion.load_raw
```

**Second end-to-end pipeline run**

```bash
python scripts/verify_second_run.py
```

**Tests and data-quality checks**

```bash
docker compose --profile core run --rm runner sh -c "cd dbt && dbt test --profiles-dir ."
docker compose --profile core run --rm runner sh -c "cd dbt && dbt test --select tag:gate --profiles-dir ."
```

**How to inspect the completed PostgreSQL output**

[State the connection method or command that gives the reviewer access to schema `analytics`. Do not include real credentials.]

**psql inside the container (no installation, no password needed)**
    bash: docker compose exec warehouse psql -U studioflow -d studioflow
    psql: SET search_path TO analytics, public;
    psql: \dt

## 3. Result summary

| Item | Result | Evidence/location |
|---|---|---|
| Monthly revenue reconciles with Finance | Pass | `select * from analytics.mart_monthly_revenue;` (6 rows, variance 0.00) |
| Required PostgreSQL relations are available | Pass | `fct_revenue_events`, `mart_monthly_revenue`, `dq_revenue_issues`, `mart_capacity_unified` in schema `analytics` |
| Second run is safe | Pass | `uv run python scripts/verify_second_run.py` |
| Capacity points and slides remain separate | Pass | `analytics.mart_capacity_unified` (`metric_unit`, `logic_version` per row) |

## 4. Data-quality findings

Every source row is either accepted or has at least one row in `analytics.dq_revenue_issues`
(54 issues: 12 error, 42 warning). Reason codes are a closed list (seed `dq_reason_codes`).

| Source/category | Count | Severity | Handling | Where to verify |
|---|---:|---|---|---|
| Malformed CSV row (`application_transactions.csv` line 259, unquoted `1,250.00`) | 1 | error | Rejected at load, raw line kept, excluded from revenue | `raw.rejected_rows`; `reason_code = 'field_count_mismatch'` |
| Duplicate delivery (identical replay) | 7 | warning | One winner kept, older copies logged | `reason_code = 'duplicate_delivery'` |
| Superseded version (correction) | 8 | warning | Latest version wins, no fallback to older versions | `reason_code = 'superseded_version'` |
| Ambiguous correction (`MANA0025`, same `updated_at`, different content) | 2 | error | All top versions quarantined and excluded, Finance decision `FIN-DECISION-MANA0025` | `reason_code = 'ambiguous_source_version'` (see `context`) |
| Missing stable key (manual rows 4 and 18) | 2 | error | Excluded, locator `file:line` used as record id | `reason_code = 'missing_stable_key'` |
| Invalid timestamp (`APPA00244`, `APPA00245`) | 2 | error | Excluded, raw value kept in `context` | `reason_code = 'invalid_timestamp'` |
| Orphan customer | 4 | error | Excluded | `reason_code = 'orphan_customer'` |
| Test account | 12 | warning | Excluded by business rule | `reason_code = 'test_account'` |
| Unsupported currency (`IDR`, `MANA0022`) | 1 | error | Excluded, no invented FX rate | `reason_code = 'unsupported_currency'` |
| Failed transaction | 10 | warning | Excluded (latest version is not `succeeded`) | `reason_code = 'failed_transaction'` |
| Unapproved adjustment (pending or rejected) | 3 | warning | Excluded | `reason_code = 'unapproved_adjustment'` |
| Outside reporting window | 2 | warning | Excluded | `reason_code = 'outside_reporting_window'` |
| Capacity: duplicate and superseded version (`CAPA0003`, `CAPA0010`) | 2 | warning | Latest version wins | `analytics.dq_capacity_issues` |

Verify any row with
`select * from analytics.dq_revenue_issues where reason_code = '<code>';`
and the totals with
`select reason_code, severity, count(*) from analytics.dq_revenue_issues group by 1, 2 order by 1;`

## 5. Key modelling decisions

| Decision | Why | Trade-off or assumption |
|---|---|---|
| Pick the latest version first, then filter by status | A newer failed or revoked row must not bring back an older good one (`APPA00094`, `MANA0008`) | A late revocation removes revenue an older version had accepted |
| Break timestamp ties with a content hash, then the lowest line number | File order is not version order, and a rerun must pick the same row every time | If two versions differ but share a timestamp, the pick is arbitrary but stable |
| Quarantine `MANA0025` instead of choosing a version | The source does not say which correction is right, and any pick would be invented | Revenue leaves out both until Finance decides. Totals still reconcile without them |
| Round once per source subtotal, not per event | It is the only way that matched every Finance control month (per-event rounding was off by up to USD 0.03) | I inferred this from the control file. Finance should confirm |
| No invented FX rates | Rates are monthly per currency, so `IDR` has none and the row is excluded as `unsupported_currency` | Revenue in unsupported currencies is left out until a rate exists |
| Load raw as text, and send malformed rows to `raw.rejected_rows` | A bad row must not crash the load or vanish. Typing happens later, in staging | Needs a small Python loader, because plain `COPY` stops on a bad row |
| Reason codes live in a seed, and tests reject unknown codes | The list stays closed and machine-readable | Adding a code means editing the seed |
| Test accounts are a warning, orphan customers are an error | A test account is an expected exclusion. An orphan customer needs someone to look at it | Another team might classify them differently |
| Capacity rules live in a mapping seed (`logic_version` to owner, measure, unit) | A fourth version is one new row, with no SQL change, and points and slides never mix | A brand-new unit also needs an explicit contract change |
| Rebuild everything on each run | A second run cannot pile up state, so it is safe | A full reload every time, which is fine at this size |

## 6. Components implemented

| Component | Status | How to verify |
|---|---|---|
| PostgreSQL pipeline | [Complete] | [ingestion/load_raw.py] |
| dbt | [Complete] | [studioflow/dbt/models] |
| Airflow or alternative | [Completed] | [studioflow_monthly.py; run with `docker compose --profile airflow up -d, then trigger the DAG] |
| Docker | Complete | `docker-compose.yaml`, `Dockerfile`, `Dockerfile.airflow` | |
| Google Sheets/dry-run export | [Complete / Partial / Not attempted] | [location or command] |
| CI/CD | [Complete / Partial / Not attempted] | [location or command] |
| Spark | [Complete / Partial / Not attempted] | [location or command] |
| Data governance | [Complete / Partial / Not attempted] | [location or command] |
| Database security | [Complete / Partial / Not attempted] | [location or command] |
| PostgreSQL function | [Complete] | [dbt/macros/util_functions.sql] |
| External-data enrichment | [Complete / Partial / Not attempted] | [location or command] |

## 7. Recorded end-to-end demo

Confirm that the recording shows: the pipeline entry point, completed execution,
reconciled revenue, one data-quality finding, safe second-run evidence, and the
capacity interface. You may show your face or not; this choice does not affect
scoring.

`https://drive.google.com/file/d/1sAKP9UJpguicevCYrobz5Ibkx77WwfJj/view?usp=sharing`

## 8. Unfinished work and next steps

What did you deliberately not build, what remains incomplete, and what would you
do next in production?

As you can see, there are a lot of leaked credentials, such as hard-coded passwords. I’d like this to be fixed by adding variables that will be set in the .env file. Also, in the DBT transformation process, the `reporting_start` and `reporting_end` variables are still hard-coded. I hope these can be changed as well so that they can use the dates from the scheduler set by Airflow not only will this allow for backfilling, but it will also make the code look neater. 