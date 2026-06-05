# =============================================================================
# Active Directory Domain Services Setup Script
# Project: Azure Infrastructure Operations Lab
# Description: Installs and configures AD DS, DNS, and DHCP on Windows Server
# =============================================================================

# ---- Variables ----
$DomainName     = "azureinfralab.local"
$DomainNetBIOS  = "AZUREINFRALAB"
$SafeModePass   = ConvertTo-SecureString "P@ssw0rd123!" -AsPlainText -Force
$DHCPScopeStart = "192.168.1.100"
$DHCPScopeEnd   = "192.168.1.200"
$DHCPSubnet     = "192.168.1.0"
$DHCPMask       = "255.255.255.0"
$DHCPGateway    = "192.168.1.1"
$DHCPDNS        = "192.168.1.10"

# ---- Step 1: Install AD DS, DNS, and DHCP roles ----
Write-Host "[INFO] Installing AD DS, DNS and DHCP roles..." -ForegroundColor Cyan

Install-WindowsFeature -Name AD-Domain-Services, DNS, DHCP `
    -IncludeManagementTools `
    -Verbose

Write-Host "[SUCCESS] Roles installed successfully." -ForegroundColor Green

# ---- Step 2: Promote server to Domain Controller ----
Write-Host "[INFO] Promoting server to Domain Controller..." -ForegroundColor Cyan

Import-Module ADDSDeployment

Install-ADDSForest `
    -DomainName $DomainName `
    -DomainNetbiosName $DomainNetBIOS `
    -SafeModeAdministratorPassword $SafeModePass `
    -InstallDns:$true `
    -Force:$true `
    -NoRebootOnCompletion:$false

Write-Host "[SUCCESS] Domain Controller promotion complete." -ForegroundColor Green

# ---- Step 3: Configure DHCP scope ----
Write-Host "[INFO] Configuring DHCP scope..." -ForegroundColor Cyan

Add-DhcpServerv4Scope `
    -Name "LabScope" `
    -StartRange $DHCPScopeStart `
    -EndRange $DHCPScopeEnd `
    -SubnetMask $DHCPMask `
    -State Active

Set-DhcpServerv4OptionValue `
    -ScopeId $DHCPSubnet `
    -Router $DHCPGateway `
    -DnsServer $DHCPDNS `
    -DnsDomain $DomainName

# Authorize DHCP server in Active Directory
Add-DhcpServerInDC

Write-Host "[SUCCESS] DHCP scope configured and authorized." -ForegroundColor Green

# ---- Step 4: Configure DNS forwarder ----
Write-Host "[INFO] Configuring DNS forwarder..." -ForegroundColor Cyan

Add-DnsServerForwarder -IPAddress "8.8.8.8" -PassThru
Add-DnsServerForwarder -IPAddress "8.8.4.4" -PassThru

Write-Host "[SUCCESS] DNS forwarders configured." -ForegroundColor Green

# ---- Step 5: Verify installations ----
Write-Host "[INFO] Verifying AD DS installation..." -ForegroundColor Cyan

Get-ADDomain
Get-DhcpServerv4Scope
Get-DnsServerForwarder

Write-Host "[COMPLETE] Active Directory setup complete." -ForegroundColor Green
Write-Host "Domain: $DomainName" -ForegroundColor Yellow
Write-Host "NetBIOS: $DomainNetBIOS" -ForegroundColor Yellow