param(
  [switch]$SkipFullTest = $false,
  [string]$ReleaseRecordPath = "",
  [switch]$RequireReleaseRecord = $false
)

$ErrorActionPreference = "Stop"
$repoRoot = Split-Path -Parent $PSScriptRoot
$script:CurrentStepName = "pre-check"

function Resolve-RecordPath {
  param(
    [string]$PathInput
  )

  if ([string]::IsNullOrWhiteSpace($PathInput)) {
    return ""
  }

  if ([System.IO.Path]::IsPathRooted($PathInput)) {
    return $PathInput
  }

  return (Join-Path $repoRoot $PathInput)
}

function Set-Or-AppendMetadataLine {
  param(
    [string]$Content,
    [string]$Prefix,
    [string]$Value
  )

  $pattern = "(?m)^- $([regex]::Escape($Prefix)).*$"
  $replacement = "- $Prefix $Value"
  if ($Content -match $pattern) {
    return [regex]::Replace($Content, $pattern, $replacement)
  }

  return "$Content`r`n$replacement"
}

function Update-ReleaseRecordMetadata {
  param(
    [string]$Path,
    [string]$Result,
    [string]$FailureStep
  )

  if ([string]::IsNullOrWhiteSpace($Path)) {
    return
  }
  if (-not (Test-Path $Path)) {
    return
  }

  $now = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
  $content = Get-Content -Path $Path -Raw -Encoding UTF8
  $content = Set-Or-AppendMetadataLine -Content $content -Prefix "Gate Script:" -Value "tools/run_stage_gate.ps1"
  $content = Set-Or-AppendMetadataLine -Content $content -Prefix "Gate Executed At:" -Value $now
  $content = Set-Or-AppendMetadataLine -Content $content -Prefix "Gate Result:" -Value $Result
  $content = Set-Or-AppendMetadataLine -Content $content -Prefix "Gate Failure Step:" -Value $FailureStep
  Set-Content -Path $Path -Value $content -Encoding UTF8
}

function Run-Step {
  param(
    [string]$Name,
    [string]$Command
  )

  $script:CurrentStepName = $Name
  Write-Host ""
  Write-Host "==> $Name" -ForegroundColor Cyan
  Invoke-Expression $Command
  if ($LASTEXITCODE -ne 0) {
    throw "Step failed: $Name"
  }
}

$resolvedRecordPath = Resolve-RecordPath -PathInput $ReleaseRecordPath

try {
  if ($RequireReleaseRecord -and [string]::IsNullOrWhiteSpace($resolvedRecordPath)) {
    throw "ReleaseRecordPath is required when RequireReleaseRecord is enabled."
  }

  if (-not [string]::IsNullOrWhiteSpace($resolvedRecordPath)) {
    if (-not (Test-Path $resolvedRecordPath)) {
      throw "Release record file not found: $resolvedRecordPath"
    }
    Write-Host "Release record attached: $resolvedRecordPath" -ForegroundColor Yellow
  }

  Run-Step `
    -Name "Analyze core chains" `
    -Command "flutter analyze lib/features/chat lib/features/payment lib/features/voice lib/pages/home_page.dart lib/pay/PaymentService.dart lib/pages/chat/bottom_input_field.dart --no-fatal-infos --no-fatal-warnings"

  Write-Host "Analyze step completed (see RELEASE_GATE_CHECKLIST.md for baseline policy)." -ForegroundColor Yellow

  Run-Step `
    -Name "Run payment and voice tests" `
    -Command "flutter test test/features/payment test/features/voice"

  if (-not $SkipFullTest) {
    Run-Step `
      -Name "Run full test suite" `
      -Command "flutter test"
  }

  Write-Host ""
  Write-Host "Stage gate passed." -ForegroundColor Green
  Update-ReleaseRecordMetadata -Path $resolvedRecordPath -Result "passed" -FailureStep "none"
  if ($SkipFullTest) {
    Write-Host "Note: full test suite was skipped." -ForegroundColor Yellow
  }
}
catch {
  Update-ReleaseRecordMetadata -Path $resolvedRecordPath -Result "failed" -FailureStep $script:CurrentStepName
  Write-Host ""
  Write-Host "Stage gate failed: $($_.Exception.Message)" -ForegroundColor Red
  exit 1
}
