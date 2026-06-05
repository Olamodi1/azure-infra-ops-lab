# =============================================================================
# Group Policy Management Script
# Project: Azure Infrastructure Operations Lab
# Description: Creates and configures Group Policy Objects for security
#              hardening, password policies, and desktop management
# =============================================================================

# ---- Variables ----
$Domain    = "azureinfralab.local"
$LogFile   = "C:\Logs\group-policy.log"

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

# ---- Ensure log directory exists ----
if (-not (Test-Path "C:\Logs")) {
    New-Item -ItemType Directory -Path "C:\Logs" | Out-Null
}

# =============================================================================
# FUNCTION: Create and configure password policy GPO
# =============================================================================
function Set-PasswordPolicyGPO {
    Write-Log "Creating password policy GPO..." "INFO"

    try {
        # Create new GPO
        $GPO = New-GPO -Name "Lab-PasswordPolicy" -Domain $Domain
        Write-Log "Created GPO: Lab-PasswordPolicy" "SUCCESS"

        # Configure password settings
        Set-GPRegistryValue -Name "Lab-PasswordPolicy" `
            -Key "HKLM\SYSTEM\CurrentControlSet\Services\Netlogon\Parameters" `
            -ValueName "MaximumPasswordAge" `
            -Type DWord `
            -Value 90

        Set-GPRegistryValue -Name "Lab-PasswordPolicy" `
            -Key "HKLM\SYSTEM\CurrentControlSet\Services\Netlogon\Parameters" `
            -ValueName "MinimumPasswordAge" `
            -Type DWord `
            -Value 1

        Set-GPRegistryValue -Name "Lab-PasswordPolicy" `
            -Key "HKLM\SYSTEM\CurrentControlSet\Services\Netlogon\Parameters" `
            -ValueName "MinimumPasswordLength" `
            -Type DWord `
            -Value 12

        # Link GPO to domain
        New-GPLink -Name "Lab-PasswordPolicy" `
            -Target "DC=azureinfralab,DC=local" `
            -LinkEnabled Yes

        Write-Log "Password policy GPO linked to domain" "SUCCESS"

    } catch {
        Write-Log "Failed to create password policy GPO: $_" "ERROR"
    }
}

# =============================================================================
# FUNCTION: Create security hardening GPO
# =============================================================================
function Set-SecurityHardeningGPO {
    Write-Log "Creating security hardening GPO..." "INFO"

    try {
        $GPO = New-GPO -Name "Lab-SecurityHardening" -Domain $Domain
        Write-Log "Created GPO: Lab-SecurityHardening" "SUCCESS"

        # Disable guest account
        Set-GPRegistryValue -Name "Lab-SecurityHardening" `
            -Key "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon" `
            -ValueName "ForceGuest" `
            -Type DWord `
            -Value 0

        # Enable audit logging
        Set-GPRegistryValue -Name "Lab-SecurityHardening" `
            -Key "HKLM\SYSTEM\CurrentControlSet\Control\Lsa" `
            -ValueName "AuditBaseObjects" `
            -Type DWord `
            -Value 1

        # Disable autorun
        Set-GPRegistryValue -Name "Lab-SecurityHardening" `
            -Key "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer" `
            -ValueName "NoDriveTypeAutoRun" `
            -Type DWord `
            -Value 255

        # Screen lock after 15 minutes
        Set-GPRegistryValue -Name "Lab-SecurityHardening" `
            -Key "HKCU\Software\Policies\Microsoft\Windows\Control Panel\Desktop" `
            -ValueName "ScreenSaveTimeOut" `
            -Type String `
            -Value "900"

        Set-GPRegistryValue -Name "Lab-SecurityHardening" `
            -Key "HKCU\Software\Policies\Microsoft\Windows\Control Panel\Desktop" `
            -ValueName "ScreenSaverIsSecure" `
            -Type String `
            -Value "1"

        # Link GPO to domain
        New-GPLink -Name "Lab-SecurityHardening" `
            -Target "DC=azureinfralab,DC=local" `
            -LinkEnabled Yes

        Write-Log "Security hardening GPO linked to domain" "SUCCESS"

    } catch {
        Write-Log "Failed to create security hardening GPO: $_" "ERROR"
    }
}

# =============================================================================
# FUNCTION: Generate GPO audit report
# =============================================================================
function Get-GPOAuditReport {
    Write-Log "Generating GPO audit report..." "INFO"

    $GPOs = Get-GPO -All -Domain $Domain |
        Select-Object DisplayName, GpoStatus, CreationTime, ModificationTime |
        Sort-Object DisplayName

    $ReportPath = "C:\Logs\gpo-audit-$(Get-Date -Format 'yyyyMMdd').csv"
    $GPOs | Export-Csv -Path $ReportPath -NoTypeInformation

    Write-Log "GPO audit report saved to: $ReportPath" "SUCCESS"
    Write-Log "Total GPOs found: $($GPOs.Count)" "INFO"
}

# =============================================================================
# MAIN: Deploy Group Policy configuration
# =============================================================================
Write-Log "Starting Group Policy configuration workflow" "INFO"

Set-PasswordPolicyGPO
Set-SecurityHardeningGPO
Get-GPOAuditReport

Write-Log "Group Policy configuration complete" "SUCCESS"