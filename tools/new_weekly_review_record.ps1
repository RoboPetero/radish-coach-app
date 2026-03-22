param(
  [string]$Version = "unknown",
  [string]$WeekWindow = "",
  [string]$Reviewer = "",
  [string]$RelatedWeeklyInput = "release-records/WEEKLY_REVIEW_INPUT.md",
  [string]$RelatedArchiveSnapshot = "release-records/ALERT_ARCHIVE_INDEX.md",
  [string]$TemplateFile = "release-records/WEEKLY_REVIEW_OUTPUT_TEMPLATE.md",
  [string]$OutputDir = "release-records/weekly-reviews",
  [string]$OutputFile = "",
  [switch]$DryRun = $false,
  [switch]$OpenFile = $false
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

function Sanitize-FileToken {
  param([string]$Value)
  if ([string]::IsNullOrWhiteSpace($Value)) { return "unknown" }
  return ([regex]::Replace($Value.Trim(), "[^a-zA-Z0-9._-]", "_"))
}

function Set-Or-AppendLine {
  param(
    [System.Collections.Generic.List[string]]$Lines,
    [string]$Prefix,
    [string]$Value
  )
  $pattern = "^- " + [regex]::Escape($Prefix) + ".*$"
  for ($i = 0; $i -lt $Lines.Count; $i++) {
    if ($Lines[$i] -match $pattern) {
      $Lines[$i] = "- $Prefix $Value"
      return
    }
  }
  $Lines.Insert(0, "- $Prefix $Value")
}

$templateAbs = Resolve-RepoPath $TemplateFile
if (-not (Test-Path $templateAbs)) {
  throw "Weekly review template not found: $templateAbs"
}

if ([string]::IsNullOrWhiteSpace($WeekWindow)) {
  $weekStart = (Get-Date).Date.AddDays(-6).ToString("yyyy-MM-dd")
  $weekEnd = (Get-Date).Date.ToString("yyyy-MM-dd")
  $WeekWindow = "$weekStart to $weekEnd"
}

$reviewCompletedAt = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
$relatedWeeklyInputRel = To-RelativePath (Resolve-RepoPath $RelatedWeeklyInput)
$relatedArchiveSnapshotRel = To-RelativePath (Resolve-RepoPath $RelatedArchiveSnapshot)

$outputAbs = ""
if (-not [string]::IsNullOrWhiteSpace($OutputFile)) {
  $outputAbs = Resolve-RepoPath $OutputFile
}
else {
  $timestamp = Get-Date -Format "yyyyMMdd-HHmmss"
  $versionToken = Sanitize-FileToken $Version
  $outputDirAbs = Resolve-RepoPath $OutputDir
  $outputAbs = Join-Path $outputDirAbs "weekly-review-$versionToken-$timestamp.md"
}

$lines = New-Object System.Collections.Generic.List[string]
foreach ($line in (Get-Content -Path $templateAbs -Encoding UTF8)) {
  [void]$lines.Add($line)
}

Set-Or-AppendLine -Lines $lines -Prefix "Week window:" -Value $WeekWindow
Set-Or-AppendLine -Lines $lines -Prefix "Reviewer:" -Value $Reviewer
Set-Or-AppendLine -Lines $lines -Prefix "Review completed at:" -Value $reviewCompletedAt
Set-Or-AppendLine -Lines $lines -Prefix "Related weekly input:" -Value ("``" + $relatedWeeklyInputRel + "``")
Set-Or-AppendLine -Lines $lines -Prefix "Related archive snapshot:" -Value ("``" + $relatedArchiveSnapshotRel + "``")

if ($DryRun) {
  Write-Host "Dry run mode. Weekly review record would be generated at:" -ForegroundColor Yellow
  Write-Host $outputAbs -ForegroundColor Yellow
  exit 0
}

$outputDirReal = Split-Path -Parent $outputAbs
if (-not (Test-Path $outputDirReal)) {
  New-Item -ItemType Directory -Path $outputDirReal | Out-Null
}

Set-Content -Path $outputAbs -Value ([string]::Join([Environment]::NewLine, $lines)) -Encoding UTF8
Write-Host "Weekly review record generated:" -ForegroundColor Green
Write-Host $outputAbs -ForegroundColor Green

if ($OpenFile) {
  Invoke-Item -Path $outputAbs
}
