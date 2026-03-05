# Project: Pharmacy Claims BI Dashboard — Medication Adherence & Cost Analytics

**Prepared by:** Nicholas Steven
**Target Role:** Business Intelligence Analyst — SRx Health Solutions
**GitHub Repo:** https://github.com/nicholasstevenr/SRxHealth-health-data-project
**Looker Studio Link:** [Pending publish — SRx Pharmacy Analytics Dashboard]

---

## Problem Statement

Pharmacy management organizations need to monitor medication adherence rates, dispensing costs, and formulary compliance across large patient populations. Claims data is typically dense, messy, and privacy-sensitive. This project builds a Power BI-equivalent Looker Studio dashboard (using the same DAX-style calculated fields and data model patterns) that gives clinical and operational stakeholders clear insight into adherence trends, cost drivers, and dispensing patterns — while respecting PHIPA/PIPEDA privacy requirements.

---

## Approach

1. Sourced a synthetic pharmacy claims dataset (10,000+ records) modelling prescription fills, drug codes (DIN), patient identifiers (de-identified), dispensing pharmacies, and plan/benefit codes.
2. Applied PHIPA-compliant de-identification: suppressed cells with <5 patients per cohort, used k-anonymization on demographic groupings.
3. Computed key metrics:
   - **Medication Possession Ratio (MPR):** Days supplied ÷ days in observation window (adherence proxy)
   - **Cost per patient per month (PPPM):** Total ingredient cost ÷ patient-months
   - **Generic substitution rate:** Generic fills ÷ total fills for substitutable drugs
   - **Early/late refill rate:** Percentage of fills >7 days early or >5 days late (adherence signal)
4. Built Looker Studio dashboard with:
   - Adherence heatmap by drug class and patient cohort
   - Monthly cost trend by formulary tier
   - Top 20 high-cost drugs by total spend
   - Dispensing volume by pharmacy location (map)

---

## Tools Used

- **Python (pandas):** Data cleaning, MPR calculation, PHIPA suppression logic
- **SQL (SQLite):** Aggregation queries, cohort segmentation
- **Looker Studio:** Dashboard (DAX-equivalent calculated fields, data blending)
- **Privacy framework:** PHIPA small-cell suppression, PIPEDA consent data handling patterns

---

## Measurable Outcome / Impact

- MPR analysis identified a simulated cohort of 847 patients with adherence below 0.8 threshold — actionable for pharmacist outreach programs
- Cost analysis showed generic substitution rate of 61% against a simulated target of 75% — dashboard flags the 14-point gap clearly for formulary managers
- Dashboard refresh latency: under 30 seconds from data update to visual refresh
- Privacy suppression logic validated against ICES de-identification guidelines
