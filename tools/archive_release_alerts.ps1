param(
  [string]$DecisionHintFile = "release-records/DECISION_HINT.md",
  [string]$RiskAnomalyFile = "release-records/RISK_ANOMALY_ALERTS.md",
  [string]$DashboardFile = "release-records/RELEASE_DASHBOARD.md",
  [string]$NotificationStateFile = "release-records/ALERT_NOTIFICATION_STATE.json",
  [string]$ArchiveDir = "release-records/alert-archives",
  [string]$ArchiveIndexFile = "release-records/ALERT_ARCHIVE_INDEX.md",
  [string]$ReleaseRecordPath = "",
  [string]$Version = "",
  [switch]$DryRun = $false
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
  foreach ($fmt in @("yyyy-MM-dd HH:mm:ss", "yyyy/MM/dd HH:mm:ss")) {
    if ([datetime]::TryParseExact($Value, $fmt, $null, [System.Globalization.DateTimeStyles]::None, [ref]$parsed)) { return $parsed }
  }
  if ([datetime]::TryParse($Value, [ref]$parsed)) { return $parsed }
  return [datetime]::MinValue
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
  if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir | Out-Null }
  Set-Content -Path $Path -Value ([string]::Join([Environment]::NewLine, $Lines)) -Encoding UTF8
}

function Sanitize-FileToken {
  param([string]$Text)
  if ([string]::IsNullOrWhiteSpace($Text)) { return "unknown" }
  return ([regex]::Replace($Text.Trim(), "[^a-zA-Z0-9._-]", "_"))
}

function To-IntSafe {
  param([string]$Value, [int]$Default = 0)
  $tmp = 0
  if ([int]::TryParse("$Value", [ref]$tmp)) { return $tmp }
  return $Default
}

$decisionHintAbs = Resolve-RepoPath $DecisionHintFile
$riskAnomalyAbs = Resolve-RepoPath $RiskAnomalyFile
$dashboardAbs = Resolve-RepoPath $DashboardFile
$notificationStateAbs = Resolve-RepoPath $NotificationStateFile
$archiveDirAbs = Resolve-RepoPath $ArchiveDir
$archiveIndexAbs = Resolve-RepoPath $ArchiveIndexFile

if (-not (Test-Path $decisionHintAbs)) {
  throw "Decision hint file not found: $decisionHintAbs"
}
if (-not (Test-Path $riskAnomalyAbs)) {
  throw "Risk anomaly file not found: $riskAnomalyAbs"
}

$decisionContent = Get-Content -Path $decisionHintAbs -Raw -Encoding UTF8
$riskContent = Get-Content -Path $riskAnomalyAbs -Raw -Encoding UTF8

$decisionCode = Read-BulletValue $decisionContent "Decision code:"
$riskLevel = Read-BulletValue $decisionContent "Risk level:"
$riskScore = Read-BulletValue $decisionContent "Risk score:"
$riskAnomalyState = Read-BulletValue $decisionContent "Risk anomaly state:"
$recommendation = Read-BulletValue $decisionContent "Recommendation:"

if ([string]::IsNullOrWhiteSpace($decisionCode)) { $decisionCode = "unknown" }
if ([string]::IsNullOrWhiteSpace($riskLevel)) { $riskLevel = "unknown" }
if ([string]::IsNullOrWhiteSpace($riskScore)) { $riskScore = "unknown" }
if ([string]::IsNullOrWhiteSpace($riskAnomalyState)) { $riskAnomalyState = "unknown" }
if ([string]::IsNullOrWhiteSpace($recommendation)) { $recommendation = "-" }

$archiveVersion = "$Version"
if ([string]::IsNullOrWhiteSpace($archiveVersion) -and -not [string]::IsNullOrWhiteSpace($ReleaseRecordPath)) {
  $releaseRecordAbs = Resolve-RepoPath $ReleaseRecordPath
  if (Test-Path $releaseRecordAbs) {
    $releaseRecordContent = Get-Content -Path $releaseRecordAbs -Raw -Encoding UTF8
    $archiveVersion = Read-BulletValue $releaseRecordContent "Version:"
  }
}
if ([string]::IsNullOrWhiteSpace($archiveVersion)) { $archiveVersion = "unknown" }

$anomalyMatches = [regex]::Matches($riskContent, "(?m)^- \[(critical|warning)\]\s*([^:]+):\s*(.+)$")
$anomalies = @()
foreach ($m in $anomalyMatches) {
  $anomalies += [PSCustomObject]@{
    severity = $m.Groups[1].Value.Trim()
    rule = $m.Groups[2].Value.Trim()
    message = $m.Groups[3].Value.Trim()
  }
}
$anomalyCount = $anomalies.Count

