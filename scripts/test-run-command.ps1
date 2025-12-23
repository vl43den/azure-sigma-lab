# =============================================================================
# Test Run Command Script
# =============================================================================
# Executes Azure Run Command on both VMs to trigger all 5 Sigma rules
# Run this AFTER the infrastructure is deployed and extensions are ready
# =============================================================================

param(
    [string]$ResourceGroup = "azure-runvm-blue-rg",
    [string]$WindowsVmName = "azure-runvm-blue-win",
    [string]$LinuxVmName = "azure-runvm-blue-lnx"
)

Write-Host "=============================================" -ForegroundColor Cyan
Write-Host " Azure Run Command - Sigma Rule Test Suite  " -ForegroundColor Cyan
Write-Host "=============================================" -ForegroundColor Cyan
Write-Host ""

# -----------------------------------------------------------------------------
# Test 1: Windows - Triggers proc_creation_win_azure_run_command_susp_child.yml
# (whoami, ipconfig, net commands from RunCommandExtension.exe)
# -----------------------------------------------------------------------------
Write-Host "[1/5] Testing Windows Run Command - Reconnaissance commands..." -ForegroundColor Yellow

$windowsScript1 = @"
whoami
ipconfig /all
net user
tasklist
"@

az vm run-command invoke `
    --resource-group $ResourceGroup `
    --name $WindowsVmName `
    --command-id RunPowerShellScript `
    --scripts $windowsScript1

Write-Host "[1/5] Complete - Should trigger: proc_creation_win_azure_run_command_susp_child.yml" -ForegroundColor Green
Write-Host ""

# -----------------------------------------------------------------------------
# Test 2: Windows - Triggers file_event_win_azure_run_command_script_drop.yml
# (Script file creation in RunCommand plugin directory)
# Note: This is automatically triggered by the Run Command itself
# -----------------------------------------------------------------------------
Write-Host "[2/5] Testing Windows Run Command - Script file creation..." -ForegroundColor Yellow

$windowsScript2 = @"

Write-Host 'Test script for file event detection'
Get-Process | Select-Object -First 5
"@

az vm run-command invoke `
    --resource-group $ResourceGroup `
    --name $WindowsVmName `
    --command-id RunPowerShellScript `
    --scripts $windowsScript2

Write-Host "[2/5] Complete - Should trigger: file_event_win_azure_run_command_script_drop.yml" -ForegroundColor Green
Write-Host ""

# -----------------------------------------------------------------------------
# Test 3: Windows - PowerShell download cradle pattern
# (Matches downloadstring, Invoke-Expression patterns)
# -----------------------------------------------------------------------------
Write-Host "[3/5] Testing Windows Run Command - Suspicious command patterns..." -ForegroundColor Yellow

$windowsScript3 = @"
# This is a benign test that matches suspicious patterns
# It does NOT actually download or execute anything malicious
Write-Host 'Testing pattern: downloadstring'
Write-Host 'Testing pattern: Net.WebClient'
Write-Host 'Testing pattern: Invoke-Expression'
"@

az vm run-command invoke `
    --resource-group $ResourceGroup `
    --name $WindowsVmName `
    --command-id RunPowerShellScript `
    --scripts $windowsScript3

Write-Host "[3/5] Complete - Pattern test for proc_creation_win_azure_run_command_susp_child.yml" -ForegroundColor Green
Write-Host ""

# -----------------------------------------------------------------------------
# Test 4: Linux - Triggers proc_creation_lnx_azure_run_command_suspicious_child.yml
# (id, hostname, curl from waagent/run-command context)
# -----------------------------------------------------------------------------
Write-Host "[4/5] Testing Linux Run Command - Reconnaissance commands..." -ForegroundColor Yellow

$linuxScript = @"
#!/bin/bash
id
whoami
hostname
uname -a
curl --version
"@

az vm run-command invoke `
    --resource-group $ResourceGroup `
    --name $LinuxVmName `
    --command-id RunShellScript `
    --scripts $linuxScript

Write-Host "[4/5] Complete - Should trigger: proc_creation_lnx_azure_run_command_suspicious_child.yml" -ForegroundColor Green
Write-Host ""

# -----------------------------------------------------------------------------
# Test 5: Azure Activity Log - All Run Commands trigger azure_run_command_execution.yml
# This is triggered by all the above commands automatically
# -----------------------------------------------------------------------------
Write-Host "[5/5] Azure Activity Log events captured automatically..." -ForegroundColor Yellow
Write-Host "[5/5] Complete - Should trigger: azure_run_command_execution.yml" -ForegroundColor Green
Write-Host ""

# -----------------------------------------------------------------------------
# Summary
# -----------------------------------------------------------------------------
Write-Host "=============================================" -ForegroundColor Cyan
Write-Host " Test Execution Complete                    " -ForegroundColor Cyan
Write-Host "=============================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "Expected Sigma Rule Triggers:" -ForegroundColor White
Write-Host "  [+] azure_run_command_execution.yml (Azure Activity Logs)" -ForegroundColor Green
Write-Host "  [+] proc_creation_win_azure_run_command_susp_child.yml (Windows Sysmon)" -ForegroundColor Green
Write-Host "  [+] file_event_win_azure_run_command_script_drop.yml (Windows Sysmon)" -ForegroundColor Green
Write-Host "  [+] proc_creation_lnx_azure_run_command_suspicious_child.yml (Linux Auditd)" -ForegroundColor Green
Write-Host ""
Write-Host "Note: proc_creation_win_azure_guest_agent_susp_child.yml requires" -ForegroundColor Yellow
Write-Host "      credential harvesting tools which are NOT included in this test." -ForegroundColor Yellow
Write-Host ""
Write-Host "Wait 5-10 minutes for logs to appear in Log Analytics, then run queries from README.md" -ForegroundColor Cyan
