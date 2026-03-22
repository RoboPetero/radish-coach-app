param(
  [Parameter(Mandatory = $true)]
  [string]$ReleaseRecordPath,

  [string]$OutputDir = "release-records/traceability",
  [switch]$OpenFile = $false,
  [switch]$DryRun = $false
)

$ErrorActionPreference = "Stop"
$repoRoot = Split-Path -Parent $PSScriptRoot

function Resolve-RepoPath {
  param(
    [string]$PathInput
  )

  if ([System.IO.Path]::IsPathRooted($PathInput)) {
    return $PathInput
  }
  return (Join-Path $repoRoot $PathInput)
}

function Read-MetadataValue {
  param(
    [string]$Content,
    [string]$KeyName
  )

  $pattern = "(?m)^- $([regex]::Escape($KeyName))\s*(.+)$"
  $match = [regex]::Match($Content, $pattern)
  if ($match.Success) {
    return $match.Groups[1].Value.Trim()
  }
  return ""
}

function Set-LineValue {
  param(
    [string]$Text,
    [string]$Prefix,
    [string]$Value
  )

  $pattern = "(?m)^- $([regex]::Escape($Prefix)).*$"
  $replacement = "- $Prefix$Value"
  if ($Text -match $pattern) {
    return [regex]::Replace($Text, $pattern, $replacement)
  }
  return $Text
}

$recordPathAbs = Resolve-RepoPath -PathInput $ReleaseRecordPath
if (-not (Test-Path $recordPathAbs)) {
  throw "Release record file not found: $recordPathAbs"
}

$templatePath = Join-Path $repoRoot "RELEASE_TRACEABILITY_TEMPLATE.md"
if (-not (Test-Path $templatePath)) {
  throw "Template file not found: $templatePath"
}

$outputDirAbs = Resolve-RepoPath -PathInput $OutputDir
$recordContent = Get-Content -Path $recordPathAbs -Raw -Encoding UTF8
$templateContent = Get-Content -Path $templatePath -Raw -Encoding UTF8

$version = Read-MetadataValue -Content $recordContent -KeyName "Version:"
$buildTime = Read-MetadataValue -Content $recordContent -KeyName "Build Time:"
$buildType = Read-MetadataValue -Content $recordContent -KeyName "Build Type:"
$gateExecutedAt = Read-MetadataValue -Content $recordContent -KeyName "Gate Executed At:"
$gateResult = Read-MetadataValue -Content $recordContent -KeyName "Gate Result:"

if ([string]::IsNullOrWhiteSpace($version)) { $version = "unknown" }
if ([string]::IsNullOrWhiteSpace($buildTime)) { $buildTime = "-" }
if ([string]::IsNullOrWhiteSpace($buildType)) { $buildType = "release" }
if ([string]::IsNullOrWhiteSpace($gateExecutedAt)) { $gateExecutedAt = "pending" }
if ([string]::IsNullOrWhiteSpace($gateResult)) { $gateResult = "pending" }

$safeVersion = ($version -replace "[^a-zA-Z0-9\.\-_]", "-")
$timestamp = Get-Date -Format "yyyyMMdd-HHmmss"
$fileName = "traceability-$safeVersion-$timestamp.md"
$targetPath = Join-Path $outputDirAbs $fileName

$relativeRecordPath = $recordPathAbs.Substring($repoRoot.Length).TrimStart('\').Replace('\', '/')
$buildTypeMd = "``$buildType``"
$recordPathMd = "``$relativeRecordPath``"
$gateResultMd = "``$gateResult``"

$filledTemplate = $templateContent
$filledTemplate = Set-LineValue -Text $filledTemplate -Prefix "版本号：" -Value $version
$filledTemplate = Set-LineValue -Text $filledTemplate -Prefix "构建时间：" -Value $buildTime
$filledTemplate = Set-LineValue -Text $filledTemplate -Prefix "构建类型：" -Value $buildTypeMd
$filledTemplate = Set-LineValue -Text $filledTemplate -Prefix "验收记录文件（`release-records/`）：" -Value $recordPathMd
$filledTemplate = Set-LineValue -Text $filledTemplate -Prefix "来源验收记录（metadata）：" -Value $recordPathMd
$filledTemplate = Set-LineValue -Text $filledTemplate -Prefix "门禁执行时间：" -Value $gateExecutedAt
$filledTemplate = Set-LineValue -Text $filledTemplate -Prefix "门禁结论：" -Value $gateResultMd

$metadataLines = @(
  "# Auto Filled Metadata",
  "",
  "- Version: $version",
  "- Source Release Record: $relativeRecordPath",
  "- Build Time: $buildTime",
  "- Build Type: $buildType",
  "- Gate Executed At: $gateExecutedAt",
  "- Gate Result: $gateResult",
  ""
)
$metadataBlock = [string]::Join([Environment]::NewLine, $metadataLines)
$finalContent = "$metadataBlock$filledTemplate"

if ($DryRun) {
  Write-Host "Dry run only. Traceability file would be created at:" -ForegroundColor Yellow
  Write-Host $targetPath -ForegroundColor Yellow
  exit 0
}

if (-not (Test-Path $outputDirAbs)) {
  New-Item -ItemType Directory -Path $outputDirAbs | Out-Null
}

Set-Content -Path $targetPath -Value $finalContent -Encoding UTF8
Write-Host "Traceability record created:" -ForegroundColor Green
Write-Host $targetPath -ForegroundColor Green

if ($OpenFile) {
  Start-Process $targetPath
}
