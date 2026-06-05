# =============================================================================
# Entra ID (Azure AD) Simulation Script
# Project: Azure Infrastructure Operations Lab
# Description: Demonstrates Entra ID user management, group assignments,
#              and conditional access concepts using Microsoft Graph
# =============================================================================

# ---- Prerequisites ----
# Install-Module Microsoft.Graph -Scope CurrentUser
# Connect-MgGraph -Scopes "User.ReadWrite.All","Group.ReadWrite.All"

# ---- Variables ----
$TenantDomain = "azureinfralab.onmicrosoft.com"
$LogFile      = "C:\Logs\entra-id.log"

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
# FUNCTION: Connect to Microsoft Graph
# =============================================================================
function Connect-EntraID {
    Write-Log "Connecting to Microsoft Graph..." "INFO"
    try {
        Connect-MgGraph -Scopes `
            "User.ReadWrite.All", `
            "Group.ReadWrite.All", `
            "Directory.ReadWrite.All"
        Write-Log "Connected to Microsoft Graph successfully" "SUCCESS"
    } catch {
        Write-Log "Failed to connect to Microsoft Graph: $_" "ERROR"
    }
}

# =============================================================================
# FUNCTION: Create Entra ID user
# =============================================================================
function New-EntraUser {
    param(
        [string]$FirstName,
        [string]$LastName,
        [string]$Department,
        [string]$JobTitle
    )

    $Username    = "$($FirstName.ToLower()).$($LastName.ToLower())"
    $UPN         = "$Username@$TenantDomain"
    $DisplayName = "$FirstName $LastName"

    $PasswordProfile = @{
        Password                      = "TempPass@123!"
        ForceChangePasswordNextSignIn = $true
    }

    try {
        $User = New-MgUser `
            -UserPrincipalName $UPN `
            -DisplayName $DisplayName `
            -GivenName $FirstName `
            -Surname $LastName `
            -Department $Department `
            -JobTitle $JobTitle `
            -PasswordProfile $PasswordProfile `
            -AccountEnabled $true `
            -MailNickname $Username

        Write-Log "Created Entra ID user: $UPN" "SUCCESS"
        return $User

    } catch {
        Write-Log "Failed to create Entra ID user $UPN : $_" "ERROR"
    }
}

# =============================================================================
# FUNCTION: Create security group and assign members
# =============================================================================
function New-EntraGroup {
    param(
        [string]$GroupName,
        [string]$Description,
        [array]$Members
    )

    try {
        $Group = New-MgGroup `
            -DisplayName $GroupName `
            -Description $Description `
            -MailEnabled:$false `
            -SecurityEnabled:$true `
            -MailNickname $GroupName.Replace(" ", "-").ToLower()

        Write-Log "Created security group: $GroupName" "SUCCESS"

        # Add members to group
        foreach ($Member in $Members) {
            New-MgGroupMember -GroupId $Group.Id -DirectoryObjectId $Member.Id
            Write-Log "Added $($Member.DisplayName) to $GroupName" "SUCCESS"
        }

        return $Group

    } catch {
        Write-Log "Failed to create group $GroupName : $_" "ERROR"
    }
}

# =============================================================================
# FUNCTION: Generate Entra ID audit report
# =============================================================================
function Get-EntraAuditReport {
    Write-Log "Generating Entra ID audit report..." "INFO"

    # Get all users
    $Users = Get-MgUser -All -Property `
        DisplayName, UserPrincipalName, Department,
        JobTitle, AccountEnabled, CreatedDateTime |
        Select-Object `
            DisplayName,
            UserPrincipalName,
            Department,
            JobTitle,
            AccountEnabled,
            CreatedDateTime |
        Sort-Object Department, DisplayName

    $ReportPath = "C:\Logs\entra-audit-$(Get-Date -Format 'yyyyMMdd').csv"
    $Users | Export-Csv -Path $ReportPath -NoTypeInformation
    Write-Log "Entra ID audit report saved to: $ReportPath" "SUCCESS"
    Write-Log "Total users found: $($Users.Count)" "INFO"

    # Flag disabled accounts
    $DisabledUsers = $Users | Where-Object { $_.AccountEnabled -eq $false }
    if ($DisabledUsers) {
        Write-Log "Disabled accounts found: $($DisabledUsers.Count)" "WARNING"
    }
}

# =============================================================================
# MAIN: Entra ID simulation workflow
# =============================================================================
Write-Log "Starting Entra ID simulation workflow" "INFO"

Connect-EntraID

# Create users
$User1 = New-EntraUser -FirstName "Alice" -LastName "Brown" `
    -Department "IT" -JobTitle "Cloud Engineer"
$User2 = New-EntraUser -FirstName "Bob" -LastName "Davis" `
    -Department "IT" -JobTitle "Security Analyst"
$User3 = New-EntraUser -FirstName "Carol" -LastName "Wilson" `
    -Department "Finance" -JobTitle "Finance Manager"

# Create security groups
New-EntraGroup `
    -GroupName "IT-CloudTeam" `
    -Description "Cloud engineering team members" `
    -Members @($User1, $User2)

New-EntraGroup `
    -GroupName "Finance-Team" `
    -Description "Finance department members" `
    -Members @($User3)

# Generate audit report
Get-EntraAuditReport

Write-Log "Entra ID simulation workflow complete" "SUCCESS"