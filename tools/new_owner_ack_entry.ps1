param(
  [Parameter(Mandatory = $true)]
  [string]$Owner,
  [ValidateSet("critical", "warning", "none")]
  [string]$Severity = "warning",
  [ValidateSet("pending", "acknowledged", "resolved", "dismissed")]
  [string]$Status = "acknowledged",
  [string]$HandlingStatus = "",
  [string]$HandledBy = "",
  [string]$HandledAt = "",
  [string]$HandlingNote = "",
  [string]$AlertAt = "",
  [string]$AckAt = "",
  [string]$ResolvedAt = "",
  [string]$TrackingId = "",
  [string]$SourceFile = "release-records/WEEKLY_OWNER_SLA_ALERTS.md",
  [string]$Note = "",
  [string]$AckId = "",
  [string]$StateFile = "release-records/WEEKLY_OWNER_ACK_STATE.json"
)

$ErrorActionPreference = "Stop"
$repoRoot = Split-Path -Parent $PSScriptRoot

function Resolve-RepoPath {
  param([string]$PathInput)
  if ([string]::IsNullOrWhiteSpace($PathInput)) { return "" }
  if ([System.IO.Path]::IsPathRooted($PathInput)) { return $PathInput }
  return (Join-Path $repoRoot $PathInput)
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

function Load-JsonOrNull {
  param([string]$Path)
  if (-not (Test-Path $Path)) { return $null }
  $raw = Get-Content -Path $Path -Raw -Encoding UTF8
  if ([string]::IsNullOrWhiteSpace($raw)) { return $null }
  return ($raw | ConvertFrom-Json)
}

function Save-Json {
  param([string]$Path, [object]$Value)
  $dir = Split-Path -Parent $Path
  if (-not (Test-Path $dir)) {
    New-Item -ItemType Directory -Path $dir | Out-Null
  }
  Set-Content -Path $Path -Value ($Value | ConvertTo-Json -Depth 10) -Encoding UTF8
}

$stateAbs = Resolve-RepoPath $StateFile
$now = Get-Date
$nowText = $now.ToString("yyyy-MM-dd HH:mm:ss")

if ([string]::IsNullOrWhiteSpace($AlertAt)) {
  $AlertAt = $nowText
}
if ([string]::IsNullOrWhiteSpace($AckId)) {
  $ownerSlug = ($Owner.Trim().ToLowerInvariant() -replace "[^a-z0-9]+", "-").Trim("-")
  if ([string]::IsNullOrWhiteSpace($ownerSlug)) { $ownerSlug = "owner" }
  $AckId = "ack-$($now.ToString('yyyyMMddHHmmss'))-$ownerSlug"
}
if ($Status -ne "pending" -and [string]::IsNullOrWhiteSpace($AckAt)) {
  $AckAt = $nowText
}
if ($Status -eq "resolved" -and [string]::IsNullOrWhiteSpace($ResolvedAt)) {
  $ResolvedAt = $nowText
}

if ([string]::IsNullOrWhiteSpace($HandlingStatus)) {
  switch ($Status) {
    "pending" { $HandlingStatus = "open" }
    "acknowledged" { $HandlingStatus = "in_progress" }
    "resolved" { $HandlingStatus = "resolved" }
    "dismissed" { $HandlingStatus = "wont_fix" }
    default { $HandlingStatus = "open" }
  }
}
$HandlingStatus = Normalize-HandlingStatus $HandlingStatus
if (($HandlingStatus -eq "resolved" -or $HandlingStatus -eq "mitigated" -or $HandlingStatus -eq "wont_fix") -and [string]::IsNullOrWhiteSpace($HandledAt)) {
  $HandledAt = $nowText
}
if ($HandlingStatus -eq "resolved" -and [string]::IsNullOrWhiteSpace($ResolvedAt)) {
  $ResolvedAt = $HandledAt
}

$state = Load-JsonOrNull $stateAbs
if ($null -eq $state) {
  $state = [PSCustomObject]@{
    updatedAt = ""
    entries = @()
  }
}

$entries = @()
if ($state.PSObject.Properties.Name -contains "entries" -and $state.entries) {
  $entries = @($state.entries)
}

$entry = [PSCustomObject]@{
  ackId = $AckId
  owner = $Owner
  severity = $Severity
  status = $Status
  handlingStatus = $HandlingStatus
  handledBy = if ([string]::IsNullOrWhiteSpace($HandledBy)) { "-" } else { $HandledBy }
  handledAt = if ([string]::IsNullOrWhiteSpace($HandledAt)) { "-" } else { $HandledAt }
  handlingNote = if ([string]::IsNullOrWhiteSpace($HandlingNote)) { "-" } else { $HandlingNote }
  alertAt = $AlertAt
  ackAt = $AckAt
  resolvedAt = $ResolvedAt
  trackingId = if ([string]::IsNullOrWhiteSpace($TrackingId)) { "-" } else { $TrackingId }
  sourceFile = if ([string]::IsNullOrWhiteSpace($SourceFile)) { "-" } else { $SourceFile }
  note = if ([string]::IsNullOrWhiteSpace($Note)) { "-" } else { $Note }
  updatedAt = $nowText
}

$replaced = $false
for ($i = 0; $i -lt $entries.Count; $i++) {
  if ("$($entries[$i].ackId)" -eq $AckId) {
    $entries[$i] = $entry
    $replaced = $true
    break
  }
}
if (-not $replaced) {
  $entries += $entry
}

$entries = @(
  $entries | Sort-Object {
    $dt = Parse-DateSafe "$($_.alertAt)"
    if ($dt -eq [datetime]::MinValue) { [datetime]::MinValue } else { $dt }
  } -Descending
)

Save-Json -Path $stateAbs -Value ([ordered]@{
  updatedAt = $nowText
  entries = $entries
})

Write-Host "Owner ACK entry saved." -ForegroundColor Green
Write-Host "State file: $stateAbs" -ForegroundColor Yellow
Write-Host "Ack ID: $AckId" -ForegroundColor Yellow
Write-Host "Owner: $Owner" -ForegroundColor Yellow
Write-Host "Status: $Status" -ForegroundColor Yellow
Write-Host "Handling status: $HandlingStatus" -ForegroundColor Yellow
