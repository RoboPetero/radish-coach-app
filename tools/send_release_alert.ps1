param(
  [string]$DecisionHintFile = "release-records/DECISION_HINT.md",
  [string]$RiskAnomalyFile = "release-records/RISK_ANOMALY_ALERTS.md",
  [string]$DashboardFile = "release-records/RELEASE_DASHBOARD.md",
  [string]$NotificationPolicyFile = "release-records/ALERT_NOTIFICATION_POLICY.json",
  [string]$NotificationStateFile = "release-records/ALERT_NOTIFICATION_STATE.json",
  [string]$AlertScope = "release_gate",
  [string]$AdditionalSummary = "",
  [string]$AdditionalFile = "",
  [string]$WebhookUrl = "",
  [string]$EmailTo = "",
  [ValidateSet("always", "on_anomaly", "on_hold_or_high_risk")]
  [string]$NotifyMode = "on_anomaly",
  [string]$SubjectPrefix = "[Release Gate]",
  [string]$EmailAttachmentPath = "",
  [switch]$FailOnWebhookError = $false,
  [switch]$ForceNotify = $false,
  [switch]$DryRun = $false
)

$ErrorActionPreference = "Stop"
$repoRoot = Split-Path -Parent $PSScriptRoot
$explicitChannelProvided = (-not [string]::IsNullOrWhiteSpace($WebhookUrl)) -or (-not [string]::IsNullOrWhiteSpace($EmailTo))
$notifyModeExplicit = $PSBoundParameters.ContainsKey("NotifyMode")
$subjectPrefixExplicit = $PSBoundParameters.ContainsKey("SubjectPrefix")
$attachmentExplicit = $PSBoundParameters.ContainsKey("EmailAttachmentPath")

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
  if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir | Out-Null }
  Set-Content -Path $Path -Value ($Value | ConvertTo-Json -Depth 10) -Encoding UTF8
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

function Test-InQuietHours {
  param([datetime]$Now, [string]$StartText, [string]$EndText)
  try {
    $start = [timespan]::Parse($StartText)
    $end = [timespan]::Parse($EndText)
  }
  catch {
    return $false
  }
  if ($start -eq $end) { return $false }
  $now = $Now.TimeOfDay
  if ($start -lt $end) { return ($now -ge $start -and $now -lt $end) }
  return ($now -ge $start -or $now -lt $end)
}

function Compress-LastSentEntries {
  param([array]$Entries, [int]$MaxEntries)
  $sorted = @($Entries | Sort-Object { Parse-DateSafe "$($_.sentAt)" } -Descending)
  $seen = @{}
  $result = @()
  foreach ($entry in $sorted) {
    $fp = "$($entry.fingerprint)"
    if ([string]::IsNullOrWhiteSpace($fp)) { continue }
    if (-not $seen.ContainsKey($fp)) {
      $seen[$fp] = $true
      $result += $entry
    }
  }
  if ($MaxEntries -gt 0 -and $result.Count -gt $MaxEntries) {
    $result = @($result | Select-Object -First $MaxEntries)
  }
  return $result
}

$policyEnabled = $true
$dedupWindowMinutes = 30
$stateMaxEntries = 200
$quietHoursEnabled = $false
$quietHoursStart = "23:00"
$quietHoursEnd = "08:00"
$allowCriticalDuringQuietHours = $true

