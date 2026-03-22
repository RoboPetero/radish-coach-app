param(
  [Parameter(Mandatory = $true)]
  [string]$ReleaseRecordPath,
  [switch]$SkipFullTest = $false,
  [switch]$SkipConsistencyCheck = $false,
  [switch]$RequireTraceability = $false,
  [switch]$CheckPolicyGovernance = $false,
  [switch]$RequirePolicyReview = $false,
  [switch]$RequireTuningComparison = $false,
  [string]$NotifyWebhookUrl = "",
  [string]$NotifyEmailTo = "",
  [ValidateSet("always", "on_anomaly", "on_hold_or_high_risk")]
  [string]$NotifyMode = "on_anomaly",
  [switch]$SkipExternalNotification = $false,
  [switch]$ForceExternalNotification = $false,
  [switch]$SkipAlertArchive = $false,
  [switch]$SkipWeeklyReviewQualityGate = $false,
  [switch]$RequireWeeklyReviewQualityGatePass = $false
)

$ErrorActionPreference = "Stop"
$repoRoot = Split-Path -Parent $PSScriptRoot

$stageGatePath = Join-Path $PSScriptRoot "run_stage_gate.ps1"
if (-not (Test-Path $stageGatePath)) {
  throw "Stage gate script not found: $stageGatePath"
}

Write-Host "Running release gate with mandatory release record..." -ForegroundColor Cyan
$indexScript = Join-Path $PSScriptRoot "update_release_reports.ps1"
$validateScript = Join-Path $PSScriptRoot "validate_release_records.ps1"
$decisionHintPath = Join-Path $repoRoot "release-records/DECISION_HINT.md"
$dashboardPath = Join-Path $repoRoot "release-records/RELEASE_DASHBOARD.md"
$tuningPath = Join-Path $repoRoot "release-records/TUNING_SUGGESTIONS.md"
$policyDiffPath = Join-Path $repoRoot "release-records/POLICY_CHANGE_DIFF.md"
$riskAnomalyPath = Join-Path $repoRoot "release-records/RISK_ANOMALY_ALERTS.md"
$riskHistoryPath = Join-Path $repoRoot "release-records/RISK_SCORE_HISTORY.json"
$weeklyReviewInputPath = Join-Path $repoRoot "release-records/WEEKLY_REVIEW_INPUT.md"
$weeklyReviewOutputTemplatePath = Join-Path $repoRoot "release-records/WEEKLY_REVIEW_OUTPUT_TEMPLATE.md"
$weeklyReviewSummaryPath = Join-Path $repoRoot "release-records/WEEKLY_REVIEW_SUMMARY.md"
$weeklyActionTrackerPath = Join-Path $repoRoot "release-records/WEEKLY_ACTION_TRACKER.md"
$weeklyOwnerViewPath = Join-Path $repoRoot "release-records/WEEKLY_REVIEW_OWNER_VIEW.md"
$weeklyOwnerSlaAlertsPath = Join-Path $repoRoot "release-records/WEEKLY_OWNER_SLA_ALERTS.md"
$weeklyOwnerSlaPolicyPath = Join-Path $repoRoot "release-records/WEEKLY_OWNER_SLA_POLICY.json"
$weeklyOwnerAckTrackerPath = Join-Path $repoRoot "release-records/WEEKLY_OWNER_ACK_TRACKER.md"
$weeklyOwnerAckPolicyPath = Join-Path $repoRoot "release-records/WEEKLY_OWNER_ACK_POLICY.json"
$weeklyOwnerAckStatePath = Join-Path $repoRoot "release-records/WEEKLY_OWNER_ACK_STATE.json"
$weeklyOverdueAlertsPath = Join-Path $repoRoot "release-records/WEEKLY_REVIEW_OVERDUE_ALERTS.md"
$weeklyMetricsPath = Join-Path $repoRoot "release-records/WEEKLY_REVIEW_METRICS.json"
$weeklyGatePolicyPath = Join-Path $repoRoot "release-records/WEEKLY_REVIEW_GATE_POLICY.json"
$weeklyGateResultPath = Join-Path $repoRoot "release-records/WEEKLY_REVIEW_GATE_RESULT.md"
$alertRetroTemplatePath = Join-Path $repoRoot "release-records/ALERT_RETROSPECTIVE_TEMPLATE.md"
$alertArchiveIndexPath = Join-Path $repoRoot "release-records/ALERT_ARCHIVE_INDEX.md"
$notificationPolicyPath = Join-Path $repoRoot "release-records/ALERT_NOTIFICATION_POLICY.json"
$notificationStatePath = Join-Path $repoRoot "release-records/ALERT_NOTIFICATION_STATE.json"
$escalationMatrixTemplatePath = Join-Path $repoRoot "release-records/ONCALL_ESCALATION_MATRIX_TEMPLATE.md"
$oncallSopPath = Join-Path $repoRoot "RELEASE_ONCALL_SOP.md"
$notifyScript = Join-Path $PSScriptRoot "send_release_alert.ps1"
$archiveScript = Join-Path $PSScriptRoot "archive_release_alerts.ps1"
$weeklyGateScript = Join-Path $PSScriptRoot "run_weekly_review_gate.ps1"
$policyReviewTemplatePath = Join-Path $repoRoot "release-records/POLICY_CHANGE_REVIEW_TEMPLATE.md"
$rollbackRulesPath = Join-Path $repoRoot "release-records/POLICY_ROLLBACK_RULES.md"
$comparisonTemplatePath = Join-Path $repoRoot "release-records/TUNING_BEFORE_AFTER_TEMPLATE.md"

