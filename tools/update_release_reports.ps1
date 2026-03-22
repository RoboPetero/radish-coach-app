param(
  [string]$RecordsDir = "release-records",
  [string]$OutputFile = "release-records/INDEX.md",
  [string]$DailySummaryFile = "release-records/DAILY_SUMMARY.md",
  [string]$TrendReportFile = "release-records/TREND_REPORT.md",
  [string]$DecisionHintFile = "release-records/DECISION_HINT.md",
  [string]$DashboardFile = "release-records/RELEASE_DASHBOARD.md",
  [string]$TuningSuggestionFile = "release-records/TUNING_SUGGESTIONS.md",
  [string]$PolicyDiffFile = "release-records/POLICY_CHANGE_DIFF.md",
  [string]$WeeklyReviewInputFile = "release-records/WEEKLY_REVIEW_INPUT.md",
  [string]$AlertArchiveIndexFile = "release-records/ALERT_ARCHIVE_INDEX.md",
  [string]$RiskHistoryFile = "release-records/RISK_SCORE_HISTORY.json",
  [string]$RiskAnomalyFile = "release-records/RISK_ANOMALY_ALERTS.md",
  [string]$AlertPolicyFile = "release-records/ALERT_POLICY.json",
  [string]$AlertStateFile = "release-records/ALERT_STATE.json",
  [int]$ConsecutiveFailThreshold = 2,
  [double]$FailureRateThresholdPercent = 50,
  [int]$FailureRateWindowSize = 5,
  [int]$MinSamplesForFailureRate = 3,
  [int]$DailyFailThreshold = 1,
  [int]$DailyPendingThreshold = 1,
  [int]$RiskHistoryMaxEntries = 200,
  [int]$RiskSpikeThreshold = 20,
  [int]$WeeklyRiskDeltaAlertThreshold = 15,
  [int]$VersionRiskDeltaAlertThreshold = 12,
  [switch]$SkipStateWrite = $false
)

$ErrorActionPreference = "Stop"
$repoRoot = Split-Path -Parent $PSScriptRoot
$alerts = @()

function Resolve-RepoPath([string]$PathInput) {
  if ([System.IO.Path]::IsPathRooted($PathInput)) { return $PathInput }
  return (Join-Path $repoRoot $PathInput)
}

function To-RelativePath([string]$AbsolutePath) {
  if ([string]::IsNullOrWhiteSpace($AbsolutePath)) { return "" }
  if ($AbsolutePath.StartsWith($repoRoot, [System.StringComparison]::OrdinalIgnoreCase)) {
    return $AbsolutePath.Substring($repoRoot.Length).TrimStart('\').Replace('\', '/')
  }
  return $AbsolutePath.Replace('\', '/')
}

function Read-MetadataValue([string]$Content, [string]$KeyName) {
  $m = [regex]::Match($Content, "(?m)^- $([regex]::Escape($KeyName))\s*(.+)$")
  if ($m.Success) { return $m.Groups[1].Value.Trim() }
  return ""
}

function Parse-DateSafe([string]$Value) {
  if ([string]::IsNullOrWhiteSpace($Value)) { return [datetime]::MinValue }
  $parsed = [datetime]::MinValue
  foreach ($fmt in @("yyyy-MM-dd HH:mm:ss", "yyyy/MM/dd HH:mm:ss")) {
    if ([datetime]::TryParseExact($Value, $fmt, $null, [System.Globalization.DateTimeStyles]::None, [ref]$parsed)) { return $parsed }
  }
  if ([datetime]::TryParse($Value, [ref]$parsed)) { return $parsed }
  return [datetime]::MinValue
}

function Load-JsonOrNull([string]$Path) {
  if (-not (Test-Path $Path)) { return $null }
  $raw = Get-Content -Path $Path -Raw -Encoding UTF8
  if ([string]::IsNullOrWhiteSpace($raw)) { return $null }
  return ($raw | ConvertFrom-Json)
}

function Save-Json([string]$Path, [object]$Value) {
  $dir = Split-Path -Parent $Path
  if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir | Out-Null }
  Set-Content -Path $Path -Value ($Value | ConvertTo-Json -Depth 10) -Encoding UTF8
}

function Write-Lines([string]$Path, [array]$Lines) {
  $dir = Split-Path -Parent $Path
  if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir | Out-Null }
  Set-Content -Path $Path -Value ([string]::Join([Environment]::NewLine, $Lines)) -Encoding UTF8
}

function Apply-ThresholdOverrides([hashtable]$Target, [object]$Source) {
  if ($null -eq $Source) { return }
  foreach ($name in @("consecutiveFailThreshold","failureRateThresholdPercent","failureRateWindowSize","minSamplesForFailureRate","dailyFailThreshold","dailyPendingThreshold")) {
    $v = $Source.$name
    if ($null -eq $v -or [string]::IsNullOrWhiteSpace("$v")) { continue }
    $Target[$name] = if ($name -eq "failureRateThresholdPercent") { [double]$v } else { [int]$v }
  }
}

function Add-Alert([string]$Severity, [string]$Rule, [string]$Message, [bool]$Escalated = $false) {
  $script:alerts += [PSCustomObject]@{ Severity = $Severity; Rule = $Rule; Message = $Message; Escalated = $Escalated }
}

function Convert-ToIntOrNull([string]$Value) {
  $tmp = 0
  if ([int]::TryParse("$Value", [ref]$tmp)) { return $tmp }
  return $null
}

function Convert-ToDoubleOrNull([string]$Value) {
  $tmp = 0.0
  if ([double]::TryParse("$Value", [System.Globalization.NumberStyles]::Any, [System.Globalization.CultureInfo]::InvariantCulture, [ref]$tmp)) { return $tmp }
  return $null
}

function New-PolicyDiffRow([string]$Field, [object]$Baseline, [object]$Current, [int]$Weight, [bool]$Percent) {
  $baselineText = if ($null -eq $Baseline) { "n/a" } else { "$Baseline" }
  $currentText = "$Current"
  $deltaText = "n/a"
  $changed = $false
  $status = "unknown"

  if ($null -ne $Baseline) {
    if ($Percent) {
      $deltaValue = [math]::Round(([double]$Current - [double]$Baseline), 2)
      $changed = [math]::Abs($deltaValue) -gt 0.0001
      $deltaText = "$deltaValue%"
    }
    else {
      $deltaValue = [int]$Current - [int]$Baseline
      $changed = $deltaValue -ne 0
      $deltaText = "$deltaValue"
    }
    $status = if ($changed) { "changed" } else { "same" }
  }

  return [PSCustomObject]@{
    Field = $Field
    Baseline = $baselineText
    Current = $currentText
    Delta = $deltaText
    Status = $status
    Weight = $Weight
    Changed = $changed
  }
}

function Get-AverageRiskScore([array]$Entries) {
  if ($null -eq $Entries -or $Entries.Count -eq 0) { return $null }
  $sum = 0.0
  foreach ($entry in $Entries) {
    $sum += [double]$entry.riskScore
  }
  return [math]::Round($sum / $Entries.Count, 2)
}

$recordsDirAbs = Resolve-RepoPath $RecordsDir
if (-not (Test-Path $recordsDirAbs)) { New-Item -ItemType Directory -Path $recordsDirAbs | Out-Null }
$recordFiles = @(
  Get-ChildItem -Path $recordsDirAbs -Filter "smoke-record-*.md" -Recurse -File |
    Where-Object { $_.FullName -notmatch "[\\/]+examples[\\/]+" }
)

$records = @()
foreach ($f in $recordFiles) {
  $content = Get-Content -Path $f.FullName -Raw -Encoding UTF8
  $version = Read-MetadataValue $content "Version:"
  $buildType = Read-MetadataValue $content "Build Type:"
  $buildTimeRaw = Read-MetadataValue $content "Build Time:"
  $gateResult = Read-MetadataValue $content "Gate Result:"
  $gateExecutedRaw = Read-MetadataValue $content "Gate Executed At:"
  $gateFailureStep = Read-MetadataValue $content "Gate Failure Step:"
  $device = Read-MetadataValue $content "Device:"
  if ([string]::IsNullOrWhiteSpace($version)) { $version = "unknown" }
  if ([string]::IsNullOrWhiteSpace($buildType)) { $buildType = "unknown" }
  if ([string]::IsNullOrWhiteSpace($gateResult)) { $gateResult = "pending" }
  if ([string]::IsNullOrWhiteSpace($gateFailureStep)) { $gateFailureStep = "none" }
  if ([string]::IsNullOrWhiteSpace($device)) { $device = "unknown" }
  $buildTime = Parse-DateSafe $buildTimeRaw
  $gateExecuted = Parse-DateSafe $gateExecutedRaw
  $sortTime = if ($buildTime -ne [datetime]::MinValue) { $buildTime } else { $f.LastWriteTime }
  $records += [PSCustomObject]@{
    Version = $version
    BuildType = $buildType
    BuildTimeRaw = if ($buildTime -eq [datetime]::MinValue) { "-" } else { $buildTime.ToString("yyyy-MM-dd HH:mm:ss") }
    GateResult = $gateResult.ToLowerInvariant()
    GateExecutedRaw = if ($gateExecuted -eq [datetime]::MinValue) { "-" } else { $gateExecuted.ToString("yyyy-MM-dd HH:mm:ss") }
    GateFailureStep = $gateFailureStep
    Device = $device
    RelativePath = To-RelativePath $f.FullName
    SortTime = $sortTime
    RecordDate = if ($buildTime -eq [datetime]::MinValue) { $f.LastWriteTime.Date } else { $buildTime.Date }
  }
}

