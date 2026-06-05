# =============================================================================
# Service Alerting Script
# Project: Azure Infrastructure Operations Lab
# Description: Monitors critical services and sends alerts when services
#              stop unexpectedly. Attempts automatic restart with logging.
# =============================================================================

# ---- Variables ----
$LogFile         = "C:\Logs\service-alert.log"
$AlertLogFile    = "C:\Logs\service-alerts.log"
$MaxRestartTries = 3
$RetryWaitSecs   = 30
$CriticalServices = @(
    @{ Name = "WinRM";    DisplayName = "Windows Remote Management" },
    @{ Name = "Schedule"; DisplayName = "Task Scheduler" },
    @{ Name = "EventLog"; DisplayName = "Windows Event Log" },
    @{ Name = "Dnscache"; DisplayName = "DNS Client" },
    @{ Name = "W32Time";  DisplayName = "Windows Time" }
)

# ---- Helper: Write log entries ----
function Write-Log {
    param(
        [string]$Message,
        [string]$Level = "INFO",
        [switch]$AlertLog
    )
    $Timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $Entry = "[$Timestamp] [$Level] $Message"

    if (-not (Test-Path "C:\Logs")) {
        New-Item -ItemType Directory -Path "C:\Logs" | Out-Null
    }

    Add-Content -Path $LogFile -Value $Entry
    if ($AlertLog) {
        Add-Content -Path $AlertLogFile -Value $Entry
    }

    Write-Host $Entry -ForegroundColor $(
        switch ($Level) {
            "INFO"    { "Cyan" }
            "SUCCESS" { "Green" }
            "WARNING" { "Yellow" }
            "ERROR"   { "Red" }
            "ALERT"   { "Magenta" }
        }
    )
}

# =============================================================================
# FUNCTION: Send alert notification
# =============================================================================
function Send-Alert {
    param(
        [string]$ServiceName,
        [string]$Message,
        [string]$Severity
    )

    # Log the alert
    Write-Log "ALERT [$Severity] Service: $ServiceName - $Message" "ALERT" -AlertLog

    # Write to Windows Event Log
    try {
        $EventSource = "LabServiceMonitor"
        if (-not [System.Diagnostics.EventLog]::SourceExists($EventSource)) {
            New-EventLog -LogName Application -Source $EventSource
        }

        $EventType = switch ($Severity) {
            "CRITICAL" { "Error" }
            "WARNING"  { "Warning" }
            default    { "Information" }
        }

        Write-EventLog `
            -LogName Application `
            -Source $EventSource `
            -EventId 1001 `
            -EntryType $EventType `
            -Message "[$Severity] $ServiceName`: $Message"

        Write-Log "Alert written to Windows Event Log" "INFO"

    } catch {
        Write-Log "Failed to write to Event Log: $_" "ERROR"
    }

    # Simulate email alert
    $AlertDetails = @{
        Timestamp   = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
        Hostname    = $env:COMPUTERNAME
        Service     = $ServiceName
        Severity    = $Severity
        Message     = $Message
    }

    $AlertPath = "C:\Logs\alert-$(Get-Date -Format 'yyyyMMddHHmmss').json"
    $AlertDetails | ConvertTo-Json | Out-File $AlertPath
    Write-Log "Alert details saved: $AlertPath" "INFO"
}

