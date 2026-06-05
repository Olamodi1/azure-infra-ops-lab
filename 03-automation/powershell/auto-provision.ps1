# =============================================================================
# Automated Provisioning Script
# Project: Azure Infrastructure Operations Lab
# Description: Automates server provisioning including software installation,
#              user setup, firewall configuration, and system hardening
# =============================================================================

# ---- Variables ----
$LogFile    = "C:\Logs\auto-provision.log"
$ServerRole = "WebServer" # Options: WebServer, FileServer, AppServer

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

# =============================================================================
# FUNCTION: Install Windows features based on server role
# =============================================================================
function Install-ServerRole {
    param([string]$Role)

    Write-Log "Installing features for role: $Role" "INFO"

    $Features = switch ($Role) {
        "WebServer" {
            @(
                "Web-Server",
                "Web-Common-Http",
                "Web-Static-Content",
                "Web-Default-Doc",
                "Web-Mgmt-Console"
            )
        }
        "FileServer" {
            @(
                "FS-FileServer",
                "FS-DFS-Namespace",
                "FS-DFS-Replication"
            )
        }
        "AppServer" {
            @(
                "Application-Server",
                "AS-NET-Framework",
                "AS-Web-Support"
            )
        }
        default {
            Write-Log "Unknown role: $Role" "ERROR"
            return
        }
    }

    foreach ($Feature in $Features) {
        try {
            Install-WindowsFeature -Name $Feature -IncludeManagementTools
            Write-Log "Installed feature: $Feature" "SUCCESS"
        } catch {
            Write-Log "Failed to install feature $Feature`: $_" "ERROR"
        }
    }
}

# =============================================================================
# FUNCTION: Configure Windows Firewall rules
# =============================================================================
function Set-FirewallRules {
    param([string]$Role)

    Write-Log "Configuring firewall rules for role: $Role" "INFO"

    # Common rules for all roles
    $CommonRules = @(
        @{ Name = "Allow-RDP";    Port = 3389; Protocol = "TCP" },
        @{ Name = "Allow-WinRM";  Port = 5985; Protocol = "TCP" },
        @{ Name = "Allow-ICMP";   Port = $null; Protocol = "ICMPv4" }
    )

    # Role-specific rules
    $RoleRules = switch ($Role) {
        "WebServer" {
            @(
                @{ Name = "Allow-HTTP";  Port = 80;  Protocol = "TCP" },
                @{ Name = "Allow-HTTPS"; Port = 443; Protocol = "TCP" }
            )
        }
        "FileServer" {
            @(
                @{ Name = "Allow-SMB"; Port = 445; Protocol = "TCP" },
                @{ Name = "Allow-NFS"; Port = 2049; Protocol = "TCP" }
            )
        }
        "AppServer" {
            @(
                @{ Name = "Allow-AppPort"; Port = 8080; Protocol = "TCP" },
                @{ Name = "Allow-AppSSL";  Port = 8443; Protocol = "TCP" }
            )
        }
    }

    $AllRules = $CommonRules + $RoleRules

    foreach ($Rule in $AllRules) {
        try {
            if ($Rule.Protocol -eq "ICMPv4") {
                New-NetFirewallRule `
                    -DisplayName $Rule.Name `
                    -Direction Inbound `
                    -Protocol ICMPv4 `
                    -Action Allow `
                    -Enabled True | Out-Null
            } else {
                New-NetFirewallRule `
                    -DisplayName $Rule.Name `
                    -Direction Inbound `
                    -Protocol $Rule.Protocol `
                    -LocalPort $Rule.Port `
                    -Action Allow `
                    -Enabled True | Out-Null
            }
            Write-Log "Firewall rule added: $($Rule.Name)" "SUCCESS"
        } catch {
            Write-Log "Failed to add firewall rule $($Rule.Name): $_" "ERROR"
        }
    }
}

# =============================================================================
# FUNCTION: Create local service accounts
# =============================================================================
function New-ServiceAccounts {
    Write-Log "Creating service accounts..." "INFO"

    $ServiceAccounts = @(
        @{ Name = "svc-web";    Description = "Web server service account" },
        @{ Name = "svc-backup"; Description = "Backup service account" },
        @{ Name = "svc-monitor"; Description = "Monitoring service account" }
    )

    foreach ($Account in $ServiceAccounts) {
        try {
            $Password = ConvertTo-SecureString "SvcPass@123!" -AsPlainText -Force

            New-LocalUser `
                -Name $Account.Name `
                -Password $Password `
                -Description $Account.Description `
                -PasswordNeverExpires $true `
                -UserMayNotChangePassword $true

            Write-Log "Created service account: $($Account.Name)" "SUCCESS"

        } catch {
            Write-Log "Failed to create account $($Account.Name): $_" "ERROR"
        }
    }
}

# =============================================================================
# FUNCTION: Apply system hardening settings
# =============================================================================
function Set-SystemHardening {
    Write-Log "Applying system hardening settings..." "INFO"

    # Disable unnecessary services
    $DisableServices = @("XblGameSave", "XboxNetApiSvc", "WSearch")
    foreach ($Svc in $DisableServices) {
        try {
            Set-Service -Name $Svc -StartupType Disabled -ErrorAction SilentlyContinue
            Write-Log "Disabled service: $Svc" "SUCCESS"
        } catch {
            Write-Log "Could not disable service $Svc`: $_" "WARNING"
        }
    }

    # Set audit policies
    auditpol /set /category:"Logon/Logoff" /success:enable /failure:enable
    auditpol /set /category:"Account Management" /success:enable /failure:enable
    Write-Log "Audit policies configured" "SUCCESS"

    # Disable SMBv1
    Set-SmbServerConfiguration -EnableSMB1Protocol $false -Force
    Write-Log "SMBv1 disabled" "SUCCESS"

    # Enable Windows Defender
    Set-MpPreference -DisableRealtimeMonitoring $false
    Write-Log "Windows Defender real-time monitoring enabled" "SUCCESS"
}

# =============================================================================
# FUNCTION: Generate provisioning report
# =============================================================================
function New-ProvisioningReport {
    param([string]$Role)

    $Report = @{
        ProvisionedAt = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
        Hostname      = $env:COMPUTERNAME
        ServerRole    = $Role
        OSVersion     = (Get-WmiObject Win32_OperatingSystem).Caption
        IPAddress     = (Get-NetIPAddress -AddressFamily IPv4 |
                            Where-Object { $_.InterfaceAlias -notmatch "Loopback" } |
                            Select-Object -First 1).IPAddress
        Status        = "Provisioned"
    }

    $ReportPath = "C:\Logs\provisioning-report-$(Get-Date -Format 'yyyyMMdd').json"
    $Report | ConvertTo-Json | Out-File $ReportPath
    Write-Log "Provisioning report saved: $ReportPath" "SUCCESS"
}

# =============================================================================
# MAIN: Run automated provisioning
# =============================================================================
Write-Log "Starting automated provisioning for role: $ServerRole" "INFO"
Write-Log "Hostname: $env:COMPUTERNAME" "INFO"

Install-ServerRole    -Role $ServerRole
Set-FirewallRules     -Role $ServerRole
New-ServiceAccounts
Set-SystemHardening
New-ProvisioningReport -Role $ServerRole

Write-Log "Automated provisioning complete" "SUCCESS"