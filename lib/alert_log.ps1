# ============================================================
#  alert_log.ps1 - Scan new log lines and send notifications
#  Called by jobs\alert_log.bat; settings come from environment
#  variables loaded from config\jobs\alert_log.ini.
#  Exit: 0=success  1=failed  2=config error
#  Keep this file ASCII only.
# ============================================================
param([switch]$Test)
$ErrorActionPreference = 'Stop'
$utf8 = New-Object Text.UTF8Encoding $false
$maxBytes = 10MB    # per file and run; the rest is read on the next run

function Write-Log([string]$Level, [string]$Message) {
    $line = '[{0}] [{1}] {2}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $Level, $Message
    if ($env:LOG_TO_CONSOLE -ne '0') { Write-Host $line }
    [IO.File]::AppendAllText($env:LOG_FILE, $line + "`r`n", $utf8)
}
function Get-List([string]$Value) {
    @($Value -split ';' | ForEach-Object { $_.Trim() } | Where-Object { $_ })
}
function Get-Number([string]$Name, [int]$Default) {
    $value = [Environment]::GetEnvironmentVariable($Name)
    if (-not $value) { return $Default }
    $number = 0
    if (-not [int]::TryParse($value, [ref]$number) -or $number -lt 0) {
        Write-Log ERROR "$Name must be a number: $value"; exit 2
    }
    $number
}

# --- Check settings -----------------------------------------
$method = $env:NOTIFY_METHOD.ToUpper()
$needed = @{ LOGONLY = @(); EMAIL = @('SMTP_SERVER', 'MAIL_FROM', 'MAIL_TO'); TEAMS = @('WEBHOOK_URL_FILE'); SLACK = @('WEBHOOK_URL_FILE') }
if (-not $needed.ContainsKey($method)) {
    Write-Log ERROR "Unknown NOTIFY_METHOD: $method (use LOGONLY / EMAIL / TEAMS / SLACK)"; exit 2
}
foreach ($name in $needed[$method]) {
    if (-not [Environment]::GetEnvironmentVariable($name)) { Write-Log ERROR "Missing setting for ${method}: $name"; exit 2 }
}
$webhook = ''
if ($method -in 'TEAMS', 'SLACK') {
    if (-not (Test-Path -LiteralPath $env:WEBHOOK_URL_FILE)) { Write-Log ERROR "Webhook URL file not found: $env:WEBHOOK_URL_FILE"; exit 2 }
    $webhook = [IO.File]::ReadAllText($env:WEBHOOK_URL_FILE).Trim()
    if (-not $webhook) { Write-Log ERROR "Webhook URL file is empty: $env:WEBHOOK_URL_FILE"; exit 2 }
}
$repeatHours = Get-Number 'REPEAT_HOURS' 4
$maxLines = Get-Number 'MAX_LINES' 20
$smtpPort = Get-Number 'SMTP_PORT' 25
try {
    $encodingName = $env:LOG_ENCODING
    if (-not $encodingName) { $encodingName = 'utf-8' }
    $encoding = [Text.Encoding]::GetEncoding($encodingName)
} catch { Write-Log ERROR "Unknown LOG_ENCODING: $encodingName"; exit 2 }