$policyAbs = Resolve-RepoPath $NotificationPolicyFile
$policy = Load-JsonOrNull $policyAbs
if ($policy) {
  if ($policy.PSObject.Properties.Name -contains "enabled") {
    $policyEnabled = [bool]$policy.enabled
  }
  if ([string]::IsNullOrWhiteSpace($WebhookUrl) -and -not [string]::IsNullOrWhiteSpace("$($policy.webhookUrl)")) {
    $WebhookUrl = "$($policy.webhookUrl)"
  }
  if ([string]::IsNullOrWhiteSpace($EmailTo) -and -not [string]::IsNullOrWhiteSpace("$($policy.emailTo)")) {
    $EmailTo = "$($policy.emailTo)"
  }
  if (-not $notifyModeExplicit -and -not [string]::IsNullOrWhiteSpace("$($policy.notifyMode)")) {
    $NotifyMode = "$($policy.notifyMode)"
  }
  if (-not $subjectPrefixExplicit -and -not [string]::IsNullOrWhiteSpace("$($policy.subjectPrefix)")) {
    $SubjectPrefix = "$($policy.subjectPrefix)"
  }
  if (-not $attachmentExplicit -and [string]::IsNullOrWhiteSpace($EmailAttachmentPath) -and -not [string]::IsNullOrWhiteSpace("$($policy.emailAttachmentPath)")) {
    $EmailAttachmentPath = "$($policy.emailAttachmentPath)"
  }

  $tmpInt = 0
  if ($policy.PSObject.Properties.Name -contains "dedupWindowMinutes" -and [int]::TryParse("$($policy.dedupWindowMinutes)", [ref]$tmpInt) -and $tmpInt -ge 0) {
    $dedupWindowMinutes = $tmpInt
  }
  if ($policy.PSObject.Properties.Name -contains "stateMaxEntries" -and [int]::TryParse("$($policy.stateMaxEntries)", [ref]$tmpInt) -and $tmpInt -gt 0) {
    $stateMaxEntries = $tmpInt
  }
  if ($policy.quietHours) {
    if ($policy.quietHours.PSObject.Properties.Name -contains "enabled") {
      $quietHoursEnabled = [bool]$policy.quietHours.enabled
    }
    if (-not [string]::IsNullOrWhiteSpace("$($policy.quietHours.start)")) {
      $quietHoursStart = "$($policy.quietHours.start)"
    }
    if (-not [string]::IsNullOrWhiteSpace("$($policy.quietHours.end)")) {
      $quietHoursEnd = "$($policy.quietHours.end)"
    }
    if ($policy.quietHours.PSObject.Properties.Name -contains "allowCriticalDuringQuietHours") {
      $allowCriticalDuringQuietHours = [bool]$policy.quietHours.allowCriticalDuringQuietHours
    }
  }
}

$decisionHintAbs = Resolve-RepoPath $DecisionHintFile
$riskAnomalyAbs = Resolve-RepoPath $RiskAnomalyFile
$dashboardAbs = Resolve-RepoPath $DashboardFile
$stateAbs = Resolve-RepoPath $NotificationStateFile
$additionalFileAbs = Resolve-RepoPath $AdditionalFile

if (-not (Test-Path $decisionHintAbs)) {
  throw "Decision hint file not found: $decisionHintAbs"
}
if (-not (Test-Path $riskAnomalyAbs)) {
  throw "Risk anomaly file not found: $riskAnomalyAbs"
}

$decisionContent = Get-Content -Path $decisionHintAbs -Raw -Encoding UTF8
$anomalyContent = Get-Content -Path $riskAnomalyAbs -Raw -Encoding UTF8

$additionalFileRel = ""
$additionalFileStatus = ""
$additionalFileMissing = $false
if (-not [string]::IsNullOrWhiteSpace($additionalFileAbs)) {
  if (Test-Path $additionalFileAbs) {
    $additionalFileRel = To-RelativePath $additionalFileAbs
    try {
      $additionalContent = Get-Content -Path $additionalFileAbs -Raw -Encoding UTF8
      $additionalFileStatus = Read-BulletValue $additionalContent "Gate status:"
      if ([string]::IsNullOrWhiteSpace($additionalFileStatus)) {
        $additionalFileStatus = Read-BulletValue $additionalContent "Overdue severity:"
      }
      if ([string]::IsNullOrWhiteSpace($additionalFileStatus)) {
        $additionalFileStatus = Read-BulletValue $additionalContent "Owner SLA severity:"
      }
      if ([string]::IsNullOrWhiteSpace($additionalFileStatus)) {
        $additionalFileStatus = Read-BulletValue $additionalContent "Owner ACK severity:"
      }
    }
    catch {
      $additionalFileStatus = ""
    }
  }
  else {
    $additionalFileMissing = $true
  }
}

$decisionCode = Read-BulletValue $decisionContent "Decision code:"
$riskLevel = Read-BulletValue $decisionContent "Risk level:"
$riskScoreText = Read-BulletValue $decisionContent "Risk score:"
$anomalyState = Read-BulletValue $decisionContent "Risk anomaly state:"

