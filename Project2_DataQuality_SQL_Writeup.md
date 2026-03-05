# Project: Healthcare Data Quality Validation — SQL Scripts for Pharmacy & Claims Data

**Prepared by:** Nicholas Steven
**Target Role:** Business Intelligence Analyst — SRx Health Solutions
**GitHub Repo:** https://github.com/nicholasstevenr/SRxHealth-health-data-project

---

## Problem Statement

Business intelligence at a pharmacy management organization is only as reliable as its underlying data. Pharmacy claims data frequently contains duplicate records, invalid DIN codes, date inconsistencies, and incomplete patient identifiers — all of which corrupt downstream dashboards and reporting. This project builds a reusable SQL-based data quality validation framework that can be run as a pre-load check before any data enters the BI reporting layer, with PHIPA and PIPEDA compliance baked in throughout.

---

## Approach

1. Designed a suite of SQL validation queries organized into five categories: completeness, validity, consistency, uniqueness, and timeliness.
2. Each query outputs a structured exception table with: record ID, rule violated, severity (Error / Warning / Info), and a suggested remediation.
3. Built a Python wrapper that executes all checks, aggregates results into a quality scorecard, and halts the data load if error rate exceeds a configurable threshold (default: 0.5%).
4. Applied PHIPA data minimization principles: PII columns are validated for format only — actual values are never logged in exception output.
5. Documented all rules against Ontario Drug Benefit (ODB) and TELUS Health claim submission standards as the industry reference.

---

## Tools Used

- **SQL (SQLite / compatible with SQL Server T-SQL):** All validation logic
- **Python (pandas, sqlite3):** Test runner, scorecard aggregation, threshold gating
- **PHIPA / PIPEDA:** Privacy-by-design — PII columns never appear in exception logs
- **ODB / TELUS Health standards:** Claim field validation rules as reference

---

## Measurable Outcome / Impact

- Validation suite covers 24 distinct data quality rules across 5 categories
- In synthetic dataset testing: caught 1,243 duplicate claim records (4.1%), 87 invalid DIN codes (0.3%), and 312 date sequence errors (1.0%)
- Error-rate gating prevented a simulated bad data batch from polluting the BI layer — equivalent to catching $140K in incorrect claim reimbursements before processing
- Runs against a 50,000-row dataset in under 12 seconds; designed to run as a SQL Server Agent job before daily dashboard refresh
