# =============================================================================
# User Lifecycle Management Script
# Project: Azure Infrastructure Operations Lab
# Description: Automates user creation, modification, and deprovisioning
#              workflows in Active Directory
# =============================================================================

# ---- Variables ----
$Domain     = "azureinfralab.local"
$OUPath     = "OU=Staff,DC=azureinfralab,DC=local"
$AdminOU    = "OU=Admins,DC=azureinfralab,DC=local"
$DisabledOU = "OU=Disabled,DC=azureinfralab,DC=local"
$LogFile    = "C:\Logs\user-lifecycle.log"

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
# FUNCTION: Create new user
# =============================================================================
function New-LabUser {
    param(
        [string]$FirstName,
        [string]$LastName,
        [string]$Department,
        [string]$JobTitle,
        [string]$Manager
    )

    $Username    = "$($FirstName.ToLower()).$($LastName.ToLower())"
    $DisplayName = "$FirstName $LastName"
    $UPN         = "$Username@$Domain"
    $Password    = ConvertTo-SecureString "Welcome@123!" -AsPlainText -Force

    try {
        New-ADUser `
            -SamAccountName $Username `
            -UserPrincipalName $UPN `
            -GivenName $FirstName `
            -Surname $LastName `
            -DisplayName $DisplayName `
            -Department $Department `
            -Title $JobTitle `
            -Manager $Manager `
            -Path $OUPath `
            -AccountPassword $Password `
            -Enabled $true `
            -PasswordNeverExpires $false `
            -ChangePasswordAtLogon $true

        Write-Log "Created user: $Username ($DisplayName) in $Department" "SUCCESS"

        # Add to department group
        Add-ADGroupMember -Identity $Department -Members $Username
        Write-Log "Added $Username to group: $Department" "SUCCESS"

    } catch {
        Write-Log "Failed to create user $Username : $_" "ERROR"
    }
}

# =============================================================================
# FUNCTION: Disable and move departing user
# =============================================================================
function Remove-LabUser {
    param([string]$Username)

    try {
        # Disable the account
        Disable-ADAccount -Identity $Username
        Write-Log "Disabled account: $Username" "SUCCESS"

        # Move to disabled OU
        $User = Get-ADUser -Identity $Username
        Move-ADObject -Identity $User.DistinguishedName -TargetPath $DisabledOU
        Write-Log "Moved $Username to Disabled OU" "SUCCESS"

        # Remove from all groups except Domain Users
        $Groups = Get-ADPrincipalGroupMembership -Identity $Username |
                  Where-Object { $_.Name -ne "Domain Users" }
        foreach ($Group in $Groups) {
            Remove-ADGroupMember -Identity $Group -Members $Username -Confirm:$false
            Write-Log "Removed $Username from group: $($Group.Name)" "INFO"
        }

        # Set account expiry to today
        Set-ADAccountExpiration -Identity $Username -DateTime (Get-Date)
        Write-Log "Set expiration date on: $Username" "SUCCESS"

    } catch {
        Write-Log "Failed to remove user $Username : $_" "ERROR"
    }
}

# =============================================================================
# FUNCTION: Generate user audit report
# =============================================================================
function Get-UserAuditReport {
    Write-Log "Generating user audit report..." "INFO"

    $Report = Get-ADUser -Filter * -Properties `
        DisplayName, Department, Title, Enabled, LastLogonDate, PasswordLastSet |
        Select-Object `
            SamAccountName,
            DisplayName,
            Department,
            Title,
            Enabled,
            LastLogonDate,
            PasswordLastSet |
        Sort-Object Department, SamAccountName

    $ReportPath = "C:\Logs\user-audit-$(Get-Date -Format 'yyyyMMdd').csv"
    $Report | Export-Csv -Path $ReportPath -NoTypeInformation
    Write-Log "Audit report saved to: $ReportPath" "SUCCESS"

    # Flag inactive accounts (no login in 90 days)
    $InactiveUsers = $Report | Where-Object {
        $_.LastLogonDate -lt (Get-Date).AddDays(-90) -and $_.Enabled -eq $true
    }

    if ($InactiveUsers) {
        Write-Log "WARNING: $($InactiveUsers.Count) inactive accounts found" "WARNING"
        $InactiveUsers | ForEach-Object {
            Write-Log "Inactive: $($_.SamAccountName) - Last logon: $($_.LastLogonDate)" "WARNING"
        }
    }
}

# =============================================================================
# MAIN: Demo user lifecycle workflow
# =============================================================================
Write-Log "Starting user lifecycle management workflow" "INFO"

# Create sample users
New-LabUser -FirstName "John"  -LastName "Smith"   -Department "IT"      -JobTitle "Systems Engineer" -Manager "CN=admin,OU=Admins,DC=azureinfralab,DC=local"
New-LabUser -FirstName "Sarah" -LastName "Johnson"  -Department "Finance" -JobTitle "Financial Analyst" -Manager "CN=admin,OU=Admins,DC=azureinfralab,DC=local"
New-LabUser -FirstName "Mike"  -LastName "Williams" -Department "IT"      -JobTitle "Network Engineer" -Manager "CN=admin,OU=Admins,DC=azureinfralab,DC=local"

# Simulate offboarding
Remove-LabUser -Username "mike.williams"

# Generate audit report
Get-UserAuditReport

Write-Log "User lifecycle workflow complete" "SUCCESS"