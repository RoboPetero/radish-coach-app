param(
  [string]$WeeklyReviewDir = "release-records/weekly-reviews",
  [string]$RetrospectiveDir = "release-records/retrospectives",
  [string]$SummaryFile = "release-records/WEEKLY_REVIEW_SUMMARY.md",
  [string]$ActionTrackerFile = "release-records/WEEKLY_ACTION_TRACKER.md",
  [string]$OwnerViewFile = "release-records/WEEKLY_REVIEW_OWNER_VIEW.md",
  [string]$OwnerSlaPolicyFile = "release-records/WEEKLY_OWNER_SLA_POLICY.json",
  [string]$OwnerSlaAlertFile = "release-records/WEEKLY_OWNER_SLA_ALERTS.md",
  [string]$OwnerAckPolicyFile = "release-records/WEEKLY_OWNER_ACK_POLICY.json",
  [string]$OwnerAckStateFile = "release-records/WEEKLY_OWNER_ACK_STATE.json",
  [string]$OwnerAckTrackerFile = "release-records/WEEKLY_OWNER_ACK_TRACKER.md",
  [string]$OverdueAlertFile = "release-records/WEEKLY_REVIEW_OVERDUE_ALERTS.md",
  [string]$MetricsFile = "release-records/WEEKLY_REVIEW_METRICS.json",
  [int]$MaxRecentItems = 10,
  [int]$OverdueWarningThreshold = 1,
  [int]$OverdueCriticalThreshold = 3,
  [int]$OverdueP0CriticalThreshold = 1
)

$ErrorActionPreference = "Stop"
$repoRoot = Split-Path -Parent $PSScriptRoot

function Resolve-RepoPath {
  param([string]$PathInput)
  if ([string]::IsNullOrWhiteSpace($PathInput)) { return "" }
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
  $m = [regex]::Match($Content, "(?m)^- $([regex]::Escape($Label))\s*(.+)$")
  if ($m.Success) { return $m.Groups[1].Value.Trim() }
  return ""
}

function Parse-DateSafe {
  param([string]$Value)
  if ([string]::IsNullOrWhiteSpace($Value)) { return [datetime]::MinValue }
  $parsed = [datetime]::MinValue
  foreach ($fmt in @("yyyy-MM-dd HH:mm:ss", "yyyy/MM/dd HH:mm:ss", "yyyy-MM-dd", "yyyy/MM/dd")) {
    if ([datetime]::TryParseExact($Value, $fmt, $null, [System.Globalization.DateTimeStyles]::None, [ref]$parsed)) { return $parsed }
  }
  if ([datetime]::TryParse($Value, [ref]$parsed)) { return $parsed }
  return [datetime]::MinValue
}

function Write-Lines {
  param([string]$Path, [array]$Lines)
  $dir = Split-Path -Parent $Path
  if (-not (Test-Path $dir)) {
    New-Item -ItemType Directory -Path $dir | Out-Null
  }
  Set-Content -Path $Path -Value ([string]::Join([Environment]::NewLine, $Lines)) -Encoding UTF8
}

function Save-Json {
  param([string]$Path, [object]$Value)
  $dir = Split-Path -Parent $Path
  if (-not (Test-Path $dir)) {
    New-Item -ItemType Directory -Path $dir | Out-Null
  }
  Set-Content -Path $Path -Value ($Value | ConvertTo-Json -Depth 12) -Encoding UTF8
}

function Load-JsonOrNull {
  param([string]$Path)
  if (-not (Test-Path $Path)) { return $null }
  $raw = Get-Content -Path $Path -Raw -Encoding UTF8
  if ([string]::IsNullOrWhiteSpace($raw)) { return $null }
  return ($raw | ConvertFrom-Json)
}

function To-IntSafe {
  param([object]$Value, [int]$Default = 0)
  $tmp = 0
  if ([int]::TryParse("$Value", [ref]$tmp)) { return $tmp }
  return $Default
}

