// =============================================================================
// Azure Run Command Test Environment - Main Bicep Template
// =============================================================================
// Deploys infrastructure for testing Sigma rules that detect Azure Run Command abuse
// Resources: VNet, NSG, Log Analytics, Windows VM (Sysmon), Linux VM (Auditd)
// =============================================================================

targetScope = 'subscription'

// -----------------------------------------------------------------------------
// Parameters
// -----------------------------------------------------------------------------

@description('Base name for all resources')
param baseName string = 'azure-runvm-blue'

@description('Azure region for deployment')
param location string = 'northeurope'

@description('Admin username for VMs')
param adminUsername string = 'azureadmin'

@description('Admin password for VMs')
@secure()
param adminPassword string

@description('Auto-shutdown time in HHmm format (24hr)')
param autoShutdownTime string = '2300'

@description('Timezone for auto-shutdown')
param autoShutdownTimezone string = 'W. Europe Standard Time'

// -----------------------------------------------------------------------------
// Variables
// -----------------------------------------------------------------------------

var resourceGroupName = '${baseName}-rg'
var tags = {
  project: 'sigma-rule-testing'
  environment: 'test'
  purpose: 'azure-run-command-detection'
}

// -----------------------------------------------------------------------------
// Resource Group
// -----------------------------------------------------------------------------

resource rg 'Microsoft.Resources/resourceGroups@2023-07-01' = {
  name: resourceGroupName
  location: location
  tags: tags
}

// -----------------------------------------------------------------------------
// Modules
// -----------------------------------------------------------------------------

module vnet 'modules/vnet.bicep' = {
  scope: rg
  name: 'vnet-deployment'
  params: {
    baseName: baseName
    location: location
    tags: tags
  }
}

module logAnalytics 'modules/log-analytics.bicep' = {
  scope: rg
  name: 'log-analytics-deployment'
  params: {
    baseName: baseName
    location: location
    tags: tags
  }
}

module windowsVm 'modules/windows-vm.bicep' = {
  scope: rg
  name: 'windows-vm-deployment'
  params: {
    baseName: baseName
    location: location
    tags: tags
    subnetId: vnet.outputs.subnetId
    adminUsername: adminUsername
    adminPassword: adminPassword
    autoShutdownTime: autoShutdownTime
    autoShutdownTimezone: autoShutdownTimezone
  }
}

module linuxVm 'modules/linux-vm.bicep' = {
  scope: rg
  name: 'linux-vm-deployment'
  params: {
    baseName: baseName
    location: location
    tags: tags
    subnetId: vnet.outputs.subnetId
    adminUsername: adminUsername
    adminPassword: adminPassword
    autoShutdownTime: autoShutdownTime
    autoShutdownTimezone: autoShutdownTimezone
  }
}

// -----------------------------------------------------------------------------
// Activity Logs Diagnostic Settings (Subscription Scope)
// -----------------------------------------------------------------------------

resource activityLogDiagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: '${baseName}-activity-logs'
  properties: {
    workspaceId: logAnalytics.outputs.workspaceId
    logs: [
      {
        category: 'Administrative'
        enabled: true
      }
      {
        category: 'Security'
        enabled: true
      }
    ]
  }
}

// -----------------------------------------------------------------------------
// Outputs
// -----------------------------------------------------------------------------

output resourceGroupName string = rg.name
output logAnalyticsWorkspaceId string = logAnalytics.outputs.workspaceId
output logAnalyticsWorkspaceName string = logAnalytics.outputs.workspaceName
output windowsVmName string = windowsVm.outputs.vmName
output linuxVmName string = linuxVm.outputs.vmName