& $stageGatePath `
  -RequireReleaseRecord `
  -ReleaseRecordPath $ReleaseRecordPath `
  -SkipFullTest:$SkipFullTest

$stageGateExitCode = $LASTEXITCODE
$weeklyGateFailed = $false
$weeklyGateFailureNotified = $false
$weeklyGateNotifyContextFile = if (Test-Path $weeklyOwnerAckTrackerPath) { "release-records/WEEKLY_OWNER_ACK_TRACKER.md" } elseif (Test-Path $weeklyOwnerSlaAlertsPath) { "release-records/WEEKLY_OWNER_SLA_ALERTS.md" } else { "release-records/WEEKLY_REVIEW_GATE_RESULT.md" }

if (Test-Path $indexScript) {
  & $indexScript -RecordsDir "release-records" -OutputFile "release-records/INDEX.md"
  if (-not $SkipWeeklyReviewQualityGate -and (Test-Path $weeklyGateScript)) {
    try {
      & $weeklyGateScript `
        -MetricsFile "release-records/WEEKLY_REVIEW_METRICS.json" `
        -PolicyFile "release-records/WEEKLY_REVIEW_GATE_POLICY.json" `
        -OutputFile "release-records/WEEKLY_REVIEW_GATE_RESULT.md"

      $weeklyGateExitCode = $LASTEXITCODE
      if ($weeklyGateExitCode -ne 0) {
        $weeklyGateFailed = $true
        Write-Host "Weekly review quality gate failed." -ForegroundColor Red
        if (-not $SkipExternalNotification -and (Test-Path $notifyScript)) {
          $weeklyGateNotifyContextFile = if (Test-Path $weeklyOwnerAckTrackerPath) { "release-records/WEEKLY_OWNER_ACK_TRACKER.md" } elseif (Test-Path $weeklyOwnerSlaAlertsPath) { "release-records/WEEKLY_OWNER_SLA_ALERTS.md" } else { "release-records/WEEKLY_REVIEW_GATE_RESULT.md" }
          try {
            & $notifyScript `
              -DecisionHintFile "release-records/DECISION_HINT.md" `
              -RiskAnomalyFile "release-records/RISK_ANOMALY_ALERTS.md" `
              -DashboardFile "release-records/RELEASE_DASHBOARD.md" `
              -WebhookUrl $NotifyWebhookUrl `
              -EmailTo $NotifyEmailTo `
              -NotifyMode "always" `
              -SubjectPrefix "[Release Gate][Weekly Gate]" `
              -EmailAttachmentPath "release-records/WEEKLY_REVIEW_GATE_RESULT.md" `
              -ForceNotify `
              -AlertScope "weekly_review_gate_failure" `
              -AdditionalSummary "Weekly review quality gate failed during release gate run." `
              -AdditionalFile $weeklyGateNotifyContextFile
            $weeklyGateFailureNotified = $true
          }
          catch {
            Write-Host "Weekly gate failure notification failed: $($_.Exception.Message)" -ForegroundColor Red
          }
        }
        if ($RequireWeeklyReviewQualityGatePass) {
          exit $weeklyGateExitCode
        }
      }
    }
    catch {
      $weeklyGateFailed = $true
      Write-Host "Weekly review quality gate execution failed: $($_.Exception.Message)" -ForegroundColor Red
      if (-not $SkipExternalNotification -and (Test-Path $notifyScript)) {
        $weeklyGateNotifyContextFile = if (Test-Path $weeklyOwnerAckTrackerPath) { "release-records/WEEKLY_OWNER_ACK_TRACKER.md" } elseif (Test-Path $weeklyOwnerSlaAlertsPath) { "release-records/WEEKLY_OWNER_SLA_ALERTS.md" } else { "release-records/WEEKLY_REVIEW_GATE_RESULT.md" }
        try {
          & $notifyScript `
            -DecisionHintFile "release-records/DECISION_HINT.md" `
            -RiskAnomalyFile "release-records/RISK_ANOMALY_ALERTS.md" `
            -DashboardFile "release-records/RELEASE_DASHBOARD.md" `
            -WebhookUrl $NotifyWebhookUrl `
            -EmailTo $NotifyEmailTo `
            -NotifyMode "always" `
            -SubjectPrefix "[Release Gate][Weekly Gate]" `
            -EmailAttachmentPath "release-records/WEEKLY_REVIEW_GATE_RESULT.md" `
            -ForceNotify `
            -AlertScope "weekly_review_gate_failure" `
            -AdditionalSummary "Weekly review quality gate execution failed." `
            -AdditionalFile $weeklyGateNotifyContextFile
          $weeklyGateFailureNotified = $true
        }
        catch {
          Write-Host "Weekly gate failure notification failed: $($_.Exception.Message)" -ForegroundColor Red
        }
      }
      if ($RequireWeeklyReviewQualityGatePass) {
        exit 1
      }
    }
  }

  if (Test-Path $decisionHintPath) {
    $decisionCodeLine = Get-Content -Path $decisionHintPath -Encoding UTF8 | Where-Object { $_ -like "- Decision code:*" } | Select-Object -First 1
    $riskLevelLine = Get-Content -Path $decisionHintPath -Encoding UTF8 | Where-Object { $_ -like "- Risk level:*" } | Select-Object -First 1
    if ($decisionCodeLine) {
      Write-Host "Release decision hint: $decisionCodeLine" -ForegroundColor Yellow
    }
    if ($riskLevelLine) {
      Write-Host "Release decision hint: $riskLevelLine" -ForegroundColor Yellow
    }
  }
  if (Test-Path $dashboardPath) {
    Write-Host "Release dashboard: $dashboardPath" -ForegroundColor Yellow
  }
  if (Test-Path $tuningPath) {
    Write-Host "Release tuning suggestions: $tuningPath" -ForegroundColor Yellow
  }
  if (Test-Path $policyDiffPath) {
    Write-Host "Policy change diff report: $policyDiffPath" -ForegroundColor Yellow
  }
  if (Test-Path $riskAnomalyPath) {
    Write-Host "Risk anomaly alerts: $riskAnomalyPath" -ForegroundColor Yellow
  }
  if (Test-Path $riskHistoryPath) {
    Write-Host "Risk score history: $riskHistoryPath" -ForegroundColor Yellow
  }
  if (Test-Path $weeklyReviewInputPath) {
    Write-Host "Weekly review input: $weeklyReviewInputPath" -ForegroundColor Yellow
  }
  if (Test-Path $weeklyReviewOutputTemplatePath) {
    Write-Host "Weekly review output template: $weeklyReviewOutputTemplatePath" -ForegroundColor Yellow
  }
  if (Test-Path $weeklyReviewSummaryPath) {
    Write-Host "Weekly review summary: $weeklyReviewSummaryPath" -ForegroundColor Yellow
  }
  if (Test-Path $weeklyActionTrackerPath) {
    Write-Host "Weekly action tracker: $weeklyActionTrackerPath" -ForegroundColor Yellow
  }
  if (Test-Path $weeklyOwnerViewPath) {
    Write-Host "Weekly owner view: $weeklyOwnerViewPath" -ForegroundColor Yellow
  }
  if (Test-Path $weeklyOwnerSlaAlertsPath) {
    Write-Host "Weekly owner SLA alerts: $weeklyOwnerSlaAlertsPath" -ForegroundColor Yellow
  }
  if (Test-Path $weeklyOwnerSlaPolicyPath) {
    Write-Host "Weekly owner SLA policy: $weeklyOwnerSlaPolicyPath" -ForegroundColor Yellow
  }
  if (Test-Path $weeklyOwnerAckTrackerPath) {
    Write-Host "Weekly owner ACK tracker: $weeklyOwnerAckTrackerPath" -ForegroundColor Yellow
  }
  if (Test-Path $weeklyOwnerAckPolicyPath) {
    Write-Host "Weekly owner ACK policy: $weeklyOwnerAckPolicyPath" -ForegroundColor Yellow
  }
  if (Test-Path $weeklyOwnerAckStatePath) {
    Write-Host "Weekly owner ACK state: $weeklyOwnerAckStatePath" -ForegroundColor Yellow
  }
  if (Test-Path $weeklyOverdueAlertsPath) {
    Write-Host "Weekly overdue alerts: $weeklyOverdueAlertsPath" -ForegroundColor Yellow
  }
  if (Test-Path $weeklyMetricsPath) {
    Write-Host "Weekly review metrics: $weeklyMetricsPath" -ForegroundColor Yellow
  }
  if (Test-Path $weeklyGatePolicyPath) {
    Write-Host "Weekly review gate policy: $weeklyGatePolicyPath" -ForegroundColor Yellow
  }
  if (Test-Path $weeklyGateResultPath) {
    Write-Host "Weekly review gate result: $weeklyGateResultPath" -ForegroundColor Yellow
  }
  if (Test-Path $alertRetroTemplatePath) {
    Write-Host "Alert retrospective template: $alertRetroTemplatePath" -ForegroundColor Yellow
  }
  if (Test-Path $alertArchiveIndexPath) {
    Write-Host "Alert archive index: $alertArchiveIndexPath" -ForegroundColor Yellow
  }
  if (Test-Path $notificationPolicyPath) {
    Write-Host "Alert notification policy: $notificationPolicyPath" -ForegroundColor Yellow
  }
  if (Test-Path $notificationStatePath) {
    Write-Host "Alert notification state: $notificationStatePath" -ForegroundColor Yellow
  }
  if (Test-Path $escalationMatrixTemplatePath) {
    Write-Host "Oncall escalation matrix template: $escalationMatrixTemplatePath" -ForegroundColor Yellow
  }
  if (Test-Path $oncallSopPath) {
    Write-Host "Release oncall SOP: $oncallSopPath" -ForegroundColor Yellow
  }
  if (Test-Path $policyReviewTemplatePath) {
    Write-Host "Policy review template: $policyReviewTemplatePath" -ForegroundColor Yellow
  }
  if (Test-Path $rollbackRulesPath) {
    Write-Host "Policy rollback rules: $rollbackRulesPath" -ForegroundColor Yellow
  }
  if (Test-Path $comparisonTemplatePath) {
    Write-Host "Tuning comparison template: $comparisonTemplatePath" -ForegroundColor Yellow
  }
}