$records = @($records | Sort-Object -Property SortTime -Descending)
$latest = if ($records.Count -gt 0) { $records[0] } else { $null }
$scopeBuildType = if ($latest) { $latest.BuildType.ToLowerInvariant() } else { "release" }
$scopeDevice = if ($latest) { $latest.Device } else { "unknown" }
$scopeDeviceGroup = "default"

$thresholds = @{
  consecutiveFailThreshold = $ConsecutiveFailThreshold
  failureRateThresholdPercent = $FailureRateThresholdPercent
  failureRateWindowSize = $FailureRateWindowSize
  minSamplesForFailureRate = $MinSamplesForFailureRate
  dailyFailThreshold = $DailyFailThreshold
  dailyPendingThreshold = $DailyPendingThreshold
}
$warningEscalateAfter = 2
$holdAfterCriticalRuns = 2

$policyAbs = Resolve-RepoPath $AlertPolicyFile
$policy = Load-JsonOrNull $policyAbs
$policyLoaded = $false
if ($policy) {
  $policyLoaded = $true
  Apply-ThresholdOverrides $thresholds $policy.defaultThresholds
  if ($policy.buildTypeOverrides) { Apply-ThresholdOverrides $thresholds $policy.buildTypeOverrides.$scopeBuildType }
  if ($policy.deviceGroupRules -and -not [string]::IsNullOrWhiteSpace($scopeDevice)) {
    $deviceLower = $scopeDevice.ToLowerInvariant()
    foreach ($rule in $policy.deviceGroupRules) {
      $matched = $false
      foreach ($p in @($rule.matchPatterns)) {
        if (-not [string]::IsNullOrWhiteSpace("$p") -and $deviceLower.Contains($p.ToString().ToLowerInvariant())) { $matched = $true; break }
      }
      if ($matched) {
        $scopeDeviceGroup = if ([string]::IsNullOrWhiteSpace("$($rule.name)")) { "custom" } else { "$($rule.name)" }
        Apply-ThresholdOverrides $thresholds $rule.thresholdOverrides
        break
      }
    }
  }
  if ($policy.escalationPolicy) {
    if ($policy.escalationPolicy.warningToCriticalAfterConsecutiveRuns -ne $null) { $warningEscalateAfter = [int]$policy.escalationPolicy.warningToCriticalAfterConsecutiveRuns }
    if ($policy.escalationPolicy.holdReleaseAfterConsecutiveCriticalRuns -ne $null) { $holdAfterCriticalRuns = [int]$policy.escalationPolicy.holdReleaseAfterConsecutiveCriticalRuns }
  }
}

$policyReviewDirAbs = Resolve-RepoPath "release-records/policy-reviews"
$tuningComparisonDirAbs = Resolve-RepoPath "release-records/tuning-comparisons"
$latestPolicyReviewFile = $null
$latestPolicyReviewRel = "-"
$latestPolicyReviewVersion = "-"
$latestPolicyReviewChangeId = "-"
$latestPolicyReviewCreatedAt = "-"
$latestPolicyReviewReason = "-"
$policyDiffRows = @()
$changedPolicyFields = @()
$policyImpactScore = 0
$policyImpactRiskScore = 0
$policyDiffAvailable = $false

if (Test-Path $policyReviewDirAbs) {
  $policyReviewFiles = @(
    Get-ChildItem -Path $policyReviewDirAbs -Filter "policy-change-review-*.md" -Recurse -File
  )
  if ($policyReviewFiles.Count -gt 0) {
    $latestPolicyReviewFile = $policyReviewFiles | Sort-Object -Property LastWriteTime -Descending | Select-Object -First 1
  }
}

if ($latestPolicyReviewFile) {
  $policyDiffAvailable = $true
  $latestPolicyReviewRel = To-RelativePath $latestPolicyReviewFile.FullName
  $policyReviewContent = Get-Content -Path $latestPolicyReviewFile.FullName -Raw -Encoding UTF8
  $latestPolicyReviewVersion = Read-MetadataValue $policyReviewContent "Version:"
  $latestPolicyReviewChangeId = Read-MetadataValue $policyReviewContent "Change ID:"
  $latestPolicyReviewCreatedAt = Read-MetadataValue $policyReviewContent "Created At:"
  $latestPolicyReviewReason = Read-MetadataValue $policyReviewContent "Change Reason:"
  if ([string]::IsNullOrWhiteSpace($latestPolicyReviewVersion)) { $latestPolicyReviewVersion = "-" }
  if ([string]::IsNullOrWhiteSpace($latestPolicyReviewChangeId)) { $latestPolicyReviewChangeId = "-" }
  if ([string]::IsNullOrWhiteSpace($latestPolicyReviewCreatedAt)) { $latestPolicyReviewCreatedAt = "-" }
  if ([string]::IsNullOrWhiteSpace($latestPolicyReviewReason)) { $latestPolicyReviewReason = "-" }

  $baselineConsecutiveFail = Convert-ToIntOrNull (Read-MetadataValue $policyReviewContent "Baseline Threshold Consecutive Fail:")
  if ($null -eq $baselineConsecutiveFail) { $baselineConsecutiveFail = Convert-ToIntOrNull (Read-MetadataValue $policyReviewContent "consecutiveFailThreshold:") }
  $baselineFailureRate = Convert-ToDoubleOrNull (Read-MetadataValue $policyReviewContent "Baseline Threshold Failure Rate Percent:")
  if ($null -eq $baselineFailureRate) { $baselineFailureRate = Convert-ToDoubleOrNull (Read-MetadataValue $policyReviewContent "failureRateThresholdPercent:") }
  $baselineFailureRateWindow = Convert-ToIntOrNull (Read-MetadataValue $policyReviewContent "Baseline Threshold Failure Rate Window:")
  if ($null -eq $baselineFailureRateWindow) { $baselineFailureRateWindow = Convert-ToIntOrNull (Read-MetadataValue $policyReviewContent "failureRateWindowSize:") }
  $baselineMinSamples = Convert-ToIntOrNull (Read-MetadataValue $policyReviewContent "Baseline Threshold Min Samples:")
  if ($null -eq $baselineMinSamples) { $baselineMinSamples = Convert-ToIntOrNull (Read-MetadataValue $policyReviewContent "minSamplesForFailureRate:") }
  $baselineDailyFail = Convert-ToIntOrNull (Read-MetadataValue $policyReviewContent "Baseline Threshold Daily Fail:")
  if ($null -eq $baselineDailyFail) { $baselineDailyFail = Convert-ToIntOrNull (Read-MetadataValue $policyReviewContent "dailyFailThreshold:") }
  $baselineDailyPending = Convert-ToIntOrNull (Read-MetadataValue $policyReviewContent "Baseline Threshold Daily Pending:")
  if ($null -eq $baselineDailyPending) { $baselineDailyPending = Convert-ToIntOrNull (Read-MetadataValue $policyReviewContent "dailyPendingThreshold:") }
  $baselineWarningEscalation = Convert-ToIntOrNull (Read-MetadataValue $policyReviewContent "Baseline Warning Escalation Runs:")
  if ($null -eq $baselineWarningEscalation) { $baselineWarningEscalation = Convert-ToIntOrNull (Read-MetadataValue $policyReviewContent "warningToCriticalAfterConsecutiveRuns:") }
  $baselineHoldCriticalRuns = Convert-ToIntOrNull (Read-MetadataValue $policyReviewContent "Baseline Hold Critical Runs:")
  if ($null -eq $baselineHoldCriticalRuns) { $baselineHoldCriticalRuns = Convert-ToIntOrNull (Read-MetadataValue $policyReviewContent "holdReleaseAfterConsecutiveCriticalRuns:") }

  $policyDiffRows += New-PolicyDiffRow -Field "consecutiveFailThreshold" -Baseline $baselineConsecutiveFail -Current $thresholds.consecutiveFailThreshold -Weight 8 -Percent $false
  $policyDiffRows += New-PolicyDiffRow -Field "failureRateThresholdPercent" -Baseline $baselineFailureRate -Current $thresholds.failureRateThresholdPercent -Weight 10 -Percent $true
  $policyDiffRows += New-PolicyDiffRow -Field "failureRateWindowSize" -Baseline $baselineFailureRateWindow -Current $thresholds.failureRateWindowSize -Weight 6 -Percent $false
  $policyDiffRows += New-PolicyDiffRow -Field "minSamplesForFailureRate" -Baseline $baselineMinSamples -Current $thresholds.minSamplesForFailureRate -Weight 5 -Percent $false
  $policyDiffRows += New-PolicyDiffRow -Field "dailyFailThreshold" -Baseline $baselineDailyFail -Current $thresholds.dailyFailThreshold -Weight 6 -Percent $false
  $policyDiffRows += New-PolicyDiffRow -Field "dailyPendingThreshold" -Baseline $baselineDailyPending -Current $thresholds.dailyPendingThreshold -Weight 6 -Percent $false
  $policyDiffRows += New-PolicyDiffRow -Field "warningToCriticalAfterConsecutiveRuns" -Baseline $baselineWarningEscalation -Current $warningEscalateAfter -Weight 7 -Percent $false
  $policyDiffRows += New-PolicyDiffRow -Field "holdReleaseAfterConsecutiveCriticalRuns" -Baseline $baselineHoldCriticalRuns -Current $holdAfterCriticalRuns -Weight 7 -Percent $false

  foreach ($row in $policyDiffRows) {
    if ($row.Changed) {
      $changedPolicyFields += $row.Field
      $policyImpactScore += [int]$row.Weight
    }
  }
}
$policyImpactRiskScore = [math]::Min(25, $policyImpactScore)

