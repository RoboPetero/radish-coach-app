param(
  [Parameter(Mandatory = $true)]
  [string]$Version,

  [ValidateSet("debug", "release")]
  [string]$BuildType = "release",

  [string]$Tester = "",
  [string]$Verifier = "",
  [string]$Device = "",
  [string]$OsVersion = "",

  [string]$OutputDir = "release-records",
  [switch]$OpenFile = $false,
  [switch]$DryRun = $false,
  [switch]$SkipIndexUpdate = $false
)

$ErrorActionPreference = "Stop"

$repoRoot = Split-Path -Parent $PSScriptRoot
$templatePath = Join-Path $repoRoot "RELEASE_SMOKE_RECORD_TEMPLATE.md"
if (-not (Test-Path $templatePath)) {
  throw "Template file not found: $templatePath"
}

$timestamp = Get-Date -Format "yyyyMMdd-HHmmss"
$displayTime = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
$safeVersion = ($Version -replace "[^a-zA-Z0-9\.\-_]", "-")
$fileName = "smoke-record-$safeVersion-$timestamp-$BuildType.md"
$targetDir = Join-Path $repoRoot $OutputDir
$targetPath = Join-Path $targetDir $fileName

$templateContent = Get-Content -Path $templatePath -Raw -Encoding UTF8
$metadataLines = @(
  "# Auto Filled Metadata",
  "",
  "- Version: $Version",
  "- Build Time: $displayTime",
  "- Build Type: $BuildType",
  "- Tester: $Tester",
  "- Verifier: $Verifier",
  "- Device: $Device",
  "- OS Version: $OsVersion",
  "- Gate Script: tools/run_stage_gate.ps1",
  "- Gate Executed At: pending",
  "- Gate Result: pending",
  "- Gate Failure Step: none",
  ""
)
$metadataBlock = [string]::Join([Environment]::NewLine, $metadataLines)
$content = "$metadataBlock$templateContent"

if ($DryRun) {
  Write-Host "Dry run only. File would be created at:" -ForegroundColor Yellow
  Write-Host $targetPath -ForegroundColor Yellow
  exit 0
}

if (-not (Test-Path $targetDir)) {
  New-Item -ItemType Directory -Path $targetDir | Out-Null
}

Set-Content -Path $targetPath -Value $content -Encoding UTF8
Write-Host "Smoke record created:" -ForegroundColor Green
Write-Host $targetPath -ForegroundColor Green

if ($OpenFile) {
  Start-Process $targetPath
}

if (-not $SkipIndexUpdate) {
  $indexScript = Join-Path $PSScriptRoot "update_release_reports.ps1"
  if (Test-Path $indexScript) {
    & $indexScript -RecordsDir "release-records" -OutputFile "release-records/INDEX.md"
  }
}