function Send-Alert([string]$Subject, [string]$Body) {
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
    if ($method -eq 'EMAIL') {
        $mail = New-Object Net.Mail.MailMessage
        $smtp = New-Object Net.Mail.SmtpClient $env:SMTP_SERVER, $smtpPort
        try {
            $mail.From = $env:MAIL_FROM
            foreach ($to in (Get-List $env:MAIL_TO)) { $mail.To.Add($to) }
            $mail.Subject = $Subject; $mail.SubjectEncoding = $utf8
            $mail.Body = $Body; $mail.BodyEncoding = $utf8
            $smtp.EnableSsl = ($env:SMTP_SSL -eq '1')
            $smtp.Timeout = 30000
            $smtp.Send($mail)
        } finally { $mail.Dispose(); $smtp.Dispose() }
        return
    }
    if ($method -eq 'SLACK') {
        $payload = @{ text = "$Subject`n$Body" }
    } else {
        # Adaptive Card, the format expected by Teams Workflows webhooks
        $blocks = @(@{ type = 'TextBlock'; text = $Subject; weight = 'Bolder'; wrap = $true })
        foreach ($line in ($Body -split "`r?`n")) {
            if ($line) { $blocks += @{ type = 'TextBlock'; text = $line; wrap = $true; spacing = 'Small' } }
        }
        $payload = @{ type = 'message'; attachments = @(@{
            contentType = 'application/vnd.microsoft.card.adaptive'
            content = @{ '$schema' = 'http://adaptivecards.io/schemas/adaptive-card.json'; type = 'AdaptiveCard'; version = '1.4'; body = $blocks }
        }) }
    }
    $bytes = $utf8.GetBytes((ConvertTo-Json $payload -Depth 10))
    Invoke-RestMethod -Uri $webhook -Method Post -ContentType 'application/json; charset=utf-8' -Body $bytes -TimeoutSec 30 | Out-Null
}

if ($Test) {
    if ($method -eq 'LOGONLY') { Write-Log WARN 'NOTIFY_METHOD=LOGONLY: nothing is sent'; exit 0 }
    try {
        Send-Alert "[TEST] Log alert from $env:COMPUTERNAME" 'This is a test notification.'
        Write-Log INFO "Test notification sent by $method"; exit 0
    } catch { Write-Log ERROR "Test notification failed ($method): $($_.Exception.Message)"; exit 1 }
}

# --- Load state: how far each file was read, what was alerted -
$now = (Get-Date).ToUniversalTime()
$offsets = @{}; $alerted = @{}; $lastRun = $null
if (Test-Path -LiteralPath $env:STATE_FILE) {
    try {
        $saved = [IO.File]::ReadAllText($env:STATE_FILE) | ConvertFrom-Json
        $savedRun = New-Object DateTime ([long]$saved.lastRun), ([DateTimeKind]::Utc)
        foreach ($p in $saved.offsets.PSObject.Properties) { $offsets[$p.Name] = [long]$p.Value }
        foreach ($p in $saved.alerted.PSObject.Properties) { $alerted[$p.Name] = [long]$p.Value }
        $lastRun = $savedRun
    } catch {
        Write-Log WARN "State file unreadable, starting over: $($_.Exception.Message)"
        $offsets = @{}; $alerted = @{}
    }
}
if (-not $lastRun) { Write-Log INFO 'First run: existing log content is skipped, only new lines will be checked' }

# --- Find files ---------------------------------------------
$failed = $false
$exclude = @(Get-List $env:EXCLUDE_FILES) + "$($env:JOB_NAME)_*.log"   # never scan our own log
$files = @{}
foreach ($path in (Get-List $env:LOG_PATHS)) {
    $parent = Split-Path $path -Parent
    if (-not (Test-Path -Path $parent)) { Write-Log ERROR "Log folder not found: $parent"; $failed = $true; continue }
    foreach ($f in @(Get-ChildItem -Path $path -File -ErrorAction SilentlyContinue)) {
        $name = $f.Name
        if (-not ($exclude | Where-Object { $name -like $_ })) { $files[$f.FullName] = $f }
    }
}

# --- Read only the new lines --------------------------------
$keywords = Get-List $env:KEYWORDS
$hits = New-Object Collections.ArrayList
$suppressed = 0
$newAlerted = @{}
foreach ($k in $alerted.Keys) {
    if ($alerted[$k] -gt $now.AddHours(-$repeatHours).Ticks) { $newAlerted[$k] = $alerted[$k] }
}
$newOffsets = @{}
foreach ($k in $offsets.Keys) { if (Test-Path -LiteralPath $k) { $newOffsets[$k] = $offsets[$k] } }

