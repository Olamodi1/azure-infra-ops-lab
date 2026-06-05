# =============================================================================
# Backup Jobs Script
# Project: Azure Infrastructure Operations Lab
# Description: Implements scheduled backup jobs for Windows and Linux systems
#              including log review and backup validation
# =============================================================================

# ---- Variables ----
$BackupRoot    = "C:\Backups"
$LogFile       = "C:\Logs\backup-jobs.log"
$RetentionDays = 30
$BackupSources = @(
    "C:\Users",
    "C:\inetpub",
    "C:\Program Files\MyApp"
)

# ---- Helper: Write log entries ----
function Write-Log {
    param([string]$Message, [string]$Level = "INFO")
    $Timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $Entry = "[$Timestamp] [$Level] $Message"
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

# ---- Ensure directories exist ----
foreach ($Dir in @($BackupRoot, "C:\Logs")) {
    if (-not (Test-Path $Dir)) {
        New-Item -ItemType Directory -Path $Dir | Out-Null
        Write-Log "Created directory: $Dir" "INFO"
    }
}

# =============================================================================
# FUNCTION: Perform full backup
# =============================================================================
function Start-FullBackup {
    $Date       = Get-Date -Format "yyyyMMdd-HHmmss"
    $BackupPath = "$BackupRoot\Full-$Date"
    New-Item -ItemType Directory -Path $BackupPath | Out-Null

    Write-Log "Starting full backup to: $BackupPath" "INFO"

    $TotalSize  = 0
    $FileCount  = 0
    $ErrorCount = 0

    foreach ($Source in $BackupSources) {
        if (Test-Path $Source) {
            try {
                $Destination = "$BackupPath\$(Split-Path $Source -Leaf)"
                Copy-Item -Path $Source -Destination $Destination `
                    -Recurse -Force

                $Size = (Get-ChildItem $Destination -Recurse |
                    Measure-Object -Property Length -Sum).Sum
                $TotalSize += $Size
                $FileCount += (Get-ChildItem $Destination -Recurse -File).Count

                Write-Log "Backed up: $Source → $Destination" "SUCCESS"

            } catch {
                Write-Log "Failed to backup $Source : $_" "ERROR"
                $ErrorCount++
            }
        } else {
            Write-Log "Source not found, skipping: $Source" "WARNING"
        }
    }

    # Write backup summary
    $SizeMB = [math]::Round($TotalSize / 1MB, 2)
    Write-Log "Full backup complete — Files: $FileCount, Size: $SizeMB MB, Errors: $ErrorCount" "SUCCESS"

    # Save backup manifest
    $Manifest = @{
        BackupType = "Full"
        BackupDate = $Date
        BackupPath = $BackupPath
        FileCount  = $FileCount
        SizeMB     = $SizeMB
        ErrorCount = $ErrorCount
        Sources    = $BackupSources
    }
    $Manifest | ConvertTo-Json |
        Out-File "$BackupPath\backup-manifest.json"

    return $BackupPath
}

# =============================================================================
# FUNCTION: Perform incremental backup
# =============================================================================
function Start-IncrementalBackup {
    $Date       = Get-Date -Format "yyyyMMdd-HHmmss"
    $BackupPath = "$BackupRoot\Incremental-$Date"
    $Since      = (Get-Date).AddDays(-1)

    New-Item -ItemType Directory -Path $BackupPath | Out-Null
    Write-Log "Starting incremental backup (changes since $Since)..." "INFO"

    $FileCount  = 0
    $ErrorCount = 0

    foreach ($Source in $BackupSources) {
        if (Test-Path $Source) {
            # Only copy files modified since last backup
            $ModifiedFiles = Get-ChildItem -Path $Source -Recurse -File |
                Where-Object { $_.LastWriteTime -gt $Since }

            foreach ($File in $ModifiedFiles) {
                try {
                    $RelativePath = $File.FullName.Substring($Source.Length)
                    $Destination  = "$BackupPath\$(Split-Path $Source -Leaf)$RelativePath"
                    $DestDir      = Split-Path $Destination -Parent

                    if (-not (Test-Path $DestDir)) {
                        New-Item -ItemType Directory -Path $DestDir -Force | Out-Null
                    }

                    Copy-Item -Path $File.FullName -Destination $Destination -Force
                    $FileCount++

                } catch {
                    Write-Log "Failed to backup file $($File.FullName): $_" "ERROR"
                    $ErrorCount++
                }
            }
        }
    }

    Write-Log "Incremental backup complete — Files: $FileCount, Errors: $ErrorCount" "SUCCESS"
    return $BackupPath
}

# =============================================================================
# FUNCTION: Review backup logs
# =============================================================================
function Get-BackupLogReview {
    Write-Log "Reviewing backup logs..." "INFO"

    if (-not (Test-Path $LogFile)) {
        Write-Log "No log file found at: $LogFile" "WARNING"
        return
    }

    $LogContent = Get-Content $LogFile
    $Errors     = $LogContent | Where-Object { $_ -match "\[ERROR\]" }
    $Warnings   = $LogContent | Where-Object { $_ -match "\[WARNING\]" }
    $Successes  = $LogContent | Where-Object { $_ -match "\[SUCCESS\]" }

    Write-Log "Log review summary:" "INFO"
    Write-Log "  Total entries : $($LogContent.Count)" "INFO"
    Write-Log "  Successes     : $($Successes.Count)" "SUCCESS"
    Write-Log "  Warnings      : $($Warnings.Count)" "WARNING"
    Write-Log "  Errors        : $($Errors.Count)" $(
        if ($Errors.Count -gt 0) { "ERROR" } else { "INFO" }
    )

    if ($Errors.Count -gt 0) {
        Write-Log "Recent errors:" "ERROR"
        $Errors | Select-Object -Last 5 |
            ForEach-Object { Write-Log $_ "ERROR" }
    }
}

# =============================================================================
# FUNCTION: Clean up old backups
# =============================================================================
function Remove-OldBackups {
    Write-Log "Cleaning up backups older than $RetentionDays days..." "INFO"

    $OldBackups = Get-ChildItem -Path $BackupRoot -Directory |
        Where-Object { $_.CreationTime -lt (Get-Date).AddDays(-$RetentionDays) }

    foreach ($Backup in $OldBackups) {
        try {
            Remove-Item -Path $Backup.FullName -Recurse -Force
            Write-Log "Removed old backup: $($Backup.Name)" "SUCCESS"
        } catch {
            Write-Log "Failed to remove backup $($Backup.Name): $_" "ERROR"
        }
    }

    Write-Log "Cleanup complete. Removed $($OldBackups.Count) old backups." "INFO"
}

# =============================================================================
# FUNCTION: Schedule backup tasks
# =============================================================================
function Register-BackupSchedule {
    Write-Log "Registering scheduled backup tasks..." "INFO"

    # Full backup — every Sunday at 2 AM
    $FullAction  = New-ScheduledTaskAction `
        -Execute "PowerShell.exe" `
        -Argument "-NonInteractive -File C:\Scripts\backup-jobs.ps1 -Mode Full"

    $FullTrigger = New-ScheduledTaskTrigger `
        -Weekly -DaysOfWeek Sunday -At "02:00"

    Register-ScheduledTask `
        -TaskName "Lab-FullBackup" `
        -Action $FullAction `
        -Trigger $FullTrigger `
        -RunLevel Highest `
        -Force

    Write-Log "Registered: Lab-FullBackup (Sundays 2AM)" "SUCCESS"

    # Incremental backup — Monday to Saturday at 2 AM
    $IncrAction  = New-ScheduledTaskAction `
        -Execute "PowerShell.exe" `
        -Argument "-NonInteractive -File C:\Scripts\backup-jobs.ps1 -Mode Incremental"

    $IncrTrigger = New-ScheduledTaskTrigger `
        -Weekly `
        -DaysOfWeek Monday, Tuesday, Wednesday, Thursday, Friday, Saturday `
        -At "02:00"

    Register-ScheduledTask `
        -TaskName "Lab-IncrementalBackup" `
        -Action $IncrAction `
        -Trigger $IncrTrigger `
        -RunLevel Highest `
        -Force

    Write-Log "Registered: Lab-IncrementalBackup (Mon-Sat 2AM)" "SUCCESS"
}

# =============================================================================
# MAIN: Run backup workflow
# =============================================================================
Write-Log "Starting backup job workflow" "INFO"

Register-BackupSchedule
Start-FullBackup
Start-IncrementalBackup
Get-BackupLogReview
Remove-OldBackups

Write-Log "Backup job workflow complete" "SUCCESS"