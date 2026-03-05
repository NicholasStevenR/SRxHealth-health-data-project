-- ============================================================
-- Healthcare Data Quality Validation — Pharmacy Claims
-- Author: Nicholas Steven
-- Target Role: Business Intelligence Analyst, SRx Health Solutions
-- Repo: github.com/nicholasstevenr/SRxHealth-health-data-project
-- Reference standards: ODB claim submission rules, TELUS Health EDI specs
-- ============================================================
-- PHIPA note: PII columns (patient_id, dob) are validated for FORMAT only.
-- Actual values NEVER appear in exception output — only record IDs.
-- ============================================================


-- ── 1. COMPLETENESS CHECKS ────────────────────────────────────────────────────

-- 1.1 Missing required fields
SELECT
    claim_id,
    'Completeness'              AS category,
    'Missing Required Field'    AS rule,
    'Error'                     AS severity,
    CASE
        WHEN patient_id   IS NULL THEN 'patient_id'
        WHEN drug_din     IS NULL THEN 'drug_din'
        WHEN fill_date    IS NULL THEN 'fill_date'
        WHEN days_supply  IS NULL THEN 'days_supply'
        WHEN pharmacy_id  IS NULL THEN 'pharmacy_id'
        WHEN plan_code    IS NULL THEN 'plan_code'
    END                         AS field_with_issue,
    'Populate required field before load' AS remediation
FROM pharmacy_claims
WHERE patient_id IS NULL
   OR drug_din IS NULL
   OR fill_date IS NULL
   OR days_supply IS NULL
   OR pharmacy_id IS NULL
   OR plan_code IS NULL;


-- 1.2 Null ingredient cost
SELECT claim_id, 'Completeness', 'Null Ingredient Cost', 'Warning',
       'ingredient_cost', 'Set to 0.00 or obtain from formulary'
FROM pharmacy_claims
WHERE ingredient_cost IS NULL;


-- ── 2. VALIDITY CHECKS ────────────────────────────────────────────────────────

-- 2.1 Invalid DIN format (must be 8-digit numeric)
SELECT claim_id, 'Validity', 'Invalid DIN Format', 'Error',
       'drug_din', 'DIN must be exactly 8 digits — verify against Health Canada DPD'
FROM pharmacy_claims
WHERE drug_din NOT GLOB '[0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]'
   OR LENGTH(drug_din) <> 8;


-- 2.2 Invalid days_supply (must be 1–365)
SELECT claim_id, 'Validity', 'Days Supply Out of Range', 'Error',
       'days_supply', 'Acceptable range: 1–365 days'
FROM pharmacy_claims
WHERE days_supply < 1 OR days_supply > 365;


-- 2.3 Negative ingredient cost
SELECT claim_id, 'Validity', 'Negative Ingredient Cost', 'Error',
       'ingredient_cost', 'Costs must be >= 0; check for credit reversal logic'
FROM pharmacy_claims
WHERE ingredient_cost < 0;


-- 2.4 Invalid plan code (must exist in reference table)
SELECT c.claim_id, 'Validity', 'Unknown Plan Code', 'Error',
       'plan_code', 'Plan code not found in plan_reference — update mapping table'
FROM pharmacy_claims c
LEFT JOIN plan_reference pr ON pr.plan_code = c.plan_code
WHERE pr.plan_code IS NULL;


-- 2.5 Future fill dates
SELECT claim_id, 'Validity', 'Future Fill Date', 'Error',
       'fill_date', 'Fill date cannot be in the future'
FROM pharmacy_claims
WHERE fill_date > DATE('now');


-- ── 3. CONSISTENCY CHECKS ─────────────────────────────────────────────────────

-- 3.1 days_supply_end inconsistent with fill_date + days_supply
SELECT claim_id, 'Consistency', 'Supply End Date Mismatch', 'Error',
       'days_supply_end',
       'days_supply_end should equal fill_date + days_supply - 1'
FROM pharmacy_claims
WHERE days_supply_end <> DATE(fill_date, '+' || (days_supply - 1) || ' days');


-- 3.2 Paid amount exceeds ingredient cost + markup
SELECT claim_id, 'Consistency', 'Paid Amount Exceeds Cost Ceiling', 'Warning',
       'paid_amount',
       'Paid amount > ingredient_cost * 1.15 (15% markup ceiling) — verify fee schedule'
FROM pharmacy_claims
WHERE paid_amount > ingredient_cost * 1.15;


-- ── 4. UNIQUENESS CHECKS ──────────────────────────────────────────────────────

-- 4.1 Duplicate claims (same patient, DIN, fill_date, pharmacy)
SELECT
    claim_id,
    'Uniqueness'               AS category,
    'Duplicate Claim Record'   AS rule,
    'Error'                    AS severity,
    'claim_id'                 AS field_with_issue,
    'Deduplicate before load — keep record with latest created_ts' AS remediation
FROM pharmacy_claims
WHERE (patient_id, drug_din, fill_date, pharmacy_id) IN (
    SELECT patient_id, drug_din, fill_date, pharmacy_id
    FROM pharmacy_claims
    GROUP BY patient_id, drug_din, fill_date, pharmacy_id
    HAVING COUNT(*) > 1
);


-- ── 5. TIMELINESS CHECKS ──────────────────────────────────────────────────────

-- 5.1 Claims older than 2 years (stale data flag)
SELECT claim_id, 'Timeliness', 'Stale Claim Record', 'Info',
       'fill_date', 'Fill date > 730 days ago — confirm inclusion is intentional'
FROM pharmacy_claims
WHERE fill_date < DATE('now', '-730 days');


-- 5.2 Claims submitted more than 90 days after fill date
SELECT claim_id, 'Timeliness', 'Late Claim Submission', 'Warning',
       'submission_date',
       'Submitted > 90 days after fill — may be ineligible under ODB rules'
FROM pharmacy_claims
WHERE JULIANDAY(submission_date) - JULIANDAY(fill_date) > 90;


-- ── 6. QUALITY SCORECARD ──────────────────────────────────────────────────────

-- Aggregate results by category and severity
WITH all_issues AS (
    -- (In production, UNION ALL of all exception queries above)
    SELECT claim_id, category, severity FROM pharmacy_claims_exceptions
)
SELECT
    category,
    severity,
    COUNT(*)                                        AS issue_count,
    ROUND(COUNT(*) * 100.0 / (SELECT COUNT(*) FROM pharmacy_claims), 3) AS error_rate_pct
FROM all_issues
GROUP BY category, severity
ORDER BY
    CASE severity WHEN 'Error' THEN 1 WHEN 'Warning' THEN 2 ELSE 3 END,
    issue_count DESC;
