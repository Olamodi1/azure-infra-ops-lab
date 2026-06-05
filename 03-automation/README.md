# Module 3: Automation & Scripting

## Objective
Develop PowerShell scripts for automated provisioning, health monitoring, service alerting, and log rotation. Build Ansible playbooks for server hardening and configuration management, demonstrating independent execution of operational tasks with minimal oversight.

## Tools Used
- PowerShell 5.1+
- Ansible 2.9+
- Windows Task Scheduler
- UFW (Uncomplicated Firewall)
- Fail2ban
- Auditd

## Scripts & Playbooks

| File | Type | Description |
|------|------|-------------|
| `powershell/health-monitor.ps1` | PowerShell | Monitors CPU, memory, disk, network and generates health reports |
| `powershell/service-alert.ps1` | PowerShell | Monitors critical services, attempts auto-restart, sends alerts |
| `powershell/auto-provision.ps1` | PowerShell | Automates server provisioning by role with firewall and hardening |
| `powershell/log-rotation.ps1` | PowerShell | Compresses, archives, and cleans up log files on schedule |
| `ansible/playbook.yml` | Ansible | Main playbook applying hardening role to all Linux hosts |
| `ansible/inventory.yml` | Ansible | Host inventory defining webservers and dbservers groups |
| `ansible/roles/server-hardening/` | Ansible Role | Full server hardening role with tasks, vars, and handlers |

## PowerShell Scripts

### Health Monitor
Checks four system dimensions and generates a JSON health report:

| Check | Threshold | Action |
|-------|-----------|--------|
| CPU usage | 85% | Alert if exceeded |
| Memory usage | 90% | Alert if exceeded |
| Disk usage | 80% | Alert if exceeded |
| Network connectivity | Timeout | Alert if unreachable |

### Service Alerting
Monitors critical Windows services with automatic recovery:

Service goes down
↓
Alert logged + Event written to Windows Event Log
↓
Restart attempt 1 → wait 30s → Restart attempt 2 → wait 30s → Restart attempt 3
↓                                                               ↓
Service recovered                                         CRITICAL alert raised
Alert: WARNING                                            Manual intervention required

### Auto Provisioning
Configures servers by role automatically:

| Role | Features Installed | Firewall Ports |
|------|--------------------|----------------|
| WebServer | IIS, Web Management | 80, 443, 3389 |
| FileServer | DFS, Replication | 445, 2049, 3389 |
| AppServer | .NET, App Support | 8080, 8443, 3389 |

### Log Rotation
| Setting | Value |
|---------|-------|
| Compress logs older than | 7 days |
| Delete archives older than | 30 days |
| Max log size before rotation | 100 MB |

## Ansible Server Hardening Role

### What the role does
| Category | Actions |
|----------|---------|
| SSH hardening | Disable root login, password auth, set max retries |
| Firewall | UFW default deny inbound, allow only required ports |
| Fail2ban | Ban IPs after 3 failed SSH attempts for 1 hour |
| Audit logging | Log identity changes, sudo usage, SSH config changes |
| Kernel hardening | Disable IP forwarding, redirects, enable SYN cookies |
| Password policy | 12-char minimum, complexity requirements, lockout after 5 attempts |
| Unnecessary services | Disable telnet, rsh, rlogin, vsftpd, avahi |

### How to run the playbook

**Prerequisites:**
```bash
# Install Ansible
pip install ansible

# Verify connectivity to hosts
ansible all -i ansible/inventory.yml -m ping
```

**Run full hardening playbook:**
```bash
ansible-playbook -i ansible/inventory.yml ansible/playbook.yml
```

**Run with verbose output:**
```bash
ansible-playbook -i ansible/inventory.yml ansible/playbook.yml -v
```

**Run only specific tags:**
```bash
ansible-playbook -i ansible/inventory.yml ansible/playbook.yml --tags ssh
```

**Dry run (check mode):**
```bash
ansible-playbook -i ansible/inventory.yml ansible/playbook.yml --check
```

## Key Concepts Demonstrated
- **Health monitoring** — automated system checks with threshold-based alerting
- **Service resilience** — auto-restart with escalating alerts on failure
- **Role-based provisioning** — repeatable server setup by function
- **Log management** — automated rotation, compression, and retention
- **Configuration management** — Ansible roles for consistent server state
- **Security hardening** — SSH, firewall, fail2ban, audit logging, kernel parameters
- **Idempotency** — Ansible playbooks can run multiple times safely