if (-not $SkipExternalNotification -and (Test-Path $notifyScript) -and -not ($weeklyGateFailed -and $weeklyGateFailureNotified)) {
  try {
    & $notifyScript `
      -DecisionHintFile "release-records/DECISION_HINT.md" `
      -RiskAnomalyFile "release-records/RISK_ANOMALY_ALERTS.md" `
      -DashboardFile "release-records/RELEASE_DASHBOARD.md" `
      -WebhookUrl $NotifyWebhookUrl `
      -EmailTo $NotifyEmailTo `
      -NotifyMode $NotifyMode `
      -ForceNotify:$ForceExternalNotification
  }
  catch {
    Write-Host "External release alert failed: $($_.Exception.Message)" -ForegroundColor Red
  }
}

if (-not $SkipAlertArchive -and (Test-Path $archiveScript)) {
  try {
    & $archiveScript `
      -DecisionHintFile "release-records/DECISION_HINT.md" `
      -RiskAnomalyFile "release-records/RISK_ANOMALY_ALERTS.md" `
      -DashboardFile "release-records/RELEASE_DASHBOARD.md" `
      -NotificationStateFile "release-records/ALERT_NOTIFICATION_STATE.json" `
      -ArchiveDir "release-records/alert-archives" `
      -ArchiveIndexFile "release-records/ALERT_ARCHIVE_INDEX.md" `
      -ReleaseRecordPath $ReleaseRecordPath
  }
  catch {
    Write-Host "Alert archive snapshot failed: $($_.Exception.Message)" -ForegroundColor Red
  }
}

if ($stageGateExitCode -ne 0) {
  exit $stageGateExitCode
}

if (-not $SkipConsistencyCheck -and (Test-Path $validateScript)) {
  & $validateScript `
    -RecordsDir "release-records" `
    -TraceabilityDir "release-records/traceability" `
    -PolicyReviewDir "release-records/policy-reviews" `
    -TuningComparisonDir "release-records/tuning-comparisons" `
    -ReleaseRecordPath $ReleaseRecordPath `
    -RequireTraceability:$RequireTraceability `
    -CheckPolicyGovernance:$CheckPolicyGovernance `
    -RequirePolicyReview:$RequirePolicyReview `
    -RequireTuningComparison:$RequireTuningComparison

  $validationExitCode = $LASTEXITCODE
  if ($validationExitCode -ne 0) {
    exit $validationExitCode
  }
}