$latestTuningComparisonFile = $null
$latestTuningComparisonRel = "-"
$latestTuningComparisonVersion = "-"
$latestTuningRelatedReview = "-"
if (Test-Path $tuningComparisonDirAbs) {
  $comparisonFiles = @(
    Get-ChildItem -Path $tuningComparisonDirAbs -Filter "tuning-comparison-*.md" -Recurse -File
  )
  if ($comparisonFiles.Count -gt 0) {
    $latestTuningComparisonFile = $comparisonFiles | Sort-Object -Property LastWriteTime -Descending | Select-Object -First 1
  }
}
if ($latestTuningComparisonFile) {
  $latestTuningComparisonRel = To-RelativePath $latestTuningComparisonFile.FullName
  $comparisonContent = Get-Content -Path $latestTuningComparisonFile.FullName -Raw -Encoding UTF8
  $latestTuningComparisonVersion = Read-MetadataValue $comparisonContent "Version:"
  $latestTuningRelatedReview = Read-MetadataValue $comparisonContent "Related Review Record:"
  if ([string]::IsNullOrWhiteSpace($latestTuningComparisonVersion)) { $latestTuningComparisonVersion = "-" }
  if ([string]::IsNullOrWhiteSpace($latestTuningRelatedReview)) { $latestTuningRelatedReview = "-" }
}

$updatedAt = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
$today = (Get-Date).Date
$passCount = @($records | Where-Object { $_.GateResult -eq "passed" }).Count
$failCount = @($records | Where-Object { $_.GateResult -eq "failed" }).Count
$pendingCount = @($records | Where-Object { $_.GateResult -eq "pending" }).Count
$todayRecords = @($records | Where-Object { $_.RecordDate -eq $today } | Sort-Object -Property SortTime -Descending)
$todayFail = @($todayRecords | Where-Object { $_.GateResult -eq "failed" }).Count
$todayPending = @($todayRecords | Where-Object { $_.GateResult -eq "pending" }).Count
$grouped = $records | Group-Object -Property Version | Sort-Object -Property Name

$consecutiveFailed = 0
foreach ($r in $records) { if ($r.GateResult -eq "failed") { $consecutiveFailed++ } else { break } }
$windowRecords = @($records | Select-Object -First $thresholds.failureRateWindowSize)
$windowCount = $windowRecords.Count
$windowFailed = @($windowRecords | Where-Object { $_.GateResult -eq "failed" }).Count
$windowFailureRate = if ($windowCount -eq 0) { 0 } else { [math]::Round(($windowFailed * 100.0) / $windowCount, 2) }

if ($thresholds.consecutiveFailThreshold -gt 0 -and $consecutiveFailed -ge $thresholds.consecutiveFailThreshold) { Add-Alert "critical" "consecutive-failures" "Consecutive failures: $consecutiveFailed (threshold: $($thresholds.consecutiveFailThreshold))" }
if ($thresholds.failureRateWindowSize -gt 0 -and $windowCount -ge $thresholds.minSamplesForFailureRate -and $windowFailureRate -ge $thresholds.failureRateThresholdPercent) { Add-Alert "critical" "failure-rate" "Failure rate in recent $windowCount records: $windowFailureRate% (threshold: $($thresholds.failureRateThresholdPercent)%)" }
if ($thresholds.dailyFailThreshold -gt 0 -and $todayFail -ge $thresholds.dailyFailThreshold) { Add-Alert "warning" "daily-failures" "Failed records today: $todayFail (threshold: $($thresholds.dailyFailThreshold))" }
if ($thresholds.dailyPendingThreshold -gt 0 -and $todayPending -ge $thresholds.dailyPendingThreshold) { Add-Alert "warning" "daily-pending" "Pending records today: $todayPending (threshold: $($thresholds.dailyPendingThreshold))" }

$stateAbs = Resolve-RepoPath $AlertStateFile
$state = Load-JsonOrNull $stateAbs
$prevAlertRuns = if ($state -and $state.consecutiveAlertRuns -ne $null) { [int]$state.consecutiveAlertRuns } else { 0 }
$prevCriticalRuns = if ($state -and $state.consecutiveCriticalRuns -ne $null) { [int]$state.consecutiveCriticalRuns } else { 0 }
$prevRuleStreaks = @{}
if ($state -and $state.ruleStreaks) { foreach ($p in $state.ruleStreaks.PSObject.Properties) { $prevRuleStreaks[$p.Name] = [int]$p.Value } }
$triggeredRules = @($alerts | ForEach-Object { $_.Rule } | Select-Object -Unique)
$ruleUniverse = @($prevRuleStreaks.Keys + $triggeredRules | Select-Object -Unique)
$newRuleStreaks = @{}
foreach ($rule in $ruleUniverse) { $newRuleStreaks[$rule] = if ($triggeredRules -contains $rule) { (if ($prevRuleStreaks.ContainsKey($rule)) { [int]$prevRuleStreaks[$rule] } else { 0 }) + 1 } else { 0 } }
foreach ($a in $alerts) {
  if ($a.Severity -eq "warning") {
    $streak = if ($newRuleStreaks.ContainsKey($a.Rule)) { [int]$newRuleStreaks[$a.Rule] } else { 0 }
    if ($warningEscalateAfter -gt 0 -and $streak -ge $warningEscalateAfter) { $a.Severity = "critical"; $a.Escalated = $true; $a.Message = "$($a.Message) (auto escalated after $streak consecutive runs)" }
  }
}
$criticalAlerts = @($alerts | Where-Object { $_.Severity -eq "critical" }).Count
$warningAlerts = @($alerts | Where-Object { $_.Severity -eq "warning" }).Count
$newAlertRuns = if (($criticalAlerts + $warningAlerts) -gt 0) { $prevAlertRuns + 1 } else { 0 }
$newCriticalRuns = if ($criticalAlerts -gt 0) { $prevCriticalRuns + 1 } else { 0 }
if ($holdAfterCriticalRuns -gt 0 -and $newCriticalRuns -ge $holdAfterCriticalRuns -and $criticalAlerts -gt 0) { Add-Alert "critical" "critical-run-streak" "Critical alerts persisted for $newCriticalRuns consecutive runs (threshold: $holdAfterCriticalRuns)" $true }
$criticalAlerts = @($alerts | Where-Object { $_.Severity -eq "critical" }).Count
$warningAlerts = @($alerts | Where-Object { $_.Severity -eq "warning" }).Count
$decisionCode = if ($criticalAlerts -gt 0) { "hold_release" } elseif ($warningAlerts -gt 0) { "cautious_release" } else { "continue_release" }
$riskScoreFromAlerts = ($criticalAlerts * 30) + ($warningAlerts * 12)
$riskScoreFromFailureRate = [math]::Min(25, [math]::Round($windowFailureRate * 0.4, 2))
$riskScoreFromConsecutiveFailures = [math]::Min(15, ($consecutiveFailed * 5))
$riskScoreFromTodayFail = [math]::Min(10, ($todayFail * 5))
$riskScoreFromTodayPending = [math]::Min(8, ($todayPending * 2))
$riskScoreFromState = [math]::Min(8, ($newCriticalRuns * 2))
$riskScoreRuleVersion = "v1"
$riskScore = [int][math]::Round($riskScoreFromAlerts + $riskScoreFromFailureRate + $riskScoreFromConsecutiveFailures + $riskScoreFromTodayFail + $riskScoreFromTodayPending + $riskScoreFromState + $policyImpactRiskScore)
if ($riskScore -gt 100) { $riskScore = 100 }
$riskLevelByScore = if ($riskScore -ge 70) { "high" } elseif ($riskScore -ge 40) { "medium" } else { "low" }
$alertDerivedRiskLevel = if ($criticalAlerts -gt 0) { "high" } elseif ($warningAlerts -gt 0) { "medium" } else { "low" }
$riskLevel = if ($alertDerivedRiskLevel -eq "high" -or $riskLevelByScore -eq "high") { "high" } elseif ($alertDerivedRiskLevel -eq "medium" -or $riskLevelByScore -eq "medium") { "medium" } else { "low" }
$decisionSummary = if ($criticalAlerts -gt 0) { "Critical threshold alert triggered. Hold release and resolve blocking risks first." } elseif ($warningAlerts -gt 0) { "Warning threshold alert triggered. Proceed only with cautious gray release and manual review." } else { "No threshold alert triggered. Continue release workflow." }
if (-not $SkipStateWrite) { Save-Json $stateAbs ([ordered]@{ updatedAt = $updatedAt; policyFile = To-RelativePath $policyAbs; consecutiveAlertRuns = $newAlertRuns; consecutiveCriticalRuns = $newCriticalRuns; warningToCriticalAfterConsecutiveRuns = $warningEscalateAfter; holdReleaseAfterConsecutiveCriticalRuns = $holdAfterCriticalRuns; ruleStreaks = $newRuleStreaks }) }

$riskHistoryAbs = Resolve-RepoPath $RiskHistoryFile
$riskHistoryRaw = Load-JsonOrNull $riskHistoryAbs
$riskHistoryEntries = @()
if ($riskHistoryRaw) {
  if ($riskHistoryRaw.entries) {
    $riskHistoryEntries = @($riskHistoryRaw.entries)
  }
  elseif ($riskHistoryRaw -is [System.Array]) {
    $riskHistoryEntries = @($riskHistoryRaw)
  }
}