if ([string]::IsNullOrWhiteSpace($decisionCode)) { $decisionCode = "unknown" }
if ([string]::IsNullOrWhiteSpace($riskLevel)) { $riskLevel = "unknown" }
if ([string]::IsNullOrWhiteSpace($riskScoreText)) { $riskScoreText = "unknown" }
if ([string]::IsNullOrWhiteSpace($anomalyState)) { $anomalyState = "unknown" }

$anomalyMatches = [regex]::Matches($anomalyContent, "(?m)^- \[(critical|warning)\]\s*([^:]+):\s*(.+)$")
$anomalies = @()
foreach ($m in $anomalyMatches) {
  $anomalies += [PSCustomObject]@{
    severity = $m.Groups[1].Value
    rule = $m.Groups[2].Value.Trim()
    message = $m.Groups[3].Value.Trim()
  }
}
$anomalyCount = $anomalies.Count
$criticalAnomalyCount = @($anomalies | Where-Object { $_.severity -eq "critical" }).Count
$isCriticalSignal = ($decisionCode -eq "hold_release") -or ($riskLevel -eq "high") -or ($criticalAnomalyCount -gt 0)

$stateRaw = Load-JsonOrNull $stateAbs
$lastSentEntries = @()
$eventHistory = @()
if ($stateRaw) {
  if ($stateRaw.lastSent) { $lastSentEntries = @($stateRaw.lastSent) }
  if ($stateRaw.events) { $eventHistory = @($stateRaw.events) }
}

$anomalyRuleSignature = @($anomalies | ForEach-Object { "$($_.severity):$($_.rule)" } | Sort-Object)
$additionalSummaryNormalized = if ([string]::IsNullOrWhiteSpace($AdditionalSummary)) { "" } else { $AdditionalSummary.Trim() }
$additionalFingerprint = "$additionalSummaryNormalized|$additionalFileRel|$additionalFileStatus|$additionalFileMissing"
$fingerprint = "$AlertScope|$decisionCode|$riskLevel|$anomalyState|$($anomalyRuleSignature -join ',')|$additionalFingerprint"

$shouldNotify = $true
switch ($NotifyMode) {
  "on_anomaly" {
    $shouldNotify = $anomalyCount -gt 0
  }
  "on_hold_or_high_risk" {
    $shouldNotify = ($decisionCode -eq "hold_release") -or ($riskLevel -eq "high")
  }
  default {
    $shouldNotify = $true
  }
}

$now = Get-Date
$nowText = $now.ToString("yyyy-MM-dd HH:mm:ss")
$inQuietHours = $quietHoursEnabled -and (Test-InQuietHours -Now $now -StartText $quietHoursStart -EndText $quietHoursEnd)

$latestSentEntry = @($lastSentEntries | Where-Object { "$($_.fingerprint)" -eq $fingerprint } | Sort-Object { Parse-DateSafe "$($_.sentAt)" } -Descending | Select-Object -First 1)
$minutesSinceLastSent = $null
if ($latestSentEntry.Count -gt 0) {
  $lastSentAt = Parse-DateSafe "$($latestSentEntry[0].sentAt)"
  if ($lastSentAt -ne [datetime]::MinValue) {
    $minutesSinceLastSent = [math]::Round(($now - $lastSentAt).TotalMinutes, 2)
  }
}

$suppressionReason = ""
$suppressionDetail = ""
if (-not $policyEnabled -and -not $explicitChannelProvided -and -not $ForceNotify) {
  $suppressionReason = "policy_disabled"
  $suppressionDetail = "Notification policy is disabled and no explicit channel is provided."
}
elseif (-not $shouldNotify -and -not $ForceNotify) {
  $suppressionReason = "notify_mode"
  $suppressionDetail = "NotifyMode=$NotifyMode and current signal does not match."
}
elseif ($inQuietHours -and -not $ForceNotify -and (-not $allowCriticalDuringQuietHours -or -not $isCriticalSignal)) {
  $suppressionReason = "quiet_hours"
  $suppressionDetail = "Current time is inside quiet hours ($quietHoursStart-$quietHoursEnd)."
}
elseif ($dedupWindowMinutes -gt 0 -and $null -ne $minutesSinceLastSent -and $minutesSinceLastSent -lt $dedupWindowMinutes -and -not $ForceNotify) {
  $suppressionReason = "dedupe_window"
  $suppressionDetail = "Same alert fingerprint was sent $minutesSinceLastSent minutes ago (< $dedupWindowMinutes)."
}
elseif ([string]::IsNullOrWhiteSpace($WebhookUrl) -and [string]::IsNullOrWhiteSpace($EmailTo)) {
  $suppressionReason = "no_channel"
  $suppressionDetail = "No external channel configured (WebhookUrl/EmailTo)."
}