# =============================================================================
# FUNCTION: Attempt service restart
# =============================================================================
function Restart-FailedService {
    param(
        [string]$ServiceName,
        [string]$DisplayName
    )

    Write-Log "Attempting to restart service: $DisplayName" "WARNING"

    for ($i = 1; $i -le $MaxRestartTries; $i++) {
        try {
            Write-Log "Restart attempt $i of $MaxRestartTries for $DisplayName" "INFO"

            Start-Service -Name $ServiceName -ErrorAction Stop
            Start-Sleep -Seconds 5

            $Service = Get-Service -Name $ServiceName
            if ($Service.Status -eq "Running") {
                Write-Log "Service $DisplayName restarted successfully on attempt $i" "SUCCESS"
                Send-Alert -ServiceName $DisplayName `
                    -Message "Service recovered after $i restart attempt(s)" `
                    -Severity "WARNING"
                return $true
            }

        } catch {
            Write-Log "Restart attempt $i failed for $DisplayName`: $_" "ERROR"
            if ($i -lt $MaxRestartTries) {
                Write-Log "Waiting $RetryWaitSecs seconds before next attempt..." "INFO"
                Start-Sleep -Seconds $RetryWaitSecs
            }
        }
    }

    Write-Log "All restart attempts failed for $DisplayName" "ERROR"
    Send-Alert -ServiceName $DisplayName `
        -Message "Service failed to restart after $MaxRestartTries attempts - manual intervention required" `
        -Severity "CRITICAL"

    return $false
}

# =============================================================================
# FUNCTION: Monitor all critical services
# =============================================================================
function Watch-CriticalServices {
    Write-Log "Checking $($CriticalServices.Count) critical services..." "INFO"

    $Results = foreach ($ServiceDef in $CriticalServices) {
        $Service = Get-Service -Name $ServiceDef.Name -ErrorAction SilentlyContinue

        if (-not $Service) {
            Write-Log "Service not found: $($ServiceDef.Name)" "WARNING"
            continue
        }

        if ($Service.Status -ne "Running") {
            Write-Log "Service DOWN: $($ServiceDef.DisplayName)" "ALERT" -AlertLog

            Send-Alert `
                -ServiceName $ServiceDef.DisplayName `
                -Message "Service is not running (Status: $($Service.Status))" `
                -Severity "CRITICAL"

            $Restarted = Restart-FailedService `
                -ServiceName $ServiceDef.Name `
                -DisplayName $ServiceDef.DisplayName

            @{
                Service    = $ServiceDef.DisplayName
                Status     = $Service.Status.ToString()
                Restarted  = $Restarted
                Action     = "Restart attempted"
            }

        } else {
            Write-Log "Service OK: $($ServiceDef.DisplayName)" "SUCCESS"

            @{
                Service    = $ServiceDef.DisplayName
                Status     = "Running"
                Restarted  = $false
                Action     = "None required"
            }
        }
    }

    return $Results
}

# =============================================================================
# FUNCTION: Generate service status report
# =============================================================================
function New-ServiceStatusReport {
    param($Results)

    $DownServices     = $Results | Where-Object { $_.Status -ne "Running" }
    $RecoveredServices = $Results | Where-Object { $_.Restarted -eq $true }

    $Report = @{
        GeneratedAt       = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
        Hostname          = $env:COMPUTERNAME
        TotalMonitored    = $Results.Count
        ServicesUp        = ($Results | Where-Object { $_.Status -eq "Running" }).Count
        ServicesDown      = $DownServices.Count
        ServicesRecovered = $RecoveredServices.Count
        Details           = $Results
    }

    $ReportPath = "C:\Logs\service-status-$(Get-Date -Format 'yyyyMMdd').json"
    $Report | ConvertTo-Json -Depth 5 | Out-File $ReportPath

    Write-Log "Service status report saved: $ReportPath" "INFO"
    Write-Log "Summary — Up: $($Report.ServicesUp), Down: $($Report.ServicesDown), Recovered: $($Report.ServicesRecovered)" $(
        if ($Report.ServicesDown -gt 0) { "WARNING" } else { "SUCCESS" }
    )
}

# =============================================================================
# MAIN: Run service monitoring
# =============================================================================
Write-Log "Starting service alert monitoring" "INFO"
Write-Log "Hostname: $env:COMPUTERNAME" "INFO"

$Results = Watch-CriticalServices
New-ServiceStatusReport -Results $Results

Write-Log "Service alert monitoring complete" "INFO"