$historyVersion = if ($latest -and -not [string]::IsNullOrWhiteSpace("$($latest.Version)")) { "$($latest.Version)" } else { "none" }
$historyEntry = [PSCustomObject]@{
  timestamp = $updatedAt
  riskScore = [int]$riskScore
  riskLevel = $riskLevel
  scoreRiskLevel = $riskLevelByScore
  decisionCode = $decisionCode
  version = $historyVersion
  buildType = $scopeBuildType
  deviceGroup = $scopeDeviceGroup
  criticalAlerts = $criticalAlerts
  warningAlerts = $warningAlerts
  failCount = $failCount
  pendingCount = $pendingCount
  policyImpactScore = $policyImpactScore
}
$riskHistoryEntries = @($riskHistoryEntries + $historyEntry)
$riskHistoryEntries = @($riskHistoryEntries | Sort-Object { Parse-DateSafe "$($_.timestamp)" } -Descending)
if ($RiskHistoryMaxEntries -gt 0 -and $riskHistoryEntries.Count -gt $RiskHistoryMaxEntries) {
  $riskHistoryEntries = @($riskHistoryEntries | Select-Object -First $RiskHistoryMaxEntries)
}
Save-Json $riskHistoryAbs ([ordered]@{
  updatedAt = $updatedAt
  ruleVersion = $riskScoreRuleVersion
  entries = $riskHistoryEntries
})

$riskHistoryDisplay = To-RelativePath $riskHistoryAbs
$riskHistoryCount = $riskHistoryEntries.Count
$previousRiskEntry = if ($riskHistoryEntries.Count -gt 1) { $riskHistoryEntries[1] } else { $null }
$runOverRunDelta = $null
if ($previousRiskEntry) {
  $runOverRunDelta = [int]$riskScore - [int]$previousRiskEntry.riskScore
}
$runOverRunDeltaText = if ($null -eq $runOverRunDelta) { "n/a" } else { "$runOverRunDelta" }

$todayDate = (Get-Date).Date
$currentWeekStart = $todayDate.AddDays(-6)
$previousWeekStart = $todayDate.AddDays(-13)
$currentWeekEntries = @(
  $riskHistoryEntries | Where-Object {
    $d = Parse-DateSafe "$($_.timestamp)"
    $d -ne [datetime]::MinValue -and $d.Date -ge $currentWeekStart
  }
)
$previousWeekEntries = @(
  $riskHistoryEntries | Where-Object {
    $d = Parse-DateSafe "$($_.timestamp)"
    $d -ne [datetime]::MinValue -and $d.Date -ge $previousWeekStart -and $d.Date -lt $currentWeekStart
  }
)
$currentWeekAvgRisk = Get-AverageRiskScore $currentWeekEntries
$previousWeekAvgRisk = Get-AverageRiskScore $previousWeekEntries
$weeklyRiskDelta = $null
if ($null -ne $currentWeekAvgRisk -and $null -ne $previousWeekAvgRisk) {
  $weeklyRiskDelta = [math]::Round(($currentWeekAvgRisk - $previousWeekAvgRisk), 2)
}
$currentWeekAvgRiskText = if ($null -eq $currentWeekAvgRisk) { "n/a" } else { "$currentWeekAvgRisk" }
$previousWeekAvgRiskText = if ($null -eq $previousWeekAvgRisk) { "n/a" } else { "$previousWeekAvgRisk" }
$weeklyRiskDeltaText = if ($null -eq $weeklyRiskDelta) { "n/a" } else { "$weeklyRiskDelta" }

$validVersionHistoryEntries = @(
  $riskHistoryEntries | Where-Object {
    $v = "$($_.version)"
    -not [string]::IsNullOrWhiteSpace($v) -and $v -ne "none" -and $v -ne "-" -and $v -ne "unknown"
  }
)
$versionOrder = New-Object System.Collections.Generic.List[string]
foreach ($entry in $validVersionHistoryEntries) {
  $v = "$($entry.version)"
  if (-not $versionOrder.Contains($v)) {
    [void]$versionOrder.Add($v)
  }
}
$latestVersionForDelta = if ($versionOrder.Count -gt 0) { $versionOrder[0] } else { "-" }
$previousVersionForDelta = if ($versionOrder.Count -gt 1) { $versionOrder[1] } else { "-" }
$latestVersionAvgRisk = $null
$previousVersionAvgRisk = $null
if ($latestVersionForDelta -ne "-") {
  $latestVersionAvgRisk = Get-AverageRiskScore @($validVersionHistoryEntries | Where-Object { "$($_.version)" -eq $latestVersionForDelta })
}
if ($previousVersionForDelta -ne "-") {
  $previousVersionAvgRisk = Get-AverageRiskScore @($validVersionHistoryEntries | Where-Object { "$($_.version)" -eq $previousVersionForDelta })
}
$versionRiskDelta = $null
if ($null -ne $latestVersionAvgRisk -and $null -ne $previousVersionAvgRisk) {
  $versionRiskDelta = [math]::Round(($latestVersionAvgRisk - $previousVersionAvgRisk), 2)
}
$latestVersionAvgRiskText = if ($null -eq $latestVersionAvgRisk) { "n/a" } else { "$latestVersionAvgRisk" }
$previousVersionAvgRiskText = if ($null -eq $previousVersionAvgRisk) { "n/a" } else { "$previousVersionAvgRisk" }
$versionRiskDeltaText = if ($null -eq $versionRiskDelta) { "n/a" } else { "$versionRiskDelta" }

$riskAnomalies = @()
if ($null -ne $runOverRunDelta -and [math]::Abs([double]$runOverRunDelta) -ge $RiskSpikeThreshold) {
  $severity = if ($runOverRunDelta -gt 0) { "critical" } else { "warning" }
  $riskAnomalies += [PSCustomObject]@{
    Severity = $severity
    Rule = "run-over-run-delta"
    Message = "Risk score changed by $runOverRunDelta compared to previous run (threshold: $RiskSpikeThreshold)."
  }
}
if ($null -ne $weeklyRiskDelta -and [math]::Abs([double]$weeklyRiskDelta) -ge $WeeklyRiskDeltaAlertThreshold) {
  $severity = if ($weeklyRiskDelta -gt 0) { "critical" } else { "warning" }
  $riskAnomalies += [PSCustomObject]@{
    Severity = $severity
    Rule = "weekly-risk-delta"
    Message = "Current week average risk delta is $weeklyRiskDelta (threshold: $WeeklyRiskDeltaAlertThreshold)."
  }
}
if ($null -ne $versionRiskDelta -and [math]::Abs([double]$versionRiskDelta) -ge $VersionRiskDeltaAlertThreshold) {
  $severity = if ($versionRiskDelta -gt 0) { "critical" } else { "warning" }
  $riskAnomalies += [PSCustomObject]@{
    Severity = $severity
    Rule = "version-risk-delta"
    Message = "Version average risk delta is $versionRiskDelta between $latestVersionForDelta and $previousVersionForDelta (threshold: $VersionRiskDeltaAlertThreshold)."
  }
}
if ($riskScore -ge 85) {
  $riskAnomalies += [PSCustomObject]@{
    Severity = "critical"
    Rule = "high-risk-score"
    Message = "Current risk score is $riskScore (>=85). Immediate release review required."
  }
}
$riskAnomalyCount = $riskAnomalies.Count
$riskAnomalyState = if ($riskAnomalyCount -gt 0) { "triggered" } else { "none" }
$riskAnomalyAbs = Resolve-RepoPath $RiskAnomalyFile
$riskAnomalyDisplay = To-RelativePath $riskAnomalyAbs

$policyStatus = if ($policyLoaded) { "loaded" } else { "fallback-defaults" }
$policyDisplay = To-RelativePath $policyAbs
$stateDisplay = To-RelativePath $stateAbs
$policyDiffDisplay = To-RelativePath (Resolve-RepoPath $PolicyDiffFile)
$weeklyReviewInputDisplay = To-RelativePath (Resolve-RepoPath $WeeklyReviewInputFile)
$alertArchiveIndexDisplay = To-RelativePath (Resolve-RepoPath $AlertArchiveIndexFile)
$weeklyReviewOutputTemplateDisplay = To-RelativePath (Resolve-RepoPath "release-records/WEEKLY_REVIEW_OUTPUT_TEMPLATE.md")
$weeklyReviewSummaryDisplay = To-RelativePath (Resolve-RepoPath "release-records/WEEKLY_REVIEW_SUMMARY.md")
$weeklyActionTrackerDisplay = To-RelativePath (Resolve-RepoPath "release-records/WEEKLY_ACTION_TRACKER.md")
$weeklyOwnerViewDisplay = To-RelativePath (Resolve-RepoPath "release-records/WEEKLY_REVIEW_OWNER_VIEW.md")
$weeklyOwnerSlaPolicyDisplay = To-RelativePath (Resolve-RepoPath "release-records/WEEKLY_OWNER_SLA_POLICY.json")
$weeklyOwnerSlaAlertDisplay = To-RelativePath (Resolve-RepoPath "release-records/WEEKLY_OWNER_SLA_ALERTS.md")
$weeklyOwnerAckPolicyDisplay = To-RelativePath (Resolve-RepoPath "release-records/WEEKLY_OWNER_ACK_POLICY.json")
$weeklyOwnerAckStateDisplay = To-RelativePath (Resolve-RepoPath "release-records/WEEKLY_OWNER_ACK_STATE.json")
$weeklyOwnerAckTrackerDisplay = To-RelativePath (Resolve-RepoPath "release-records/WEEKLY_OWNER_ACK_TRACKER.md")
$weeklyOverdueAlertDisplay = To-RelativePath (Resolve-RepoPath "release-records/WEEKLY_REVIEW_OVERDUE_ALERTS.md")
$weeklyMetricsDisplay = To-RelativePath (Resolve-RepoPath "release-records/WEEKLY_REVIEW_METRICS.json")
$weeklyGatePolicyDisplay = To-RelativePath (Resolve-RepoPath "release-records/WEEKLY_REVIEW_GATE_POLICY.json")
$weeklyGateResultDisplay = To-RelativePath (Resolve-RepoPath "release-records/WEEKLY_REVIEW_GATE_RESULT.md")
$alertRetroTemplateDisplay = To-RelativePath (Resolve-RepoPath "release-records/ALERT_RETROSPECTIVE_TEMPLATE.md")

