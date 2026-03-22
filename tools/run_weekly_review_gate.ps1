param(
  [string]$MetricsFile = "release-records/WEEKLY_REVIEW_METRICS.json",
  [string]$PolicyFile = "release-records/WEEKLY_REVIEW_GATE_POLICY.json",
  [string]$OutputFile = "release-records/WEEKLY_REVIEW_GATE_RESULT.md",
  [int]$MaxLatestReviewAgeDays = -1,
  [int]$MaxMissingDecision = -1,
  [int]$MaxMissingConfidence = -1,
  [int]$MaxReviewsWithoutActions = -1,
  [int]$MaxOverdueActions = -1,
  [int]$MaxOverdueP0Actions = -1,
  [ValidateSet("none", "warning", "critical")]
  [string]$FailOnOverdueSeverity = "critical",
  [int]$MaxOwnersWithSlaBreach = -1,
  [int]$MaxCriticalOwnerSlaBreach = -1,
  [ValidateSet("none", "warning", "critical")]
  [string]$FailOnOwnerSlaSeverity = "critical",
  [int]$MaxPendingOwnerAcks = -1,
  [int]$MaxOverduePendingOwnerAcks = -1,
  [double]$MinOwnerAckOnTimeRatePercent = -1,
  [int]$MaxCriticalAckMinutes = -1,
  [ValidateSet("none", "warning", "critical")]
  [string]$FailOnOwnerAckSeverity = "critical",
  [int]$MaxUnresolvedEscalations = -1,
  [int]$MaxCriticalUnresolvedEscalations = -1,
  [int]$MaxOverdueUnresolvedEscalations = -1,
  [int]$MaxCriticalResolveMinutes = -1,
  [ValidateSet("none", "warning", "critical")]
  [string]$FailOnEscalationSeverity = "critical",
  [switch]$RequireAtLeastOneWeeklyReview = $false,
  [switch]$DryRun = $false
)

$ErrorActionPreference = "Stop"
$repoRoot = Split-Path -Parent $PSScriptRoot

$maxLatestReviewAgeDaysExplicit = $PSBoundParameters.ContainsKey("MaxLatestReviewAgeDays")
$maxMissingDecisionExplicit = $PSBoundParameters.ContainsKey("MaxMissingDecision")
$maxMissingConfidenceExplicit = $PSBoundParameters.ContainsKey("MaxMissingConfidence")
$maxReviewsWithoutActionsExplicit = $PSBoundParameters.ContainsKey("MaxReviewsWithoutActions")
$maxOverdueActionsExplicit = $PSBoundParameters.ContainsKey("MaxOverdueActions")
$maxOverdueP0ActionsExplicit = $PSBoundParameters.ContainsKey("MaxOverdueP0Actions")
$failOnOverdueSeverityExplicit = $PSBoundParameters.ContainsKey("FailOnOverdueSeverity")
$maxOwnersWithSlaBreachExplicit = $PSBoundParameters.ContainsKey("MaxOwnersWithSlaBreach")
$maxCriticalOwnerSlaBreachExplicit = $PSBoundParameters.ContainsKey("MaxCriticalOwnerSlaBreach")
$failOnOwnerSlaSeverityExplicit = $PSBoundParameters.ContainsKey("FailOnOwnerSlaSeverity")
$maxPendingOwnerAcksExplicit = $PSBoundParameters.ContainsKey("MaxPendingOwnerAcks")
$maxOverduePendingOwnerAcksExplicit = $PSBoundParameters.ContainsKey("MaxOverduePendingOwnerAcks")
$minOwnerAckOnTimeRatePercentExplicit = $PSBoundParameters.ContainsKey("MinOwnerAckOnTimeRatePercent")
$maxCriticalAckMinutesExplicit = $PSBoundParameters.ContainsKey("MaxCriticalAckMinutes")
$failOnOwnerAckSeverityExplicit = $PSBoundParameters.ContainsKey("FailOnOwnerAckSeverity")
$maxUnresolvedEscalationsExplicit = $PSBoundParameters.ContainsKey("MaxUnresolvedEscalations")
$maxCriticalUnresolvedEscalationsExplicit = $PSBoundParameters.ContainsKey("MaxCriticalUnresolvedEscalations")
$maxOverdueUnresolvedEscalationsExplicit = $PSBoundParameters.ContainsKey("MaxOverdueUnresolvedEscalations")
$maxCriticalResolveMinutesExplicit = $PSBoundParameters.ContainsKey("MaxCriticalResolveMinutes")
$failOnEscalationSeverityExplicit = $PSBoundParameters.ContainsKey("FailOnEscalationSeverity")
$requireAtLeastOneWeeklyReviewExplicit = $PSBoundParameters.ContainsKey("RequireAtLeastOneWeeklyReview")

