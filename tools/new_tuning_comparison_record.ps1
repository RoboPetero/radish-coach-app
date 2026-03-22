param(
  [Parameter(Mandatory = $true)]
  [string]$Version,

  [string]$RelatedReviewRecord = "",
  [string]$OutputDir = "release-records/tuning-comparisons",
  [string]$DecisionHintFile = "release-records/DECISION_HINT.md",
  [string]$DashboardFile = "release-records/RELEASE_DASHBOARD.md",
  [string]$TrendReportFile = "release-records/TREND_REPORT.md",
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

$decisionPathAbs = Resolve-RepoPath -PathInput $DecisionHintFile
$dashboardPathAbs = Resolve-RepoPath -PathInput $DashboardFile
$trendPathAbs = Resolve-RepoPath -PathInput $TrendReportFile
$outputDirAbs = Resolve-RepoPath -PathInput $OutputDir

$decisionCode = "unknown"
$riskLevel = "unknown"
$windowFailureRate = "unknown"
$consecutiveFailed = "unknown"
$todayFailed = "unknown"
$todayPending = "unknown"
if (Test-Path $decisionPathAbs) {
  $decisionRaw = Get-Content -Path $decisionPathAbs -Raw -Encoding UTF8
  $decisionCode = Read-BulletValue -Content $decisionRaw -Label "Decision code:"
  $riskLevel = Read-BulletValue -Content $decisionRaw -Label "Risk level:"
  $windowFailureRate = Read-BulletValue -Content $decisionRaw -Label "Recent window failure rate:"
  $consecutiveFailed = Read-BulletValue -Content $decisionRaw -Label "Consecutive failed records:"
  $todayFailed = Read-BulletValue -Content $decisionRaw -Label "Today failed:"
  $todayPending = Read-BulletValue -Content $decisionRaw -Label "Today pending:"
}

$timestamp = Get-Date -Format "yyyyMMdd-HHmmss"
$displayTime = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
$safeVersion = ($Version -replace "[^a-zA-Z0-9\.\-_]", "-")
$comparisonId = "TUNE-$timestamp"
$fileName = "tuning-comparison-$safeVersion-$timestamp.md"
$targetPath = Join-Path $outputDirAbs $fileName

$decisionPathRel = To-RelativePath -AbsolutePath $decisionPathAbs
$dashboardPathRel = To-RelativePath -AbsolutePath $dashboardPathAbs
$trendPathRel = To-RelativePath -AbsolutePath $trendPathAbs
$reviewRecordRel = ""
if (-not [string]::IsNullOrWhiteSpace($RelatedReviewRecord)) {
  $reviewRecordRel = To-RelativePath -AbsolutePath (Resolve-RepoPath -PathInput $RelatedReviewRecord)
}

$lines = New-Object System.Collections.Generic.List[string]
$lines.Add("# Threshold Tuning Comparison Record")
$lines.Add("")
$lines.Add("# Auto Filled Metadata")
$lines.Add("")
$lines.Add("- Comparison ID: $comparisonId")
$lines.Add("- Version: $Version")
$lines.Add("- Created At: $displayTime")
$lines.Add("- Related Review Record: $reviewRecordRel")
$lines.Add("- Decision Hint File: $decisionPathRel")
$lines.Add("- Dashboard File: $dashboardPathRel")
$lines.Add("- Trend Report File: $trendPathRel")
$lines.Add("")
$lines.Add("## 1. Basic Info")
$lines.Add("")
$lines.Add("- Comparison ID: $comparisonId")
$lines.Add("- Version: $Version")
$lines.Add("- Created At: $displayTime")
$lines.Add("- Author:")
$lines.Add("- Related review record: $reviewRecordRel")
$lines.Add("")
$lines.Add("## 2. Before")
$lines.Add("")
$lines.Add("- Decision code: $decisionCode")
$lines.Add("- Risk level: $riskLevel")
$lines.Add("- Window failure rate: $windowFailureRate")
$lines.Add("- Consecutive failed records: $consecutiveFailed")
$lines.Add("- Today failed records: $todayFailed")
$lines.Add("- Today pending records: $todayPending")
$lines.Add("")
$lines.Add("## 3. Tuning Changes")
$lines.Add("")
$lines.Add("- Target fields:")
$lines.Add("- Before values:")
$lines.Add("- After values:")
$lines.Add("- Reason:")
$lines.Add("")
$lines.Add("## 4. After")
$lines.Add("")
$lines.Add("- Decision code:")
$lines.Add("- Risk level:")
$lines.Add("- Window failure rate:")
$lines.Add("- Consecutive failed records:")
$lines.Add("- Today failed records:")
$lines.Add("- Today pending records:")
$lines.Add("")
$lines.Add("## 5. Delta Summary")
$lines.Add("")
$lines.Add("- Reduced false positives:")
$lines.Add("- Reduced false negatives:")
$lines.Add("- Improved decision stability:")
$lines.Add("- Rollback needed:")
$lines.Add("- Notes:")
$lines.Add("")
$lines.Add("## 6. Reference Reports")
$lines.Add("")
$lines.Add("- $decisionPathRel")
$lines.Add("- $dashboardPathRel")
$lines.Add("- $trendPathRel")

$finalContent = [string]::Join([Environment]::NewLine, $lines)
if ($DryRun) {
  Write-Host "Dry run only. Comparison record would be created at:" -ForegroundColor Yellow
  Write-Host $targetPath -ForegroundColor Yellow
  exit 0
}

if (-not (Test-Path $outputDirAbs)) {
  New-Item -ItemType Directory -Path $outputDirAbs | Out-Null
}

Set-Content -Path $targetPath -Value $finalContent -Encoding UTF8
Write-Host "Tuning comparison record created:" -ForegroundColor Green
Write-Host $targetPath -ForegroundColor Green

if ($OpenFile) {
  Start-Process $targetPath
}