$indexLines = @("# Release Record Index","","Generated at: $updatedAt","","- Total records: $($records.Count)","- Passed: $passCount","- Failed: $failCount","- Pending: $pendingCount","","## Decision Snapshot","","- Decision code: $decisionCode","- Risk level: $riskLevel","- Recommendation: $decisionSummary","- Policy: $policyDisplay ($policyStatus)","- Scope build type: $scopeBuildType","- Scope device group: $scopeDeviceGroup","","## Records","","| Version | Build Type | Build Time | Gate Result | Gate Executed At | File |","| --- | --- | --- | --- | --- | --- |")
if ($records.Count -eq 0) { $indexLines += "| - | - | - | - | - | - |" } else { foreach ($r in $records) { $indexLines += "| $($r.Version) | $($r.BuildType) | $($r.BuildTimeRaw) | $($r.GateResult) | $($r.GateExecutedRaw) | ``$($r.RelativePath)`` |" } }
$indexLines += @("","## Version Summary","")
if ($grouped.Count -eq 0) { $indexLines += "- No release records yet." } else { foreach ($g in $grouped) { $indexLines += "- $($g.Name): total=$($g.Count), passed=$(@($g.Group | Where-Object GateResult -eq "passed").Count), failed=$(@($g.Group | Where-Object GateResult -eq "failed").Count), pending=$(@($g.Group | Where-Object GateResult -eq "pending").Count)" } }
$indexLines += @(
  "",
  "## Risk Scoring Snapshot",
  "",
  "- Risk score: $riskScore/100",
  "- Score risk level: $riskLevelByScore",
  "- Final risk level: $riskLevel",
  "- Policy impact score: $policyImpactScore",
  "- Policy diff report: $policyDiffDisplay",
  "- Risk history file: $riskHistoryDisplay",
  "- Current week avg risk: $currentWeekAvgRiskText",
  "- Previous week avg risk: $previousWeekAvgRiskText",
  "- Weekly risk delta: $weeklyRiskDeltaText",
  "- Run-over-run risk delta: $runOverRunDeltaText",
  "- Risk anomaly state: $riskAnomalyState",
  "- Risk anomaly report: $riskAnomalyDisplay"
)
Write-Lines (Resolve-RepoPath $OutputFile) $indexLines
Write-Host "Release record index updated:" -ForegroundColor Green
Write-Host (Resolve-RepoPath $OutputFile) -ForegroundColor Green

$dailyLines = @("# Release Daily Summary","","Date: $((Get-Date).ToString("yyyy-MM-dd"))","Generated at: $updatedAt","","- Total records today: $($todayRecords.Count)","- Passed: $(@($todayRecords | Where-Object GateResult -eq "passed").Count)","- Failed: $todayFail","- Pending: $todayPending","","## Decision Hint","","- Decision code: $decisionCode","- Risk level: $riskLevel","- Recommendation: $decisionSummary","- Critical alerts: $criticalAlerts","- Warning alerts: $warningAlerts","","## Today Records","","| Version | Build Type | Build Time | Gate Result | Failure Step | File |","| --- | --- | --- | --- | --- | --- |")
if ($todayRecords.Count -eq 0) { $dailyLines += "| - | - | - | - | - | - |" } else { foreach ($r in $todayRecords) { $dailyLines += "| $($r.Version) | $($r.BuildType) | $($r.BuildTimeRaw) | $($r.GateResult) | $($r.GateFailureStep) | ``$($r.RelativePath)`` |" } }
$dailyLines += @("","## Triggered Alerts","")
if ($alerts.Count -eq 0) { $dailyLines += "- No threshold alerts." } else { foreach ($a in $alerts) { $dailyLines += "- [$($a.Severity)] $($a.Rule): $($a.Message)" } }
$dailyLines += @(
  "",
  "## Risk Scoring",
  "",
  "- Risk score: $riskScore/100",
  "- Score risk level: $riskLevelByScore",
  "- Final risk level: $riskLevel",
  "- Policy impact score: $policyImpactScore",
  "- Policy diff report: $policyDiffDisplay",
  "- Risk history file: $riskHistoryDisplay",
  "- Current week avg risk: $currentWeekAvgRiskText",
  "- Previous week avg risk: $previousWeekAvgRiskText",
  "- Weekly risk delta: $weeklyRiskDeltaText",
  "- Run-over-run risk delta: $runOverRunDeltaText",
  "- Risk anomaly state: $riskAnomalyState",
  "- Risk anomaly report: $riskAnomalyDisplay"
)
$dailyLines += @(
  "",
  "## Risk Anomaly Alerts",
  ""
)
if ($riskAnomalies.Count -eq 0) {
  $dailyLines += "- No risk anomaly alerts."
}
else {
  foreach ($item in $riskAnomalies) {
    $dailyLines += "- [$($item.Severity)] $($item.Rule): $($item.Message)"
  }
}
Write-Lines (Resolve-RepoPath $DailySummaryFile) $dailyLines
Write-Host "Release daily summary updated:" -ForegroundColor Green
Write-Host (Resolve-RepoPath $DailySummaryFile) -ForegroundColor Green

$trendLines = @("# Release Trend Report","","Generated at: $updatedAt","","## Overall Stats","","- Total records: $($records.Count)","- Passed: $passCount","- Failed: $failCount","- Pending: $pendingCount","","## Decision Hint","","- Decision code: $decisionCode","- Risk level: $riskLevel","- Recommendation: $decisionSummary","- Critical alerts: $criticalAlerts","- Warning alerts: $warningAlerts","","## Per-Version Trend","","| Version | Total | Passed | Failed | Pending | Latest Build Time |","| --- | --- | --- | --- | --- | --- |")
if ($grouped.Count -eq 0) { $trendLines += "| - | - | - | - | - | - |" } else { foreach ($g in $grouped) { $latestRow = ($g.Group | Sort-Object SortTime -Descending | Select-Object -First 1); $trendLines += "| $($g.Name) | $($g.Count) | $(@($g.Group | Where-Object GateResult -eq "passed").Count) | $(@($g.Group | Where-Object GateResult -eq "failed").Count) | $(@($g.Group | Where-Object GateResult -eq "pending").Count) | $($latestRow.BuildTimeRaw) |" } }
$trendLines += @("","## Recent 7-Day Trend","","| Date | Total | Passed | Failed | Pending |","| --- | --- | --- | --- | --- |")
$recent = @($records | Where-Object { $_.RecordDate -ge (Get-Date).Date.AddDays(-6) })
if ($recent.Count -eq 0) { $trendLines += "| - | - | - | - | - |" } else { foreach ($d in ($recent | Group-Object { $_.RecordDate.ToString("yyyy-MM-dd") } | Sort-Object Name)) { $trendLines += "| $($d.Name) | $($d.Count) | $(@($d.Group | Where-Object GateResult -eq "passed").Count) | $(@($d.Group | Where-Object GateResult -eq "failed").Count) | $(@($d.Group | Where-Object GateResult -eq "pending").Count) |" } }
$trendLines += @("","## Failure Step Distribution","")
$failed = @($records | Where-Object GateResult -eq "failed")
if ($failed.Count -eq 0) { $trendLines += "- No failed release records yet." } else { foreach ($s in ($failed | Group-Object GateFailureStep | Sort-Object Count -Descending)) { $trendLines += "- $($s.Name): $($s.Count)" } }
$trendLines += @("","## Alert Rules Snapshot","","- Policy: $policyDisplay ($policyStatus)","- Scope build type: $scopeBuildType","- Scope device group: $scopeDeviceGroup","- Scope device: $scopeDevice","- Consecutive fail threshold: $($thresholds.consecutiveFailThreshold)","- Failure rate threshold: $($thresholds.failureRateThresholdPercent)%","- Failure rate window size: $($thresholds.failureRateWindowSize)","- Failure rate minimum samples: $($thresholds.minSamplesForFailureRate)","- Daily fail threshold: $($thresholds.dailyFailThreshold)","- Daily pending threshold: $($thresholds.dailyPendingThreshold)","- Warning escalation runs: $warningEscalateAfter","- Hold-release critical run threshold: $holdAfterCriticalRuns","","## Alert State Snapshot","","- State file: $stateDisplay","- Consecutive alert runs: $newAlertRuns","- Consecutive critical runs: $newCriticalRuns","","## Triggered Alerts","")
if ($alerts.Count -eq 0) { $trendLines += "- No threshold alerts." } else { foreach ($a in $alerts) { $trendLines += "- [$($a.Severity)] $($a.Rule): $($a.Message)" } }
$trendLines += @(
  "",
  "## Risk Scoring",
  "",
  "- Risk score: $riskScore/100",
  "- Score risk level: $riskLevelByScore",
  "- Final risk level: $riskLevel",
  "- Rule version: $riskScoreRuleVersion",
  "- Policy impact score: $policyImpactScore",
  "- Policy diff report: $policyDiffDisplay",
  "- Risk history file: $riskHistoryDisplay",
  "- Risk history entries: $riskHistoryCount",
  "- Current week avg risk: $currentWeekAvgRiskText",
  "- Previous week avg risk: $previousWeekAvgRiskText",
  "- Weekly risk delta: $weeklyRiskDeltaText",
  "- Latest version avg risk ($latestVersionForDelta): $latestVersionAvgRiskText",
  "- Previous version avg risk ($previousVersionForDelta): $previousVersionAvgRiskText",
  "- Version risk delta: $versionRiskDeltaText",
  "- Run-over-run risk delta: $runOverRunDeltaText",
  "- Risk anomaly state: $riskAnomalyState",
  "- Risk anomaly report: $riskAnomalyDisplay"
)
$trendLines += @(
  "",
  "## Risk Anomaly Alerts",
  ""
)
if ($riskAnomalies.Count -eq 0) {
  $trendLines += "- No risk anomaly alerts."
}
else {
  foreach ($item in $riskAnomalies) {
    $trendLines += "- [$($item.Severity)] $($item.Rule): $($item.Message)"
  }
}
Write-Lines (Resolve-RepoPath $TrendReportFile) $trendLines
Write-Host "Release trend report updated:" -ForegroundColor Green
Write-Host (Resolve-RepoPath $TrendReportFile) -ForegroundColor Green