foreach ($full in ($files.Keys | Sort-Object)) {
    $stream = $null
    try {
        $share = [IO.FileShare]::ReadWrite -bor [IO.FileShare]::Delete
        $stream = New-Object IO.FileStream $full, ([IO.FileMode]::Open), ([IO.FileAccess]::Read), $share
        $length = $stream.Length
        if ($offsets.ContainsKey($full)) {
            $start = $offsets[$full]
            if ($length -lt $start) { $start = 0 }           # file was truncated or recreated
        } elseif ($lastRun -and $files[$full].CreationTimeUtc -ge $lastRun) {
            $start = 0                                       # new file since the last run
        } else {
            $start = $length                                 # existing file seen for the first time
        }
        $newOffsets[$full] = $start
        $size = [int][Math]::Min($length - $start, $maxBytes)
        if ($size -le 0) { continue }

        $buffer = New-Object byte[] $size
        [void]$stream.Seek($start, [IO.SeekOrigin]::Begin)
        $read = 0
        while ($read -lt $size) {
            $n = $stream.Read($buffer, $read, $size - $read)
            if ($n -eq 0) { break }
            $read += $n
        }
        if ($read -eq 0) { continue }
        # Stop at the last line break: a half-written line waits for the next run
        $end = [Array]::LastIndexOf($buffer, [byte]10, $read - 1) + 1
        if ($end -eq 0) { if ($read -lt $maxBytes) { continue }; $end = $read }
        $newOffsets[$full] = $start + $end

        $file = $files[$full].Name
        foreach ($line in ($encoding.GetString($buffer, 0, $end) -split "`r?`n")) {
            $match = $false
            foreach ($word in $keywords) {
                if ($line.IndexOf($word, [StringComparison]::OrdinalIgnoreCase) -ge 0) { $match = $true; break }
            }
            if (-not $match) { continue }
            # Same problem = same text ignoring dates, times, percentages and sizes
            $key = ($file -replace '\d{8}', '') + '|' + ($line -replace '^\[[^\]]*\d:\d\d[^\]]*\]', '' `
                -replace '\d{4}[-/]\d{1,2}[-/]\d{1,2}', '' -replace '\d{1,2}:\d{2}:\d{2}([.,]\d+)?', '' `
                -replace '\d{8}_\d{6}', '' -replace '\d+(\.\d+)?\s*(%|[KMGT]B)', '')
            if ($repeatHours -gt 0) {
                if ($newAlerted.ContainsKey($key)) { $suppressed++; continue }
                $newAlerted[$key] = $now.Ticks
            }
            [void]$hits.Add("${file}: $($line.Trim())")
        }
    } catch {
        Write-Log ERROR "Cannot read ${full}: $($_.Exception.Message)"; $failed = $true
    } finally { if ($stream) { $stream.Dispose() } }
}
Write-Log INFO "Files: $($files.Count), new alerts: $($hits.Count), repeated (not sent): $suppressed"

# --- Notify -------------------------------------------------
if ($hits.Count -gt 0) {
    foreach ($hit in $hits) { Write-Log INFO "  ALERT $hit" }
    $lines = @($hits | Select-Object -First $maxLines)
    if ($hits.Count -gt $maxLines) { $lines += "... and $($hits.Count - $maxLines) more, see the log files" }
    if ($method -eq 'LOGONLY') {
        Write-Log WARN 'NOTIFY_METHOD=LOGONLY: nothing was sent'
    } else {
        try {
            Send-Alert "[ALERT] $env:COMPUTERNAME - $($hits.Count) log error(s)" ($lines -join "`r`n")
            Write-Log INFO "Notification sent by $method"
        } catch {
            # State is not saved, so the same lines are tried again next run
            Write-Log ERROR "Notification failed ($method), will retry next run: $($_.Exception.Message)"
            exit 1
        }
    }
}

# --- Save state (write to a temp file first) ----------------
try {
    $dir = Split-Path $env:STATE_FILE -Parent
    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir | Out-Null }
    $json = ConvertTo-Json @{ lastRun = $now.Ticks; offsets = $newOffsets; alerted = $newAlerted } -Depth 5
    [IO.File]::WriteAllText("$env:STATE_FILE.tmp", $json, $utf8)
    Move-Item -LiteralPath "$env:STATE_FILE.tmp" -Destination $env:STATE_FILE -Force
} catch { Write-Log ERROR "Cannot save state file: $($_.Exception.Message)"; exit 1 }

if ($failed) { exit 1 }
exit 0
