# =============================================================================
# Log Rotation Script
# Project: Azure Infrastructure Operations Lab
# Description: Automates log rotation including compression, archiving,
#              and cleanup of old log files across Windows and Linux systems
# =============================================================================

# ---- Variables ----
$LogFile          = "C:\Logs\log-rotation.log"
$LogDirectories   = @(
    "C:\Logs",
    "C:\inetpub\logs\LogFiles",
    "C:\Windows\System32\winevt\Logs"
)
$ArchiveRoot      = "C:\LogArchives"
$RetentionDays    = 30
$CompressDays     = 7
$MaxLogSizeMB     = 100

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
        }
    )
}

# ---- Ensure archive directory exists ----
if (-not (Test-Path $ArchiveRoot)) {
    New-Item -ItemType Directory -Path $ArchiveRoot | Out-Null
    Write-Log "Created archive directory: $ArchiveRoot" "INFO"
}

# =============================================================================
# FUNCTION: Compress old log files
# =============================================================================
function Compress-OldLogs {
    param([string]$Directory)

    Write-Log "Compressing logs older than $CompressDays days in: $Directory" "INFO"

    $OldLogs = Get-ChildItem -Path $Directory -Filter "*.log" -File |
        Where-Object {
            $_.LastWriteTime -lt (Get-Date).AddDays(-$CompressDays) -and
            $_.Extension -ne ".zip"
        }

    $CompressedCount = 0
    $ErrorCount      = 0

    foreach ($Log in $OldLogs) {
        try {
            $ArchiveDate = $Log.LastWriteTime.ToString("yyyyMM")
            $ArchivePath = "$ArchiveRoot\$ArchiveDate"

            if (-not (Test-Path $ArchivePath)) {
                New-Item -ItemType Directory -Path $ArchivePath | Out-Null
            }

            $ZipPath = "$ArchivePath\$($Log.BaseName).zip"

            Compress-Archive `
                -Path $Log.FullName `
                -DestinationPath $ZipPath `
                -Force

            # Verify zip was created successfully
            if (Test-Path $ZipPath) {
                Remove-Item -Path $Log.FullName -Force
                $CompressedCount++
                Write-Log "Compressed: $($Log.Name) → $ZipPath" "SUCCESS"
            }

        } catch {
            Write-Log "Failed to compress $($Log.Name): $_" "ERROR"
            $ErrorCount++
        }
    }

    Write-Log "Compression complete — Compressed: $CompressedCount, Errors: $ErrorCount" $(
        if ($ErrorCount -gt 0) { "WARNING" } else { "SUCCESS" }
    )

    return $CompressedCount
}

# =============================================================================
# FUNCTION: Remove expired archives
# =============================================================================
function Remove-ExpiredArchives {
    Write-Log "Removing archives older than $RetentionDays days..." "INFO"

    $ExpiredFiles = Get-ChildItem -Path $ArchiveRoot -Recurse -File |
        Where-Object { $_.LastWriteTime -lt (Get-Date).AddDays(-$RetentionDays) }

    $RemovedCount = 0
    $ErrorCount   = 0

    foreach ($File in $ExpiredFiles) {
        try {
            Remove-Item -Path $File.FullName -Force
            $RemovedCount++
            Write-Log "Removed expired archive: $($File.Name)" "INFO"
        } catch {
            Write-Log "Failed to remove $($File.Name): $_" "ERROR"
            $ErrorCount++
        }
    }

    # Remove empty archive directories
    Get-ChildItem -Path $ArchiveRoot -Directory |
        Where-Object { (Get-ChildItem $_.FullName).Count -eq 0 } |
        ForEach-Object {
            Remove-Item -Path $_.FullName -Force
            Write-Log "Removed empty archive folder: $($_.Name)" "INFO"
        }

    Write-Log "Cleanup complete — Removed: $RemovedCount files, Errors: $ErrorCount" $(
        if ($ErrorCount -gt 0) { "WARNING" } else { "SUCCESS" }
    )
}

# =============================================================================
# FUNCTION: Check for oversized logs
# =============================================================================
function Watch-LogSize {
    param([string]$Directory)

    Write-Log "Checking for oversized logs in: $Directory" "INFO"

    $OversizedLogs = Get-ChildItem -Path $Directory -Filter "*.log" -File |
        Where-Object { $_.Length / 1MB -gt $MaxLogSizeMB }

    foreach ($Log in $OversizedLogs) {
        $SizeMB = [math]::Round($Log.Length / 1MB, 2)
        Write-Log "Oversized log detected: $($Log.Name) ($SizeMB MB)" "WARNING"

        # Force rotate oversized log immediately
        $RotatedName = "$($Log.BaseName)-$(Get-Date -Format 'yyyyMMddHHmmss').log"
        $RotatedPath = Join-Path $Log.DirectoryName $RotatedName

        Rename-Item -Path $Log.FullName -NewName $RotatedName
        New-Item -ItemType File -Path $Log.FullName | Out-Null

        Write-Log "Rotated oversized log: $($Log.Name) → $RotatedName" "SUCCESS"
    }
}

# =============================================================================
# FUNCTION: Generate rotation report
# =============================================================================
function New-RotationReport {
    param([int]$TotalCompressed, [string[]]$ProcessedDirs)

    $ArchiveSize = if (Test-Path $ArchiveRoot) {
        [math]::Round(
            (Get-ChildItem $ArchiveRoot -Recurse -File |
                Measure-Object Length -Sum).Sum / 1MB, 2
        )
    } else { 0 }

    $Report = @{
        RotationDate       = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
        Hostname           = $env:COMPUTERNAME
        ProcessedDirs      = $ProcessedDirs
        TotalCompressed    = $TotalCompressed
        ArchiveSizeMB      = $ArchiveSize
        RetentionDays      = $RetentionDays
        CompressAfterDays  = $CompressDays
    }

    $ReportPath = "C:\Logs\rotation-report-$(Get-Date -Format 'yyyyMMdd').json"
    $Report | ConvertTo-Json | Out-File $ReportPath
    Write-Log "Rotation report saved: $ReportPath" "SUCCESS"
}

# =============================================================================
# MAIN: Run log rotation workflow
# =============================================================================
Write-Log "Starting log rotation workflow" "INFO"
Write-Log "Hostname: $env:COMPUTERNAME" "INFO"

$TotalCompressed = 0

foreach ($Directory in $LogDirectories) {
    if (Test-Path $Directory) {
        Watch-LogSize       -Directory $Directory
        $TotalCompressed += Compress-OldLogs -Directory $Directory
    } else {
        Write-Log "Directory not found, skipping: $Directory" "WARNING"
    }
}

Remove-ExpiredArchives
New-RotationReport -TotalCompressed $TotalCompressed -ProcessedDirs $LogDirectories

Write-Log "Log rotation workflow complete" "SUCCESS"