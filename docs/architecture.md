# Architecture Overview

## Project Summary
This lab simulates a real-world Azure infrastructure operations environment
across three domains: cloud infrastructure provisioning, identity and backup
management, and automation scripting.

---

## Module 1: Azure Infrastructure (Terraform)
┌─────────────────────────────────────────────────────┐
│            Resource Group: rg-azure-infra-lab-dev    │
│                                                       │
│  ┌─────────────────────────────────────────────┐    │
│  │         VNet: 10.0.0.0/16                   │    │
│  │                                              │    │
│  │  ┌──────────────────────────────────────┐   │    │
│  │  │      Subnet: 10.0.1.0/24             │   │    │
│  │  │                                      │   │    │
│  │  │  ┌─────────┐      ┌──────────────┐  │   │    │
│  │  │  │   NSG   │──────│  VM: Ubuntu  │  │   │    │
│  │  │  │ Port 22 │      │  nginx+data  │  │   │    │
│  │  │  └─────────┘      └──────────────┘  │   │    │
│  │  └──────────────────────────────────────┘   │    │
│  └─────────────────────────────────────────────┘    │
│                                                       │
│  Remote State → Azure Storage (olamodi1tfstate)      │
└─────────────────────────────────────────────────────┘

### Key Design Decisions
- All resources tagged with `environment`, `project`, `managed_by`
- NSG follows default-deny security model
- VM uses SSH key authentication only — no passwords
- Remote state enables team collaboration and disaster recovery
- Modular design separates network and compute concerns

---

## Module 2: Identity & Backup Operations
┌─────────────────────────────────────────────────────┐
│              Active Directory Domain                  │
│              azureinfralab.local                      │
│                                                       │
│  ┌──────────────┐    ┌──────────────┐               │
│  │  OU: Staff   │    │  OU: Admins  │               │
│  │  john.smith  │    │  admin       │               │
│  │  sarah.jones │    └──────────────┘               │
│  └──────────────┘                                    │
│                                                       │
│  ┌──────────────────────────────────────────────┐   │
│  │              Group Policy Objects             │   │
│  │  Lab-PasswordPolicy → Password requirements  │   │
│  │  Lab-SecurityHardening → Audit, screen lock  │   │
│  └──────────────────────────────────────────────┘   │
└─────────────────────────────────────────────────────┘
┌─────────────────────────────────────────────────────┐
│                  Backup Strategy                      │
│                                                       │
│  Sunday 2AM          Monday-Saturday 2AM             │
│  Full Backup    →    Incremental Backup              │
│       ↓                      ↓                       │
│  C:\Backups\Full-*    C:\Backups\Incremental-*       │
│       ↓                                              │
│  Manifest + Integrity check + Restore validation     │
│       ↓                                              │
│  Retention: 30 days → Auto cleanup                  │
└─────────────────────────────────────────────────────┘
### Key Design Decisions
- User lifecycle follows onboard/offboard/audit pattern
- GPOs enforce security at domain level automatically
- Backup strategy uses full + incremental to balance speed and storage
- Restore validation runs after every backup cycle

---

## Module 3: Automation & Scripting
┌─────────────────────────────────────────────────────┐
│              PowerShell Automation                    │
│                                                       │
│  health-monitor.ps1                                  │
│  CPU/Memory/Disk/Network → JSON health report        │
│                                                       │
│  service-alert.ps1                                   │
│  Service down → Auto restart (3x) → CRITICAL alert  │
│                                                       │
│  auto-provision.ps1                                  │
│  Role selected → Features + Firewall + Hardening    │
│                                                       │
│  log-rotation.ps1                                    │
│  >7 days → Compress → Archive → Delete after 30d   │
└─────────────────────────────────────────────────────┘
┌─────────────────────────────────────────────────────┐
│              Ansible Configuration                    │
│                                                       │
│  inventory.yml                                       │
│  ├── webservers: web01, web02                        │
│  └── dbservers: db01                                 │
│                                                       │
│  playbook.yml → server-hardening role                │
│  ├── tasks/main.yml  (SSH, UFW, fail2ban, audit)    │
│  ├── vars/main.yml   (thresholds, policies)          │
│  └── handlers/main.yml (service restarts)            │
└─────────────────────────────────────────────────────┘
### Key Design Decisions
- PowerShell scripts follow single-responsibility principle
- All scripts write structured logs with timestamps and severity
- Ansible role is idempotent — safe to run multiple times
- Fail2ban blocks brute force after 3 failed SSH attempts
- UFW default-deny mirrors the NSG security model in Module 1

---

## Technology Stack

| Layer | Technology | Purpose |
|-------|-----------|---------|
| Cloud | Microsoft Azure | Infrastructure hosting |
| IaC | Terraform | Infrastructure provisioning |
| Identity | Active Directory / Entra ID | User and access management |
| Automation | PowerShell | Windows scripting and monitoring |
| Config Mgmt | Ansible | Linux server hardening |
| Version Control | Git / GitHub | Code and documentation |
| Remote State | Azure Blob Storage | Terraform state management |

---

## Security Principles Applied
- **Default deny** — NSG and UFW block all inbound traffic by default
- **Least privilege** — service accounts have minimum required permissions
- **Audit logging** — all identity and system changes are logged
- **Encryption in transit** — SSH key auth, HTTPS only, TLS enforced
- **Automated patching** — unattended-upgrades enabled on Linux hosts
- **Password policy** — 12-character minimum, complexity, expiry enforced