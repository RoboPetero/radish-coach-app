# Weekly Review Records

This folder stores finalized weekly review outputs created from `WEEKLY_REVIEW_OUTPUT_TEMPLATE.md`.

## Naming

- File format: `weekly-review-<version>-<yyyymmdd-HHmmss>.md`
- Example: `weekly-review-v1.2.3-20260222-210000.md`

## Recommended workflow

1. Generate weekly input snapshot: `tools/update_release_reports.ps1`
2. Create weekly review file: `tools/new_weekly_review_record.ps1`
3. Fill decision, risks, and action items
4. Rebuild summary and tracker: `tools/update_weekly_review_reports.ps1`

## Downstream reports

- Weekly summary: `release-records/WEEKLY_REVIEW_SUMMARY.md`
- Action tracker ledger: `release-records/WEEKLY_ACTION_TRACKER.md`