function Resolve-RepoPath {
  param([string]$PathInput)
  if ([string]::IsNullOrWhiteSpace($PathInput)) { return "" }
  if ([System.IO.Path]::IsPathRooted($PathInput)) { return $PathInput }
  return (Join-Path $repoRoot $PathInput)
}

function Load-JsonOrNull {
  param([string]$Path)
  if (-not (Test-Path $Path)) { return $null }
  $raw = Get-Content -Path $Path -Raw -Encoding UTF8
  if ([string]::IsNullOrWhiteSpace($raw)) { return $null }
  return ($raw | ConvertFrom-Json)
}

function Write-Lines {
  param([string]$Path, [array]$Lines)
  $dir = Split-Path -Parent $Path
  if (-not (Test-Path $dir)) {
    New-Item -ItemType Directory -Path $dir | Out-Null
  }
  Set-Content -Path $Path -Value ([string]::Join([Environment]::NewLine, $Lines)) -Encoding UTF8
}

function To-IntSafe {
  param([object]$Value, [int]$Default = 0)
  $tmp = 0
  if ([int]::TryParse("$Value", [ref]$tmp)) { return $tmp }
  return $Default
}

function To-DoubleSafe {
  param([object]$Value, [double]$Default = 0)
  $tmp = 0.0
  if ([double]::TryParse("$Value", [System.Globalization.NumberStyles]::Any, [System.Globalization.CultureInfo]::InvariantCulture, [ref]$tmp)) {
    return $tmp
  }
  return $Default
}

function To-NullableInt {
  param([object]$Value)
  if ($null -eq $Value) { return $null }
  if ([string]::IsNullOrWhiteSpace("$Value")) { return $null }
  $tmp = 0
  if ([int]::TryParse("$Value", [ref]$tmp)) { return $tmp }
  return $null
}

function Get-SeverityRank {
  param([string]$Severity)
  switch ("$Severity".ToLowerInvariant()) {
    "critical" { return 2 }
    "warning" { return 1 }
    default { return 0 }
  }
}

$metricsAbs = Resolve-RepoPath $MetricsFile
$policyAbs = Resolve-RepoPath $PolicyFile
$outputAbs = Resolve-RepoPath $OutputFile

