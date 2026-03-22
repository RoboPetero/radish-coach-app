# Release Threshold Tuning Suggestions

Generated at: 2026-02-22 23:11:44

## Current Baseline

- Decision code: continue_release
- Risk level: low
- Risk score: 0/100
- Score risk level: low
- Recent window failure rate: 0%
- Consecutive failed records: 0
- Scope build type: release
- Scope device group: default
- Scope device: unknown
- Policy impact score: 0
- Policy diff report: release-records/POLICY_CHANGE_DIFF.md
- Risk history file: release-records/RISK_SCORE_HISTORY.json
- Current week avg risk: 0
- Previous week avg risk: n/a
- Weekly risk delta: n/a
- Version risk delta: n/a
- Risk anomaly state: none
- Risk anomaly report: release-records/RISK_ANOMALY_ALERTS.md

## Suggestions

- Sample size is limited (0). Keep current thresholds and collect more release records before tuning.

## Governance Next Step

- If you plan to change alert thresholds, create a review record first:
- tools/new_policy_change_review_record.ps1 -Version <version> -ChangeReason <reason>
- After tuning, create before/after comparison record:
- tools/new_tuning_comparison_record.ps1 -Version <version> -RelatedReviewRecord <review-record>

## Suggested Policy Patch (Example)

```json
{
  "defaultThresholds": {
    "failureRateThresholdPercent": 50,
    "dailyPendingThreshold": 1
  }
}
```
