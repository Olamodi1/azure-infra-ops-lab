# =============================================================================
# Health Monitoring Script
# Project: Azure Infrastructure Operations Lab
# Description: Monitors system health including CPU, memory, disk, and
#              network connectivity. Generates alerts and health reports.
# =============================================================================

# ---- Variables ----
$LogFile        = "C:\Logs\health-monitor.log"
$ReportPath     = "C:\Logs\health-report-$(Get-Date -Format 'yyyyMMdd').json"
$CPUThreshold   = 85    # Alert if CPU exceeds 85%
$MemThreshold   = 90    # Alert if memory exceeds 90%
$DiskThreshold  = 80    # Alert if disk exceeds 80%
$MonitorTargets = @(
    "8.8.8.8",          # Google DNS
    "portal.azure.com"  # Azure portal
)

# ---- Helper: Write log entries ----
function Write-Log {
    param([string]$Message, [string]$Level = "INFO")
    $Timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $Entry = "[$Timestamp] [$Level] $Message"
    if (-not (Test-Path "C:\Logs")) {
        New-Item -ItemType Directory -Path "C:\Logs" | Out-Null
    }
    Add-Content -Path $LogFile -Value $Entry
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
# FUNCTION: Check CPU usage
# =============================================================================
function Get-CPUHealth {
    $CPU = (Get-WmiObject Win32_Processor |
        Measure-Object -Property LoadPercentage -Average).Average

    $Status = if ($CPU -gt $CPUThreshold) { "ALERT" } else { "SUCCESS" }
    Write-Log "CPU usage: $CPU%" $Status

    return @{
        Metric    = "CPU"
        Value     = $CPU
        Threshold = $CPUThreshold
        Status    = $Status
        Unit      = "%"
    }
}

# =============================================================================
# FUNCTION: Check memory usage
# =============================================================================
function Get-MemoryHealth {
    $OS        = Get-WmiObject Win32_OperatingSystem
    $TotalMB   = [math]::Round($OS.TotalVisibleMemorySize / 1KB, 2)
    $FreeMB    = [math]::Round($OS.FreePhysicalMemory / 1KB, 2)
    $UsedMB    = $TotalMB - $FreeMB
    $UsedPct   = [math]::Round(($UsedMB / $TotalMB) * 100, 2)

    $Status = if ($UsedPct -gt $MemThreshold) { "ALERT" } else { "SUCCESS" }
    Write-Log "Memory usage: $UsedPct% ($UsedMB MB / $TotalMB MB)" $Status

    return @{
        Metric    = "Memory"
        Value     = $UsedPct
        Threshold = $MemThreshold
        Status    = $Status
        Unit      = "%"
        TotalMB   = $TotalMB
        UsedMB    = $UsedMB
        FreeMB    = $FreeMB
    }
}

# =============================================================================
# FUNCTION: Check disk usage
# =============================================================================
function Get-DiskHealth {
    $Disks = Get-WmiObject Win32_LogicalDisk -Filter "DriveType=3" |
        ForEach-Object {
            $UsedPct = [math]::Round(
                (($_.Size - $_.FreeSpace) / $_.Size) * 100, 2
            )
            $Status = if ($UsedPct -gt $DiskThreshold) { "ALERT" } else { "SUCCESS" }

            Write-Log "Disk $($_.DeviceID) usage: $UsedPct% $(
                [math]::Round($_.FreeSpace / 1GB, 2)
            ) GB free" $Status

            @{
                Drive     = $_.DeviceID
                Value     = $UsedPct
                Threshold = $DiskThreshold
                Status    = $Status
                TotalGB   = [math]::Round($_.Size / 1GB, 2)
                FreeGB    = [math]::Round($_.FreeSpace / 1GB, 2)
            }
        }

    return $Disks
}

# =============================================================================
# FUNCTION: Check network connectivity
# =============================================================================
function Get-NetworkHealth {
    $Results = foreach ($Target in $MonitorTargets) {
        $Ping   = Test-Connection -ComputerName $Target -Count 3 -ErrorAction SilentlyContinue
        $Status = if ($Ping) { "SUCCESS" } else { "ALERT" }
        $AvgMs  = if ($Ping) {
            [math]::Round(($Ping | Measure-Object ResponseTime -Average).Average, 2)
        } else { $null }

        Write-Log "Network connectivity to $Target`: $Status $(
            if ($AvgMs) { "($AvgMs ms avg)" }
        )" $Status

        @{
            Target  = $Target
            Status  = $Status
            AvgMs   = $AvgMs
        }
    }
    return $Results
}

# =============================================================================
# FUNCTION: Check critical services
# =============================================================================
function Get-ServiceHealth {
    $CriticalServices = @("WinRM", "EventLog", "Themes", "Schedule")

    $Results = foreach ($ServiceName in $CriticalServices) {
        $Service = Get-Service -Name $ServiceName -ErrorAction SilentlyContinue
        $Status  = if ($Service.Status -eq "Running") { "SUCCESS" } else { "ALERT" }

        Write-Log "Service $ServiceName`: $($Service.Status)" $Status

        @{
            Service = $ServiceName
            Status  = $Service.Status.ToString()
            Health  = $Status
        }
    }
    return $Results
}

# =============================================================================
# FUNCTION: Generate health report
# =============================================================================
function New-HealthReport {
    param(
        $CPU, $Memory, $Disks, $Network, $Services
    )

    $OverallStatus = if (
        $CPU.Status -eq "ALERT" -or
        $Memory.Status -eq "ALERT" -or
        ($Disks | Where-Object { $_.Status -eq "ALERT" }) -or
        ($Network | Where-Object { $_.Status -eq "ALERT" }) -or
        ($Services | Where-Object { $_.Health -eq "ALERT" })
    ) { "DEGRADED" } else { "HEALTHY" }

    $Report = @{
        GeneratedAt   = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
        Hostname      = $env:COMPUTERNAME
        OverallStatus = $OverallStatus
        CPU           = $CPU
        Memory        = $Memory
        Disks         = $Disks
        Network       = $Network
        Services      = $Services
    }

    $Report | ConvertTo-Json -Depth 5 | Out-File $ReportPath
    Write-Log "Health report saved: $ReportPath" "INFO"
    Write-Log "Overall system status: $OverallStatus" $(
        if ($OverallStatus -eq "HEALTHY") { "SUCCESS" } else { "ALERT" }
    )

    return $Report
}

# =============================================================================
# MAIN: Run health monitoring checks
# =============================================================================
Write-Log "Starting system health monitoring" "INFO"
Write-Log "Hostname: $env:COMPUTERNAME" "INFO"

$CPU      = Get-CPUHealth
$Memory   = Get-MemoryHealth
$Disks    = Get-DiskHealth
$Network  = Get-NetworkHealth
$Services = Get-ServiceHealth

New-HealthReport -CPU $CPU -Memory $Memory `
    -Disks $Disks -Network $Network -Services $Services

Write-Log "Health monitoring complete" "INFO"