$decisionLines = @("# Release Decision Hint","","Generated at: $updatedAt","","## Decision","","- Decision code: $decisionCode","- Risk level: $riskLevel","- Recommendation: $decisionSummary","","## Context Snapshot","","- Total records: $($records.Count)","- Passed: $passCount","- Failed: $failCount","- Pending: $pendingCount","- Today records: $($todayRecords.Count)","- Today failed: $todayFail","- Today pending: $todayPending","- Consecutive failed records: $consecutiveFailed","- Recent window size: $windowCount","- Recent window failed: $windowFailed","- Recent window failure rate: $windowFailureRate%","- Scope build type: $scopeBuildType","- Scope device group: $scopeDeviceGroup","- Scope device: $scopeDevice","","## Alert Rules","","- Policy: $policyDisplay ($policyStatus)","- State file: $stateDisplay","- Consecutive fail threshold: $($thresholds.consecutiveFailThreshold)","- Failure rate threshold: $($thresholds.failureRateThresholdPercent)%","- Failure rate window size: $($thresholds.failureRateWindowSize)","- Failure rate minimum samples: $($thresholds.minSamplesForFailureRate)","- Daily fail threshold: $($thresholds.dailyFailThreshold)","- Daily pending threshold: $($thresholds.dailyPendingThreshold)","- Warning escalation runs: $warningEscalateAfter","- Hold-release critical run threshold: $holdAfterCriticalRuns","","## Alert State","","- Consecutive alert runs: $newAlertRuns","- Consecutive critical runs: $newCriticalRuns","","## Triggered Alerts","")
if ($alerts.Count -eq 0) { $decisionLines += "- No threshold alerts." } else { foreach ($a in $alerts) { $decisionLines += "- [$($a.Severity)] $($a.Rule): $($a.Message)" } }
$decisionLines += @(
  "",
  "## Risk Scoring",
  "",
  "- Risk score: $riskScore/100",
  "- Score risk level: $riskLevelByScore",
  "- Final risk level: $riskLevel",
  "- Rule version: $riskScoreRuleVersion",
  "- Alerts contribution: $riskScoreFromAlerts",
  "- Failure rate contribution: $riskScoreFromFailureRate",
  "- Consecutive failures contribution: $riskScoreFromConsecutiveFailures",
  "- Daily fail contribution: $riskScoreFromTodayFail",
  "- Daily pending contribution: $riskScoreFromTodayPending",
  "- Critical streak contribution: $riskScoreFromState",
  "- Policy diff contribution: $policyImpactRiskScore",
  "- Current week avg risk: $currentWeekAvgRiskText",
  "- Previous week avg risk: $previousWeekAvgRiskText",
  "- Weekly risk delta: $weeklyRiskDeltaText",
  "- Latest version avg risk ($latestVersionForDelta): $latestVersionAvgRiskText",
  "- Previous version avg risk ($previousVersionForDelta): $previousVersionAvgRiskText",
  "- Version risk delta: $versionRiskDeltaText",
  "- Run-over-run risk delta: $runOverRunDeltaText",
  "- Risk history file: $riskHistoryDisplay",
  "",
  "## Policy Diff Snapshot",
  "",
  "- Policy diff report: $policyDiffDisplay",
  "- Policy impact score: $policyImpactScore",
  "- Latest policy review: $latestPolicyReviewRel",
  "- Latest tuning comparison: $latestTuningComparisonRel",
  "",
  "## Risk Anomaly Alerts",
  "",
  "- Risk anomaly state: $riskAnomalyState",
  "- Risk anomaly report: $riskAnomalyDisplay"
)
if ($riskAnomalies.Count -eq 0) {
  $decisionLines += "- No risk anomaly alerts."
}
else {
  foreach ($item in $riskAnomalies) {
    $decisionLines += "- [$($item.Severity)] $($item.Rule): $($item.Message)"
  }
}
Write-Lines (Resolve-RepoPath $DecisionHintFile) $decisionLines
Write-Host "Release decision hint updated:" -ForegroundColor Green
Write-Host (Resolve-RepoPath $DecisionHintFile) -ForegroundColor Green

$policyDiffLines = @(
  "# Policy Change Diff Report",
  "",
  "Generated at: $updatedAt",
  "",
  "## Overview",
  "",
  "- Policy file: $policyDisplay ($policyStatus)",
  "- Scope build type: $scopeBuildType",
  "- Scope device group: $scopeDeviceGroup",
  "- Scope device: $scopeDevice",
  "- Latest policy review: $latestPolicyReviewRel",
  "- Latest policy review version: $latestPolicyReviewVersion",
  "- Latest policy review change id: $latestPolicyReviewChangeId",
  "- Latest policy review created at: $latestPolicyReviewCreatedAt",
  "- Latest policy review reason: $latestPolicyReviewReason",
  "- Latest tuning comparison: $latestTuningComparisonRel",
  "- Latest tuning comparison version: $latestTuningComparisonVersion",
  "- Latest tuning comparison related review: $latestTuningRelatedReview",
  "- Policy change impact score: $policyImpactScore",
  "- Policy impact contribution in risk score: $policyImpactRiskScore/25",
  "- Changed fields count: $($changedPolicyFields.Count)",
  "- Risk history file: $riskHistoryDisplay",
  "- Current week avg risk: $currentWeekAvgRiskText",
  "- Previous week avg risk: $previousWeekAvgRiskText",
  "- Weekly risk delta: $weeklyRiskDeltaText",
  "- Version risk delta: $versionRiskDeltaText",
  "- Risk anomaly report: $riskAnomalyDisplay",
  "",
  "## Threshold Diff",
  "",
  "| Field | Baseline | Current | Delta | Status | Weight |",
  "| --- | --- | --- | --- | --- | --- |"
)

if (-not $policyDiffAvailable -or $policyDiffRows.Count -eq 0) {
  $policyDiffLines += "| - | - | - | - | no_review_record | - |"
}
else {
  foreach ($row in $policyDiffRows) {
    $policyDiffLines += "| $($row.Field) | $($row.Baseline) | $($row.Current) | $($row.Delta) | $($row.Status) | $($row.Weight) |"
  }
}

$policyDiffLines += @(
  "",
  "## Risk Scoring Rule (v1)",
  "",
  "- Formula: alerts + failure rate + consecutive failures + daily fail/pending + critical streak + policy impact",
  "- Alerts: critical*30 + warning*12",
  "- Failure rate: min(25, failureRatePercent * 0.4)",
  "- Consecutive failures: min(15, consecutiveFailed * 5)",
  "- Daily fail: min(10, todayFail * 5)",
  "- Daily pending: min(8, todayPending * 2)",
  "- Critical streak: min(8, consecutiveCriticalRuns * 2)",
  "- Policy impact: min(25, policyImpactScore)",
  "",
  "## Summary",
  ""
)

if ($changedPolicyFields.Count -eq 0) {
  $policyDiffLines += "- No detected threshold diff against latest policy review baseline."
}
else {
  $policyDiffLines += "- Changed fields: $($changedPolicyFields -join ', ')"
}

Write-Lines (Resolve-RepoPath $PolicyDiffFile) $policyDiffLines
Write-Host "Policy change diff report updated:" -ForegroundColor Green
Write-Host (Resolve-RepoPath $PolicyDiffFile) -ForegroundColor Green

$riskAnomalyLines = @(
  "# Risk Anomaly Alerts",
  "",
  "Generated at: $updatedAt",
  "",
  "## Current Snapshot",
  "",
  "- Risk score: $riskScore/100",
  "- Risk level: $riskLevel",
  "- Decision code: $decisionCode",
  "- Risk history file: $riskHistoryDisplay",
  "- Risk history entries: $riskHistoryCount",
  "- Current week avg risk: $currentWeekAvgRiskText",
  "- Previous week avg risk: $previousWeekAvgRiskText",
  "- Weekly risk delta: $weeklyRiskDeltaText",
  "- Latest version avg risk ($latestVersionForDelta): $latestVersionAvgRiskText",
  "- Previous version avg risk ($previousVersionForDelta): $previousVersionAvgRiskText",
  "- Version risk delta: $versionRiskDeltaText",
  "- Run-over-run risk delta: $runOverRunDeltaText",
  "- Alert thresholds: run=$RiskSpikeThreshold, weekly=$WeeklyRiskDeltaAlertThreshold, version=$VersionRiskDeltaAlertThreshold",
  "",
  "## Triggered Anomalies",
  ""
)

