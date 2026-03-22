# Alert Retrospective Records

This folder stores completed retrospective files created from `ALERT_RETROSPECTIVE_TEMPLATE.md`.

## Naming

- File format: `alert-retrospective-<id>-<yyyymmdd-HHmmss>.md`
- Example: `alert-retrospective-week08-anomaly-20260222-213000.md`

## Recommended workflow

1. Identify anomaly from `RISK_ANOMALY_ALERTS.md`
2. Create retrospective file: `tools/new_alert_retrospective_record.ps1`
3. Fill timeline, root cause, and actions
4. Rebuild weekly summary/tracker: `tools/update_weekly_review_reports.ps1`
