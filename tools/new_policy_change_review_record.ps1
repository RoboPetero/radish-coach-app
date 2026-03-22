param(
  [Parameter(Mandatory = $true)]
  [string]$Version,

  [string]$ChangeReason = "",
  [string]$OutputDir = "release-records/policy-reviews",
  [string]$PolicyFile = "release-records/ALERT_POLICY.json",
  [string]$DecisionHintFile = "release-records/DECISION_HINT.md",
  [string]$TrendReportFile = "release-records/TREND_REPORT.md",
  [string]$RollbackRulesFile = "release-records/POLICY_ROLLBACK_RULES.md",
  [switch]$OpenFile = $false,
  [switch]$DryRun = $false
)

$ErrorActionPreference = "Stop"
$repoRoot = Split-Path -Parent $PSScriptRoot

function Resolve-RepoPath {
  param([string]$PathInput)
  if ([System.IO.Path]::IsPathRooted($PathInput)) { return $PathInput }
  return (Join-Path $repoRoot $PathInput)
}

function To-RelativePath {
  param([string]$AbsolutePath)
  if ([string]::IsNullOrWhiteSpace($AbsolutePath)) { return "" }
  if ($AbsolutePath.StartsWith($repoRoot, [System.StringComparison]::OrdinalIgnoreCase)) {
    return $AbsolutePath.Substring($repoRoot.Length).TrimStart('\').Replace('\', '/')
  }
  return $AbsolutePath.Replace('\', '/')
}

function Read-BulletValue {
  param([string]$Content, [string]$Label)
  $pattern = "(?m)^- $([regex]::Escape($Label))\s*(.+)$"
  $match = [regex]::Match($Content, $pattern)
  if ($match.Success) { return $match.Groups[1].Value.Trim() }
  return "unknown"
}

$policyPathAbs = Resolve-RepoPath -PathInput $PolicyFile
if (-not (Test-Path $policyPathAbs)) {
  throw "Policy file not found: $policyPathAbs"
}

$decisionPathAbs = Resolve-RepoPath -PathInput $DecisionHintFile
$trendPathAbs = Resolve-RepoPath -PathInput $TrendReportFile
$rollbackPathAbs = Resolve-RepoPath -PathInput $RollbackRulesFile
$outputDirAbs = Resolve-RepoPath -PathInput $OutputDir

$policyRaw = Get-Content -Path $policyPathAbs -Raw -Encoding UTF8
$policy = $policyRaw | ConvertFrom-Json

$decisionCode = "unknown"
$riskLevel = "unknown"
$windowFailureRate = "unknown"
$consecutiveFailed = "unknown"
$todayFailed = "unknown"
if (Test-Path $decisionPathAbs) {
  $decisionRaw = Get-Content -Path $decisionPathAbs -Raw -Encoding UTF8
  $decisionCode = Read-BulletValue -Content $decisionRaw -Label "Decision code:"
  $riskLevel = Read-BulletValue -Content $decisionRaw -Label "Risk level:"
  $windowFailureRate = Read-BulletValue -Content $decisionRaw -Label "Recent window failure rate:"
  $consecutiveFailed = Read-BulletValue -Content $decisionRaw -Label "Consecutive failed records:"
  $todayFailed = Read-BulletValue -Content $decisionRaw -Label "Today failed:"
}

$timestamp = Get-Date -Format "yyyyMMdd-HHmmss"
$displayTime = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
$safeVersion = ($Version -replace "[^a-zA-Z0-9\.\-_]", "-")
$changeId = "PCR-$timestamp"
$fileName = "policy-change-review-$safeVersion-$timestamp.md"
$targetPath = Join-Path $outputDirAbs $fileName

$policyPathRel = To-RelativePath -AbsolutePath $policyPathAbs
$decisionPathRel = To-RelativePath -AbsolutePath $decisionPathAbs
$trendPathRel = To-RelativePath -AbsolutePath $trendPathAbs
$rollbackPathRel = To-RelativePath -AbsolutePath $rollbackPathAbs

$defaultThresholds = $policy.defaultThresholds
$releaseOverrides = $null
if ($policy.buildTypeOverrides) {
  $releaseOverrides = $policy.buildTypeOverrides.release
}
$escalationPolicy = $policy.escalationPolicy

$lines = New-Object System.Collections.Generic.List[string]
$lines.Add("# Policy Change Review Record")
$lines.Add("")
$lines.Add("# Auto Filled Metadata")
$lines.Add("")
$lines.Add("- Change ID: $changeId")
$lines.Add("- Version: $Version")
$lines.Add("- Created At: $displayTime")
$lines.Add("- Change Reason: $ChangeReason")
$lines.Add("- Baseline Decision Code: $decisionCode")
$lines.Add("- Baseline Risk Level: $riskLevel")
$lines.Add("- Baseline Threshold Consecutive Fail: $($defaultThresholds.consecutiveFailThreshold)")
$lines.Add("- Baseline Threshold Failure Rate Percent: $($defaultThresholds.failureRateThresholdPercent)")
$lines.Add("- Baseline Threshold Failure Rate Window: $($defaultThresholds.failureRateWindowSize)")
$lines.Add("- Baseline Threshold Min Samples: $($defaultThresholds.minSamplesForFailureRate)")
$lines.Add("- Baseline Threshold Daily Fail: $($defaultThresholds.dailyFailThreshold)")
$lines.Add("- Baseline Threshold Daily Pending: $($defaultThresholds.dailyPendingThreshold)")
$lines.Add("- Baseline Warning Escalation Runs: $($escalationPolicy.warningToCriticalAfterConsecutiveRuns)")
$lines.Add("- Baseline Hold Critical Runs: $($escalationPolicy.holdReleaseAfterConsecutiveCriticalRuns)")
$lines.Add("- Policy File: $policyPathRel")
$lines.Add("- Decision Hint File: $decisionPathRel")
$lines.Add("- Trend Report File: $trendPathRel")
$lines.Add("- Rollback Rules File: $rollbackPathRel")
$lines.Add("")
$lines.Add("## 1. Basic Info")
$lines.Add("")
$lines.Add("- Review ID: $changeId")
$lines.Add("- Version: $Version")
$lines.Add("- Created At: $displayTime")
$lines.Add("- Author:")
$lines.Add("- Reviewer:")
$lines.Add("- Reason: $ChangeReason")
$lines.Add("")
$lines.Add("## 2. Baseline Snapshot")
$lines.Add("")
$lines.Add("- Decision code: $decisionCode")
$lines.Add("- Risk level: $riskLevel")
$lines.Add("- Window failure rate: $windowFailureRate")
$lines.Add("- Consecutive failed records: $consecutiveFailed")
$lines.Add("- Today failed records: $todayFailed")
$lines.Add("")
$lines.Add("### 2.1 Default Thresholds")
$lines.Add("")
$lines.Add("- consecutiveFailThreshold: $($defaultThresholds.consecutiveFailThreshold)")
$lines.Add("- failureRateThresholdPercent: $($defaultThresholds.failureRateThresholdPercent)")
$lines.Add("- failureRateWindowSize: $($defaultThresholds.failureRateWindowSize)")
$lines.Add("- minSamplesForFailureRate: $($defaultThresholds.minSamplesForFailureRate)")
$lines.Add("- dailyFailThreshold: $($defaultThresholds.dailyFailThreshold)")
$lines.Add("- dailyPendingThreshold: $($defaultThresholds.dailyPendingThreshold)")
$lines.Add("")
$lines.Add("### 2.2 Release Overrides")
$lines.Add("")
if ($releaseOverrides) {
  $lines.Add("- failureRateThresholdPercent: $($releaseOverrides.failureRateThresholdPercent)")
  $lines.Add("- dailyPendingThreshold: $($releaseOverrides.dailyPendingThreshold)")
}
else {
  $lines.Add("- no release override configured")
}
$lines.Add("")
$lines.Add("### 2.3 Escalation Policy")
$lines.Add("")
$lines.Add("- warningToCriticalAfterConsecutiveRuns: $($escalationPolicy.warningToCriticalAfterConsecutiveRuns)")
$lines.Add("- holdReleaseAfterConsecutiveCriticalRuns: $($escalationPolicy.holdReleaseAfterConsecutiveCriticalRuns)")
$lines.Add("")
$lines.Add("## 3. Planned Changes")
$lines.Add("")
$lines.Add("- Scope (default/buildType/deviceGroup/escalation):")
$lines.Add("- Target fields:")
$lines.Add("- Before values:")
$lines.Add("- After values:")
$lines.Add("- Expected impact:")
$lines.Add("")
$lines.Add("## 4. Verification Plan")
$lines.Add("")
$lines.Add("- [ ] Run tools/update_release_reports.ps1 and verify report generation")
$lines.Add("- [ ] Compare DECISION_HINT.md before and after")
$lines.Add("- [ ] Compare TREND_REPORT.md before and after")
$lines.Add("- [ ] Run tools/run_release_gate.ps1 once and verify outputs")
$lines.Add("")
$lines.Add("## 5. Rollback Conditions")
$lines.Add("")
$lines.Add("- Rollback trigger:")
$lines.Add("- Rollback action (see rollback rules): $rollbackPathRel")
$lines.Add("- Owner:")
$lines.Add("")
$lines.Add("## 6. Review Conclusion")
$lines.Add("")
$lines.Add("- Approved:")
$lines.Add("- Risk:")
$lines.Add("- Notes:")

$finalContent = [string]::Join([Environment]::NewLine, $lines)
if ($DryRun) {
  Write-Host "Dry run only. Review record would be created at:" -ForegroundColor Yellow
  Write-Host $targetPath -ForegroundColor Yellow
  exit 0
}

if (-not (Test-Path $outputDirAbs)) {
  New-Item -ItemType Directory -Path $outputDirAbs | Out-Null
}

Set-Content -Path $targetPath -Value $finalContent -Encoding UTF8
Write-Host "Policy change review record created:" -ForegroundColor Green
Write-Host $targetPath -ForegroundColor Green

if ($OpenFile) {
  Start-Process $targetPath
}