$decisionHintRel = To-RelativePath $decisionHintAbs
$riskAnomalyRel = To-RelativePath $riskAnomalyAbs
$dashboardRel = To-RelativePath $dashboardAbs
$headline = "decision=$decisionCode risk=$riskLevel score=$riskScoreText anomaly=$anomalyState count=$anomalyCount"

$messageLines = @(
  "Release alert ($AlertScope)",
  $headline,
  "decision_hint=$decisionHintRel",
  "risk_anomaly=$riskAnomalyRel"
)
if (-not [string]::IsNullOrWhiteSpace($additionalSummaryNormalized)) {
  $messageLines += "context_summary=$additionalSummaryNormalized"
}
if (-not [string]::IsNullOrWhiteSpace($additionalFileRel)) {
  $messageLines += "context_file=$additionalFileRel"
}
elseif ($additionalFileMissing) {
  $messageLines += "context_file_missing=$AdditionalFile"
}
if (-not [string]::IsNullOrWhiteSpace($additionalFileStatus)) {
  $messageLines += "context_status=$additionalFileStatus"
}
if (-not [string]::IsNullOrWhiteSpace($dashboardRel)) {
  $messageLines += "dashboard=$dashboardRel"
}
if ($anomalies.Count -gt 0) {
  $messageLines += "top_anomalies:"
  foreach ($item in ($anomalies | Select-Object -First 5)) {
    $messageLines += "- [$($item.severity)] $($item.rule): $($item.message)"
  }
}
else {
  $messageLines += "top_anomalies: none"
}
$messageText = [string]::Join("`n", $messageLines)

if ($DryRun) {
  Write-Host "Dry run mode. External release alert payload preview:" -ForegroundColor Yellow
  if ([string]::IsNullOrWhiteSpace($suppressionReason)) {
    Write-Host "Dry run evaluation: notification would be sent." -ForegroundColor Green
  }
  else {
    Write-Host "Dry run evaluation: notification would be skipped ($suppressionReason)." -ForegroundColor Yellow
    if (-not [string]::IsNullOrWhiteSpace($suppressionDetail)) {
      Write-Host $suppressionDetail -ForegroundColor Yellow
    }
  }
  Write-Host $messageText -ForegroundColor Yellow
  exit 0
}