$notificationStatus = "state_missing"
$notificationReason = "-"
$notificationChannels = "-"
$notificationDetail = "-"
$notificationTimestamp = "-"

$notificationState = Load-JsonOrNull $notificationStateAbs
if ($notificationState) {
  $events = @()
  if ($notificationState.events) { $events = @($notificationState.events) }
  if ($events.Count -eq 0) {
    $notificationStatus = "no_event"
  }
  else {
    $latestEvent = @($events | Sort-Object { Parse-DateSafe "$($_.timestamp)" } -Descending | Select-Object -First 1)[0]
    $isSuppressed = [bool]$latestEvent.suppressed
    $notificationStatus = if ($isSuppressed) { "suppressed" } else { "sent" }
    $notificationReason = if ([string]::IsNullOrWhiteSpace("$($latestEvent.reason)")) { "-" } else { "$($latestEvent.reason)" }
    $notificationDetail = if ([string]::IsNullOrWhiteSpace("$($latestEvent.detail)")) { "-" } else { "$($latestEvent.detail)" }
    $notificationTimestamp = if ([string]::IsNullOrWhiteSpace("$($latestEvent.timestamp)")) { "-" } else { "$($latestEvent.timestamp)" }
    $channelList = @()
    if ($latestEvent.channels) { $channelList = @($latestEvent.channels) }
    if ($channelList.Count -gt 0) {
      $notificationChannels = ($channelList -join ",")
    }
  }
}

$archivedAt = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
$fileTimestamp = Get-Date -Format "yyyyMMdd-HHmmss"
$versionToken = Sanitize-FileToken $archiveVersion
$archiveName = "alert-archive-$versionToken-$fileTimestamp.md"
$archiveAbs = Join-Path $archiveDirAbs $archiveName

$releaseRecordRel = "-"
if (-not [string]::IsNullOrWhiteSpace($ReleaseRecordPath)) {
  $releaseRecordRel = To-RelativePath (Resolve-RepoPath $ReleaseRecordPath)
}

$decisionHintRel = To-RelativePath $decisionHintAbs
$riskAnomalyRel = To-RelativePath $riskAnomalyAbs
$dashboardRel = if (Test-Path $dashboardAbs) { To-RelativePath $dashboardAbs } else { "-" }
$notificationStateRel = if (Test-Path $notificationStateAbs) { To-RelativePath $notificationStateAbs } else { "-" }

$archiveLines = @(
  "# Alert Archive Snapshot",
  "",
  "- Archived At: $archivedAt",
  "- Version: $archiveVersion",
  "- Decision Code: $decisionCode",
  "- Risk Level: $riskLevel",
  "- Risk Score: $riskScore",
  "- Risk Anomaly State: $riskAnomalyState",
  "- Anomaly Count: $anomalyCount",
  "- Notification Status: $notificationStatus",
  "- Notification Reason: $notificationReason",
  "- Notification Channels: $notificationChannels",
  "- Source Release Record: $releaseRecordRel",
  "",
  "## Recommendation Snapshot",
  "",
  "- Recommendation: $recommendation",
  "",
  "## Source Files",
  "",
  "- Decision hint: $decisionHintRel",
  "- Risk anomaly report: $riskAnomalyRel",
  "- Release dashboard: $dashboardRel",
  "- Notification state: $notificationStateRel",
  "",
  "## Triggered Anomalies",
  ""
)

if ($anomalies.Count -eq 0) {
  $archiveLines += "- No risk anomaly alerts."
}
else {
  foreach ($item in $anomalies) {
    $archiveLines += "- [$($item.severity)] $($item.rule): $($item.message)"
  }
}

$archiveLines += @(
  "",
  "## Notification Snapshot",
  "",
  "- Latest event timestamp: $notificationTimestamp",
  "- Latest event status: $notificationStatus",
  "- Latest event reason: $notificationReason",
  "- Latest event detail: $notificationDetail",
  "- Latest event channels: $notificationChannels",
  "",
  "## Reviewer Notes",
  "",
  "- Owner:",
  "- Follow-up:",
  "- Link to retrospective:"
)

if ($DryRun) {
  Write-Host "Dry run mode. Alert archive file would be generated at:" -ForegroundColor Yellow
  Write-Host $archiveAbs -ForegroundColor Yellow
}
else {
  Write-Lines $archiveAbs $archiveLines
  Write-Host "Alert archive snapshot created:" -ForegroundColor Green
  Write-Host $archiveAbs -ForegroundColor Green
}

