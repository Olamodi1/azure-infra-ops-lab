# Azure & Infrastructure Operations Lab

![Terraform](https://img.shields.io/badge/IaC-Terraform-7B42BC?logo=terraform&logoColor=white)
![Azure](https://img.shields.io/badge/Cloud-Azure-0078D4?logo=microsoftazure&logoColor=white)
![PowerShell](https://img.shields.io/badge/Scripting-PowerShell-5391FE?logo=powershell&logoColor=white)
![Ansible](https://img.shields.io/badge/Config-Ansible-EE0000?logo=ansible&logoColor=white)
![Status](https://img.shields.io/badge/Status-In%20Progress-yellow)

A hands-on infrastructure operations lab documenting real-world Azure administration, identity management, backup operations, and automation workflows. Built to demonstrate repeatable cloud operations skills across provisioning, configuration management, and scripting.

---

## Modules

| # | Module | Description | Key Tools |
|---|--------|-------------|-----------|
| 1 | [Azure Admin & IaC](./01-terraform-iac/) | Multi-tier Azure infrastructure provisioned with Terraform — VNets, subnets, NSGs, VM deployments, remote state | Terraform, Azure CLI |
| 2 | [Identity & Backup Operations](./02-identity-backup/) | Active Directory and Entra ID simulation with Group Policy, DNS, DHCP, user lifecycle management, and backup/restore validation | PowerShell, Windows Server |
| 3 | [Automation & Scripting](./03-automation/) | PowerShell health monitoring, service alerting, log rotation, and Ansible playbooks for server hardening | PowerShell, Ansible |

---

## Skills Demonstrated

- **Infrastructure as Code** — Terraform modules for repeatable Azure deployments with remote state management
- **Azure Networking** — VNet design, subnet segmentation, Network Security Groups, and routing
- **Identity Management** — Active Directory user lifecycle, Group Policy Objects, DNS/DHCP administration, Entra ID (Azure AD) simulation
- **Backup & Recovery** — Scheduled backup jobs, log review workflows, and restoration validation across Windows and Linux
- **PowerShell Automation** — Provisioning scripts, health monitoring, service alerting, and log rotation
- **Configuration Management** — Ansible playbooks for server hardening and repeatable configuration management

---

## Repository Structure

```
azure-infra-ops-lab/
├── 01-terraform-iac/
│   ├── environments/
│   │   └── dev/               # Dev environment entry point
│   └── modules/
│       ├── network/           # VNet, subnets, NSGs
│       └── compute/           # VM deployments, user data
├── 02-identity-backup/
│   ├── active-directory/      # AD setup, GPO, DNS, DHCP scripts
│   ├── entra-id/              # Entra ID simulation workflows
│   └── backup-recovery/       # Backup jobs, log review, restore validation
├── 03-automation/
│   ├── powershell/            # Monitoring, alerting, provisioning scripts
│   └── ansible/               # Hardening playbooks, roles
├── docs/                      # Architecture diagrams, notes
├── screenshots/               # Lab evidence and validation output
└── README.md



```


---

## How to Use This Lab

Each module folder contains its own `README.md` with:
- **Objective** — what the module demonstrates
- **Prerequisites** — tools and accounts needed
- **Steps** — how to reproduce the setup
- **Validation** — how to confirm it worked
- **Screenshots** — evidence of successful deployment

> This lab is built progressively. Each module can be run independently.

---

## Author

**Olamodi1** — [github.com/Olamodi1](https://github.com/Olamodi1)

> Built as a practical operations lab to develop and document cloud infrastructure skills directly applicable to Azure administration and DevOps engineering roles.