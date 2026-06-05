# Module 2: Identity & Backup Operations

## Objective
Build and demonstrate Active Directory and Entra ID simulation environments with Group Policy, DNS, DHCP, and user lifecycle management workflows. Implement and test backup and recovery procedures including scheduled jobs, log review, and restoration validation across Windows and Linux systems.

## Tools Used
- PowerShell 5.1+
- Active Directory Domain Services (AD DS)
- Microsoft Graph PowerShell SDK
- Windows Server Backup
- Task Scheduler

## Scripts

| Script | Description |
|--------|-------------|
| `active-directory/setup-ad.ps1` | Installs AD DS, DNS, DHCP roles and promotes server to Domain Controller |
| `active-directory/user-lifecycle.ps1` | Automates user creation, modification, and deprovisioning workflows |
| `active-directory/group-policy.ps1` | Creates and links GPOs for password policy and security hardening |
| `entra-id/entra-simulation.ps1` | Demonstrates Entra ID user management and group assignments via Microsoft Graph |
| `backup-recovery/backup-jobs.ps1` | Implements scheduled full and incremental backup jobs with log review |
| `backup-recovery/restore-validation.ps1` | Validates backup integrity and tests restore procedures |

## Active Directory Setup

### Domain Configuration
| Setting | Value |
|---------|-------|
| Domain Name | `azureinfralab.local` |
| NetBIOS Name | `AZUREINFRALAB` |
| DNS Forwarders | `8.8.8.8`, `8.8.4.4` |
| DHCP Scope | `192.168.1.100 - 192.168.1.200` |

### Group Policy Objects
| GPO | Purpose |
|-----|---------|
| `Lab-PasswordPolicy` | 12-char minimum, 90-day expiry, complexity required |
| `Lab-SecurityHardening` | Audit logging, screen lock, autorun disabled |

## User Lifecycle Workflow

New Employee                    Departing Employee
─────────────                   ──────────────────
Create AD account           →   Disable AD account
Set temporary password      →   Move to Disabled OU
Add to department group     →   Remove from all groups
Force password change       →   Set account expiration
Log creation event          →   Log offboarding event

## Backup Strategy

| Backup Type | Schedule | Retention |
|-------------|----------|-----------|
| Full backup | Every Sunday 2AM | 30 days |
| Incremental | Mon-Sat 2AM | 30 days |

### Backup Validation Steps
1. Manifest check — verify backup completed without errors
2. Integrity check — confirm all files are readable and non-zero
3. Restore test — copy files to staging area
4. Accuracy check — verify 100% of files restored correctly
5. Validation report — JSON report saved to `C:\Logs\`

## How to Use

**Prerequisites:**
```powershell
# Install required modules
Install-Module Microsoft.Graph -Scope CurrentUser
Install-Module ActiveDirectory -Scope CurrentUser

# Connect to Entra ID
Connect-MgGraph -Scopes "User.ReadWrite.All","Group.ReadWrite.All"
```

**Run AD setup:**
```powershell
.\active-directory\setup-ad.ps1
```

**Run user lifecycle:**
```powershell
.\active-directory\user-lifecycle.ps1
```

**Run backup jobs:**
```powershell
.\backup-recovery\backup-jobs.ps1
```

**Run restore validation:**
```powershell
.\backup-recovery\restore-validation.ps1
```

## Key Concepts Demonstrated
- **Active Directory** — domain controller setup, OU structure, DNS, DHCP
- **User lifecycle management** — onboarding, offboarding, audit reporting
- **Group Policy** — password policies, security hardening, desktop management
- **Entra ID** — cloud identity management via Microsoft Graph API
- **Backup operations** — full and incremental backups with scheduling
- **Restore validation** — integrity checks, staging restores, accuracy verification
- **Logging** — structured log entries with timestamps and severity levels