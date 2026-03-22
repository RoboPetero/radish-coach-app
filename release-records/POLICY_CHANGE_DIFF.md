# Policy Change Diff Report

Generated at: 2026-02-22 23:11:44

## Overview

- Policy file: release-records/ALERT_POLICY.json (loaded)
- Scope build type: release
- Scope device group: default
- Scope device: unknown
- Latest policy review: -
- Latest policy review version: -
- Latest policy review change id: -
- Latest policy review created at: -
- Latest policy review reason: -
- Latest tuning comparison: -
- Latest tuning comparison version: -
- Latest tuning comparison related review: -
- Policy change impact score: 0
- Policy impact contribution in risk score: 0/25
- Changed fields count: 0
- Risk history file: release-records/RISK_SCORE_HISTORY.json
- Current week avg risk: 0
- Previous week avg risk: n/a
- Weekly risk delta: n/a
- Version risk delta: n/a
- Risk anomaly report: release-records/RISK_ANOMALY_ALERTS.md

## Threshold Diff

| Field | Baseline | Current | Delta | Status | Weight |
| --- | --- | --- | --- | --- | --- |
| - | - | - | - | no_review_record | - |

## Risk Scoring Rule (v1)

- Formula: alerts + failure rate + consecutive failures + daily fail/pending + critical streak + policy impact
- Alerts: critical*30 + warning*12
- Failure rate: min(25, failureRatePercent * 0.4)
- Consecutive failures: min(15, consecutiveFailed * 5)
- Daily fail: min(10, todayFail * 5)
- Daily pending: min(8, todayPending * 2)
- Critical streak: min(8, consecutiveCriticalRuns * 2)
- Policy impact: min(25, policyImpactScore)

## Summary

- No detected threshold diff against latest policy review baseline.