function To-BoolSafe {
  param([object]$Value, [bool]$Default = $false)
  if ($null -eq $Value) { return $Default }
  $text = "$Value".Trim().ToLowerInvariant()
  if ($text -eq "true" -or $text -eq "1" -or $text -eq "yes") { return $true }
  if ($text -eq "false" -or $text -eq "0" -or $text -eq "no") { return $false }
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

function Get-SeverityRank {
  param([string]$Severity)
  switch ("$Severity".ToLowerInvariant()) {
    "critical" { return 2 }
    "warning" { return 1 }
    default { return 0 }
  }
}

function Normalize-ActionStatus {
  param([string]$StatusRaw, [string]$ActionText)
  $raw = "$StatusRaw".Trim().ToLowerInvariant()
  if ([string]::IsNullOrWhiteSpace($raw)) {
    $actionLower = "$ActionText".ToLowerInvariant()
    if ($actionLower.Contains("[done]") -or $actionLower.Contains("(done)")) { return "done" }
    if ($actionLower.Contains("[blocked]") -or $actionLower.Contains("(blocked)")) { return "blocked" }
    if ($actionLower.Contains("[in_progress]") -or $actionLower.Contains("(in_progress)")) { return "in_progress" }
    return "open"
  }

  switch -Regex ($raw) {
    "^(done|closed|complete|completed)$" { return "done" }
    "^(blocked|block)$" { return "blocked" }
    "^(in_progress|in-progress|doing|wip)$" { return "in_progress" }
    default { return "open" }
  }
}

function Parse-MarkdownRowValues {
  param([string]$Line)
  if ([string]::IsNullOrWhiteSpace($Line)) { return @() }
  $trimmed = $Line.Trim()
  if (-not $trimmed.StartsWith("|")) { return @() }
  $parts = @($trimmed.Split("|"))
  if ($parts.Count -lt 3) { return @() }
  $values = @()
  for ($i = 1; $i -lt ($parts.Count - 1); $i++) {
    $values += $parts[$i].Trim()
  }
  return $values
}

function Get-SectionLines {
  param([string]$Content, [string]$HeaderRegex)
  $lines = @($Content -split "`r?`n")
  $start = -1
  for ($i = 0; $i -lt $lines.Count; $i++) {
    if ($lines[$i] -match $HeaderRegex) {
      $start = $i
      break
    }
  }
  if ($start -lt 0) { return @() }

  $end = $lines.Count - 1
  for ($j = $start + 1; $j -lt $lines.Count; $j++) {
    if ($lines[$j] -match "^##\s+") {
      $end = $j - 1
      break
    }
  }
  if ($end -lt ($start + 1)) { return @() }
  return @($lines[($start + 1)..$end])
}

function Parse-ActionRowsFromSection {
  param(
    [array]$SectionLines,
    [string]$SourceType,
    [string]$SourcePath,
    [string]$WeekWindow
  )
  $rows = @()
  foreach ($line in $SectionLines) {
    $trimmed = "$line".Trim()
    if (-not $trimmed.StartsWith("|")) { continue }
    if ($trimmed -match "^\|\s*-+\s*\|") { continue }

    $values = Parse-MarkdownRowValues -Line $trimmed
    if ($values.Count -lt 5) { continue }
    if ("$($values[0])".Trim().ToLowerInvariant() -eq "action") { continue }
    if ([string]::IsNullOrWhiteSpace("$($values[0])")) { continue }

    $action = "$($values[0])"
    $owner = "$($values[1])"
    $priority = "$($values[2])"
    $dueDate = "$($values[3])"
    $trackingId = "$($values[4])"
    $statusRaw = if ($values.Count -ge 6) { "$($values[5])" } else { "" }
    $status = Normalize-ActionStatus -StatusRaw $statusRaw -ActionText $action

    $dueDateParsed = Parse-DateSafe $dueDate
    $isOverdue = $false
    if ($dueDateParsed -ne [datetime]::MinValue -and $status -ne "done" -and $status -ne "blocked") {
      $isOverdue = $dueDateParsed.Date -lt (Get-Date).Date
    }

    $rows += [PSCustomObject]@{
      Action = $action
      Owner = if ([string]::IsNullOrWhiteSpace($owner)) { "-" } else { $owner }
      Priority = if ([string]::IsNullOrWhiteSpace($priority)) { "-" } else { $priority }
      DueDate = if ([string]::IsNullOrWhiteSpace($dueDate)) { "-" } else { $dueDate }
      DueDateParsed = $dueDateParsed
      TrackingId = if ([string]::IsNullOrWhiteSpace($trackingId)) { "-" } else { $trackingId }
      Status = $status
      IsOverdue = $isOverdue
      SourceType = $SourceType
      SourcePath = $SourcePath
      WeekWindow = if ([string]::IsNullOrWhiteSpace($WeekWindow)) { "-" } else { $WeekWindow }
    }
  }
  return $rows
}

function Normalize-OwnerName {
  param([string]$Owner)
  $name = "$Owner".Trim()
  if ([string]::IsNullOrWhiteSpace($name) -or $name -eq "-") { return "unassigned" }
  return $name
}

function Normalize-AckStatus {
  param([string]$StatusRaw)
  $raw = "$StatusRaw".Trim().ToLowerInvariant()
  if ([string]::IsNullOrWhiteSpace($raw)) { return "pending" }
  switch -Regex ($raw) {
    "^(pending|open|new)$" { return "pending" }
    "^(ack|acked|acknowledge|acknowledged)$" { return "acknowledged" }
    "^(resolved|closed|done|completed)$" { return "resolved" }
    "^(dismissed|ignored|false_positive|false-positive)$" { return "dismissed" }
    default { return "pending" }
  }
}

function Normalize-HandlingStatus {
  param([string]$StatusRaw)
  $raw = "$StatusRaw".Trim().ToLowerInvariant()
  if ([string]::IsNullOrWhiteSpace($raw)) { return "open" }
  switch -Regex ($raw) {
    "^(open|new|todo)$" { return "open" }
    "^(in_progress|in-progress|processing|working)$" { return "in_progress" }
    "^(blocked|on_hold|on-hold)$" { return "blocked" }
    "^(mitigated|fixed_partially|fixed-partially)$" { return "mitigated" }
    "^(resolved|fixed|closed|done|completed)$" { return "resolved" }
    "^(wont_fix|won't_fix|dismissed|ignored|false_positive|false-positive)$" { return "wont_fix" }
    default { return "open" }
  }
}

function Get-AllowedOverdueDays {
  param([object]$Policy, [string]$Priority)
  if ($null -eq $Policy -or $null -eq $Policy.maxOverdueDaysByPriority) { return 0 }
  $map = $Policy.maxOverdueDaysByPriority
  $p = "$Priority".ToUpperInvariant()
  if ($p -eq "P0" -and $map.PSObject.Properties.Name -contains "P0") { return To-IntSafe $map.P0 0 }
  if ($p -eq "P1" -and $map.PSObject.Properties.Name -contains "P1") { return To-IntSafe $map.P1 0 }
  if ($p -eq "P2" -and $map.PSObject.Properties.Name -contains "P2") { return To-IntSafe $map.P2 0 }
  if ($map.PSObject.Properties.Name -contains "default") { return To-IntSafe $map.default 0 }
  return 0
}

function Get-AckSlaMinutes {
  param([object]$Policy, [string]$Severity)
  if ($null -eq $Policy -or $null -eq $Policy.maxAckMinutesBySeverity) { return 120 }
  $map = $Policy.maxAckMinutesBySeverity
  $s = "$Severity".ToLowerInvariant()
  if ($s -eq "critical" -and $map.PSObject.Properties.Name -contains "critical") { return To-IntSafe $map.critical 30 }
  if ($s -eq "warning" -and $map.PSObject.Properties.Name -contains "warning") { return To-IntSafe $map.warning 120 }
  if ($s -eq "none" -and $map.PSObject.Properties.Name -contains "none") { return To-IntSafe $map.none 240 }
  if ($map.PSObject.Properties.Name -contains "default") { return To-IntSafe $map.default 120 }
  return 120
}

function Get-ResolveSlaMinutes {
  param([object]$Policy, [string]$Severity)
  if ($null -eq $Policy -or $null -eq $Policy.resolveSlaMinutesBySeverity) { return 240 }
  $map = $Policy.resolveSlaMinutesBySeverity
  $s = "$Severity".ToLowerInvariant()
  if ($s -eq "critical" -and $map.PSObject.Properties.Name -contains "critical") { return To-IntSafe $map.critical 180 }
  if ($s -eq "warning" -and $map.PSObject.Properties.Name -contains "warning") { return To-IntSafe $map.warning 1440 }
  if ($s -eq "none" -and $map.PSObject.Properties.Name -contains "none") { return To-IntSafe $map.none 2880 }
  if ($map.PSObject.Properties.Name -contains "default") { return To-IntSafe $map.default 240 }
  return 240
}

$weeklyReviewDirAbs = Resolve-RepoPath $WeeklyReviewDir
$retrospectiveDirAbs = Resolve-RepoPath $RetrospectiveDir
$summaryAbs = Resolve-RepoPath $SummaryFile
$actionTrackerAbs = Resolve-RepoPath $ActionTrackerFile
$ownerViewAbs = Resolve-RepoPath $OwnerViewFile
$ownerSlaPolicyAbs = Resolve-RepoPath $OwnerSlaPolicyFile
$ownerSlaAlertAbs = Resolve-RepoPath $OwnerSlaAlertFile
$ownerAckPolicyAbs = Resolve-RepoPath $OwnerAckPolicyFile
$ownerAckStateAbs = Resolve-RepoPath $OwnerAckStateFile
$ownerAckTrackerAbs = Resolve-RepoPath $OwnerAckTrackerFile
$overdueAlertAbs = Resolve-RepoPath $OverdueAlertFile
$metricsAbs = Resolve-RepoPath $MetricsFile
$updatedAt = Get-Date -Format "yyyy-MM-dd HH:mm:ss"

$ownerSlaPolicyDefault = [ordered]@{
  enabled = $true
  maxOverdueDaysByPriority = [ordered]@{
    P0 = 0
    P1 = 2
    P2 = 5
    default = 3
  }
  maxOpenActionsPerOwner = 8
  maxOverdueActionsPerOwner = 2
  criticalIfOwnerHasOverdueP0 = $true
  warningOwnersWithOverdueThreshold = 1
  criticalOwnersWithOverdueThreshold = 3
  escalationMatrixFile = "release-records/ONCALL_ESCALATION_MATRIX_TEMPLATE.md"
  escalationTargets = [ordered]@{
    warning = "L2"
    critical = "L3 + L4"
  }
}

$ownerSlaPolicy = Load-JsonOrNull $ownerSlaPolicyAbs
if ($null -eq $ownerSlaPolicy) {
  Save-Json -Path $ownerSlaPolicyAbs -Value $ownerSlaPolicyDefault
  $ownerSlaPolicy = Load-JsonOrNull $ownerSlaPolicyAbs
  Write-Host "Weekly owner SLA policy initialized:" -ForegroundColor Green
  Write-Host $ownerSlaPolicyAbs -ForegroundColor Green
}
if ($null -eq $ownerSlaPolicy) {
  $ownerSlaPolicy = [PSCustomObject]$ownerSlaPolicyDefault
}

$ownerAckPolicyDefault = [ordered]@{
  enabled = $true
  maxAckMinutesBySeverity = [ordered]@{
    critical = 30
    warning = 120
    none = 240
    default = 120
  }
  maxPendingAcks = 3
  maxOverduePendingAcks = 1
  minOnTimeAckRatePercent = 80
  maxCriticalAckMinutes = 60
  maxUnresolvedEscalations = 3
  maxCriticalUnresolvedEscalations = 0
  maxOverdueUnresolvedEscalations = 1
  maxCriticalResolveMinutes = 240
  resolveSlaMinutesBySeverity = [ordered]@{
    critical = 180
    warning = 1440
    none = 2880
    default = 1440
  }
  escalationMatrixFile = "release-records/ONCALL_ESCALATION_MATRIX_TEMPLATE.md"
  escalationTargets = [ordered]@{
    warning = "L2"
    critical = "L3 + L4"
  }
}

$ownerAckStateDefault = [ordered]@{
  updatedAt = ""
  entries = @()
}

$ownerAckPolicy = Load-JsonOrNull $ownerAckPolicyAbs
if ($null -eq $ownerAckPolicy) {
  Save-Json -Path $ownerAckPolicyAbs -Value $ownerAckPolicyDefault
  $ownerAckPolicy = Load-JsonOrNull $ownerAckPolicyAbs
  Write-Host "Weekly owner ACK policy initialized:" -ForegroundColor Green
  Write-Host $ownerAckPolicyAbs -ForegroundColor Green
}
if ($null -eq $ownerAckPolicy) {
  $ownerAckPolicy = [PSCustomObject]$ownerAckPolicyDefault
}

$ownerAckState = Load-JsonOrNull $ownerAckStateAbs
if ($null -eq $ownerAckState) {
  Save-Json -Path $ownerAckStateAbs -Value $ownerAckStateDefault
  $ownerAckState = Load-JsonOrNull $ownerAckStateAbs
  Write-Host "Weekly owner ACK state initialized:" -ForegroundColor Green
  Write-Host $ownerAckStateAbs -ForegroundColor Green
}
if ($null -eq $ownerAckState) {
  $ownerAckState = [PSCustomObject]$ownerAckStateDefault
}

$reviewFiles = @()
if (Test-Path $weeklyReviewDirAbs) {
  $reviewFiles = @(
    Get-ChildItem -Path $weeklyReviewDirAbs -Filter "weekly-review-*.md" -Recurse -File
  )
}

$retrospectiveFiles = @()
if (Test-Path $retrospectiveDirAbs) {
  $retrospectiveFiles = @(
    Get-ChildItem -Path $retrospectiveDirAbs -Filter "alert-retrospective-*.md" -Recurse -File
  )
}

$reviewRows = @()
$retrospectiveRows = @()
$actionRows = @()

foreach ($f in $reviewFiles) {
  $content = Get-Content -Path $f.FullName -Raw -Encoding UTF8
  $weekWindow = Read-BulletValue $content "Week window:"
  $reviewer = Read-BulletValue $content "Reviewer:"
  $reviewCompletedAt = Read-BulletValue $content "Review completed at:"
  $decision = Read-BulletValue $content "Decision code (go_with_watch / hold_release / stop_release):"
  if ([string]::IsNullOrWhiteSpace($decision)) { $decision = Read-BulletValue $content "Decision code:" }
  $confidence = Read-BulletValue $content "Confidence (high / medium / low):"
  $retroStarted = Read-BulletValue $content "Whether to start retrospective (yes/no):"
  $retroPath = Read-BulletValue $content "Retrospective file path:"

  if ([string]::IsNullOrWhiteSpace($weekWindow)) { $weekWindow = "-" }
  if ([string]::IsNullOrWhiteSpace($reviewer)) { $reviewer = "-" }
  if ([string]::IsNullOrWhiteSpace($reviewCompletedAt)) { $reviewCompletedAt = "-" }
  if ([string]::IsNullOrWhiteSpace($decision)) { $decision = "unknown" }
  if ([string]::IsNullOrWhiteSpace($confidence)) { $confidence = "unknown" }
  if ([string]::IsNullOrWhiteSpace($retroStarted)) { $retroStarted = "unknown" }
  if ([string]::IsNullOrWhiteSpace($retroPath)) { $retroPath = "-" }

  $sortTime = Parse-DateSafe $reviewCompletedAt
  if ($sortTime -eq [datetime]::MinValue) { $sortTime = $f.LastWriteTime }
  $sourceRel = To-RelativePath $f.FullName
  $reviewActionSection = Get-SectionLines -Content $content -HeaderRegex "^##\s*5\.\s*Action Items"
  $reviewActionRows = Parse-ActionRowsFromSection -SectionLines $reviewActionSection -SourceType "weekly_review" -SourcePath $sourceRel -WeekWindow $weekWindow
  $reviewActionCount = @($reviewActionRows).Count

  $reviewRows += [PSCustomObject]@{
    WeekWindow = $weekWindow
    Reviewer = $reviewer
    ReviewCompletedAt = $reviewCompletedAt
    DecisionCode = "$decision".Trim().ToLowerInvariant()
    Confidence = "$confidence".Trim().ToLowerInvariant()
    RetrospectiveStarted = "$retroStarted".Trim().ToLowerInvariant()
    RetrospectivePath = $retroPath
    ActionCount = $reviewActionCount
    SourcePath = $sourceRel
    SortTime = $sortTime
  }
  $actionRows += $reviewActionRows
}

foreach ($f in $retrospectiveFiles) {
  $content = Get-Content -Path $f.FullName -Raw -Encoding UTF8
  $retroId = Read-BulletValue $content "Retrospective ID:"
  $reviewDate = Read-BulletValue $content "Review date:"
  $facilitator = Read-BulletValue $content "Facilitator:"
  $timeWindow = Read-BulletValue $content "Time window:"

  if ([string]::IsNullOrWhiteSpace($retroId)) { $retroId = "-" }
  if ([string]::IsNullOrWhiteSpace($reviewDate)) { $reviewDate = "-" }
  if ([string]::IsNullOrWhiteSpace($facilitator)) { $facilitator = "-" }
  if ([string]::IsNullOrWhiteSpace($timeWindow)) { $timeWindow = "-" }

  $sortTime = Parse-DateSafe $reviewDate
  if ($sortTime -eq [datetime]::MinValue) { $sortTime = $f.LastWriteTime }
  $sourceRel = To-RelativePath $f.FullName

  $retrospectiveRows += [PSCustomObject]@{
    RetrospectiveId = $retroId
    ReviewDate = $reviewDate
    Facilitator = $facilitator
    TimeWindow = $timeWindow
    SourcePath = $sourceRel
    SortTime = $sortTime
  }

  $actionSection = Get-SectionLines -Content $content -HeaderRegex "^##\s*4\.\s*Actions"
  $actionRows += Parse-ActionRowsFromSection -SectionLines $actionSection -SourceType "retrospective" -SourcePath $sourceRel -WeekWindow $timeWindow
}

$reviewRows = @($reviewRows | Sort-Object -Property SortTime -Descending)
$retrospectiveRows = @($retrospectiveRows | Sort-Object -Property SortTime -Descending)
$actionRows = @(
  $actionRows | Sort-Object `
    @{ Expression = {
      $s = "$($_.Status)".ToLowerInvariant()
      if ($s -eq "open") { 0 } elseif ($s -eq "in_progress") { 1 } elseif ($s -eq "blocked") { 2 } elseif ($s -eq "done") { 3 } else { 4 }
    } }, `
    @{ Expression = {
      $p = "$($_.Priority)".ToUpperInvariant()
      if ($p -eq "P0") { 0 } elseif ($p -eq "P1") { 1 } elseif ($p -eq "P2") { 2 } else { 3 }
    } }, `
    @{ Expression = {
      $d = $_.DueDateParsed
      if ($d -eq [datetime]::MinValue) { [datetime]::MaxValue } else { $d }
    } }, `
    @{ Expression = { "$($_.Owner)" } }
)

$totalReviews = $reviewRows.Count
$totalRetrospectives = $retrospectiveRows.Count
$totalActions = $actionRows.Count
$openActions = @($actionRows | Where-Object { "$($_.Status)" -eq "open" }).Count
$inProgressActions = @($actionRows | Where-Object { "$($_.Status)" -eq "in_progress" }).Count
$doneActions = @($actionRows | Where-Object { "$($_.Status)" -eq "done" }).Count
$blockedActions = @($actionRows | Where-Object { "$($_.Status)" -eq "blocked" }).Count
$overdueActions = @($actionRows | Where-Object { $_.IsOverdue }).Count
$overdueP0Actions = @($actionRows | Where-Object { $_.IsOverdue -and "$($_.Priority)".ToUpperInvariant() -eq "P0" }).Count
$overdueP1Actions = @($actionRows | Where-Object { $_.IsOverdue -and "$($_.Priority)".ToUpperInvariant() -eq "P1" }).Count
$reviewsMissingDecision = @($reviewRows | Where-Object {
  $d = "$($_.DecisionCode)".ToLowerInvariant()
  $d -ne "go_with_watch" -and $d -ne "hold_release" -and $d -ne "stop_release"
}).Count
$reviewsMissingConfidence = @($reviewRows | Where-Object {
  $c = "$($_.Confidence)".ToLowerInvariant()
  $c -ne "high" -and $c -ne "medium" -and $c -ne "low"
}).Count
$reviewsWithoutActions = @($reviewRows | Where-Object { [int]$_.ActionCount -le 0 }).Count

$overdueSeverity = "none"
if ($overdueActions -ge $OverdueCriticalThreshold -or $overdueP0Actions -ge $OverdueP0CriticalThreshold) {
  $overdueSeverity = "critical"
}
elseif ($overdueActions -ge $OverdueWarningThreshold) {
  $overdueSeverity = "warning"
}

$ownerStats = @()
$ownerGroups = @(
  $actionRows | Group-Object { Normalize-OwnerName "$($_.Owner)" } | Sort-Object Name
)
foreach ($group in $ownerGroups) {
  $ownerRows = @($group.Group)
  $open = @($ownerRows | Where-Object { "$($_.Status)" -eq "open" }).Count
  $inProgress = @($ownerRows | Where-Object { "$($_.Status)" -eq "in_progress" }).Count
  $blocked = @($ownerRows | Where-Object { "$($_.Status)" -eq "blocked" }).Count
  $done = @($ownerRows | Where-Object { "$($_.Status)" -eq "done" }).Count
  $overdue = @($ownerRows | Where-Object { $_.IsOverdue }).Count
  $overdueP0 = @($ownerRows | Where-Object { $_.IsOverdue -and "$($_.Priority)".ToUpperInvariant() -eq "P0" }).Count
  $unresolvedP0 = @($ownerRows | Where-Object {
    "$($_.Priority)".ToUpperInvariant() -eq "P0" -and "$($_.Status)" -ne "done"
  }).Count
  $unresolvedP1 = @($ownerRows | Where-Object {
    "$($_.Priority)".ToUpperInvariant() -eq "P1" -and "$($_.Status)" -ne "done"
  }).Count

  $unresolvedRows = @($ownerRows | Where-Object { "$($_.Status)" -ne "done" })
  $earliestDueDateText = "-"
  if ($unresolvedRows.Count -gt 0) {
    $earliestDue = @(
      $unresolvedRows | Where-Object { $_.DueDateParsed -ne [datetime]::MinValue } | Sort-Object DueDateParsed | Select-Object -First 1
    )
    if ($earliestDue.Count -gt 0) {
      $earliestDueDateText = $earliestDue[0].DueDate
    }
  }

  $ownerStats += [PSCustomObject]@{
    Owner = $group.Name
    Total = $ownerRows.Count
    Open = $open
    InProgress = $inProgress
    Blocked = $blocked
    Done = $done
    Overdue = $overdue
    OverdueP0 = $overdueP0
    UnresolvedP0 = $unresolvedP0
    UnresolvedP1 = $unresolvedP1
    EarliestDue = $earliestDueDateText
  }
}
$ownerStats = @(
  $ownerStats | Sort-Object `
    @{ Expression = { [int]$_.Overdue }; Descending = $true }, `
    @{ Expression = { [int]$_.OverdueP0 }; Descending = $true }, `
    @{ Expression = { [int]$_.UnresolvedP0 }; Descending = $true }, `
    @{ Expression = { [int]$_.Open + [int]$_.InProgress + [int]$_.Blocked }; Descending = $true }, `
    @{ Expression = { "$($_.Owner)" } }
)

$ownerSlaEnabled = To-BoolSafe $ownerSlaPolicy.enabled $true
$ownerSlaMaxOpenActionsPerOwner = To-IntSafe $ownerSlaPolicy.maxOpenActionsPerOwner 8
$ownerSlaMaxOverdueActionsPerOwner = To-IntSafe $ownerSlaPolicy.maxOverdueActionsPerOwner 2
$ownerSlaCriticalIfOwnerHasOverdueP0 = To-BoolSafe $ownerSlaPolicy.criticalIfOwnerHasOverdueP0 $true
$ownerSlaWarningOwnersWithOverdueThreshold = To-IntSafe $ownerSlaPolicy.warningOwnersWithOverdueThreshold 1
$ownerSlaCriticalOwnersWithOverdueThreshold = To-IntSafe $ownerSlaPolicy.criticalOwnersWithOverdueThreshold 3
$ownerSlaEscalationMatrixFile = "$($ownerSlaPolicy.escalationMatrixFile)"
if ([string]::IsNullOrWhiteSpace($ownerSlaEscalationMatrixFile)) {
  $ownerSlaEscalationMatrixFile = "release-records/ONCALL_ESCALATION_MATRIX_TEMPLATE.md"
}
$ownerSlaEscalationMatrixDisplay = To-RelativePath (Resolve-RepoPath $ownerSlaEscalationMatrixFile)
$ownerSlaEscalationWarningTarget = if ($ownerSlaPolicy.escalationTargets -and -not [string]::IsNullOrWhiteSpace("$($ownerSlaPolicy.escalationTargets.warning)")) {
  "$($ownerSlaPolicy.escalationTargets.warning)"
}
else { "L2" }
$ownerSlaEscalationCriticalTarget = if ($ownerSlaPolicy.escalationTargets -and -not [string]::IsNullOrWhiteSpace("$($ownerSlaPolicy.escalationTargets.critical)")) {
  "$($ownerSlaPolicy.escalationTargets.critical)"
}
else { "L3 + L4" }

$ownerSlaRows = @()
$ownerSlaOwnersWithOverdue = @($ownerStats | Where-Object { [int]$_.Overdue -gt 0 }).Count
$ownerSlaOwnersWithOverdueP0 = @($ownerStats | Where-Object { [int]$_.OverdueP0 -gt 0 }).Count
$todayDate = (Get-Date).Date

foreach ($owner in $ownerStats) {
  $ownerName = "$($owner.Owner)"
  $ownerActions = @($actionRows | Where-Object { (Normalize-OwnerName "$($_.Owner)") -eq $ownerName })
  $ownerUnresolvedActions = @($ownerActions | Where-Object { "$($_.Status)" -ne "done" })
  $reasonParts = New-Object System.Collections.Generic.List[string]
  $ownerSeverity = "none"

  if ($ownerSlaMaxOpenActionsPerOwner -ge 0 -and $ownerUnresolvedActions.Count -gt $ownerSlaMaxOpenActionsPerOwner) {
    [void]$reasonParts.Add("unresolvedActions=$($ownerUnresolvedActions.Count) > threshold=$ownerSlaMaxOpenActionsPerOwner")
    if ((Get-SeverityRank $ownerSeverity) -lt (Get-SeverityRank "warning")) { $ownerSeverity = "warning" }
  }
  if ($ownerSlaMaxOverdueActionsPerOwner -ge 0 -and [int]$owner.Overdue -gt $ownerSlaMaxOverdueActionsPerOwner) {
    [void]$reasonParts.Add("overdueActions=$($owner.Overdue) > threshold=$ownerSlaMaxOverdueActionsPerOwner")
    if ((Get-SeverityRank $ownerSeverity) -lt (Get-SeverityRank "warning")) { $ownerSeverity = "warning" }
  }
  if ($ownerSlaCriticalIfOwnerHasOverdueP0 -and [int]$owner.OverdueP0 -gt 0) {
    [void]$reasonParts.Add("overdueP0Actions=$($owner.OverdueP0) triggered critical owner SLA")
    $ownerSeverity = "critical"
  }

  foreach ($a in $ownerActions) {
    if (-not $a.IsOverdue) { continue }
    if ("$($a.Status)" -eq "done") { continue }
    if ($a.DueDateParsed -eq [datetime]::MinValue) { continue }

    $priority = "$($a.Priority)".ToUpperInvariant()
    $allowedDays = Get-AllowedOverdueDays -Policy $ownerSlaPolicy -Priority $priority
    $overdueDays = [int]($todayDate - $a.DueDateParsed.Date).TotalDays
    if ($overdueDays -gt $allowedDays) {
      $tid = if ([string]::IsNullOrWhiteSpace("$($a.TrackingId)") -or "$($a.TrackingId)" -eq "-") { "n/a" } else { "$($a.TrackingId)" }
      [void]$reasonParts.Add("tracking=$tid priority=$priority overdueDays=$overdueDays > allowed=$allowedDays")
      if ($priority -eq "P0") {
        $ownerSeverity = "critical"
      }
      elseif ((Get-SeverityRank $ownerSeverity) -lt (Get-SeverityRank "warning")) {
        $ownerSeverity = "warning"
      }
    }
  }

  if ($reasonParts.Count -gt 0) {
    $ownerSlaRows += [PSCustomObject]@{
      Owner = $ownerName
      Severity = $ownerSeverity
      Overdue = [int]$owner.Overdue
      OverdueP0 = [int]$owner.OverdueP0
      Unresolved = $ownerUnresolvedActions.Count
      Reason = ($reasonParts -join "; ")
      EscalationTarget = if ($ownerSeverity -eq "critical") { $ownerSlaEscalationCriticalTarget } elseif ($ownerSeverity -eq "warning") { $ownerSlaEscalationWarningTarget } else { "-" }
    }
  }
}

$ownerSlaCriticalOwners = @($ownerSlaRows | Where-Object { "$($_.Severity)" -eq "critical" }).Count
$ownerSlaWarningOwners = @($ownerSlaRows | Where-Object { "$($_.Severity)" -eq "warning" }).Count
$ownerSlaOwnersWithBreach = $ownerSlaRows.Count
$ownerSlaSeverity = "none"
if ($ownerSlaEnabled) {
  if ($ownerSlaCriticalOwners -gt 0 -or $ownerSlaOwnersWithOverdue -ge $ownerSlaCriticalOwnersWithOverdueThreshold) {
    $ownerSlaSeverity = "critical"
  }
  elseif ($ownerSlaWarningOwners -gt 0 -or $ownerSlaOwnersWithOverdue -ge $ownerSlaWarningOwnersWithOverdueThreshold) {
    $ownerSlaSeverity = "warning"
  }
}
$ownerSlaEscalationTarget = if ($ownerSlaSeverity -eq "critical") { $ownerSlaEscalationCriticalTarget } elseif ($ownerSlaSeverity -eq "warning") { $ownerSlaEscalationWarningTarget } else { "-" }

$ownerAckEnabled = To-BoolSafe $ownerAckPolicy.enabled $true
$ownerAckMaxPendingAcks = To-IntSafe $ownerAckPolicy.maxPendingAcks 3
$ownerAckMaxOverduePendingAcks = To-IntSafe $ownerAckPolicy.maxOverduePendingAcks 1
$ownerAckMinOnTimeAckRatePercent = To-DoubleSafe $ownerAckPolicy.minOnTimeAckRatePercent 80
$ownerAckMaxCriticalAckMinutes = To-IntSafe $ownerAckPolicy.maxCriticalAckMinutes 60
$ownerAckMaxUnresolvedEscalations = To-IntSafe $ownerAckPolicy.maxUnresolvedEscalations 3
$ownerAckMaxCriticalUnresolvedEscalations = To-IntSafe $ownerAckPolicy.maxCriticalUnresolvedEscalations 0
$ownerAckMaxOverdueUnresolvedEscalations = To-IntSafe $ownerAckPolicy.maxOverdueUnresolvedEscalations 1
$ownerAckMaxCriticalResolveMinutes = To-IntSafe $ownerAckPolicy.maxCriticalResolveMinutes 240
$ownerAckEscalationMatrixFile = "$($ownerAckPolicy.escalationMatrixFile)"
if ([string]::IsNullOrWhiteSpace($ownerAckEscalationMatrixFile)) {
  $ownerAckEscalationMatrixFile = "release-records/ONCALL_ESCALATION_MATRIX_TEMPLATE.md"
}
$ownerAckEscalationMatrixDisplay = To-RelativePath (Resolve-RepoPath $ownerAckEscalationMatrixFile)
$ownerAckEscalationWarningTarget = if ($ownerAckPolicy.escalationTargets -and -not [string]::IsNullOrWhiteSpace("$($ownerAckPolicy.escalationTargets.warning)")) {
  "$($ownerAckPolicy.escalationTargets.warning)"
}
else { "L2" }
$ownerAckEscalationCriticalTarget = if ($ownerAckPolicy.escalationTargets -and -not [string]::IsNullOrWhiteSpace("$($ownerAckPolicy.escalationTargets.critical)")) {
  "$($ownerAckPolicy.escalationTargets.critical)"
}
else { "L3 + L4" }

$ownerAckEntriesRaw = @()
if ($ownerAckState.PSObject.Properties.Name -contains "entries" -and $ownerAckState.entries) {
  $ownerAckEntriesRaw = @($ownerAckState.entries)
}

$ownerAckNow = Get-Date
$ownerAckRows = @()
foreach ($entry in $ownerAckEntriesRaw) {
  $ackId = if ([string]::IsNullOrWhiteSpace("$($entry.ackId)")) { "-" } else { "$($entry.ackId)" }
  $ownerName = Normalize-OwnerName "$($entry.owner)"
  $severity = "$($entry.severity)".ToLowerInvariant()
  if ($severity -ne "critical" -and $severity -ne "warning" -and $severity -ne "none") {
    $severity = "warning"
  }

  $status = Normalize-AckStatus "$($entry.status)"
  $alertAt = Parse-DateSafe "$($entry.alertAt)"
  $ackAt = Parse-DateSafe "$($entry.ackAt)"
  $resolvedAt = Parse-DateSafe "$($entry.resolvedAt)"
  $handledAt = Parse-DateSafe "$($entry.handledAt)"
  if ($status -eq "pending" -and $ackAt -ne [datetime]::MinValue) { $status = "acknowledged" }
  if ($status -eq "acknowledged" -and $resolvedAt -ne [datetime]::MinValue) { $status = "resolved" }
  $handlingStatusRaw = "$($entry.handlingStatus)"
  if ([string]::IsNullOrWhiteSpace($handlingStatusRaw)) {
    switch ($status) {
      "pending" { $handlingStatusRaw = "open" }
      "acknowledged" { $handlingStatusRaw = "in_progress" }
      "resolved" { $handlingStatusRaw = "resolved" }
      "dismissed" { $handlingStatusRaw = "wont_fix" }
      default { $handlingStatusRaw = "open" }
    }
  }
  $handlingStatus = Normalize-HandlingStatus $handlingStatusRaw
  if ($handlingStatus -eq "resolved" -and $handledAt -eq [datetime]::MinValue -and $resolvedAt -ne [datetime]::MinValue) {
    $handledAt = $resolvedAt
  }

  $slaMinutes = Get-AckSlaMinutes -Policy $ownerAckPolicy -Severity $severity
  $resolveSlaMinutes = Get-ResolveSlaMinutes -Policy $ownerAckPolicy -Severity $severity
  $ackDelayMinutes = $null
  if ($alertAt -ne [datetime]::MinValue -and $ackAt -ne [datetime]::MinValue -and $ackAt -ge $alertAt) {
    $ackDelayMinutes = [math]::Round(($ackAt - $alertAt).TotalMinutes, 2)
  }
  $handleDelayMinutes = $null
  if ($alertAt -ne [datetime]::MinValue -and $handledAt -ne [datetime]::MinValue -and $handledAt -ge $alertAt) {
    $handleDelayMinutes = [math]::Round(($handledAt - $alertAt).TotalMinutes, 2)
  }

  $isPending = ($status -eq "pending")
  $isEscalationOpen = ($handlingStatus -eq "open" -or $handlingStatus -eq "in_progress" -or $handlingStatus -eq "blocked")
  if ($status -eq "pending" -and -not $isEscalationOpen) { $isEscalationOpen = $true }
  $pendingMinutes = $null
  if ($isPending -and $alertAt -ne [datetime]::MinValue) {
    $pendingMinutes = [math]::Round(($ownerAckNow - $alertAt).TotalMinutes, 2)
  }
  $openEscalationMinutes = $null
  if ($isEscalationOpen -and $alertAt -ne [datetime]::MinValue) {
    $openEscalationMinutes = [math]::Round(($ownerAckNow - $alertAt).TotalMinutes, 2)
  }
  $isOverduePending = ($isPending -and $null -ne $pendingMinutes -and $pendingMinutes -gt $slaMinutes)
  $isOverdueEscalation = ($isEscalationOpen -and $null -ne $openEscalationMinutes -and $openEscalationMinutes -gt $resolveSlaMinutes)
  $isOnTime = ($null -ne $ackDelayMinutes -and $ackDelayMinutes -le $slaMinutes)
  $isLate = ($null -ne $ackDelayMinutes -and $ackDelayMinutes -gt $slaMinutes)

  $ownerAckRows += [PSCustomObject]@{
    AckId = $ackId
    Owner = $ownerName
    Severity = $severity
    Status = $status
    HandlingStatus = $handlingStatus
    HandledBy = if ([string]::IsNullOrWhiteSpace("$($entry.handledBy)")) { "-" } else { "$($entry.handledBy)" }
    AlertAt = if ($alertAt -eq [datetime]::MinValue) { "-" } else { $alertAt.ToString("yyyy-MM-dd HH:mm:ss") }
    AckAt = if ($ackAt -eq [datetime]::MinValue) { "-" } else { $ackAt.ToString("yyyy-MM-dd HH:mm:ss") }
    ResolvedAt = if ($resolvedAt -eq [datetime]::MinValue) { "-" } else { $resolvedAt.ToString("yyyy-MM-dd HH:mm:ss") }
    HandledAt = if ($handledAt -eq [datetime]::MinValue) { "-" } else { $handledAt.ToString("yyyy-MM-dd HH:mm:ss") }
    AlertAtParsed = $alertAt
    AckAtParsed = $ackAt
    ResolvedAtParsed = $resolvedAt
    HandledAtParsed = $handledAt
    AckDelayMinutes = $ackDelayMinutes
    HandleDelayMinutes = $handleDelayMinutes
    PendingMinutes = $pendingMinutes
    OpenEscalationMinutes = $openEscalationMinutes
    SlaMinutes = $slaMinutes
    ResolveSlaMinutes = $resolveSlaMinutes
    IsPending = $isPending
    IsEscalationOpen = $isEscalationOpen
    IsOverduePending = $isOverduePending
    IsOverdueEscalation = $isOverdueEscalation
    IsOnTime = $isOnTime
    IsLate = $isLate
    SourceFile = if ([string]::IsNullOrWhiteSpace("$($entry.sourceFile)")) { "-" } else { "$($entry.sourceFile)" }
    TrackingId = if ([string]::IsNullOrWhiteSpace("$($entry.trackingId)")) { "-" } else { "$($entry.trackingId)" }
    Note = if ([string]::IsNullOrWhiteSpace("$($entry.note)")) { "-" } else { "$($entry.note)" }
    HandlingNote = if ([string]::IsNullOrWhiteSpace("$($entry.handlingNote)")) { "-" } else { "$($entry.handlingNote)" }
  }
}

$ownerAckRows = @(
  $ownerAckRows | Sort-Object `
    @{ Expression = {
      if ($_.Severity -eq "critical") { 0 } elseif ($_.Severity -eq "warning") { 1 } else { 2 }
    } }, `
    @{ Expression = { if ($_.IsOverduePending) { 0 } else { 1 } } }, `
    @{ Expression = { if ($_.IsPending) { 0 } else { 1 } } }, `
    @{ Expression = {
      $t = $_.AlertAtParsed
      if ($t -eq [datetime]::MinValue) { [datetime]::MinValue } else { $t }
    } ; Descending = $true }
)

$ownerAckTotalEntries = $ownerAckRows.Count
$ownerAckPendingCount = @($ownerAckRows | Where-Object { $_.IsPending }).Count
$ownerAckOverduePendingCount = @($ownerAckRows | Where-Object { $_.IsOverduePending }).Count
$ownerAckCriticalPendingCount = @($ownerAckRows | Where-Object { $_.IsPending -and "$($_.Severity)" -eq "critical" }).Count
$ownerAckCriticalOverduePendingCount = @($ownerAckRows | Where-Object { $_.IsOverduePending -and "$($_.Severity)" -eq "critical" }).Count
$ownerAckAcknowledgedCount = @($ownerAckRows | Where-Object { "$($_.Status)" -eq "acknowledged" }).Count
$ownerAckResolvedCount = @($ownerAckRows | Where-Object { "$($_.Status)" -eq "resolved" }).Count
$ownerAckDismissedCount = @($ownerAckRows | Where-Object { "$($_.Status)" -eq "dismissed" }).Count
$ownerAckAckedRows = @($ownerAckRows | Where-Object { $null -ne $_.AckDelayMinutes })
$ownerAckAckedCount = $ownerAckAckedRows.Count
$ownerAckOnTimeCount = @($ownerAckAckedRows | Where-Object { $_.IsOnTime }).Count
$ownerAckLateCount = @($ownerAckAckedRows | Where-Object { $_.IsLate }).Count
$ownerAckOnTimeRatePercent = $null
if ($ownerAckAckedCount -gt 0) {
  $ownerAckOnTimeRatePercent = [math]::Round(($ownerAckOnTimeCount * 100.0) / $ownerAckAckedCount, 2)
}
$ownerAckMeanAckMinutes = $null
$ownerAckMaxAckMinutes = $null
if ($ownerAckAckedCount -gt 0) {
  $ownerAckMeanAckMinutesRaw = ($ownerAckAckedRows | Measure-Object -Property AckDelayMinutes -Average).Average
  if ($null -ne $ownerAckMeanAckMinutesRaw) {
    $ownerAckMeanAckMinutes = [math]::Round([double]$ownerAckMeanAckMinutesRaw, 2)
  }
  $ownerAckMaxAckMinutesRaw = ($ownerAckAckedRows | Measure-Object -Property AckDelayMinutes -Maximum).Maximum
  if ($null -ne $ownerAckMaxAckMinutesRaw) {
    $ownerAckMaxAckMinutes = [math]::Round([double]$ownerAckMaxAckMinutesRaw, 2)
  }
}
$ownerAckCriticalAckedRows = @($ownerAckAckedRows | Where-Object { "$($_.Severity)" -eq "critical" })
$ownerAckCriticalMeanAckMinutes = $null
if ($ownerAckCriticalAckedRows.Count -gt 0) {
  $ownerAckCriticalMeanRaw = ($ownerAckCriticalAckedRows | Measure-Object -Property AckDelayMinutes -Average).Average
  if ($null -ne $ownerAckCriticalMeanRaw) {
    $ownerAckCriticalMeanAckMinutes = [math]::Round([double]$ownerAckCriticalMeanRaw, 2)
  }
}

$ownerEscalationOpenRows = @($ownerAckRows | Where-Object { $_.IsEscalationOpen })
$ownerEscalationOpenCount = $ownerEscalationOpenRows.Count
$ownerEscalationCriticalOpenCount = @($ownerEscalationOpenRows | Where-Object { "$($_.Severity)" -eq "critical" }).Count
$ownerEscalationOverdueCount = @($ownerEscalationOpenRows | Where-Object { $_.IsOverdueEscalation }).Count
$ownerEscalationCriticalOverdueCount = @($ownerEscalationOpenRows | Where-Object { $_.IsOverdueEscalation -and "$($_.Severity)" -eq "critical" }).Count
$ownerEscalationClosedRows = @($ownerAckRows | Where-Object { -not $_.IsEscalationOpen })
$ownerEscalationClosedCount = $ownerEscalationClosedRows.Count
$ownerEscalationHandledRows = @($ownerAckRows | Where-Object { $null -ne $_.HandleDelayMinutes })
$ownerEscalationHandledCount = $ownerEscalationHandledRows.Count
$ownerEscalationMeanHandleMinutes = $null
$ownerEscalationMaxHandleMinutes = $null
if ($ownerEscalationHandledCount -gt 0) {
  $ownerEscalationMeanRaw = ($ownerEscalationHandledRows | Measure-Object -Property HandleDelayMinutes -Average).Average
  if ($null -ne $ownerEscalationMeanRaw) {
    $ownerEscalationMeanHandleMinutes = [math]::Round([double]$ownerEscalationMeanRaw, 2)
  }
  $ownerEscalationMaxRaw = ($ownerEscalationHandledRows | Measure-Object -Property HandleDelayMinutes -Maximum).Maximum
  if ($null -ne $ownerEscalationMaxRaw) {
    $ownerEscalationMaxHandleMinutes = [math]::Round([double]$ownerEscalationMaxRaw, 2)
  }
}
$ownerEscalationCriticalHandledRows = @($ownerEscalationHandledRows | Where-Object { "$($_.Severity)" -eq "critical" })
$ownerEscalationCriticalMeanHandleMinutes = $null
if ($ownerEscalationCriticalHandledRows.Count -gt 0) {
  $ownerEscalationCriticalMeanRaw = ($ownerEscalationCriticalHandledRows | Measure-Object -Property HandleDelayMinutes -Average).Average
  if ($null -ne $ownerEscalationCriticalMeanRaw) {
    $ownerEscalationCriticalMeanHandleMinutes = [math]::Round([double]$ownerEscalationCriticalMeanRaw, 2)
  }
}

$ownerAckAlertRows = New-Object System.Collections.Generic.List[object]
$ownerAckSeverity = "none"
if ($ownerAckEnabled) {
  if ($ownerAckCriticalOverduePendingCount -gt 0) {
    [void]$ownerAckAlertRows.Add([PSCustomObject]@{
      Severity = "critical"
      Rule = "critical-overdue-pending-ack"
      Message = "Critical overdue pending ACK count is $ownerAckCriticalOverduePendingCount."
    })
    $ownerAckSeverity = "critical"
  }
  if ($ownerAckMaxOverduePendingAcks -ge 0 -and $ownerAckOverduePendingCount -gt $ownerAckMaxOverduePendingAcks) {
    [void]$ownerAckAlertRows.Add([PSCustomObject]@{
      Severity = "critical"
      Rule = "overdue-pending-ack-count"
      Message = "Overdue pending ACK count $ownerAckOverduePendingCount exceeds threshold $ownerAckMaxOverduePendingAcks."
    })
    $ownerAckSeverity = "critical"
  }
  if ($ownerAckMaxPendingAcks -ge 0 -and $ownerAckPendingCount -gt $ownerAckMaxPendingAcks) {
    [void]$ownerAckAlertRows.Add([PSCustomObject]@{
      Severity = "warning"
      Rule = "pending-ack-count"
      Message = "Pending ACK count $ownerAckPendingCount exceeds threshold $ownerAckMaxPendingAcks."
    })
    if ((Get-SeverityRank $ownerAckSeverity) -lt (Get-SeverityRank "warning")) { $ownerAckSeverity = "warning" }
  }
  if ($null -ne $ownerAckOnTimeRatePercent -and $ownerAckOnTimeRatePercent -lt $ownerAckMinOnTimeAckRatePercent) {
    [void]$ownerAckAlertRows.Add([PSCustomObject]@{
      Severity = "warning"
      Rule = "ack-on-time-rate"
      Message = "Owner ACK on-time rate $ownerAckOnTimeRatePercent% is below threshold $ownerAckMinOnTimeAckRatePercent%."
    })
    if ((Get-SeverityRank $ownerAckSeverity) -lt (Get-SeverityRank "warning")) { $ownerAckSeverity = "warning" }
  }
  if ($null -ne $ownerAckCriticalMeanAckMinutes -and $ownerAckCriticalMeanAckMinutes -gt $ownerAckMaxCriticalAckMinutes) {
    [void]$ownerAckAlertRows.Add([PSCustomObject]@{
      Severity = "warning"
      Rule = "critical-ack-latency"
      Message = "Critical ACK average latency $ownerAckCriticalMeanAckMinutes min exceeds threshold $ownerAckMaxCriticalAckMinutes min."
    })
    if ((Get-SeverityRank $ownerAckSeverity) -lt (Get-SeverityRank "warning")) { $ownerAckSeverity = "warning" }
  }
}
$ownerAckEscalationTarget = if ($ownerAckSeverity -eq "critical") { $ownerAckEscalationCriticalTarget } elseif ($ownerAckSeverity -eq "warning") { $ownerAckEscalationWarningTarget } else { "-" }

$ownerEscalationAlertRows = New-Object System.Collections.Generic.List[object]
$ownerEscalationSeverity = "none"
if ($ownerAckEnabled) {
  if ($ownerAckMaxCriticalUnresolvedEscalations -ge 0 -and $ownerEscalationCriticalOpenCount -gt $ownerAckMaxCriticalUnresolvedEscalations) {
    [void]$ownerEscalationAlertRows.Add([PSCustomObject]@{
      Severity = "critical"
      Rule = "critical-unresolved-escalations"
      Message = "Critical unresolved escalations $ownerEscalationCriticalOpenCount exceed threshold $ownerAckMaxCriticalUnresolvedEscalations."
    })
    $ownerEscalationSeverity = "critical"
  }
  if ($ownerAckMaxOverdueUnresolvedEscalations -ge 0 -and $ownerEscalationOverdueCount -gt $ownerAckMaxOverdueUnresolvedEscalations) {
    [void]$ownerEscalationAlertRows.Add([PSCustomObject]@{
      Severity = "critical"
      Rule = "overdue-unresolved-escalations"
      Message = "Overdue unresolved escalations $ownerEscalationOverdueCount exceed threshold $ownerAckMaxOverdueUnresolvedEscalations."
    })
    $ownerEscalationSeverity = "critical"
  }
  if ($ownerAckMaxUnresolvedEscalations -ge 0 -and $ownerEscalationOpenCount -gt $ownerAckMaxUnresolvedEscalations) {
    [void]$ownerEscalationAlertRows.Add([PSCustomObject]@{
      Severity = "warning"
      Rule = "unresolved-escalations"
      Message = "Unresolved escalations $ownerEscalationOpenCount exceed threshold $ownerAckMaxUnresolvedEscalations."
    })
    if ((Get-SeverityRank $ownerEscalationSeverity) -lt (Get-SeverityRank "warning")) { $ownerEscalationSeverity = "warning" }
  }
  if ($null -ne $ownerEscalationCriticalMeanHandleMinutes -and $ownerEscalationCriticalMeanHandleMinutes -gt $ownerAckMaxCriticalResolveMinutes) {
    [void]$ownerEscalationAlertRows.Add([PSCustomObject]@{
      Severity = "warning"
      Rule = "critical-resolve-latency"
      Message = "Critical escalation average handle latency $ownerEscalationCriticalMeanHandleMinutes min exceeds threshold $ownerAckMaxCriticalResolveMinutes min."
    })
    if ((Get-SeverityRank $ownerEscalationSeverity) -lt (Get-SeverityRank "warning")) { $ownerEscalationSeverity = "warning" }
  }
}
$ownerEscalationTarget = if ($ownerEscalationSeverity -eq "critical") { $ownerAckEscalationCriticalTarget } elseif ($ownerEscalationSeverity -eq "warning") { $ownerAckEscalationWarningTarget } else { "-" }

$goWithWatchCount = @($reviewRows | Where-Object { "$($_.DecisionCode)" -eq "go_with_watch" }).Count
$holdReleaseCount = @($reviewRows | Where-Object { "$($_.DecisionCode)" -eq "hold_release" }).Count
$stopReleaseCount = @($reviewRows | Where-Object { "$($_.DecisionCode)" -eq "stop_release" }).Count

$latestReview = if ($reviewRows.Count -gt 0) { $reviewRows[0] } else { $null }
$latestReviewWindow = if ($latestReview) { $latestReview.WeekWindow } else { "-" }
$latestReviewDecision = if ($latestReview) { $latestReview.DecisionCode } else { "-" }
$latestReviewConfidence = if ($latestReview) { $latestReview.Confidence } else { "-" }
$latestReviewCompletedAt = if ($latestReview) { $latestReview.ReviewCompletedAt } else { "-" }
$latestReviewSource = if ($latestReview) { $latestReview.SourcePath } else { "-" }
$latestReviewDate = Parse-DateSafe $latestReviewCompletedAt
$latestReviewAgeDays = if ($latestReviewDate -eq [datetime]::MinValue) { $null } else { [int][math]::Floor(((Get-Date) - $latestReviewDate).TotalDays) }
$latestReviewAgeDaysText = if ($null -eq $latestReviewAgeDays) { "n/a" } else { "$latestReviewAgeDays" }

$summaryLines = @(
  "# Weekly Review Summary",
  "",
  "Generated at: $updatedAt",
  "",
  "## Snapshot",
  "",
  "- Total weekly reviews: $totalReviews",
  "- Total retrospectives: $totalRetrospectives",
  "- Total actions tracked: $totalActions",
  "- Open actions: $openActions",
  "- In-progress actions: $inProgressActions",
  "- Done actions: $doneActions",
  "- Blocked actions: $blockedActions",
  "- Overdue actions: $overdueActions",
  "- Overdue P0 actions: $overdueP0Actions",
  "- Overdue P1 actions: $overdueP1Actions",
  "- Overdue severity: $overdueSeverity",
  "- Owner SLA severity: $ownerSlaSeverity",
  "- Owner SLA breach owners: $ownerSlaOwnersWithBreach",
  "- Owner SLA escalation target: $ownerSlaEscalationTarget",
  "- Owner ACK severity: $ownerAckSeverity",
  "- Owner ACK pending/overdue: $ownerAckPendingCount/$ownerAckOverduePendingCount",
  "- Owner ACK on-time rate: $(if ($null -eq $ownerAckOnTimeRatePercent) { "n/a" } else { "$ownerAckOnTimeRatePercent%" })",
  "- Owner ACK escalation target: $ownerAckEscalationTarget",
  "- Escalation closure severity: $ownerEscalationSeverity",
  "- Escalation open/critical open: $ownerEscalationOpenCount/$ownerEscalationCriticalOpenCount",
  "- Escalation overdue open: $ownerEscalationOverdueCount",
  "- Escalation closure target: $ownerEscalationTarget",
  "- Latest week window: $latestReviewWindow",
  "- Latest decision: $latestReviewDecision",
  "- Latest confidence: $latestReviewConfidence",
  "- Latest review completed at: $latestReviewCompletedAt",
  "- Latest review age (days): $latestReviewAgeDaysText",
  "- Latest review file: $latestReviewSource",
  "- Reviews missing decision: $reviewsMissingDecision",
  "- Reviews missing confidence: $reviewsMissingConfidence",
  "- Reviews without actions: $reviewsWithoutActions",
  "",
  "## Decision Distribution",
  "",
  "- go_with_watch: $goWithWatchCount",
  "- hold_release: $holdReleaseCount",
  "- stop_release: $stopReleaseCount",
  "",
  "## Quality Signals",
  "",
  "- Missing decision reviews: $reviewsMissingDecision",
  "- Missing confidence reviews: $reviewsMissingConfidence",
  "- Reviews without actions: $reviewsWithoutActions",
  "- Overdue actions: $overdueActions (severity: $overdueSeverity)",
  "- Overdue P0/P1 actions: $overdueP0Actions/$overdueP1Actions",
  "- Owner SLA severity: $ownerSlaSeverity (breach owners: $ownerSlaOwnersWithBreach, critical: $ownerSlaCriticalOwners)",
  "- Owner SLA escalation target: $ownerSlaEscalationTarget",
  "- Owner ACK severity: $ownerAckSeverity (pending/overdue: $ownerAckPendingCount/$ownerAckOverduePendingCount, critical overdue: $ownerAckCriticalOverduePendingCount)",
  "- Owner ACK on-time rate: $(if ($null -eq $ownerAckOnTimeRatePercent) { "n/a" } else { "$ownerAckOnTimeRatePercent%" })",
  "- Owner ACK escalation target: $ownerAckEscalationTarget",
  "- Escalation closure severity: $ownerEscalationSeverity (open: $ownerEscalationOpenCount, critical open: $ownerEscalationCriticalOpenCount, overdue open: $ownerEscalationOverdueCount)",
  "- Escalation closure target: $ownerEscalationTarget",
  "- Alert thresholds: warning=$OverdueWarningThreshold, critical=$OverdueCriticalThreshold, p0-critical=$OverdueP0CriticalThreshold",
  "",
  "## Recent Weekly Reviews",
  "",
  "| Week Window | Reviewer | Decision | Confidence | Retrospective Started | File |",
  "| --- | --- | --- | --- | --- | --- |"
)

$recentReviews = @($reviewRows | Select-Object -First $MaxRecentItems)
if ($recentReviews.Count -eq 0) {
  $summaryLines += "| - | - | - | - | - | - |"
}
else {
  foreach ($row in $recentReviews) {
    $summaryLines += "| $($row.WeekWindow) | $($row.Reviewer) | $($row.DecisionCode) | $($row.Confidence) | $($row.RetrospectiveStarted) | ``$($row.SourcePath)`` |"
  }
}

$summaryLines += @(
  "",
  "## Recent Retrospectives",
  "",
  "| Review Date | Retrospective ID | Facilitator | Time Window | File |",
  "| --- | --- | --- | --- | --- |"
)

$recentRetros = @($retrospectiveRows | Select-Object -First $MaxRecentItems)
if ($recentRetros.Count -eq 0) {
  $summaryLines += "| - | - | - | - | - |"
}
else {
  foreach ($row in $recentRetros) {
    $summaryLines += "| $($row.ReviewDate) | $($row.RetrospectiveId) | $($row.Facilitator) | $($row.TimeWindow) | ``$($row.SourcePath)`` |"
  }
}

$summaryLines += @(
  "",
  "## Outputs",
  "",
  '- Weekly action tracker: `release-records/WEEKLY_ACTION_TRACKER.md`',
  '- Weekly owner view: `release-records/WEEKLY_REVIEW_OWNER_VIEW.md`',
  '- Weekly owner SLA alerts: `release-records/WEEKLY_OWNER_SLA_ALERTS.md`',
  '- Weekly owner ACK tracker: `release-records/WEEKLY_OWNER_ACK_TRACKER.md`',
  '- Weekly owner ACK policy: `release-records/WEEKLY_OWNER_ACK_POLICY.json`',
  '- Weekly owner ACK state: `release-records/WEEKLY_OWNER_ACK_STATE.json`',
  "- Escalation matrix reference: $ownerSlaEscalationMatrixDisplay",
  "- Data sources:",
  '  - `release-records/weekly-reviews/`',
  '  - `release-records/retrospectives/`'
)

Write-Lines -Path $summaryAbs -Lines $summaryLines
Write-Host "Weekly review summary updated:" -ForegroundColor Green
Write-Host $summaryAbs -ForegroundColor Green

$trackerLines = @(
  "# Weekly Action Tracker",
  "",
  "Generated at: $updatedAt",
  "",
  "## Status Snapshot",
  "",
  "- Total actions: $totalActions",
  "- Open: $openActions",
  "- In-progress: $inProgressActions",
  "- Done: $doneActions",
  "- Blocked: $blockedActions",
  "- Overdue: $overdueActions",
  "- Overdue P0/P1: $overdueP0Actions/$overdueP1Actions",
  "- Overdue severity: $overdueSeverity",
  "",
  "## Status Rules",
  "",
  '- Supported status: `open`, `in_progress`, `done`, `blocked`',
  '- Overdue rule: due date before today and status not `done`/`blocked`',
  "",
  "## Actions",
  "",
  "| Status | Priority | Due Date | Owner | Action | Tracking ID | Source Type | Week Window | Source File |",
  "| --- | --- | --- | --- | --- | --- | --- | --- | --- |"
)

$recentActions = @($actionRows | Select-Object -First 300)
if ($recentActions.Count -eq 0) {
  $trackerLines += "| - | - | - | - | - | - | - | - | - |"
}
else {
  foreach ($row in $recentActions) {
    $statusText = if ($row.IsOverdue -and "$($row.Status)" -ne "done" -and "$($row.Status)" -ne "blocked") { "$($row.Status) (overdue)" } else { "$($row.Status)" }
    $trackerLines += "| $statusText | $($row.Priority) | $($row.DueDate) | $($row.Owner) | $($row.Action) | $($row.TrackingId) | $($row.SourceType) | $($row.WeekWindow) | ``$($row.SourcePath)`` |"
  }
}

Write-Lines -Path $actionTrackerAbs -Lines $trackerLines
Write-Host "Weekly action tracker updated:" -ForegroundColor Green
Write-Host $actionTrackerAbs -ForegroundColor Green

$ownersWithOverdue = @($ownerStats | Where-Object { [int]$_.Overdue -gt 0 }).Count
$ownersWithUnresolvedP0 = @($ownerStats | Where-Object { [int]$_.UnresolvedP0 -gt 0 }).Count

$ownerLines = @(
  "# Weekly Owner View",
  "",
  "Generated at: $updatedAt",
  "",
  "## Snapshot",
  "",
  "- Total owners in tracker: $($ownerStats.Count)",
  "- Owners with overdue actions: $ownersWithOverdue",
  "- Owners with unresolved P0 actions: $ownersWithUnresolvedP0",
  "- Overdue severity: $overdueSeverity",
  "- Owner SLA severity: $ownerSlaSeverity",
  "- Owner SLA breach owners: $ownerSlaOwnersWithBreach",
  "- Owner SLA escalation target: $ownerSlaEscalationTarget",
  "- Owner ACK severity: $ownerAckSeverity",
  "- Owner ACK pending/overdue: $ownerAckPendingCount/$ownerAckOverduePendingCount",
  "- Owner ACK escalation target: $ownerAckEscalationTarget",
  "- Escalation closure severity: $ownerEscalationSeverity",
  "- Escalation open/critical open: $ownerEscalationOpenCount/$ownerEscalationCriticalOpenCount",
  "- Escalation closure target: $ownerEscalationTarget",
  "",
  "## Owner Workload",
  "",
  "| Owner | Total | Open | In-progress | Blocked | Done | Overdue | Overdue P0 | Unresolved P0 | Unresolved P1 | Earliest Due |",
  "| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |"
)
if ($ownerStats.Count -eq 0) {
  $ownerLines += "| - | - | - | - | - | - | - | - | - | - | - |"
}
else {
  foreach ($owner in $ownerStats) {
    $ownerLines += "| $($owner.Owner) | $($owner.Total) | $($owner.Open) | $($owner.InProgress) | $($owner.Blocked) | $($owner.Done) | $($owner.Overdue) | $($owner.OverdueP0) | $($owner.UnresolvedP0) | $($owner.UnresolvedP1) | $($owner.EarliestDue) |"
  }
}

$ownerLines += @(
  "",
  "## Urgent Actions (Top 30)",
  "",
  "| Owner | Priority | Due Date | Status | Action | Tracking ID | Source |",
  "| --- | --- | --- | --- | --- | --- | --- |"
)
$urgentRows = @(
  $actionRows | Where-Object {
    $_.IsOverdue -or "$($_.Priority)".ToUpperInvariant() -eq "P0" -or "$($_.Status)" -eq "blocked"
  } | Select-Object -First 30
)
if ($urgentRows.Count -eq 0) {
  $ownerLines += "| - | - | - | - | - | - | - |"
}
else {
  foreach ($row in $urgentRows) {
    $ownerName = Normalize-OwnerName "$($row.Owner)"
    $ownerLines += "| $ownerName | $($row.Priority) | $($row.DueDate) | $($row.Status) | $($row.Action) | $($row.TrackingId) | ``$($row.SourcePath)`` |"
  }
}

Write-Lines -Path $ownerViewAbs -Lines $ownerLines
Write-Host "Weekly owner view updated:" -ForegroundColor Green
Write-Host $ownerViewAbs -ForegroundColor Green

$ownerSlaLines = @(
  "# Weekly Owner SLA Alerts",
  "",
  "Generated at: $updatedAt",
  "",
  "## Policy Snapshot",
  "",
  "- Owner SLA enabled: $ownerSlaEnabled",
  "- Max unresolved actions per owner: $ownerSlaMaxOpenActionsPerOwner",
  "- Max overdue actions per owner: $ownerSlaMaxOverdueActionsPerOwner",
  "- Critical if owner has overdue P0: $ownerSlaCriticalIfOwnerHasOverdueP0",
  "- Warning owners-with-overdue threshold: $ownerSlaWarningOwnersWithOverdueThreshold",
  "- Critical owners-with-overdue threshold: $ownerSlaCriticalOwnersWithOverdueThreshold",
  "- Escalation matrix: $ownerSlaEscalationMatrixDisplay",
  "- Escalation targets: warning=$ownerSlaEscalationWarningTarget, critical=$ownerSlaEscalationCriticalTarget",
  "",
  "## Snapshot",
  "",
  "- Owner SLA severity: $ownerSlaSeverity",
  "- Owners tracked: $($ownerStats.Count)",
  "- Owners with overdue actions: $ownerSlaOwnersWithOverdue",
  "- Owners with overdue P0 actions: $ownerSlaOwnersWithOverdueP0",
  "- Owners with SLA breach: $ownerSlaOwnersWithBreach",
  "- Critical/Warning breach owners: $ownerSlaCriticalOwners/$ownerSlaWarningOwners",
  "- Suggested escalation target: $ownerSlaEscalationTarget",
  "",
  "## Triggered Owner SLA Alerts",
  ""
)

if (-not $ownerSlaEnabled) {
  $ownerSlaLines += "- Owner SLA policy is disabled."
}
elseif ($ownerSlaRows.Count -eq 0) {
  $ownerSlaLines += "- No owner SLA alerts."
}
else {
  foreach ($row in ($ownerSlaRows | Select-Object -First 50)) {
    $ownerSlaLines += "- [$($row.Severity)] owner=$($row.Owner) escalation=$($row.EscalationTarget): $($row.Reason)"
  }
}

$ownerSlaLines += @(
  "",
  "## Owner Breach Details (Top 50)",
  "",
  "| Owner | Severity | Overdue | Overdue P0 | Unresolved | Escalation Target | Reason |",
  "| --- | --- | --- | --- | --- | --- | --- |"
)
if ($ownerSlaRows.Count -eq 0) {
  $ownerSlaLines += "| - | - | - | - | - | - | - |"
}
else {
  foreach ($row in ($ownerSlaRows | Select-Object -First 50)) {
    $reasonText = "$($row.Reason)" -replace "\|", "/"
    $ownerSlaLines += "| $($row.Owner) | $($row.Severity) | $($row.Overdue) | $($row.OverdueP0) | $($row.Unresolved) | $($row.EscalationTarget) | $reasonText |"
  }
}

Write-Lines -Path $ownerSlaAlertAbs -Lines $ownerSlaLines
Write-Host "Weekly owner SLA alerts updated:" -ForegroundColor Green
Write-Host $ownerSlaAlertAbs -ForegroundColor Green

$ownerAckLines = @(
  "# Weekly Owner ACK Tracker",
  "",
  "Generated at: $updatedAt",
  "",
  "## Policy Snapshot",
  "",
  "- Owner ACK enabled: $ownerAckEnabled",
  "- Max pending ACK count: $ownerAckMaxPendingAcks",
  "- Max overdue pending ACK count: $ownerAckMaxOverduePendingAcks",
  "- Min on-time ACK rate (%): $ownerAckMinOnTimeAckRatePercent",
  "- Max critical ACK latency (minutes): $ownerAckMaxCriticalAckMinutes",
  "- Max unresolved escalations: $ownerAckMaxUnresolvedEscalations",
  "- Max critical unresolved escalations: $ownerAckMaxCriticalUnresolvedEscalations",
  "- Max overdue unresolved escalations: $ownerAckMaxOverdueUnresolvedEscalations",
  "- Max critical resolve latency (minutes): $ownerAckMaxCriticalResolveMinutes",
  "- ACK SLA by severity (minutes): critical=$(Get-AckSlaMinutes -Policy $ownerAckPolicy -Severity 'critical'), warning=$(Get-AckSlaMinutes -Policy $ownerAckPolicy -Severity 'warning'), none=$(Get-AckSlaMinutes -Policy $ownerAckPolicy -Severity 'none')",
  "- Resolve SLA by severity (minutes): critical=$(Get-ResolveSlaMinutes -Policy $ownerAckPolicy -Severity 'critical'), warning=$(Get-ResolveSlaMinutes -Policy $ownerAckPolicy -Severity 'warning'), none=$(Get-ResolveSlaMinutes -Policy $ownerAckPolicy -Severity 'none')",
  "- Escalation matrix: $ownerAckEscalationMatrixDisplay",
  "- Escalation targets: warning=$ownerAckEscalationWarningTarget, critical=$ownerAckEscalationCriticalTarget",
  "",
  "## Snapshot",
  "",
  "- Owner ACK severity: $ownerAckSeverity",
  "- Total ACK entries: $ownerAckTotalEntries",
  "- Pending ACK entries: $ownerAckPendingCount",
  "- Overdue pending ACK entries: $ownerAckOverduePendingCount",
  "- Critical pending ACK entries: $ownerAckCriticalPendingCount",
  "- Critical overdue pending ACK entries: $ownerAckCriticalOverduePendingCount",
  "- Acknowledged entries: $ownerAckAcknowledgedCount",
  "- Resolved entries: $ownerAckResolvedCount",
  "- Dismissed entries: $ownerAckDismissedCount",
  "- On-time/Late ACK entries: $ownerAckOnTimeCount/$ownerAckLateCount",
  "- ACK on-time rate: $(if ($null -eq $ownerAckOnTimeRatePercent) { "n/a" } else { "$ownerAckOnTimeRatePercent%" })",
  "- Mean ACK latency (min): $(if ($null -eq $ownerAckMeanAckMinutes) { "n/a" } else { "$ownerAckMeanAckMinutes" })",
  "- Mean critical ACK latency (min): $(if ($null -eq $ownerAckCriticalMeanAckMinutes) { "n/a" } else { "$ownerAckCriticalMeanAckMinutes" })",
  "- Max ACK latency (min): $(if ($null -eq $ownerAckMaxAckMinutes) { "n/a" } else { "$ownerAckMaxAckMinutes" })",
  "- Escalation closure severity: $ownerEscalationSeverity",
  "- Escalation open/critical open: $ownerEscalationOpenCount/$ownerEscalationCriticalOpenCount",
  "- Escalation overdue open (all/critical): $ownerEscalationOverdueCount/$ownerEscalationCriticalOverdueCount",
  "- Escalation closed entries: $ownerEscalationClosedCount",
  "- Mean escalation handle latency (min): $(if ($null -eq $ownerEscalationMeanHandleMinutes) { "n/a" } else { "$ownerEscalationMeanHandleMinutes" })",
  "- Mean critical escalation handle latency (min): $(if ($null -eq $ownerEscalationCriticalMeanHandleMinutes) { "n/a" } else { "$ownerEscalationCriticalMeanHandleMinutes" })",
  "- Max escalation handle latency (min): $(if ($null -eq $ownerEscalationMaxHandleMinutes) { "n/a" } else { "$ownerEscalationMaxHandleMinutes" })",
  "- Suggested escalation target: $ownerAckEscalationTarget",
  "- Escalation closure target: $ownerEscalationTarget",
  "",
  "## Triggered ACK Alerts",
  ""
)
if (-not $ownerAckEnabled) {
  $ownerAckLines += "- Owner ACK policy is disabled."
}
elseif ($ownerAckAlertRows.Count -eq 0) {
  $ownerAckLines += "- No ACK timing alerts."
}
else {
  foreach ($row in $ownerAckAlertRows) {
    $ownerAckLines += "- [$($row.Severity)] $($row.Rule): $($row.Message)"
  }
}

$ownerAckLines += @(
  "",
  "## Triggered Escalation Closure Alerts",
  ""
)
if (-not $ownerAckEnabled) {
  $ownerAckLines += "- Escalation closure checks are disabled because ACK policy is disabled."
}
elseif ($ownerEscalationAlertRows.Count -eq 0) {
  $ownerAckLines += "- No escalation closure alerts."
}
else {
  foreach ($row in $ownerEscalationAlertRows) {
    $ownerAckLines += "- [$($row.Severity)] $($row.Rule): $($row.Message)"
  }
}

$ownerAckPendingRows = @($ownerAckRows | Where-Object { $_.IsPending } | Select-Object -First 50)
$ownerAckLines += @(
  "",
  "## Pending ACK Entries (Top 50)",
  "",
  "| Ack ID | Owner | Severity | Alert At | Pending Minutes | ACK SLA Minutes | Handling Status | Tracking ID | Source | Note |",
  "| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |"
)
if ($ownerAckPendingRows.Count -eq 0) {
  $ownerAckLines += "| - | - | - | - | - | - | - | - | - | - |"
}
else {
  foreach ($row in $ownerAckPendingRows) {
    $pendingText = if ($null -eq $row.PendingMinutes) { "n/a" } else { "$($row.PendingMinutes)" }
    $sourceText = "$($row.SourceFile)".Replace("|", "/")
    $noteText = "$($row.Note)".Replace("|", "/")
    $ownerAckLines += "| $($row.AckId) | $($row.Owner) | $($row.Severity) | $($row.AlertAt) | $pendingText | $($row.SlaMinutes) | $($row.HandlingStatus) | $($row.TrackingId) | $sourceText | $noteText |"
  }
}

$ownerEscalationOpenTop = @($ownerEscalationOpenRows | Select-Object -First 50)
$ownerAckLines += @(
  "",
  "## Open Escalations (Top 50)",
  "",
  "| Ack ID | Owner | Severity | Handling Status | Alert At | Open Minutes | Resolve SLA Minutes | Overdue | Handled By | Tracking ID | Source |",
  "| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |"
)
if ($ownerEscalationOpenTop.Count -eq 0) {
  $ownerAckLines += "| - | - | - | - | - | - | - | - | - | - | - |"
}
else {
  foreach ($row in $ownerEscalationOpenTop) {
    $openMinutesText = if ($null -eq $row.OpenEscalationMinutes) { "n/a" } else { "$($row.OpenEscalationMinutes)" }
    $overdueText = if ($row.IsOverdueEscalation) { "yes" } else { "no" }
    $sourceText = "$($row.SourceFile)".Replace("|", "/")
    $ownerAckLines += "| $($row.AckId) | $($row.Owner) | $($row.Severity) | $($row.HandlingStatus) | $($row.AlertAt) | $openMinutesText | $($row.ResolveSlaMinutes) | $overdueText | $($row.HandledBy) | $($row.TrackingId) | $sourceText |"
  }
}

$ownerAckRecentRows = @(
  $ownerAckRows | Where-Object { $null -ne $_.AckDelayMinutes } | Sort-Object AckAtParsed -Descending | Select-Object -First 50
)
$ownerAckLines += @(
  "",
  "## Recent ACK Timeline (Top 50)",
  "",
  "| Ack ID | Owner | Severity | Alert At | ACK At | ACK Delay (min) | ACK SLA Minutes | On Time | ACK Status | Handling Status | Handled At | Handle Delay (min) | Resolved At | Source |",
  "| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |"
)
if ($ownerAckRecentRows.Count -eq 0) {
  $ownerAckLines += "| - | - | - | - | - | - | - | - | - | - | - | - | - | - |"
}
else {
  foreach ($row in $ownerAckRecentRows) {
    $onTimeText = if ($row.IsOnTime) { "yes" } elseif ($row.IsLate) { "no" } else { "n/a" }
    $sourceText = "$($row.SourceFile)".Replace("|", "/")
    $handleDelayText = if ($null -eq $row.HandleDelayMinutes) { "n/a" } else { "$($row.HandleDelayMinutes)" }
    $ownerAckLines += "| $($row.AckId) | $($row.Owner) | $($row.Severity) | $($row.AlertAt) | $($row.AckAt) | $($row.AckDelayMinutes) | $($row.SlaMinutes) | $onTimeText | $($row.Status) | $($row.HandlingStatus) | $($row.HandledAt) | $handleDelayText | $($row.ResolvedAt) | $sourceText |"
  }
}

Write-Lines -Path $ownerAckTrackerAbs -Lines $ownerAckLines
Write-Host "Weekly owner ACK tracker updated:" -ForegroundColor Green
Write-Host $ownerAckTrackerAbs -ForegroundColor Green

$overdueLines = @(
  "# Weekly Review Overdue Alerts",
  "",
  "Generated at: $updatedAt",
  "",
  "## Snapshot",
  "",
  "- Overdue actions: $overdueActions",
  "- Overdue P0 actions: $overdueP0Actions",
  "- Overdue P1 actions: $overdueP1Actions",
  "- Overdue severity: $overdueSeverity",
  "- Thresholds: warning=$OverdueWarningThreshold, critical=$OverdueCriticalThreshold, p0-critical=$OverdueP0CriticalThreshold",
  "",
  "## Triggered Alerts",
  ""
)

if ($overdueSeverity -eq "none") {
  $overdueLines += "- No overdue action alerts."
}
else {
  if ($overdueSeverity -eq "critical") {
    $overdueLines += "- [critical] overdue-actions: Overdue action count is $overdueActions."
  }
  elseif ($overdueSeverity -eq "warning") {
    $overdueLines += "- [warning] overdue-actions: Overdue action count is $overdueActions."
  }
  if ($overdueP0Actions -ge $OverdueP0CriticalThreshold) {
    $overdueLines += "- [critical] overdue-p0: Overdue P0 actions are $overdueP0Actions."
  }
}

$overdueTop = @($actionRows | Where-Object { $_.IsOverdue } | Select-Object -First 30)
$overdueLines += @(
  "",
  "## Overdue Actions (Top 30)",
  "",
  "| Priority | Due Date | Owner | Action | Tracking ID | Status | Source |",
  "| --- | --- | --- | --- | --- | --- | --- |"
)
if ($overdueTop.Count -eq 0) {
  $overdueLines += "| - | - | - | - | - | - | - |"
}
else {
  foreach ($row in $overdueTop) {
    $overdueLines += "| $($row.Priority) | $($row.DueDate) | $($row.Owner) | $($row.Action) | $($row.TrackingId) | $($row.Status) | ``$($row.SourcePath)`` |"
  }
}

Write-Lines -Path $overdueAlertAbs -Lines $overdueLines
Write-Host "Weekly overdue alerts updated:" -ForegroundColor Green
Write-Host $overdueAlertAbs -ForegroundColor Green

$metrics = [ordered]@{
  updatedAt = $updatedAt
  reviewCounts = [ordered]@{
    totalWeeklyReviews = $totalReviews
    totalRetrospectives = $totalRetrospectives
    reviewsMissingDecision = $reviewsMissingDecision
    reviewsMissingConfidence = $reviewsMissingConfidence
    reviewsWithoutActions = $reviewsWithoutActions
  }
  actionCounts = [ordered]@{
    totalActions = $totalActions
    open = $openActions
    inProgress = $inProgressActions
    done = $doneActions
    blocked = $blockedActions
    overdue = $overdueActions
    overdueP0 = $overdueP0Actions
    overdueP1 = $overdueP1Actions
  }
  decisionCounts = [ordered]@{
    goWithWatch = $goWithWatchCount
    holdRelease = $holdReleaseCount
    stopRelease = $stopReleaseCount
  }
  latestReview = [ordered]@{
    weekWindow = $latestReviewWindow
    decisionCode = $latestReviewDecision
    confidence = $latestReviewConfidence
    reviewCompletedAt = $latestReviewCompletedAt
    reviewAgeDays = $latestReviewAgeDays
    sourcePath = $latestReviewSource
  }
  qualitySignals = [ordered]@{
    overdueSeverity = $overdueSeverity
    overdueWarningThreshold = $OverdueWarningThreshold
    overdueCriticalThreshold = $OverdueCriticalThreshold
    overdueP0CriticalThreshold = $OverdueP0CriticalThreshold
  }
  ownerSla = [ordered]@{
    enabled = $ownerSlaEnabled
    severity = $ownerSlaSeverity
    ownersTracked = $ownerStats.Count
    ownersWithOverdue = $ownerSlaOwnersWithOverdue
    ownersWithOverdueP0 = $ownerSlaOwnersWithOverdueP0
    ownersWithBreach = $ownerSlaOwnersWithBreach
    criticalOwners = $ownerSlaCriticalOwners
    warningOwners = $ownerSlaWarningOwners
    suggestedEscalationTarget = $ownerSlaEscalationTarget
    escalationMatrixFile = $ownerSlaEscalationMatrixDisplay
    thresholds = [ordered]@{
      maxOpenActionsPerOwner = $ownerSlaMaxOpenActionsPerOwner
      maxOverdueActionsPerOwner = $ownerSlaMaxOverdueActionsPerOwner
      criticalIfOwnerHasOverdueP0 = $ownerSlaCriticalIfOwnerHasOverdueP0
      warningOwnersWithOverdueThreshold = $ownerSlaWarningOwnersWithOverdueThreshold
      criticalOwnersWithOverdueThreshold = $ownerSlaCriticalOwnersWithOverdueThreshold
      maxOverdueDaysByPriority = [ordered]@{
        P0 = Get-AllowedOverdueDays -Policy $ownerSlaPolicy -Priority "P0"
        P1 = Get-AllowedOverdueDays -Policy $ownerSlaPolicy -Priority "P1"
        P2 = Get-AllowedOverdueDays -Policy $ownerSlaPolicy -Priority "P2"
        default = Get-AllowedOverdueDays -Policy $ownerSlaPolicy -Priority "default"
      }
    }
  }
  ownerAck = [ordered]@{
    enabled = $ownerAckEnabled
    severity = $ownerAckSeverity
    totalEntries = $ownerAckTotalEntries
    pendingCount = $ownerAckPendingCount
    overduePendingCount = $ownerAckOverduePendingCount
    criticalPendingCount = $ownerAckCriticalPendingCount
    criticalOverduePendingCount = $ownerAckCriticalOverduePendingCount
    acknowledgedCount = $ownerAckAcknowledgedCount
    resolvedCount = $ownerAckResolvedCount
    dismissedCount = $ownerAckDismissedCount
    ackedCount = $ownerAckAckedCount
    onTimeCount = $ownerAckOnTimeCount
    lateCount = $ownerAckLateCount
    onTimeRatePercent = $ownerAckOnTimeRatePercent
    meanAckMinutes = $ownerAckMeanAckMinutes
    meanCriticalAckMinutes = $ownerAckCriticalMeanAckMinutes
    maxAckMinutes = $ownerAckMaxAckMinutes
    suggestedEscalationTarget = $ownerAckEscalationTarget
    escalationMatrixFile = $ownerAckEscalationMatrixDisplay
    thresholds = [ordered]@{
      maxPendingAcks = $ownerAckMaxPendingAcks
      maxOverduePendingAcks = $ownerAckMaxOverduePendingAcks
      minOnTimeAckRatePercent = $ownerAckMinOnTimeAckRatePercent
      maxCriticalAckMinutes = $ownerAckMaxCriticalAckMinutes
      maxUnresolvedEscalations = $ownerAckMaxUnresolvedEscalations
      maxCriticalUnresolvedEscalations = $ownerAckMaxCriticalUnresolvedEscalations
      maxOverdueUnresolvedEscalations = $ownerAckMaxOverdueUnresolvedEscalations
      maxCriticalResolveMinutes = $ownerAckMaxCriticalResolveMinutes
      maxAckMinutesBySeverity = [ordered]@{
        critical = Get-AckSlaMinutes -Policy $ownerAckPolicy -Severity "critical"
        warning = Get-AckSlaMinutes -Policy $ownerAckPolicy -Severity "warning"
        none = Get-AckSlaMinutes -Policy $ownerAckPolicy -Severity "none"
      }
      resolveSlaMinutesBySeverity = [ordered]@{
        critical = Get-ResolveSlaMinutes -Policy $ownerAckPolicy -Severity "critical"
        warning = Get-ResolveSlaMinutes -Policy $ownerAckPolicy -Severity "warning"
        none = Get-ResolveSlaMinutes -Policy $ownerAckPolicy -Severity "none"
      }
    }
  }
  ownerEscalation = [ordered]@{
    enabled = $ownerAckEnabled
    severity = $ownerEscalationSeverity
    unresolvedCount = $ownerEscalationOpenCount
    criticalUnresolvedCount = $ownerEscalationCriticalOpenCount
    overdueUnresolvedCount = $ownerEscalationOverdueCount
    criticalOverdueUnresolvedCount = $ownerEscalationCriticalOverdueCount
    closedCount = $ownerEscalationClosedCount
    handledCount = $ownerEscalationHandledCount
    meanHandleMinutes = $ownerEscalationMeanHandleMinutes
    meanCriticalHandleMinutes = $ownerEscalationCriticalMeanHandleMinutes
    maxHandleMinutes = $ownerEscalationMaxHandleMinutes
    suggestedEscalationTarget = $ownerEscalationTarget
    escalationMatrixFile = $ownerAckEscalationMatrixDisplay
    thresholds = [ordered]@{
      maxUnresolvedEscalations = $ownerAckMaxUnresolvedEscalations
      maxCriticalUnresolvedEscalations = $ownerAckMaxCriticalUnresolvedEscalations
      maxOverdueUnresolvedEscalations = $ownerAckMaxOverdueUnresolvedEscalations
      maxCriticalResolveMinutes = $ownerAckMaxCriticalResolveMinutes
    }
  }
  ownerStats = @(
    $ownerStats | Select-Object -First 50 | ForEach-Object {
      [ordered]@{
        owner = $_.Owner
        total = $_.Total
        open = $_.Open
        inProgress = $_.InProgress
        blocked = $_.Blocked
        done = $_.Done
        overdue = $_.Overdue
        overdueP0 = $_.OverdueP0
        unresolvedP0 = $_.UnresolvedP0
        unresolvedP1 = $_.UnresolvedP1
        earliestDue = $_.EarliestDue
      }
    }
  )
}

Save-Json -Path $metricsAbs -Value $metrics
Write-Host "Weekly review metrics updated:" -ForegroundColor Green
Write-Host $metricsAbs -ForegroundColor Green
