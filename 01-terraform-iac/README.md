# Module 1: Azure Administration & Infrastructure as Code

## Objective
Provision and administer a multi-tier Azure infrastructure using Terraform, demonstrating repeatable cloud operations including networking, compute, security groups, and remote state management.

## Tools Used
- Terraform v1.15.5
- Azure CLI
- Azure Resource Manager (ARM)

## Infrastructure Deployed

| Resource | Name | Purpose |
|----------|------|---------|
| Resource Group | `rg-azure-infra-lab-dev` | Container for all resources |
| Virtual Network | `vnet-dev-001` | Private network (`10.0.0.0/16`) |
| Subnet | `snet-dev-001` | VM subnet (`10.0.1.0/24`) |
| Network Security Group | `nsg-dev-001` | Firewall — SSH allow, deny all |
| Public IP | `pip-dev-001` | Static public IP for VM access |
| Network Interface | `nic-dev-001` | VM network card |
| Linux VM | `vm-dev-001` | Ubuntu 18.04, nginx auto-installed |

## Prerequisites
- Azure subscription with active credits
- Terraform v1.0+ installed
- Azure CLI installed and authenticated (`az login`)
- SSH key pair generated (`ssh-keygen -t rsa -b 4096`)

## Remote State Configuration
Terraform state is stored remotely in Azure Storage:

| Setting | Value |
|---------|-------|
| Resource Group | `rg-terraform-state` |
| Storage Account | `olamodi1tfstate` |
| Container | `tfstate` |
| State File | `dev.terraform.tfstate` |

## How to Deploy

**1. Clone the repository:**
```bash
git clone https://github.com/Olamodi1/azure-infra-ops-lab.git
cd azure-infra-ops-lab/01-terraform-iac/environments/dev
```

**2. Initialize Terraform:**
```bash
terraform init
```

**3. Preview changes:**
```bash
terraform plan
```

**4. Deploy infrastructure:**
```bash
terraform apply
```

**5. Connect to VM:**
```bash
ssh -i ~/.ssh/id_rsa azureadmin@<vm_public_ip>
```

## Validation
After deployment the following was verified:

- ✅ All 8 resources created successfully in Azure portal
- ✅ nginx installed and running automatically via user data
- ✅ Custom webpage served confirming automated provisioning
- ✅ VM reachable via SSH on public IP
- ✅ Private IP assigned from subnet range `10.0.1.0/24`
- ✅ Terraform state stored remotely in Azure Storage

## Screenshots
| Screenshot | Description |
|------------|-------------|
| `../screenshots/01-terraform-resources.png` | Azure portal showing all deployed resources |
| `../screenshots/02-vm-nginx-status.png` | nginx service running on VM |
| `../screenshots/03-vm-custom-webpage.png` | Custom webpage created by user data script |
| `../screenshots/04-vm-private-ip.png` | VM private IP from subnet range |

## How to Destroy
To tear down all resources and stop charges:
```bash
terraform destroy
```

## Key Concepts Demonstrated
- **Infrastructure as Code** — all resources defined in version-controlled Terraform files
- **Modular design** — network and compute separated into reusable modules
- **Remote state** — state file stored in Azure Storage for team collaboration
- **Security** — NSG with default-deny policy, SSH key authentication
- **Automated provisioning** — nginx installed via user data on first boot
- **Tagging** — all resources tagged with environment, project, and managed_by