$policy = Load-JsonOrNull $policyAbs
if ($policy) {
  if (-not $maxLatestReviewAgeDaysExplicit -and $policy.maxLatestReviewAgeDays -ne $null) {
    $MaxLatestReviewAgeDays = To-IntSafe $policy.maxLatestReviewAgeDays -1
  }
  if (-not $maxMissingDecisionExplicit -and $policy.maxMissingDecision -ne $null) {
    $MaxMissingDecision = To-IntSafe $policy.maxMissingDecision -1
  }
  if (-not $maxMissingConfidenceExplicit -and $policy.maxMissingConfidence -ne $null) {
    $MaxMissingConfidence = To-IntSafe $policy.maxMissingConfidence -1
  }
  if (-not $maxReviewsWithoutActionsExplicit -and $policy.maxReviewsWithoutActions -ne $null) {
    $MaxReviewsWithoutActions = To-IntSafe $policy.maxReviewsWithoutActions -1
  }
  if (-not $maxOverdueActionsExplicit -and $policy.maxOverdueActions -ne $null) {
    $MaxOverdueActions = To-IntSafe $policy.maxOverdueActions -1
  }
  if (-not $maxOverdueP0ActionsExplicit -and $policy.maxOverdueP0Actions -ne $null) {
    $MaxOverdueP0Actions = To-IntSafe $policy.maxOverdueP0Actions -1
  }
  if (-not $failOnOverdueSeverityExplicit -and -not [string]::IsNullOrWhiteSpace("$($policy.failOnOverdueSeverity)")) {
    $FailOnOverdueSeverity = "$($policy.failOnOverdueSeverity)".ToLowerInvariant()
  }
  if (-not $maxOwnersWithSlaBreachExplicit -and $policy.maxOwnersWithSlaBreach -ne $null) {
    $MaxOwnersWithSlaBreach = To-IntSafe $policy.maxOwnersWithSlaBreach -1
  }
  if (-not $maxCriticalOwnerSlaBreachExplicit -and $policy.maxCriticalOwnerSlaBreach -ne $null) {
    $MaxCriticalOwnerSlaBreach = To-IntSafe $policy.maxCriticalOwnerSlaBreach -1
  }
  if (-not $failOnOwnerSlaSeverityExplicit -and -not [string]::IsNullOrWhiteSpace("$($policy.failOnOwnerSlaSeverity)")) {
    $FailOnOwnerSlaSeverity = "$($policy.failOnOwnerSlaSeverity)".ToLowerInvariant()
  }
  if (-not $maxPendingOwnerAcksExplicit -and $policy.maxPendingOwnerAcks -ne $null) {
    $MaxPendingOwnerAcks = To-IntSafe $policy.maxPendingOwnerAcks -1
  }
  if (-not $maxOverduePendingOwnerAcksExplicit -and $policy.maxOverduePendingOwnerAcks -ne $null) {
    $MaxOverduePendingOwnerAcks = To-IntSafe $policy.maxOverduePendingOwnerAcks -1
  }
  if (-not $minOwnerAckOnTimeRatePercentExplicit -and $policy.minOwnerAckOnTimeRatePercent -ne $null) {
    $MinOwnerAckOnTimeRatePercent = To-DoubleSafe $policy.minOwnerAckOnTimeRatePercent -1
  }
  if (-not $maxCriticalAckMinutesExplicit -and $policy.maxCriticalAckMinutes -ne $null) {
    $MaxCriticalAckMinutes = To-IntSafe $policy.maxCriticalAckMinutes -1
  }
  if (-not $failOnOwnerAckSeverityExplicit -and -not [string]::IsNullOrWhiteSpace("$($policy.failOnOwnerAckSeverity)")) {
    $FailOnOwnerAckSeverity = "$($policy.failOnOwnerAckSeverity)".ToLowerInvariant()
  }
  if (-not $maxUnresolvedEscalationsExplicit -and $policy.maxUnresolvedEscalations -ne $null) {
    $MaxUnresolvedEscalations = To-IntSafe $policy.maxUnresolvedEscalations -1
  }
  if (-not $maxCriticalUnresolvedEscalationsExplicit -and $policy.maxCriticalUnresolvedEscalations -ne $null) {
    $MaxCriticalUnresolvedEscalations = To-IntSafe $policy.maxCriticalUnresolvedEscalations -1
  }
  if (-not $maxOverdueUnresolvedEscalationsExplicit -and $policy.maxOverdueUnresolvedEscalations -ne $null) {
    $MaxOverdueUnresolvedEscalations = To-IntSafe $policy.maxOverdueUnresolvedEscalations -1
  }
  if (-not $maxCriticalResolveMinutesExplicit -and $policy.maxCriticalResolveMinutes -ne $null) {
    $MaxCriticalResolveMinutes = To-IntSafe $policy.maxCriticalResolveMinutes -1
  }
  if (-not $failOnEscalationSeverityExplicit -and -not [string]::IsNullOrWhiteSpace("$($policy.failOnEscalationSeverity)")) {
    $FailOnEscalationSeverity = "$($policy.failOnEscalationSeverity)".ToLowerInvariant()
  }
  if (-not $requireAtLeastOneWeeklyReviewExplicit -and $policy.requireAtLeastOneWeeklyReview -ne $null) {
    $RequireAtLeastOneWeeklyReview = [bool]$policy.requireAtLeastOneWeeklyReview
  }
}

