# =============================================================================
# Restore Validation Script
# Project: Azure Infrastructure Operations Lab
# Description: Validates backup integrity and tests restore procedures
#              across Windows and Linux systems
# =============================================================================

# ---- Variables ----
$BackupRoot  = "C:\Backups"
$RestoreRoot = "C:\Restore-Test"
$LogFile     = "C:\Logs\restore-validation.log"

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
foreach ($Dir in @($RestoreRoot, "C:\Logs")) {
    if (-not (Test-Path $Dir)) {
        New-Item -ItemType Directory -Path $Dir | Out-Null
    }
}

# =============================================================================
# FUNCTION: Validate backup manifest
# =============================================================================
function Test-BackupManifest {
    param([string]$BackupPath)

    Write-Log "Validating backup manifest: $BackupPath" "INFO"

    $ManifestPath = "$BackupPath\backup-manifest.json"

    if (-not (Test-Path $ManifestPath)) {
        Write-Log "Manifest not found: $ManifestPath" "ERROR"
        return $false
    }

    $Manifest = Get-Content $ManifestPath | ConvertFrom-Json

    Write-Log "Backup date   : $($Manifest.BackupDate)" "INFO"
    Write-Log "Backup type   : $($Manifest.BackupType)" "INFO"
    Write-Log "File count    : $($Manifest.FileCount)" "INFO"
    Write-Log "Size (MB)     : $($Manifest.SizeMB)" "INFO"
    Write-Log "Error count   : $($Manifest.ErrorCount)" $(
        if ($Manifest.ErrorCount -gt 0) { "WARNING" } else { "INFO" }
    )

    if ($Manifest.ErrorCount -gt 0) {
        Write-Log "Backup had errors — review before restoring" "WARNING"
        return $false
    }

    Write-Log "Manifest validation passed" "SUCCESS"
    return $true
}

# =============================================================================
# FUNCTION: Validate backup file integrity
# =============================================================================
function Test-BackupIntegrity {
    param([string]$BackupPath)

    Write-Log "Checking file integrity for: $BackupPath" "INFO"

    $Files      = Get-ChildItem -Path $BackupPath -Recurse -File |
                    Where-Object { $_.Name -ne "backup-manifest.json" }
    $TotalFiles = $Files.Count
    $ValidFiles = 0
    $InvalidFiles = 0

    foreach ($File in $Files) {
        try {
            # Check file is readable and not zero bytes
            if ($File.Length -gt 0) {
                $null = Get-Content $File.FullName -TotalCount 1 -ErrorAction Stop
                $ValidFiles++
            } else {
                Write-Log "Zero-byte file found: $($File.Name)" "WARNING"
                $InvalidFiles++
            }
        } catch {
            Write-Log "Unreadable file: $($File.Name)" "ERROR"
            $InvalidFiles++
        }
    }

    Write-Log "Integrity check — Total: $TotalFiles, Valid: $ValidFiles, Invalid: $InvalidFiles" $(
        if ($InvalidFiles -gt 0) { "WARNING" } else { "SUCCESS" }
    )

    return $InvalidFiles -eq 0
}

# =============================================================================
# FUNCTION: Test restore to staging area
# =============================================================================
function Start-RestoreTest {
    param([string]$BackupPath)

    $Date        = Get-Date -Format "yyyyMMdd-HHmmss"
    $RestorePath = "$RestoreRoot\Restore-$Date"

    Write-Log "Starting restore test to: $RestorePath" "INFO"
    New-Item -ItemType Directory -Path $RestorePath | Out-Null

    try {
        # Copy backup files to restore location
        $Files = Get-ChildItem -Path $BackupPath -Recurse -File |
            Where-Object { $_.Name -ne "backup-manifest.json" }

        $RestoredCount = 0
        $FailedCount   = 0

        foreach ($File in $Files) {
            try {
                $RelativePath = $File.FullName.Substring($BackupPath.Length)
                $Destination  = "$RestorePath$RelativePath"
                $DestDir      = Split-Path $Destination -Parent

                if (-not (Test-Path $DestDir)) {
                    New-Item -ItemType Directory -Path $DestDir -Force | Out-Null
                }

                Copy-Item -Path $File.FullName -Destination $Destination -Force
                $RestoredCount++

            } catch {
                Write-Log "Failed to restore file $($File.Name): $_" "ERROR"
                $FailedCount++
            }
        }

        Write-Log "Restore test complete — Restored: $RestoredCount, Failed: $FailedCount" $(
            if ($FailedCount -gt 0) { "WARNING" } else { "SUCCESS" }
        )

        return $RestorePath

    } catch {
        Write-Log "Restore test failed: $_" "ERROR"
        return $null
    }
}