$sentChannels = @()
$sendFailed = $false
if ([string]::IsNullOrWhiteSpace($suppressionReason)) {
  if (-not [string]::IsNullOrWhiteSpace($WebhookUrl)) {
    $payload = [ordered]@{
      text = $messageText
      scope = $AlertScope
      decisionCode = $decisionCode
      riskLevel = $riskLevel
      riskScore = $riskScoreText
      anomalyState = $anomalyState
      anomalyCount = $anomalyCount
      anomalies = $anomalies
      context = [ordered]@{
        summary = $additionalSummaryNormalized
        file = $additionalFileRel
        status = $additionalFileStatus
      }
      links = [ordered]@{
        decisionHint = $decisionHintRel
        riskAnomaly = $riskAnomalyRel
        dashboard = $dashboardRel
      }
    }
    try {
      Invoke-RestMethod -Method Post -Uri $WebhookUrl -ContentType "application/json" -Body ($payload | ConvertTo-Json -Depth 8) | Out-Null
      Write-Host "Webhook release alert sent." -ForegroundColor Green
      $sentChannels += "webhook"
    }
    catch {
      Write-Host "Webhook release alert failed: $($_.Exception.Message)" -ForegroundColor Red
      $sendFailed = $true
      if ($FailOnWebhookError) { throw }
    }
  }

  if (-not [string]::IsNullOrWhiteSpace($EmailTo)) {
    $mailScript = Join-Path $PSScriptRoot "open_mail_with_attachment.ps1"
    if (-not (Test-Path $mailScript)) {
      Write-Host "Mail helper script not found: $mailScript" -ForegroundColor Yellow
      $sendFailed = $true
    }
    else {
      $attachmentAbs = Resolve-RepoPath $EmailAttachmentPath
      if ([string]::IsNullOrWhiteSpace($attachmentAbs)) {
        $attachmentAbs = $riskAnomalyAbs
      }
      if (-not (Test-Path $attachmentAbs)) {
        Write-Host "Email attachment not found: $attachmentAbs" -ForegroundColor Yellow
        $sendFailed = $true
      }
      else {
        try {
          $subject = "$SubjectPrefix $AlertScope $decisionCode $riskLevel $riskScoreText"
          & $mailScript -To $EmailTo -AttachmentPath $attachmentAbs -Subject $subject -Body $messageText
          Write-Host "Email draft opened for release alert." -ForegroundColor Green
          $sentChannels += "email"
        }
        catch {
          Write-Host "Email release alert failed: $($_.Exception.Message)" -ForegroundColor Red
          $sendFailed = $true
        }
      }
    }
  }

  if ($sentChannels.Count -eq 0) {
    $suppressionReason = "delivery_failed"
    $suppressionDetail = "No notification channel completed successfully."
  }
}

$event = [PSCustomObject]@{
  timestamp = $nowText
  scope = $AlertScope
  fingerprint = $fingerprint
  decisionCode = $decisionCode
  riskLevel = $riskLevel
  riskScore = $riskScoreText
  anomalyState = $anomalyState
  anomalyCount = $anomalyCount
  additionalSummary = $additionalSummaryNormalized
  additionalFile = $additionalFileRel
  additionalStatus = $additionalFileStatus
  mode = $NotifyMode
  force = [bool]$ForceNotify
  quietHoursApplied = [bool]$inQuietHours
  dedupWindowMinutes = $dedupWindowMinutes
  channels = $sentChannels
  suppressed = -not [string]::IsNullOrWhiteSpace($suppressionReason)
  reason = $suppressionReason
  detail = $suppressionDetail
}
$eventHistory = @($eventHistory + $event)
$eventHistory = @($eventHistory | Sort-Object { Parse-DateSafe "$($_.timestamp)" } -Descending)
if ($stateMaxEntries -gt 0 -and $eventHistory.Count -gt $stateMaxEntries) {
  $eventHistory = @($eventHistory | Select-Object -First $stateMaxEntries)
}

if ([string]::IsNullOrWhiteSpace($suppressionReason)) {
  $lastSentEntries = @($lastSentEntries + [PSCustomObject]@{
    fingerprint = $fingerprint
    sentAt = $nowText
    channels = $sentChannels
    decisionCode = $decisionCode
    riskLevel = $riskLevel
    anomalyCount = $anomalyCount
  })
}
$lastSentEntries = Compress-LastSentEntries -Entries $lastSentEntries -MaxEntries $stateMaxEntries

Save-Json $stateAbs ([ordered]@{
  updatedAt = $nowText
  policyFile = To-RelativePath $policyAbs
  dedupWindowMinutes = $dedupWindowMinutes
  quietHours = [ordered]@{
    enabled = $quietHoursEnabled
    start = $quietHoursStart
    end = $quietHoursEnd
    allowCriticalDuringQuietHours = $allowCriticalDuringQuietHours
  }
  lastSent = $lastSentEntries
  events = $eventHistory
})

if (-not [string]::IsNullOrWhiteSpace($suppressionReason)) {
  Write-Host "External release alert skipped: $suppressionReason" -ForegroundColor Yellow
  if (-not [string]::IsNullOrWhiteSpace($suppressionDetail)) {
    Write-Host $suppressionDetail -ForegroundColor Yellow
  }
  exit 0
}

if ($sendFailed) {
  Write-Host "External release alert partially failed." -ForegroundColor Yellow
}