if (-not $maxLatestReviewAgeDaysExplicit -and $MaxLatestReviewAgeDays -lt 0) { $MaxLatestReviewAgeDays = 14 }
if (-not $maxMissingDecisionExplicit -and $MaxMissingDecision -lt 0) { $MaxMissingDecision = 0 }
if (-not $maxMissingConfidenceExplicit -and $MaxMissingConfidence -lt 0) { $MaxMissingConfidence = 0 }
if (-not $maxReviewsWithoutActionsExplicit -and $MaxReviewsWithoutActions -lt 0) { $MaxReviewsWithoutActions = 0 }
if (-not $maxOverdueActionsExplicit -and $MaxOverdueActions -lt 0) { $MaxOverdueActions = 3 }
if (-not $maxOverdueP0ActionsExplicit -and $MaxOverdueP0Actions -lt 0) { $MaxOverdueP0Actions = 0 }
if (-not $maxOwnersWithSlaBreachExplicit -and $MaxOwnersWithSlaBreach -lt 0) { $MaxOwnersWithSlaBreach = 2 }
if (-not $maxCriticalOwnerSlaBreachExplicit -and $MaxCriticalOwnerSlaBreach -lt 0) { $MaxCriticalOwnerSlaBreach = 0 }
if (-not $maxPendingOwnerAcksExplicit -and $MaxPendingOwnerAcks -lt 0) { $MaxPendingOwnerAcks = 3 }
if (-not $maxOverduePendingOwnerAcksExplicit -and $MaxOverduePendingOwnerAcks -lt 0) { $MaxOverduePendingOwnerAcks = 1 }
if (-not $minOwnerAckOnTimeRatePercentExplicit -and $MinOwnerAckOnTimeRatePercent -lt 0) { $MinOwnerAckOnTimeRatePercent = 80 }
if (-not $maxCriticalAckMinutesExplicit -and $MaxCriticalAckMinutes -lt 0) { $MaxCriticalAckMinutes = 60 }
if (-not $maxUnresolvedEscalationsExplicit -and $MaxUnresolvedEscalations -lt 0) { $MaxUnresolvedEscalations = 3 }
if (-not $maxCriticalUnresolvedEscalationsExplicit -and $MaxCriticalUnresolvedEscalations -lt 0) { $MaxCriticalUnresolvedEscalations = 0 }
if (-not $maxOverdueUnresolvedEscalationsExplicit -and $MaxOverdueUnresolvedEscalations -lt 0) { $MaxOverdueUnresolvedEscalations = 1 }
if (-not $maxCriticalResolveMinutesExplicit -and $MaxCriticalResolveMinutes -lt 0) { $MaxCriticalResolveMinutes = 240 }
if ([string]::IsNullOrWhiteSpace($FailOnOverdueSeverity)) { $FailOnOverdueSeverity = "critical" }
if ([string]::IsNullOrWhiteSpace($FailOnOwnerSlaSeverity)) { $FailOnOwnerSlaSeverity = "critical" }
if ([string]::IsNullOrWhiteSpace($FailOnOwnerAckSeverity)) { $FailOnOwnerAckSeverity = "critical" }
if ([string]::IsNullOrWhiteSpace($FailOnEscalationSeverity)) { $FailOnEscalationSeverity = "critical" }

$violations = New-Object System.Collections.Generic.List[string]
$notes = New-Object System.Collections.Generic.List[string]

if (-not (Test-Path $metricsAbs)) {
  $resultLines = @(
    "# Weekly Review Quality Gate Result",
    "",
    "Generated at: $(Get-Date -Format "yyyy-MM-dd HH:mm:ss")",
    "",
    "## Result",
    "",
    "- Gate status: failed",
    "- Reason: metrics file not found",
    "- Metrics file: $metricsAbs"
  )
  Write-Lines -Path $outputAbs -Lines $resultLines
  Write-Host "Weekly review quality gate failed: metrics file missing." -ForegroundColor Red
  Write-Host $metricsAbs -ForegroundColor Red
  if ($DryRun) { exit 0 }
  exit 1
}

$metrics = Load-JsonOrNull $metricsAbs
if ($null -eq $metrics) {
  $resultLines = @(
    "# Weekly Review Quality Gate Result",
    "",
    "Generated at: $(Get-Date -Format "yyyy-MM-dd HH:mm:ss")",
    "",
    "## Result",
    "",
    "- Gate status: failed",
    "- Reason: metrics file is empty or invalid json",
    "- Metrics file: $metricsAbs"
  )
  Write-Lines -Path $outputAbs -Lines $resultLines
  Write-Host "Weekly review quality gate failed: metrics file invalid." -ForegroundColor Red
  Write-Host $metricsAbs -ForegroundColor Red
  if ($DryRun) { exit 0 }
  exit 1
}

