param(
  [string]$RetrospectiveId = "",
  [string]$Facilitator = "",
  [string]$RelatedWeeklyInput = "release-records/WEEKLY_REVIEW_INPUT.md",
  [string]$RelatedWeeklyOutput = "",
  [string]$RelatedAlertArchive = "release-records/ALERT_ARCHIVE_INDEX.md",
  [string]$TemplateFile = "release-records/ALERT_RETROSPECTIVE_TEMPLATE.md",
  [string]$OutputDir = "release-records/retrospectives",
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
  throw "Retrospective template not found: $templateAbs"
}

if ([string]::IsNullOrWhiteSpace($RetrospectiveId)) {
  $RetrospectiveId = "retro-" + (Get-Date -Format "yyyyMMdd-HHmmss")
}

$reviewDate = Get-Date -Format "yyyy-MM-dd"
$retrospectiveIdToken = Sanitize-FileToken $RetrospectiveId

$outputAbs = ""
if (-not [string]::IsNullOrWhiteSpace($OutputFile)) {
  $outputAbs = Resolve-RepoPath $OutputFile
}
else {
  $timestamp = Get-Date -Format "yyyyMMdd-HHmmss"
  $outputDirAbs = Resolve-RepoPath $OutputDir
  $outputAbs = Join-Path $outputDirAbs "alert-retrospective-$retrospectiveIdToken-$timestamp.md"
}

$relatedWeeklyInputRel = To-RelativePath (Resolve-RepoPath $RelatedWeeklyInput)
$relatedWeeklyOutputRel = if ([string]::IsNullOrWhiteSpace($RelatedWeeklyOutput)) { "" } else { To-RelativePath (Resolve-RepoPath $RelatedWeeklyOutput) }
$relatedAlertArchiveRel = To-RelativePath (Resolve-RepoPath $RelatedAlertArchive)

$lines = New-Object System.Collections.Generic.List[string]
foreach ($line in (Get-Content -Path $templateAbs -Encoding UTF8)) {
  [void]$lines.Add($line)
}

Set-Or-AppendLine -Lines $lines -Prefix "Retrospective ID:" -Value $RetrospectiveId
Set-Or-AppendLine -Lines $lines -Prefix "Review date:" -Value $reviewDate
Set-Or-AppendLine -Lines $lines -Prefix "Facilitator:" -Value $Facilitator
Set-Or-AppendLine -Lines $lines -Prefix "Related weekly input:" -Value ("``" + $relatedWeeklyInputRel + "``")
if ([string]::IsNullOrWhiteSpace($relatedWeeklyOutputRel)) {
  Set-Or-AppendLine -Lines $lines -Prefix "Related weekly output:" -Value "-"
}
else {
  Set-Or-AppendLine -Lines $lines -Prefix "Related weekly output:" -Value ("``" + $relatedWeeklyOutputRel + "``")
}
Set-Or-AppendLine -Lines $lines -Prefix "Related alert archive:" -Value ("``" + $relatedAlertArchiveRel + "``")

if ($DryRun) {
  Write-Host "Dry run mode. Retrospective record would be generated at:" -ForegroundColor Yellow
  Write-Host $outputAbs -ForegroundColor Yellow
  exit 0
}

$outputDirReal = Split-Path -Parent $outputAbs
if (-not (Test-Path $outputDirReal)) {
  New-Item -ItemType Directory -Path $outputDirReal | Out-Null
}

Set-Content -Path $outputAbs -Value ([string]::Join([Environment]::NewLine, $lines)) -Encoding UTF8
Write-Host "Retrospective record generated:" -ForegroundColor Green
Write-Host $outputAbs -ForegroundColor Green

if ($OpenFile) {
  Invoke-Item -Path $outputAbs
}
