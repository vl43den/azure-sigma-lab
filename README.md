# Azure Run Command Test Environment

[![Validate Bicep](../../actions/workflows/validate.yml/badge.svg)](../../actions/workflows/validate.yml)

Test environment for validating Sigma rules that detect Azure Run Command abuse.

## Prerequisites

- Azure CLI installed ([Install Azure CLI](https://docs.microsoft.com/cli/azure/install-azure-cli))
- Azure subscription (Free Trial works)
- Bicep CLI (included with Azure CLI 2.20.0+)

## Quick Start

### 1. Login to Azure

```powershell
az login
```

### 2. Deploy Infrastructure

```powershell
# Deploy (you'll be prompted for admin password)
az deployment sub create `
    --location westeurope `
    --template-file main.bicep `
    --parameters main.bicepparam `
    --parameters adminPassword='YourSecurePassword123!'
```

> **Note**: Deployment takes ~10-15 minutes (VM provisioning + extension installation)

### 3. Verify Deployment

```powershell
# Check VM extensions are installed
az vm extension list --resource-group azure-runvm-blue-rg --vm-name azure-runvm-blue-win -o table
az vm extension list --resource-group azure-runvm-blue-rg --vm-name azure-runvm-blue-lnx -o table
```

### 4. Run Tests

```powershell
.\scripts\test-run-command.ps1
```

### 5. Query Logs (after 5-10 minutes)

Go to **Azure Portal** → **Log Analytics** → **azure-runvm-blue-law** → **Logs**

```kusto
// Azure Activity - Run Command execution
AzureActivity
| where OperationNameValue contains "runCommand"
| project TimeGenerated, OperationNameValue, ActivityStatusValue

// Windows Sysmon - Process creation
Event
| where Source == "Microsoft-Windows-Sysmon"
| where EventID == 1
| extend ParentImage = extract(@"ParentImage: (.+?)(?:\r|$)", 1, RenderedDescription)
| where ParentImage contains "RunCommandExtension" or ParentImage contains "WindowsAzureGuestAgent"
| project TimeGenerated, Computer, RenderedDescription

// Windows Sysmon - File creation  
Event
| where Source == "Microsoft-Windows-Sysmon"
| where EventID == 11
| where RenderedDescription contains "RunCommandWindows"
| project TimeGenerated, Computer, RenderedDescription

// Linux - Process creation via Syslog
Syslog
| where SyslogMessage contains "waagent" or SyslogMessage contains "run-command"
| project TimeGenerated, Computer, SyslogMessage
```

### 6. Cleanup

```powershell
az group delete --name azure-runvm-blue-rg --yes --no-wait
```

## Files

| File | Purpose |
|------|---------|
| `main.bicep` | Main orchestration template |
| `main.bicepparam` | Parameters (naming, region, auto-shutdown) |
| `modules/vnet.bicep` | VNet + NSG (blocks all inbound) |
| `modules/log-analytics.bicep` | Log Analytics + Data Collection Rules |
| `modules/windows-vm.bicep` | Windows Server 2022 + Sysmon |
| `modules/linux-vm.bicep` | Ubuntu 22.04 + Auditd |
| `scripts/test-run-command.ps1` | Test script to trigger Sigma rules |

## Sigma Rules Being Tested

| Rule | Triggered By |
|------|--------------|
| `azure_run_command_execution.yml` | Any Run Command execution |
| `proc_creation_win_azure_run_command_susp_child.yml` | whoami, ipconfig, net from RunCommandExtension.exe |
| `file_event_win_azure_run_command_script_drop.yml` | Script file creation in plugin directory |
| `proc_creation_lnx_azure_run_command_suspicious_child.yml` | id, hostname, curl from waagent context |
| `proc_creation_win_azure_guest_agent_susp_child.yml` | (Requires credential tools - not tested) |

## Cost Estimate

- Windows VM (B2s): ~$0.05/hr
- Linux VM (B1s): ~$0.01/hr
- Auto-shutdown: 23:00 (saves credits overnight)
- **Estimated daily cost**: ~$0.50

## Security

- ✅ NSG blocks ALL inbound traffic
- ✅ No public IPs assigned
- ✅ VMs accessed only via Azure Run Command
- ✅ Auto-shutdown enabled

## Customizing for Your Environment

This project is designed to be a reusable starting point. To adapt it for your own needs:

1. **Rename resources** — edit `baseName` in `main.bicepparam` to change the naming prefix for all resources.
2. **Change region** — edit `location` in `main.bicepparam`.
3. **Adjust VM sizes** — edit `vmSize` in `modules/windows-vm.bicep` and `modules/linux-vm.bicep`.
4. **Add modules** — drop new `.bicep` files in `modules/` and reference them from `main.bicep`.
5. **Data Collection Rules** — the `dcr-windows.json` and `dcr-linux.json` files are reference templates for Azure Monitor. Replace the `<SUBSCRIPTION_ID>`, `<RESOURCE_GROUP>`, and `<WORKSPACE_NAME>` placeholders before applying them via the Azure CLI.
6. **CI/CD** — the `.github/workflows/validate.yml` workflow automatically lints and builds Bicep templates on every push and PR.
7. **Bicep linting** — rules are configured in `bicepconfig.json`; add or adjust rules to match your team's standards.

## Project Structure

```text
├── .gitignore            # Git ignore rules
├── main.bicep            # Orchestration template (subscription scope)
├── main.bicepparam       # Default parameter values
├── bicepconfig.json      # Bicep linter configuration
├── dcr-windows.json      # Data Collection Rule reference — Windows
├── dcr-linux.json        # Data Collection Rule reference — Linux
├── modules/
│   ├── vnet.bicep        # VNet + NSG (blocks all inbound)
│   ├── log-analytics.bicep  # Log Analytics workspace
│   ├── windows-vm.bicep  # Windows Server 2022 + Sysmon
│   └── linux-vm.bicep    # Ubuntu 22.04 + Auditd
├── scripts/
│   └── test-run-command.ps1  # Test script to trigger Sigma rules
└── .github/
    └── workflows/
        └── validate.yml  # CI — Bicep lint & build
```