$updatedAt = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
$totalWeeklyReviews = To-IntSafe $metrics.reviewCounts.totalWeeklyReviews 0
$reviewsMissingDecision = To-IntSafe $metrics.reviewCounts.reviewsMissingDecision 0
$reviewsMissingConfidence = To-IntSafe $metrics.reviewCounts.reviewsMissingConfidence 0
$reviewsWithoutActions = To-IntSafe $metrics.reviewCounts.reviewsWithoutActions 0
$overdueActions = To-IntSafe $metrics.actionCounts.overdue 0
$overdueP0Actions = To-IntSafe $metrics.actionCounts.overdueP0 0
$latestReviewAgeDays = To-NullableInt $metrics.latestReview.reviewAgeDays
$overdueSeverity = "$($metrics.qualitySignals.overdueSeverity)".ToLowerInvariant()
if ([string]::IsNullOrWhiteSpace($overdueSeverity)) { $overdueSeverity = "none" }
$ownerSlaEnabled = if ($null -eq $metrics.ownerSla.enabled) { $false } else { [bool]$metrics.ownerSla.enabled }
$ownerSlaSeverity = "$($metrics.ownerSla.severity)".ToLowerInvariant()
if ([string]::IsNullOrWhiteSpace($ownerSlaSeverity)) { $ownerSlaSeverity = "none" }
$ownersWithSlaBreach = To-IntSafe $metrics.ownerSla.ownersWithBreach 0
$criticalOwnerSlaBreach = To-IntSafe $metrics.ownerSla.criticalOwners 0
$ownerSlaEscalationTarget = "$($metrics.ownerSla.suggestedEscalationTarget)"
if ([string]::IsNullOrWhiteSpace($ownerSlaEscalationTarget)) { $ownerSlaEscalationTarget = "-" }
$ownerAckEnabled = if ($null -eq $metrics.ownerAck.enabled) { $false } else { [bool]$metrics.ownerAck.enabled }
$ownerAckSeverity = "$($metrics.ownerAck.severity)".ToLowerInvariant()
if ([string]::IsNullOrWhiteSpace($ownerAckSeverity)) { $ownerAckSeverity = "none" }
$ownerAckPendingCount = To-IntSafe $metrics.ownerAck.pendingCount 0
$ownerAckOverduePendingCount = To-IntSafe $metrics.ownerAck.overduePendingCount 0
$ownerAckCriticalOverduePendingCount = To-IntSafe $metrics.ownerAck.criticalOverduePendingCount 0
$ownerAckOnTimeRatePercent = $null
if ($null -ne $metrics.ownerAck.onTimeRatePercent -and -not [string]::IsNullOrWhiteSpace("$($metrics.ownerAck.onTimeRatePercent)")) {
  $ownerAckOnTimeRatePercent = To-DoubleSafe $metrics.ownerAck.onTimeRatePercent -1
  if ($ownerAckOnTimeRatePercent -lt 0) { $ownerAckOnTimeRatePercent = $null }
}
$ownerAckCriticalMeanAckMinutes = $null
if ($null -ne $metrics.ownerAck.meanCriticalAckMinutes -and -not [string]::IsNullOrWhiteSpace("$($metrics.ownerAck.meanCriticalAckMinutes)")) {
  $ownerAckCriticalMeanAckMinutes = To-DoubleSafe $metrics.ownerAck.meanCriticalAckMinutes -1
  if ($ownerAckCriticalMeanAckMinutes -lt 0) { $ownerAckCriticalMeanAckMinutes = $null }
}
$ownerAckEscalationTarget = "$($metrics.ownerAck.suggestedEscalationTarget)"
if ([string]::IsNullOrWhiteSpace($ownerAckEscalationTarget)) { $ownerAckEscalationTarget = "-" }
$ownerEscalationEnabled = if ($null -eq $metrics.ownerEscalation.enabled) { $false } else { [bool]$metrics.ownerEscalation.enabled }
$ownerEscalationSeverity = "$($metrics.ownerEscalation.severity)".ToLowerInvariant()
if ([string]::IsNullOrWhiteSpace($ownerEscalationSeverity)) { $ownerEscalationSeverity = "none" }
$ownerEscalationUnresolvedCount = To-IntSafe $metrics.ownerEscalation.unresolvedCount 0
$ownerEscalationCriticalUnresolvedCount = To-IntSafe $metrics.ownerEscalation.criticalUnresolvedCount 0
$ownerEscalationOverdueUnresolvedCount = To-IntSafe $metrics.ownerEscalation.overdueUnresolvedCount 0
$ownerEscalationCriticalMeanHandleMinutes = $null
if ($null -ne $metrics.ownerEscalation.meanCriticalHandleMinutes -and -not [string]::IsNullOrWhiteSpace("$($metrics.ownerEscalation.meanCriticalHandleMinutes)")) {
  $ownerEscalationCriticalMeanHandleMinutes = To-DoubleSafe $metrics.ownerEscalation.meanCriticalHandleMinutes -1
  if ($ownerEscalationCriticalMeanHandleMinutes -lt 0) { $ownerEscalationCriticalMeanHandleMinutes = $null }
}
$ownerEscalationTarget = "$($metrics.ownerEscalation.suggestedEscalationTarget)"
if ([string]::IsNullOrWhiteSpace($ownerEscalationTarget)) { $ownerEscalationTarget = "-" }