# =============================================================================
# FUNCTION: Verify restored files match backup
# =============================================================================
function Confirm-RestoreAccuracy {
    param(
        [string]$BackupPath,
        [string]$RestorePath
    )

    Write-Log "Verifying restore accuracy..." "INFO"

    $BackupFiles  = Get-ChildItem -Path $BackupPath -Recurse -File |
        Where-Object { $_.Name -ne "backup-manifest.json" }
    $RestoreFiles = Get-ChildItem -Path $RestorePath -Recurse -File

    $MissingFiles  = 0
    $MatchedFiles  = 0

    foreach ($File in $BackupFiles) {
        $RelativePath   = $File.FullName.Substring($BackupPath.Length)
        $ExpectedRestore = "$RestorePath$RelativePath"

        if (Test-Path $ExpectedRestore) {
            $MatchedFiles++
        } else {
            Write-Log "Missing in restore: $RelativePath" "WARNING"
            $MissingFiles++
        }
    }

    $AccuracyPct = [math]::Round(($MatchedFiles / $BackupFiles.Count) * 100, 2)

    Write-Log "Restore accuracy: $AccuracyPct% ($MatchedFiles/$($BackupFiles.Count) files)" $(
        if ($AccuracyPct -eq 100) { "SUCCESS" } else { "WARNING" }
    )

    return $AccuracyPct -eq 100
}

# =============================================================================
# FUNCTION: Generate validation report
# =============================================================================
function New-ValidationReport {
    param(
        [string]$BackupPath,
        [bool]$ManifestValid,
        [bool]$IntegrityValid,
        [bool]$RestoreValid,
        [bool]$AccuracyValid
    )

    $Report = @{
        ValidationDate  = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
        BackupPath      = $BackupPath
        ManifestValid   = $ManifestValid
        IntegrityValid  = $IntegrityValid
        RestoreValid    = $RestoreValid
        AccuracyValid   = $AccuracyValid
        OverallStatus   = $(
            if ($ManifestValid -and $IntegrityValid -and
                $RestoreValid -and $AccuracyValid) {
                "PASSED"
            } else {
                "FAILED"
            }
        )
    }

    $ReportPath = "C:\Logs\restore-validation-$(Get-Date -Format 'yyyyMMdd').json"
    $Report | ConvertTo-Json | Out-File $ReportPath

    Write-Log "Validation report saved: $ReportPath" "INFO"
    Write-Log "Overall status: $($Report.OverallStatus)" $(
        if ($Report.OverallStatus -eq "PASSED") { "SUCCESS" } else { "ERROR" }
    )
}

# =============================================================================
# MAIN: Run restore validation workflow
# =============================================================================
Write-Log "Starting restore validation workflow" "INFO"

# Find most recent backup
$LatestBackup = Get-ChildItem -Path $BackupRoot -Directory |
    Sort-Object CreationTime -Descending |
    Select-Object -First 1

if (-not $LatestBackup) {
    Write-Log "No backups found in $BackupRoot" "ERROR"
    exit 1
}

Write-Log "Validating backup: $($LatestBackup.FullName)" "INFO"

# Run all validation steps
$ManifestValid  = Test-BackupManifest  -BackupPath $LatestBackup.FullName
$IntegrityValid = Test-BackupIntegrity -BackupPath $LatestBackup.FullName
$RestorePath    = Start-RestoreTest    -BackupPath $LatestBackup.FullName
$AccuracyValid  = Confirm-RestoreAccuracy `
    -BackupPath $LatestBackup.FullName `
    -RestorePath $RestorePath

# Generate final report
New-ValidationReport `
    -BackupPath     $LatestBackup.FullName `
    -ManifestValid  $ManifestValid `
    -IntegrityValid $IntegrityValid `
    -RestoreValid   ($null -ne $RestorePath) `
    -AccuracyValid  $AccuracyValid

Write-Log "Restore validation workflow complete" "SUCCESS"