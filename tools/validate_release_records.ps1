param(
  [string]$RecordsDir = "release-records",
  [string]$TraceabilityDir = "release-records/traceability",
  [string]$PolicyReviewDir = "release-records/policy-reviews",
  [string]$TuningComparisonDir = "release-records/tuning-comparisons",
  [string]$ReleaseRecordPath = "",
  [switch]$RequireTraceability = $false,
  [switch]$CheckPolicyGovernance = $false,
  [switch]$RequirePolicyReview = $false,
  [switch]$RequireTuningComparison = $false
)

$ErrorActionPreference = "Stop"
$repoRoot = Split-Path -Parent $PSScriptRoot

function Resolve-RepoPath {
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

function To-RelativePath {
  param(
    [string]$AbsolutePath
  )

  if ([string]::IsNullOrWhiteSpace($AbsolutePath)) {
    return ""
  }
  if ($AbsolutePath.StartsWith($repoRoot, [System.StringComparison]::OrdinalIgnoreCase)) {
    return $AbsolutePath.Substring($repoRoot.Length).TrimStart('\').Replace('\', '/')
  }
  return $AbsolutePath.Replace('\', '/')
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

function Find-LatestVersionFile {
  param(
    [string]$DirAbs,
    [string]$SafeVersion
  )

  if ([string]::IsNullOrWhiteSpace($DirAbs) -or -not (Test-Path $DirAbs)) {
    return $null
  }

  $matches = @(
    Get-ChildItem -Path $DirAbs -Filter "*$SafeVersion*.md" -Recurse -File
  )
  if ($matches.Count -eq 0) {
    return $null
  }
  return ($matches | Sort-Object -Property LastWriteTime -Descending | Select-Object -First 1)
}

function Validate-OneRecord {
  param(
    [string]$FilePath,
    [string]$TraceabilityDirAbs,
    [string]$PolicyReviewDirAbs,
    [string]$TuningComparisonDirAbs,
    [switch]$RequireTraceabilityFlag,
    [switch]$CheckPolicyGovernanceFlag,
    [switch]$RequirePolicyReviewFlag,
    [switch]$RequireTuningComparisonFlag
  )

  $errors = @()
  $warnings = @()
  $content = Get-Content -Path $FilePath -Raw -Encoding UTF8

  $requiredKeys = @(
    "Version:",
    "Build Time:",
    "Build Type:",
    "Tester:",
    "Verifier:",
    "Device:",
    "OS Version:",
    "Gate Script:",
    "Gate Executed At:",
    "Gate Result:",
    "Gate Failure Step:"
  )

  $meta = @{}
  foreach ($key in $requiredKeys) {
    $value = Read-MetadataValue -Content $content -KeyName $key
    $meta[$key] = $value
    if ([string]::IsNullOrWhiteSpace($value)) {
      $errors += "Missing metadata: $key"
    }
  }

  $gateResult = ($meta["Gate Result:"] | ForEach-Object { $_.ToLowerInvariant() })
  if ($gateResult -and @("pending", "passed", "failed") -notcontains $gateResult) {
    $errors += "Invalid Gate Result value: $gateResult"
  }

  $gateExecuted = $meta["Gate Executed At:"]
  $failureStep = $meta["Gate Failure Step:"]
  if ($gateResult -ne "pending" -and $gateResult -ne "" -and $gateExecuted -eq "pending") {
    $errors += "Gate Executed At cannot be pending when Gate Result is $gateResult"
  }
  if ($gateResult -eq "passed" -and $failureStep -ne "none") {
    $warnings += "Gate Failure Step should be none when Gate Result is passed"
  }
  if ($gateResult -eq "failed" -and $failureStep -eq "none") {
    $warnings += "Gate Failure Step should describe failed step when Gate Result is failed"
  }

  $requiredSectionPatterns = @(
    "(?m)^##\s*1\.",
    "(?m)^##\s*2\.",
    "(?m)^##\s*6\."
  )
  foreach ($sectionPattern in $requiredSectionPatterns) {
    if (-not ([regex]::IsMatch($content, $sectionPattern))) {
      $warnings += "Missing section heading pattern: $sectionPattern"
    }
  }

  $version = $meta["Version:"]
  if ([string]::IsNullOrWhiteSpace($version)) {
    $version = "unknown"
  }
  $safeVersion = ($version -replace "[^a-zA-Z0-9\.\-_]", "-")
  $relativeRecordPath = To-RelativePath -AbsolutePath $FilePath

  if (-not [string]::IsNullOrWhiteSpace($TraceabilityDirAbs) -and (Test-Path $TraceabilityDirAbs)) {
    $traceabilityMatches = @(
      Get-ChildItem -Path $TraceabilityDirAbs -Filter "*$safeVersion*.md" -Recurse -File
    )

    if ($traceabilityMatches.Count -eq 0) {
      if ($RequireTraceabilityFlag) {
        $errors += "No traceability file found for version $version under $TraceabilityDirAbs"
      }
      else {
        $warnings += "No traceability file found for version $version (recommended before final release)"
      }
    }
    else {
      $selectedTraceability = $traceabilityMatches | Sort-Object -Property LastWriteTime -Descending | Select-Object -First 1
      $traceContent = Get-Content -Path $selectedTraceability.FullName -Raw -Encoding UTF8
      $traceVersion = Read-MetadataValue -Content $traceContent -KeyName "Version:"
      $traceSourceRecord = Read-MetadataValue -Content $traceContent -KeyName "Source Release Record:"

      if (-not [string]::IsNullOrWhiteSpace($traceVersion) -and $traceVersion -ne $version) {
        $warnings += "Traceability version mismatch: traceability=$traceVersion, releaseRecord=$version"
      }
      if ([string]::IsNullOrWhiteSpace($traceSourceRecord)) {
        $warnings += "Traceability metadata is missing Source Release Record"
      }
      elseif ($traceSourceRecord -ne $relativeRecordPath) {
        $warnings += "Traceability Source Release Record mismatch: $traceSourceRecord"
      }
    }
  }

  if ($CheckPolicyGovernanceFlag -or $RequirePolicyReviewFlag -or $RequireTuningComparisonFlag) {
    $selectedPolicyReview = $null
    $selectedPolicyReviewRel = ""
    $selectedTuningComparison = $null

    if ([string]::IsNullOrWhiteSpace($PolicyReviewDirAbs) -or -not (Test-Path $PolicyReviewDirAbs)) {
      if ($RequirePolicyReviewFlag) {
        $errors += "Policy review directory not found: $PolicyReviewDirAbs"
      }
      else {
        $warnings += "Policy review directory not found: $PolicyReviewDirAbs"
      }
    }
    else {
      $selectedPolicyReview = Find-LatestVersionFile -DirAbs $PolicyReviewDirAbs -SafeVersion $safeVersion
      if ($null -eq $selectedPolicyReview) {
        if ($RequirePolicyReviewFlag) {
          $errors += "No policy review record found for version $version under $PolicyReviewDirAbs"
        }
        else {
          $warnings += "No policy review record found for version $version (recommended when policy changed)"
        }
      }
      else {
        $selectedPolicyReviewRel = To-RelativePath -AbsolutePath $selectedPolicyReview.FullName
        $policyReviewContent = Get-Content -Path $selectedPolicyReview.FullName -Raw -Encoding UTF8
        $policyReviewRequiredKeys = @(
          "Change ID:",
          "Version:",
          "Created At:",
          "Change Reason:",
          "Baseline Decision Code:",
          "Baseline Risk Level:",
          "Policy File:",
          "Decision Hint File:",
          "Trend Report File:",
          "Rollback Rules File:"
        )
        foreach ($key in $policyReviewRequiredKeys) {
          $value = Read-MetadataValue -Content $policyReviewContent -KeyName $key
          if ([string]::IsNullOrWhiteSpace($value)) {
            $errors += "Policy review missing metadata: $key ($selectedPolicyReviewRel)"
          }
        }

        $policyReviewVersion = Read-MetadataValue -Content $policyReviewContent -KeyName "Version:"
        if (-not [string]::IsNullOrWhiteSpace($policyReviewVersion) -and $policyReviewVersion -ne $version) {
          $errors += "Policy review version mismatch: policyReview=$policyReviewVersion, releaseRecord=$version"
        }

        $policyReviewSectionPatterns = @(
          "(?m)^##\s*1\.",
          "(?m)^##\s*2\.",
          "(?m)^##\s*3\.",
          "(?m)^##\s*4\.",
          "(?m)^##\s*5\.",
          "(?m)^##\s*6\."
        )
        foreach ($sectionPattern in $policyReviewSectionPatterns) {
          if (-not ([regex]::IsMatch($policyReviewContent, $sectionPattern))) {
            $warnings += "Policy review missing section heading pattern: $sectionPattern ($selectedPolicyReviewRel)"
          }
        }

        foreach ($refKey in @("Policy File:", "Decision Hint File:", "Trend Report File:", "Rollback Rules File:")) {
          $refValue = Read-MetadataValue -Content $policyReviewContent -KeyName $refKey
          if (-not [string]::IsNullOrWhiteSpace($refValue)) {
            $refAbs = Resolve-RepoPath -PathInput $refValue
            if (-not (Test-Path $refAbs)) {
              $warnings += "Policy review reference file not found ($refKey): $refValue"
            }
          }
        }
      }
    }

    if ([string]::IsNullOrWhiteSpace($TuningComparisonDirAbs) -or -not (Test-Path $TuningComparisonDirAbs)) {
      if ($RequireTuningComparisonFlag) {
        $errors += "Tuning comparison directory not found: $TuningComparisonDirAbs"
      }
      else {
        $warnings += "Tuning comparison directory not found: $TuningComparisonDirAbs"
      }
    }
    else {
      $selectedTuningComparison = Find-LatestVersionFile -DirAbs $TuningComparisonDirAbs -SafeVersion $safeVersion
      if ($null -eq $selectedTuningComparison) {
        if ($RequireTuningComparisonFlag) {
          $errors += "No tuning comparison record found for version $version under $TuningComparisonDirAbs"
        }
        else {
          $warnings += "No tuning comparison record found for version $version (recommended after policy tuning)"
        }
      }
      else {
        $selectedTuningComparisonRel = To-RelativePath -AbsolutePath $selectedTuningComparison.FullName
        $comparisonContent = Get-Content -Path $selectedTuningComparison.FullName -Raw -Encoding UTF8
        $comparisonRequiredKeys = @(
          "Comparison ID:",
          "Version:",
          "Created At:",
          "Related Review Record:",
          "Decision Hint File:",
          "Dashboard File:",
          "Trend Report File:"
        )
        foreach ($key in $comparisonRequiredKeys) {
          $value = Read-MetadataValue -Content $comparisonContent -KeyName $key
          if ([string]::IsNullOrWhiteSpace($value)) {
            $errors += "Tuning comparison missing metadata: $key ($selectedTuningComparisonRel)"
          }
        }

        $comparisonVersion = Read-MetadataValue -Content $comparisonContent -KeyName "Version:"
        if (-not [string]::IsNullOrWhiteSpace($comparisonVersion) -and $comparisonVersion -ne $version) {
          $errors += "Tuning comparison version mismatch: comparison=$comparisonVersion, releaseRecord=$version"
        }

        $relatedReviewRecord = Read-MetadataValue -Content $comparisonContent -KeyName "Related Review Record:"
        if ([string]::IsNullOrWhiteSpace($relatedReviewRecord)) {
          if ($RequirePolicyReviewFlag) {
            $errors += "Tuning comparison must reference Related Review Record when policy review is required"
          }
        }
        else {
          $relatedReviewAbs = Resolve-RepoPath -PathInput $relatedReviewRecord
          if (-not (Test-Path $relatedReviewAbs)) {
            $errors += "Related review record not found: $relatedReviewRecord"
          }
          elseif (-not [string]::IsNullOrWhiteSpace($selectedPolicyReviewRel)) {
            $relatedReviewRel = To-RelativePath -AbsolutePath $relatedReviewAbs
            if ($relatedReviewRel -ne $selectedPolicyReviewRel) {
              $warnings += "Tuning comparison references different review record than latest matched review: $relatedReviewRel"
            }
          }
        }

        $comparisonSectionPatterns = @(
          "(?m)^##\s*1\.",
          "(?m)^##\s*2\.",
          "(?m)^##\s*3\.",
          "(?m)^##\s*4\.",
          "(?m)^##\s*5\.",
          "(?m)^##\s*6\."
        )
        foreach ($sectionPattern in $comparisonSectionPatterns) {
          if (-not ([regex]::IsMatch($comparisonContent, $sectionPattern))) {
            $warnings += "Tuning comparison missing section heading pattern: $sectionPattern ($selectedTuningComparisonRel)"
          }
        }

        foreach ($refKey in @("Decision Hint File:", "Dashboard File:", "Trend Report File:")) {
          $refValue = Read-MetadataValue -Content $comparisonContent -KeyName $refKey
          if (-not [string]::IsNullOrWhiteSpace($refValue)) {
            $refAbs = Resolve-RepoPath -PathInput $refValue
            if (-not (Test-Path $refAbs)) {
              $warnings += "Tuning comparison reference file not found ($refKey): $refValue"
            }
          }
        }
      }
    }
  }

  return [PSCustomObject]@{
    FilePath = $FilePath
    Errors = $errors
    Warnings = $warnings
  }
}

$recordsDirAbs = Resolve-RepoPath -PathInput $RecordsDir
$traceabilityDirAbs = Resolve-RepoPath -PathInput $TraceabilityDir
$policyReviewDirAbs = Resolve-RepoPath -PathInput $PolicyReviewDir
$tuningComparisonDirAbs = Resolve-RepoPath -PathInput $TuningComparisonDir
$targetRecordAbs = Resolve-RepoPath -PathInput $ReleaseRecordPath

$recordFiles = @()
if (-not [string]::IsNullOrWhiteSpace($targetRecordAbs)) {
  if (-not (Test-Path $targetRecordAbs)) {
    Write-Host "Validation failed: target release record not found: $targetRecordAbs" -ForegroundColor Red
    exit 1
  }
  $recordFiles = @(Get-Item -Path $targetRecordAbs)
}
else {
  if (-not (Test-Path $recordsDirAbs)) {
    Write-Host "No release-records directory found, skip validation." -ForegroundColor Yellow
    exit 0
  }
  $recordFiles = @(
    Get-ChildItem -Path $recordsDirAbs -Filter "smoke-record-*.md" -Recurse -File |
      Where-Object { $_.FullName -notmatch "[\\/]+examples[\\/]+" }
  )
}

if ($recordFiles.Count -eq 0) {
  Write-Host "No release record files found, skip validation." -ForegroundColor Yellow
  exit 0
}

$results = @()
foreach ($file in $recordFiles) {
  $results += Validate-OneRecord `
    -FilePath $file.FullName `
    -TraceabilityDirAbs $traceabilityDirAbs `
    -PolicyReviewDirAbs $policyReviewDirAbs `
    -TuningComparisonDirAbs $tuningComparisonDirAbs `
    -RequireTraceabilityFlag:$RequireTraceability `
    -CheckPolicyGovernanceFlag:$CheckPolicyGovernance `
    -RequirePolicyReviewFlag:$RequirePolicyReview `
    -RequireTuningComparisonFlag:$RequireTuningComparison
}

$totalErrors = 0
$totalWarnings = 0
foreach ($result in $results) {
  $relative = $result.FilePath.Substring($repoRoot.Length).TrimStart('\').Replace('\', '/')
  if ($result.Errors.Count -gt 0 -or $result.Warnings.Count -gt 0) {
    Write-Host ""
    Write-Host "Record: $relative" -ForegroundColor Cyan
  }
  foreach ($errorLine in $result.Errors) {
    $totalErrors++
    Write-Host "  [ERROR] $errorLine" -ForegroundColor Red
  }
  foreach ($warningLine in $result.Warnings) {
    $totalWarnings++
    Write-Host "  [WARN ] $warningLine" -ForegroundColor Yellow
  }
}

Write-Host ""
Write-Host "Validation summary: records=$($recordFiles.Count), errors=$totalErrors, warnings=$totalWarnings" -ForegroundColor Cyan

if ($totalErrors -gt 0) {
  exit 1
}

if ($totalWarnings -gt 0) {
  Write-Host "Validation passed with warnings." -ForegroundColor Yellow
}
else {
  Write-Host "Validation passed." -ForegroundColor Green
}