if ($RequireAtLeastOneWeeklyReview -and $totalWeeklyReviews -le 0) {
  [void]$violations.Add("No weekly review records found, but at least one review is required.")
}
elseif (-not $RequireAtLeastOneWeeklyReview -and $totalWeeklyReviews -le 0) {
  [void]$notes.Add("No weekly review records yet. Gate does not fail because requireAtLeastOneWeeklyReview=false.")
}

if ($MaxMissingDecision -ge 0 -and $reviewsMissingDecision -gt $MaxMissingDecision) {
  [void]$violations.Add("reviewsMissingDecision=$reviewsMissingDecision exceeds threshold=$MaxMissingDecision.")
}
if ($MaxMissingConfidence -ge 0 -and $reviewsMissingConfidence -gt $MaxMissingConfidence) {
  [void]$violations.Add("reviewsMissingConfidence=$reviewsMissingConfidence exceeds threshold=$MaxMissingConfidence.")
}
if ($MaxReviewsWithoutActions -ge 0 -and $reviewsWithoutActions -gt $MaxReviewsWithoutActions) {
  [void]$violations.Add("reviewsWithoutActions=$reviewsWithoutActions exceeds threshold=$MaxReviewsWithoutActions.")
}
if ($MaxOverdueActions -ge 0 -and $overdueActions -gt $MaxOverdueActions) {
  [void]$violations.Add("overdueActions=$overdueActions exceeds threshold=$MaxOverdueActions.")
}
if ($MaxOverdueP0Actions -ge 0 -and $overdueP0Actions -gt $MaxOverdueP0Actions) {
  [void]$violations.Add("overdueP0Actions=$overdueP0Actions exceeds threshold=$MaxOverdueP0Actions.")
}
if ($MaxLatestReviewAgeDays -ge 0 -and $null -ne $latestReviewAgeDays -and $latestReviewAgeDays -gt $MaxLatestReviewAgeDays) {
  [void]$violations.Add("latestReviewAgeDays=$latestReviewAgeDays exceeds threshold=$MaxLatestReviewAgeDays.")
}

$failSeverityRank = Get-SeverityRank $FailOnOverdueSeverity
$currentSeverityRank = Get-SeverityRank $overdueSeverity
if ($failSeverityRank -gt 0 -and $currentSeverityRank -ge $failSeverityRank) {
  [void]$violations.Add("overdueSeverity=$overdueSeverity meets fail level=$FailOnOverdueSeverity.")
}

if ($ownerSlaEnabled) {
  if ($MaxOwnersWithSlaBreach -ge 0 -and $ownersWithSlaBreach -gt $MaxOwnersWithSlaBreach) {
    [void]$violations.Add("ownersWithSlaBreach=$ownersWithSlaBreach exceeds threshold=$MaxOwnersWithSlaBreach.")
  }
  if ($MaxCriticalOwnerSlaBreach -ge 0 -and $criticalOwnerSlaBreach -gt $MaxCriticalOwnerSlaBreach) {
    [void]$violations.Add("criticalOwnerSlaBreach=$criticalOwnerSlaBreach exceeds threshold=$MaxCriticalOwnerSlaBreach.")
  }
  $ownerFailRank = Get-SeverityRank $FailOnOwnerSlaSeverity
  $ownerCurrentRank = Get-SeverityRank $ownerSlaSeverity
  if ($ownerFailRank -gt 0 -and $ownerCurrentRank -ge $ownerFailRank) {
    [void]$violations.Add("ownerSlaSeverity=$ownerSlaSeverity meets fail level=$FailOnOwnerSlaSeverity.")
  }
}
else {
  [void]$notes.Add("Owner SLA is disabled in metrics snapshot.")
}