if ($riskAnomalies.Count -eq 0) {
  $riskAnomalyLines += "- No risk anomaly alerts."
}
else {
  foreach ($item in $riskAnomalies) {
    $riskAnomalyLines += "- [$($item.Severity)] $($item.Rule): $($item.Message)"
  }
}

Write-Lines $riskAnomalyAbs $riskAnomalyLines
Write-Host "Risk anomaly alerts updated:" -ForegroundColor Green
Write-Host $riskAnomalyAbs -ForegroundColor Green

$weeklyHistoryRunCount = $currentWeekEntries.Count
$weeklyHoldRuns = @($currentWeekEntries | Where-Object { "$($_.decisionCode)" -eq "hold_release" }).Count
$weeklyHighRiskRuns = @($currentWeekEntries | Where-Object { "$($_.riskLevel)" -eq "high" }).Count
$weeklyMediumRiskRuns = @($currentWeekEntries | Where-Object { "$($_.riskLevel)" -eq "medium" }).Count
$weeklyLowRiskRuns = @($currentWeekEntries | Where-Object { "$($_.riskLevel)" -eq "low" }).Count
$weeklyMaxRisk = if ($weeklyHistoryRunCount -gt 0) { [int](@($currentWeekEntries | Sort-Object { [int]$_.riskScore } -Descending | Select-Object -First 1)[0].riskScore) } else { $null }
$weeklyMinRisk = if ($weeklyHistoryRunCount -gt 0) { [int](@($currentWeekEntries | Sort-Object { [int]$_.riskScore } | Select-Object -First 1)[0].riskScore) } else { $null }
$weeklyMaxRiskText = if ($null -eq $weeklyMaxRisk) { "n/a" } else { "$weeklyMaxRisk" }
$weeklyMinRiskText = if ($null -eq $weeklyMinRisk) { "n/a" } else { "$weeklyMinRisk" }
$weekStartText = $currentWeekStart.ToString("yyyy-MM-dd")
$weekEndText = $todayDate.ToString("yyyy-MM-dd")

$weeklyReviewLines = @(
  "# Weekly Release Review Input",
  "",
  "Generated at: $updatedAt",
  "Window: $weekStartText to $weekEndText",
  "",
  "## Input Snapshot",
  "",
  "- Current decision code: $decisionCode",
  "- Current risk level: $riskLevel",
  "- Current risk score: $riskScore/100",
  "- Current week average risk: $currentWeekAvgRiskText",
  "- Previous week average risk: $previousWeekAvgRiskText",
  "- Weekly risk delta: $weeklyRiskDeltaText",
  "- Latest version average risk ($latestVersionForDelta): $latestVersionAvgRiskText",
  "- Previous version average risk ($previousVersionForDelta): $previousVersionAvgRiskText",
  "- Version risk delta: $versionRiskDeltaText",
  "- Run-over-run risk delta: $runOverRunDeltaText",
  "- Risk anomaly count (current run): $riskAnomalyCount",
  "- Alert anomaly state: $riskAnomalyState",
  "",
  "## Weekly Risk Metrics",
  "",
  "- Weekly run count: $weeklyHistoryRunCount",
  "- Weekly risk max: $weeklyMaxRiskText",
  "- Weekly risk min: $weeklyMinRiskText",
  "- Weekly hold_release runs: $weeklyHoldRuns",
  "- Weekly high/medium/low risk runs: $weeklyHighRiskRuns/$weeklyMediumRiskRuns/$weeklyLowRiskRuns",
  "",
  "## Required Input Artifacts",
  "",
  "- $policyDiffDisplay",
  "- $riskAnomalyDisplay",
  "- $riskHistoryDisplay",
  "- release-records/DECISION_HINT.md",
  "- release-records/DAILY_SUMMARY.md",
  "- release-records/TREND_REPORT.md",
  "- release-records/RELEASE_DASHBOARD.md",
  "- $weeklyReviewSummaryDisplay",
  "- $weeklyActionTrackerDisplay",
  "- $weeklyOwnerViewDisplay",
  "- $weeklyOwnerSlaAlertDisplay",
  "- $weeklyOwnerSlaPolicyDisplay",
  "- $weeklyOwnerAckTrackerDisplay",
  "- $weeklyOwnerAckPolicyDisplay",
  "- $weeklyOwnerAckStateDisplay",
  "- $weeklyOverdueAlertDisplay",
  "- $weeklyMetricsDisplay",
  "- $weeklyGatePolicyDisplay",
  "- $weeklyGateResultDisplay",
  "- $alertArchiveIndexDisplay",
  "",
  "## Weekly Review Output Checklist",
  "",
  "- Fill output template: $weeklyReviewOutputTemplateDisplay",
  "- If anomaly occurred, fill retrospective template: $alertRetroTemplateDisplay",
  "- Include top 3 risks with owner and due date",
  "- Include threshold tuning decision (keep/tighten/relax) with evidence",
  "- Include follow-up action tracking IDs",
  "",
  "## Current Run Anomalies",
  ""
)
if ($riskAnomalies.Count -eq 0) {
  $weeklyReviewLines += "- No risk anomaly alerts in current run."
}
else {
  foreach ($item in $riskAnomalies) {
    $weeklyReviewLines += "- [$($item.Severity)] $($item.Rule): $($item.Message)"
  }
}

Write-Lines (Resolve-RepoPath $WeeklyReviewInputFile) $weeklyReviewLines
Write-Host "Weekly review input updated:" -ForegroundColor Green
Write-Host (Resolve-RepoPath $WeeklyReviewInputFile) -ForegroundColor Green

$alertArchiveIndexAbs = Resolve-RepoPath $AlertArchiveIndexFile
if (-not (Test-Path $alertArchiveIndexAbs)) {
  $alertArchivePlaceholder = @(
    "# Alert Archive Index",
    "",
    "Generated at: $updatedAt",
    "",
    "No alert archive snapshots yet.",
    "",
    "Run this command to generate the first snapshot:",
    '- `tools/archive_release_alerts.ps1 -ReleaseRecordPath <release-record>`'
  )
  Write-Lines $alertArchiveIndexAbs $alertArchivePlaceholder
  Write-Host "Alert archive index initialized:" -ForegroundColor Green
  Write-Host $alertArchiveIndexAbs -ForegroundColor Green
}

$weeklyGateResultAbs = Resolve-RepoPath "release-records/WEEKLY_REVIEW_GATE_RESULT.md"
if (-not (Test-Path $weeklyGateResultAbs)) {
  $weeklyGatePlaceholder = @(
    "# Weekly Review Quality Gate Result",
    "",
    "Generated at: $updatedAt",
    "",
    "No weekly review quality gate result yet.",
    "",
    "Run this command to generate gate result:",
    '- `tools/run_weekly_review_gate.ps1`'
  )
  Write-Lines $weeklyGateResultAbs $weeklyGatePlaceholder
  Write-Host "Weekly review gate result initialized:" -ForegroundColor Green
  Write-Host $weeklyGateResultAbs -ForegroundColor Green
}

$tuningLines = @(
  "# Release Threshold Tuning Suggestions",
  "",
  "Generated at: $updatedAt",
  "",
  "## Current Baseline",
  "",
  "- Decision code: $decisionCode",
  "- Risk level: $riskLevel",
  "- Risk score: $riskScore/100",
  "- Score risk level: $riskLevelByScore",
  "- Recent window failure rate: $windowFailureRate%",
  "- Consecutive failed records: $consecutiveFailed",
  "- Scope build type: $scopeBuildType",
  "- Scope device group: $scopeDeviceGroup",
  "- Scope device: $scopeDevice",
  "- Policy impact score: $policyImpactScore",
  "- Policy diff report: $policyDiffDisplay",
  "- Risk history file: $riskHistoryDisplay",
  "- Current week avg risk: $currentWeekAvgRiskText",
  "- Previous week avg risk: $previousWeekAvgRiskText",
  "- Weekly risk delta: $weeklyRiskDeltaText",
  "- Version risk delta: $versionRiskDeltaText",
  "- Risk anomaly state: $riskAnomalyState",
  "- Risk anomaly report: $riskAnomalyDisplay",
  "",
  "## Suggestions",
  ""
)

$suggestions = @()
if ($records.Count -lt $thresholds.minSamplesForFailureRate) {
  $suggestions += "Sample size is limited ($($records.Count)). Keep current thresholds and collect more release records before tuning."
}
if ($decisionCode -eq "hold_release") {
  $suggestions += "Do not relax thresholds now. Focus on fixing blocking failures and clear critical alerts first."
}
if ($decisionCode -eq "cautious_release" -and $todayPending -gt 0 -and $todayFail -eq 0 -and $scopeDeviceGroup -eq "emulator") {
  $suggestions += "Current warning is pending-heavy on emulator scope. Consider increasing dailyPendingThreshold by 1 for emulator group after manual review."
}
if ($windowCount -ge $thresholds.minSamplesForFailureRate -and $windowFailureRate -eq 0 -and $decisionCode -eq "continue_release") {
  $relaxed = [math]::Min([double]90, [double]$thresholds.failureRateThresholdPercent + 10)
  $suggestions += "Recent failures are zero. You may consider relaxing failureRateThresholdPercent to around $relaxed% if release stability stays consistent."
}
if ($windowCount -ge $thresholds.minSamplesForFailureRate -and $windowFailureRate -ge ([double]$thresholds.failureRateThresholdPercent - 10) -and $windowFailureRate -lt $thresholds.failureRateThresholdPercent) {
  $suggestions += "Failure rate is close to threshold. Keep current settings and monitor upcoming 3-5 releases before any threshold change."
}
if ($policyImpactScore -ge 15) {
  $suggestions += "Policy impact score is high ($policyImpactScore). Run focused smoke checks and verify decision stability for at least 2 release cycles before further tuning."
}
if ($riskAnomalies.Count -gt 0) {
  $suggestions += "Risk anomaly alerts are triggered ($riskAnomalyCount). Review risk deltas and complete targeted regression checks before policy adjustments."
}
if ($alerts.Count -eq 0 -and $suggestions.Count -eq 0) {
  $suggestions += "No immediate threshold change is required. Keep current policy and continue monitoring trend reports."
}

