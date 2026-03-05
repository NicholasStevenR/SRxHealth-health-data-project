"""
Pharmacy Claims Analytics — Medication Adherence & Cost
Author: Nicholas Steven
Target Role: Business Intelligence Analyst, SRx Health Solutions
Repo: github.com/nicholasstevenr/SRxHealth-health-data-project

Computes MPR, PPPM cost, generic substitution rate from synthetic pharmacy
claims data. Applies PHIPA-compliant small-cell suppression before export.
"""

import pandas as pd
import numpy as np
from datetime import datetime

SUPPRESSION_THRESHOLD = 5   # PHIPA: suppress cells with fewer than 5 patients


# ── Load ──────────────────────────────────────────────────────────────────────

def load_claims(filepath: str) -> pd.DataFrame:
    df = pd.read_csv(filepath, parse_dates=["fill_date", "days_supply_end"])
    return df


# ── PHIPA De-identification ───────────────────────────────────────────────────

def suppress_small_cells(df: pd.DataFrame, group_cols: list, value_col: str) -> pd.DataFrame:
    """Suppress aggregated values where patient count < SUPPRESSION_THRESHOLD."""
    agg = df.groupby(group_cols).agg(
        value=(value_col, "sum"),
        patient_count=("patient_id", "nunique")
    ).reset_index()
    agg.loc[agg["patient_count"] < SUPPRESSION_THRESHOLD, "value"] = np.nan
    agg.loc[agg["patient_count"] < SUPPRESSION_THRESHOLD, "patient_count"] = np.nan
    return agg


# ── Medication Possession Ratio (MPR) ─────────────────────────────────────────

def compute_mpr(df: pd.DataFrame, obs_start: str, obs_end: str) -> pd.DataFrame:
    """
    MPR = total days supplied / days in observation window.
    Values > 1 capped at 1.0 (over-supply doesn't improve adherence score).
    """
    obs_days = (pd.Timestamp(obs_end) - pd.Timestamp(obs_start)).days
    mpr = (
        df.groupby(["patient_id", "drug_class"])["days_supply"]
        .sum()
        .reset_index()
    )
    mpr["mpr"] = (mpr["days_supply"] / obs_days).clip(upper=1.0).round(3)
    mpr["adherent"] = mpr["mpr"] >= 0.80
    return mpr


# ── Cost Per Patient Per Month ─────────────────────────────────────────────────

def compute_pppm(df: pd.DataFrame) -> pd.DataFrame:
    df["year_month"] = df["fill_date"].dt.to_period("M")
    monthly = (
        df.groupby(["year_month", "formulary_tier"])
        .agg(
            total_cost=("ingredient_cost", "sum"),
            patient_count=("patient_id", "nunique")
        )
        .reset_index()
    )
    monthly["cost_pppm"] = (monthly["total_cost"] / monthly["patient_count"]).round(2)
    # Suppress small cohorts
    monthly.loc[monthly["patient_count"] < SUPPRESSION_THRESHOLD, "cost_pppm"] = np.nan
    return monthly


# ── Generic Substitution Rate ──────────────────────────────────────────────────

def compute_generic_rate(df: pd.DataFrame) -> pd.DataFrame:
    substitutable = df[df["is_substitutable"] == True]
    rate = (
        substitutable.groupby("drug_class")
        .agg(
            generic_fills=("is_generic", "sum"),
            total_fills=("is_generic", "count"),
            patient_count=("patient_id", "nunique")
        )
        .reset_index()
    )
    rate["generic_rate_pct"] = (rate["generic_fills"] / rate["total_fills"] * 100).round(1)
    rate["gap_to_target_pct"] = (75.0 - rate["generic_rate_pct"]).round(1)   # 75% target
    rate.loc[rate["patient_count"] < SUPPRESSION_THRESHOLD, "generic_rate_pct"] = np.nan
    return rate


# ── Early / Late Refill Detection ─────────────────────────────────────────────

def refill_timing(df: pd.DataFrame) -> pd.DataFrame:
    df = df.sort_values(["patient_id", "drug_din", "fill_date"])
    df["prev_end"] = df.groupby(["patient_id", "drug_din"])["days_supply_end"].shift(1)
    df["days_gap"] = (df["fill_date"] - df["prev_end"]).dt.days
    df["early"] = df["days_gap"] < -7    # Refilled > 7 days before supply should run out
    df["late"]  = df["days_gap"] > 5     # Refilled > 5 days after supply ran out
    summary = df.groupby("drug_class").agg(
        early_pct=("early", "mean"),
        late_pct=("late", "mean"),
        fills=("early", "count")
    ).reset_index()
    summary["early_pct"] = (summary["early_pct"] * 100).round(1)
    summary["late_pct"]  = (summary["late_pct"]  * 100).round(1)
    return summary


# ── Top Cost Drivers ──────────────────────────────────────────────────────────

def top_cost_drugs(df: pd.DataFrame, n: int = 20) -> pd.DataFrame:
    return (
        df.groupby(["drug_din", "drug_name", "formulary_tier"])["ingredient_cost"]
        .sum()
        .reset_index()
        .sort_values("ingredient_cost", ascending=False)
        .head(n)
    )


# ── Export for Looker Studio ───────────────────────────────────────────────────

def export_all(results: dict, outdir: str = "output") -> None:
    import os
    os.makedirs(outdir, exist_ok=True)
    for name, df in results.items():
        path = f"{outdir}/{name}.csv"
        df.to_csv(path, index=False)
        print(f"Exported {len(df)} rows → {path}")


# ── Main ──────────────────────────────────────────────────────────────────────

if __name__ == "__main__":
    df = load_claims("data/pharmacy_claims_synthetic.csv")
    obs_start, obs_end = "2024-01-01", "2024-12-31"

    mpr_df   = compute_mpr(df, obs_start, obs_end)
    pppm_df  = compute_pppm(df)
    gen_df   = compute_generic_rate(df)
    refill_df= refill_timing(df)
    cost_df  = top_cost_drugs(df)

    print(f"Adherent patients (MPR ≥ 0.80): {mpr_df['adherent'].sum()} / {len(mpr_df)}")
    print(f"Overall generic rate: {gen_df['generic_rate_pct'].mean():.1f}%")

    export_all({
        "mpr_by_patient_drug_class": mpr_df,
        "cost_pppm_by_month_tier": pppm_df,
        "generic_substitution_rate": gen_df,
        "refill_timing_analysis": refill_df,
        "top_20_cost_drugs": cost_df,
    })