if ($ownerAckEnabled) {
  if ($MaxPendingOwnerAcks -ge 0 -and $ownerAckPendingCount -gt $MaxPendingOwnerAcks) {
    [void]$violations.Add("ownerAckPendingCount=$ownerAckPendingCount exceeds threshold=$MaxPendingOwnerAcks.")
  }
  if ($MaxOverduePendingOwnerAcks -ge 0 -and $ownerAckOverduePendingCount -gt $MaxOverduePendingOwnerAcks) {
    [void]$violations.Add("ownerAckOverduePendingCount=$ownerAckOverduePendingCount exceeds threshold=$MaxOverduePendingOwnerAcks.")
  }
  if ($MinOwnerAckOnTimeRatePercent -ge 0 -and $null -ne $ownerAckOnTimeRatePercent -and $ownerAckOnTimeRatePercent -lt $MinOwnerAckOnTimeRatePercent) {
    [void]$violations.Add("ownerAckOnTimeRatePercent=$ownerAckOnTimeRatePercent is below threshold=$MinOwnerAckOnTimeRatePercent.")
  }
  if ($MaxCriticalAckMinutes -ge 0 -and $null -ne $ownerAckCriticalMeanAckMinutes -and $ownerAckCriticalMeanAckMinutes -gt $MaxCriticalAckMinutes) {
    [void]$violations.Add("ownerAckCriticalMeanAckMinutes=$ownerAckCriticalMeanAckMinutes exceeds threshold=$MaxCriticalAckMinutes.")
  }
  $ownerAckFailRank = Get-SeverityRank $FailOnOwnerAckSeverity
  $ownerAckCurrentRank = Get-SeverityRank $ownerAckSeverity
  if ($ownerAckFailRank -gt 0 -and $ownerAckCurrentRank -ge $ownerAckFailRank) {
    [void]$violations.Add("ownerAckSeverity=$ownerAckSeverity meets fail level=$FailOnOwnerAckSeverity.")
  }
}
else {
  [void]$notes.Add("Owner ACK policy is disabled in metrics snapshot.")
}

if ($ownerEscalationEnabled) {
  if ($MaxUnresolvedEscalations -ge 0 -and $ownerEscalationUnresolvedCount -gt $MaxUnresolvedEscalations) {
    [void]$violations.Add("ownerEscalationUnresolvedCount=$ownerEscalationUnresolvedCount exceeds threshold=$MaxUnresolvedEscalations.")
  }
  if ($MaxCriticalUnresolvedEscalations -ge 0 -and $ownerEscalationCriticalUnresolvedCount -gt $MaxCriticalUnresolvedEscalations) {
    [void]$violations.Add("ownerEscalationCriticalUnresolvedCount=$ownerEscalationCriticalUnresolvedCount exceeds threshold=$MaxCriticalUnresolvedEscalations.")
  }
  if ($MaxOverdueUnresolvedEscalations -ge 0 -and $ownerEscalationOverdueUnresolvedCount -gt $MaxOverdueUnresolvedEscalations) {
    [void]$violations.Add("ownerEscalationOverdueUnresolvedCount=$ownerEscalationOverdueUnresolvedCount exceeds threshold=$MaxOverdueUnresolvedEscalations.")
  }
  if ($MaxCriticalResolveMinutes -ge 0 -and $null -ne $ownerEscalationCriticalMeanHandleMinutes -and $ownerEscalationCriticalMeanHandleMinutes -gt $MaxCriticalResolveMinutes) {
    [void]$violations.Add("ownerEscalationCriticalMeanHandleMinutes=$ownerEscalationCriticalMeanHandleMinutes exceeds threshold=$MaxCriticalResolveMinutes.")
  }
  $ownerEscalationFailRank = Get-SeverityRank $FailOnEscalationSeverity
  $ownerEscalationCurrentRank = Get-SeverityRank $ownerEscalationSeverity
  if ($ownerEscalationFailRank -gt 0 -and $ownerEscalationCurrentRank -ge $ownerEscalationFailRank) {
    [void]$violations.Add("ownerEscalationSeverity=$ownerEscalationSeverity meets fail level=$FailOnEscalationSeverity.")
  }
}
else {
  [void]$notes.Add("Owner escalation closure metrics are disabled in metrics snapshot.")
}

$gatePassed = $violations.Count -eq 0
$gateStatus = if ($gatePassed) { "passed" } else { "failed" }

