// =============================================================================
// Windows VM Module
// =============================================================================
// Deploys Windows Server 2022 with:
// - Azure Monitor Agent
// - Sysmon installation via Custom Script Extension
// - Data Collection Rule association
// - Auto-shutdown schedule
// =============================================================================

@description('Base name for resources')
param baseName string

@description('Azure region')
param location string

@description('Resource tags')
param tags object

@description('Subnet ID for the VM NIC')
param subnetId string

@description('Admin username')
param adminUsername string

@description('Admin password')
@secure()
param adminPassword string



@description('Auto-shutdown time (HHmm)')
param autoShutdownTime string

@description('Auto-shutdown timezone')
param autoShutdownTimezone string

// -----------------------------------------------------------------------------
// Variables
// -----------------------------------------------------------------------------

var vmName = '${baseName}-win'
var nicName = '${vmName}-nic'
var osDiskName = '${vmName}-osdisk'

// -----------------------------------------------------------------------------
// Network Interface
// -----------------------------------------------------------------------------

resource nic 'Microsoft.Network/networkInterfaces@2023-09-01' = {
  name: nicName
  location: location
  tags: tags
  properties: {
    ipConfigurations: [
      {
        name: 'ipconfig1'
        properties: {
          privateIPAllocationMethod: 'Dynamic'
          subnet: {
            id: subnetId
          }
        }
      }
    ]
  }
}

// -----------------------------------------------------------------------------
// Windows Virtual Machine
// -----------------------------------------------------------------------------

resource vm 'Microsoft.Compute/virtualMachines@2023-09-01' = {
  name: vmName
  location: location
  tags: tags
  properties: {
    hardwareProfile: {
      vmSize: 'Standard_D2s_v5'
    }
    osProfile: {
      computerName: 'winvm'
      adminUsername: adminUsername
      adminPassword: adminPassword
      windowsConfiguration: {
        enableAutomaticUpdates: false
        provisionVMAgent: true
      }
    }
    storageProfile: {
      imageReference: {
        publisher: 'MicrosoftWindowsServer'
        offer: 'WindowsServer'
        sku: '2022-datacenter-azure-edition'
        version: 'latest'
      }
      osDisk: {
        name: osDiskName
        createOption: 'FromImage'
        managedDisk: {
          storageAccountType: 'Standard_LRS'
        }
      }
    }
    networkProfile: {
      networkInterfaces: [
        {
          id: nic.id
        }
      ]
    }
    diagnosticsProfile: {
      bootDiagnostics: {
        enabled: true
      }
    }
  }
}

// -----------------------------------------------------------------------------
// Azure Monitor Agent Extension
// -----------------------------------------------------------------------------

resource amaExtension 'Microsoft.Compute/virtualMachines/extensions@2023-09-01' = {
  parent: vm
  name: 'AzureMonitorWindowsAgent'
  location: location
  properties: {
    publisher: 'Microsoft.Azure.Monitor'
    type: 'AzureMonitorWindowsAgent'
    typeHandlerVersion: '1.0'
    autoUpgradeMinorVersion: true
    enableAutomaticUpgrade: true
  }
}

// -----------------------------------------------------------------------------
// Custom Script Extension - Install Sysmon
// -----------------------------------------------------------------------------

resource sysmonExtension 'Microsoft.Compute/virtualMachines/extensions@2023-09-01' = {
  parent: vm
  name: 'InstallSysmon'
  location: location
  dependsOn: [
    amaExtension
  ]
  properties: {
    publisher: 'Microsoft.Compute'
    type: 'CustomScriptExtension'
    typeHandlerVersion: '1.10'
    autoUpgradeMinorVersion: true
    settings: {
      commandToExecute: 'powershell -ExecutionPolicy Bypass -Command "Invoke-WebRequest -Uri \'https://download.sysinternals.com/files/Sysmon.zip\' -OutFile C:\\sysmon.zip; Expand-Archive C:\\sysmon.zip -DestinationPath C:\\Sysmon -Force; Invoke-WebRequest -Uri \'https://raw.githubusercontent.com/SwiftOnSecurity/sysmon-config/master/sysmonconfig-export.xml\' -OutFile C:\\Sysmon\\sysmonconfig.xml; C:\\Sysmon\\Sysmon64.exe -accepteula -i C:\\Sysmon\\sysmonconfig.xml"'
    }
  }
}



// -----------------------------------------------------------------------------
// Auto-Shutdown Schedule
// -----------------------------------------------------------------------------

resource autoShutdown 'Microsoft.DevTestLab/schedules@2018-09-15' = {
  name: 'shutdown-computevm-${vmName}'
  location: location
  tags: tags
  properties: {
    status: 'Enabled'
    taskType: 'ComputeVmShutdownTask'
    dailyRecurrence: {
      time: autoShutdownTime
    }
    timeZoneId: autoShutdownTimezone
    targetResourceId: vm.id
    notificationSettings: {
      status: 'Disabled'
    }
  }
}

// -----------------------------------------------------------------------------
// Outputs
// -----------------------------------------------------------------------------

output vmName string = vm.name
output vmId string = vm.id