foreach ($item in $suggestions) {
  $tuningLines += "- $item"
}

$tuningLines += @(
  "",
  "## Governance Next Step",
  "",
  "- If you plan to change alert thresholds, create a review record first:",
  '- tools/new_policy_change_review_record.ps1 -Version <version> -ChangeReason <reason>',
  "- After tuning, create before/after comparison record:",
  '- tools/new_tuning_comparison_record.ps1 -Version <version> -RelatedReviewRecord <review-record>',
  "",
  "## Suggested Policy Patch (Example)",
  "",
  '```json',
  "{",
  '  "defaultThresholds": {',
  ('    "failureRateThresholdPercent": ' + $thresholds.failureRateThresholdPercent + ','),
  ('    "dailyPendingThreshold": ' + $thresholds.dailyPendingThreshold),
  "  }",
  "}",
  '```'
)

Write-Lines (Resolve-RepoPath $TuningSuggestionFile) $tuningLines
Write-Host "Release tuning suggestions updated:" -ForegroundColor Green
Write-Host (Resolve-RepoPath $TuningSuggestionFile) -ForegroundColor Green

$dashboardLines = @(
  "# Release Dashboard",
  "",
  "Generated at: $updatedAt",
  "",
  "## Decision Overview",
  "",
  "| Key | Value |",
  "| --- | --- |",
  "| Decision code | $decisionCode |",
  "| Risk level | $riskLevel |",
  "| Risk score | $riskScore/100 |",
  "| Score risk level | $riskLevelByScore |",
  "| Recommendation | $decisionSummary |",
  "| Policy status | $policyStatus |",
  "| Scope build type | $scopeBuildType |",
  "| Scope device group | $scopeDeviceGroup |",
  "| Scope device | $scopeDevice |",
  "",
  "## Metrics",
  "",
  "| Metric | Value |",
  "| --- | --- |",
  "| Total records | $($records.Count) |",
  "| Passed | $passCount |",
  "| Failed | $failCount |",
  "| Pending | $pendingCount |",
  "| Today records | $($todayRecords.Count) |",
  "| Today failed | $todayFail |",
  "| Today pending | $todayPending |",
  "| Recent window failure rate | $windowFailureRate% |",
  "| Consecutive failed records | $consecutiveFailed |",
  "| Policy impact score | $policyImpactScore |",
  "| Risk history entries | $riskHistoryCount |",
  "| Current week avg risk | $currentWeekAvgRiskText |",
  "| Previous week avg risk | $previousWeekAvgRiskText |",
  "| Weekly risk delta | $weeklyRiskDeltaText |",
  "| Version risk delta | $versionRiskDeltaText |",
  "",
  "## Risk Scoring",
  "",
  "- Rule version: $riskScoreRuleVersion",
  "- Alerts contribution: $riskScoreFromAlerts",
  "- Failure rate contribution: $riskScoreFromFailureRate",
  "- Consecutive failures contribution: $riskScoreFromConsecutiveFailures",
  "- Daily fail contribution: $riskScoreFromTodayFail",
  "- Daily pending contribution: $riskScoreFromTodayPending",
  "- Critical streak contribution: $riskScoreFromState",
  "- Policy diff contribution: $policyImpactRiskScore",
  "- Run-over-run risk delta: $runOverRunDeltaText",
  "- Risk history file: $riskHistoryDisplay",
  "",
  "## Alerts",
  ""
)

if ($alerts.Count -eq 0) {
  $dashboardLines += "- No threshold alerts."
} else {
  foreach ($a in $alerts) {
    $dashboardLines += "- [$($a.Severity)] $($a.Rule): $($a.Message)"
  }
}

$dashboardLines += @(
  "",
  "## Risk Anomaly Alerts",
  "",
  "- Risk anomaly state: $riskAnomalyState",
  "- Risk anomaly report: $riskAnomalyDisplay"
)
if ($riskAnomalies.Count -eq 0) {
  $dashboardLines += "- No risk anomaly alerts."
}
else {
  foreach ($item in $riskAnomalies) {
    $dashboardLines += "- [$($item.Severity)] $($item.Rule): $($item.Message)"
  }
}

$dashboardLines += @(
  "",
  "## Report Links",
  "",
  '- `release-records/INDEX.md`',
  '- `release-records/DAILY_SUMMARY.md`',
  '- `release-records/TREND_REPORT.md`',
  '- `release-records/DECISION_HINT.md`',
  '- `release-records/TUNING_SUGGESTIONS.md`',
  '- `release-records/WEEKLY_REVIEW_INPUT.md`',
  '- `release-records/WEEKLY_REVIEW_OUTPUT_TEMPLATE.md`',
  '- `release-records/WEEKLY_REVIEW_SUMMARY.md`',
  '- `release-records/WEEKLY_ACTION_TRACKER.md`',
  '- `release-records/WEEKLY_REVIEW_OWNER_VIEW.md`',
  '- `release-records/WEEKLY_OWNER_SLA_ALERTS.md`',
  '- `release-records/WEEKLY_OWNER_SLA_POLICY.json`',
  '- `release-records/WEEKLY_OWNER_ACK_TRACKER.md`',
  '- `release-records/WEEKLY_OWNER_ACK_POLICY.json`',
  '- `release-records/WEEKLY_OWNER_ACK_STATE.json`',
  '- `release-records/WEEKLY_REVIEW_OVERDUE_ALERTS.md`',
  '- `release-records/WEEKLY_REVIEW_METRICS.json`',
  '- `release-records/WEEKLY_REVIEW_GATE_POLICY.json`',
  '- `release-records/WEEKLY_REVIEW_GATE_RESULT.md`',
  '- `release-records/ALERT_RETROSPECTIVE_TEMPLATE.md`',
  '- `release-records/ALERT_ARCHIVE_INDEX.md`',
  '- `release-records/POLICY_CHANGE_DIFF.md`',
  '- `release-records/RISK_ANOMALY_ALERTS.md`',
  '- `release-records/RISK_SCORE_HISTORY.json`',
  '- `release-records/ALERT_NOTIFICATION_POLICY.json`',
  '- `release-records/ALERT_NOTIFICATION_STATE.json`',
  '- `release-records/POLICY_CHANGE_REVIEW_TEMPLATE.md`',
  '- `release-records/POLICY_ROLLBACK_RULES.md`',
  '- `release-records/TUNING_BEFORE_AFTER_TEMPLATE.md`',
  '- `release-records/ONCALL_ESCALATION_MATRIX_TEMPLATE.md`',
  '- `RELEASE_ONCALL_SOP.md`',
  "",
  "## Recent Records (Top 10)",
  "",
  "| Version | Build Type | Build Time | Gate Result | Failure Step | File |",
  "| --- | --- | --- | --- | --- | --- |"
)

$recentTop = @($records | Select-Object -First 10)
if ($recentTop.Count -eq 0) {
  $dashboardLines += "| - | - | - | - | - | - |"
} else {
  foreach ($r in $recentTop) {
    $dashboardLines += "| $($r.Version) | $($r.BuildType) | $($r.BuildTimeRaw) | $($r.GateResult) | $($r.GateFailureStep) | ``$($r.RelativePath)`` |"
  }
}

Write-Lines (Resolve-RepoPath $DashboardFile) $dashboardLines
Write-Host "Release dashboard updated:" -ForegroundColor Green
Write-Host (Resolve-RepoPath $DashboardFile) -ForegroundColor Green

$weeklyReviewScript = Join-Path $PSScriptRoot "update_weekly_review_reports.ps1"
if (Test-Path $weeklyReviewScript) {
  try {
    & $weeklyReviewScript `
      -WeeklyReviewDir "release-records/weekly-reviews" `
      -RetrospectiveDir "release-records/retrospectives" `
      -SummaryFile "release-records/WEEKLY_REVIEW_SUMMARY.md" `
      -ActionTrackerFile "release-records/WEEKLY_ACTION_TRACKER.md" `
      -OwnerViewFile "release-records/WEEKLY_REVIEW_OWNER_VIEW.md" `
      -OwnerSlaPolicyFile "release-records/WEEKLY_OWNER_SLA_POLICY.json" `
      -OwnerSlaAlertFile "release-records/WEEKLY_OWNER_SLA_ALERTS.md" `
      -OwnerAckPolicyFile "release-records/WEEKLY_OWNER_ACK_POLICY.json" `
      -OwnerAckStateFile "release-records/WEEKLY_OWNER_ACK_STATE.json" `
      -OwnerAckTrackerFile "release-records/WEEKLY_OWNER_ACK_TRACKER.md" `
      -OverdueAlertFile "release-records/WEEKLY_REVIEW_OVERDUE_ALERTS.md" `
      -MetricsFile "release-records/WEEKLY_REVIEW_METRICS.json"
  }
  catch {
    Write-Host "Weekly review summary update failed: $($_.Exception.Message)" -ForegroundColor Red
  }
}
