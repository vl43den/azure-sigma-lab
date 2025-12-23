# Azure Run Command Test Environment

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
cd c:\Users\bob\Desktop\sigma\azure-runvm-blue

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