$resultLines = @(
  "# Weekly Review Quality Gate Result",
  "",
  "Generated at: $updatedAt",
  "",
  "## Result",
  "",
  "- Gate status: $gateStatus",
  "- Metrics file: $metricsAbs",
  "- Policy file: $policyAbs",
  "",
  "## Thresholds",
  "",
  "- Max latest review age days: $MaxLatestReviewAgeDays",
  "- Max missing decision count: $MaxMissingDecision",
  "- Max missing confidence count: $MaxMissingConfidence",
  "- Max reviews without actions: $MaxReviewsWithoutActions",
  "- Max overdue actions: $MaxOverdueActions",
  "- Max overdue P0 actions: $MaxOverdueP0Actions",
  "- Fail on overdue severity: $FailOnOverdueSeverity",
  "- Max owners with SLA breach: $MaxOwnersWithSlaBreach",
  "- Max critical owner SLA breach: $MaxCriticalOwnerSlaBreach",
  "- Fail on owner SLA severity: $FailOnOwnerSlaSeverity",
  "- Max pending owner ACK count: $MaxPendingOwnerAcks",
  "- Max overdue pending owner ACK count: $MaxOverduePendingOwnerAcks",
  "- Min owner ACK on-time rate percent: $MinOwnerAckOnTimeRatePercent",
  "- Max critical owner ACK latency minutes: $MaxCriticalAckMinutes",
  "- Fail on owner ACK severity: $FailOnOwnerAckSeverity",
  "- Max unresolved escalations: $MaxUnresolvedEscalations",
  "- Max critical unresolved escalations: $MaxCriticalUnresolvedEscalations",
  "- Max overdue unresolved escalations: $MaxOverdueUnresolvedEscalations",
  "- Max critical resolve latency minutes: $MaxCriticalResolveMinutes",
  "- Fail on escalation severity: $FailOnEscalationSeverity",
  "- Require at least one weekly review: $([bool]$RequireAtLeastOneWeeklyReview)",
  "",
  "## Metrics Snapshot",
  "",
  "- Total weekly reviews: $totalWeeklyReviews",
  "- Missing decision reviews: $reviewsMissingDecision",
  "- Missing confidence reviews: $reviewsMissingConfidence",
  "- Reviews without actions: $reviewsWithoutActions",
  "- Overdue actions: $overdueActions",
  "- Overdue P0 actions: $overdueP0Actions",
  "- Overdue severity: $overdueSeverity",
  "- Owner SLA enabled: $ownerSlaEnabled",
  "- Owners with SLA breach: $ownersWithSlaBreach",
  "- Critical owner SLA breach: $criticalOwnerSlaBreach",
  "- Owner SLA severity: $ownerSlaSeverity",
  "- Owner SLA escalation target: $ownerSlaEscalationTarget",
  "- Owner ACK enabled: $ownerAckEnabled",
  "- Owner ACK pending/overdue: $ownerAckPendingCount/$ownerAckOverduePendingCount",
  "- Owner ACK critical overdue pending: $ownerAckCriticalOverduePendingCount",
  "- Owner ACK on-time rate percent: $(if ($null -eq $ownerAckOnTimeRatePercent) { "n/a" } else { "$ownerAckOnTimeRatePercent" })",
  "- Owner ACK critical mean latency minutes: $(if ($null -eq $ownerAckCriticalMeanAckMinutes) { "n/a" } else { "$ownerAckCriticalMeanAckMinutes" })",
  "- Owner ACK severity: $ownerAckSeverity",
  "- Owner ACK escalation target: $ownerAckEscalationTarget",
  "- Escalation metrics enabled: $ownerEscalationEnabled",
  "- Escalation unresolved/critical unresolved/overdue unresolved: $ownerEscalationUnresolvedCount/$ownerEscalationCriticalUnresolvedCount/$ownerEscalationOverdueUnresolvedCount",
  "- Escalation critical mean handle latency minutes: $(if ($null -eq $ownerEscalationCriticalMeanHandleMinutes) { "n/a" } else { "$ownerEscalationCriticalMeanHandleMinutes" })",
  "- Escalation severity: $ownerEscalationSeverity",
  "- Escalation target: $ownerEscalationTarget",
  "- Latest review age days: $(if ($null -eq $latestReviewAgeDays) { "n/a" } else { "$latestReviewAgeDays" })",
  "",
  "## Violations",
  ""
)

if ($violations.Count -eq 0) {
  $resultLines += "- No violations."
}
else {
  foreach ($v in $violations) {
    $resultLines += "- $v"
  }
}

$resultLines += @(
  "",
  "## Notes",
  ""
)
if ($notes.Count -eq 0) {
  $resultLines += "- No additional notes."
}
else {
  foreach ($n in $notes) {
    $resultLines += "- $n"
  }
}

Write-Lines -Path $outputAbs -Lines $resultLines

if ($gatePassed) {
  Write-Host "Weekly review quality gate passed." -ForegroundColor Green
}
else {
  Write-Host "Weekly review quality gate failed." -ForegroundColor Red
}
Write-Host "Gate result file: $outputAbs" -ForegroundColor Yellow

if ($DryRun) {
  Write-Host "Dry run mode enabled; returning success regardless of gate status." -ForegroundColor Yellow
  exit 0
}

if ($gatePassed) {
  exit 0
}
exit 1