$archiveFiles = @()
if (Test-Path $archiveDirAbs) {
  $archiveFiles = @(
    Get-ChildItem -Path $archiveDirAbs -Filter "alert-archive-*.md" -Recurse -File
  )
}

$archiveRows = @()
foreach ($f in $archiveFiles) {
  $content = Get-Content -Path $f.FullName -Raw -Encoding UTF8
  $itemArchivedAt = Read-BulletValue $content "Archived At:"
  $itemVersion = Read-BulletValue $content "Version:"
  $itemDecision = Read-BulletValue $content "Decision Code:"
  $itemRiskLevel = Read-BulletValue $content "Risk Level:"
  $itemRiskScore = Read-BulletValue $content "Risk Score:"
  $itemAnomalyCount = Read-BulletValue $content "Anomaly Count:"
  $itemNotificationStatus = Read-BulletValue $content "Notification Status:"
  $sortTime = Parse-DateSafe $itemArchivedAt
  if ($sortTime -eq [datetime]::MinValue) { $sortTime = $f.LastWriteTime }
  $archiveRows += [PSCustomObject]@{
    ArchivedAt = if ([string]::IsNullOrWhiteSpace($itemArchivedAt)) { "-" } else { $itemArchivedAt }
    Version = if ([string]::IsNullOrWhiteSpace($itemVersion)) { "-" } else { $itemVersion }
    DecisionCode = if ([string]::IsNullOrWhiteSpace($itemDecision)) { "-" } else { $itemDecision }
    RiskLevel = if ([string]::IsNullOrWhiteSpace($itemRiskLevel)) { "-" } else { $itemRiskLevel }
    RiskScore = if ([string]::IsNullOrWhiteSpace($itemRiskScore)) { "-" } else { $itemRiskScore }
    AnomalyCount = if ([string]::IsNullOrWhiteSpace($itemAnomalyCount)) { "-" } else { $itemAnomalyCount }
    NotificationStatus = if ([string]::IsNullOrWhiteSpace($itemNotificationStatus)) { "-" } else { $itemNotificationStatus }
    RelativePath = To-RelativePath $f.FullName
    SortTime = $sortTime
  }
}

$archiveRows = @($archiveRows | Sort-Object -Property SortTime -Descending)
$totalArchiveCount = $archiveRows.Count
$holdCount = @($archiveRows | Where-Object { "$($_.DecisionCode)" -eq "hold_release" }).Count
$highRiskCount = @($archiveRows | Where-Object { "$($_.RiskLevel)" -eq "high" }).Count
$anomalyArchiveCount = @($archiveRows | Where-Object { (To-IntSafe "$($_.AnomalyCount)") -gt 0 }).Count
$latestArchivePath = if ($archiveRows.Count -gt 0) { "$($archiveRows[0].RelativePath)" } else { "-" }

$indexLines = @(
  "# Alert Archive Index",
  "",
  "Generated at: $archivedAt",
  "",
  "## Summary",
  "",
  "- Total archive records: $totalArchiveCount",
  "- hold_release records: $holdCount",
  "- High risk records: $highRiskCount",
  "- Records with anomalies: $anomalyArchiveCount",
  "- Latest archive file: $latestArchivePath",
  "",
  "## Archive Records",
  "",
  "| Archived At | Version | Decision | Risk Level | Risk Score | Anomaly Count | Notification | File |",
  "| --- | --- | --- | --- | --- | --- | --- | --- |"
)

if ($archiveRows.Count -eq 0) {
  $indexLines += "| - | - | - | - | - | - | - | - |"
}
else {
  foreach ($row in $archiveRows) {
    $indexLines += "| $($row.ArchivedAt) | $($row.Version) | $($row.DecisionCode) | $($row.RiskLevel) | $($row.RiskScore) | $($row.AnomalyCount) | $($row.NotificationStatus) | ``$($row.RelativePath)`` |"
  }
}

if ($DryRun) {
  Write-Host "Dry run mode. Alert archive index would be rebuilt at:" -ForegroundColor Yellow
  Write-Host $archiveIndexAbs -ForegroundColor Yellow
  exit 0
}

Write-Lines $archiveIndexAbs $indexLines
Write-Host "Alert archive index updated:" -ForegroundColor Green
Write-Host $archiveIndexAbs -ForegroundColor Green
