// =============================================================================
// Linux VM Module
// =============================================================================
// Deploys Ubuntu 22.04 LTS with:
// - Azure Monitor Agent
// - Auditd configuration via Custom Script Extension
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

var vmName = '${baseName}-lnx'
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
// Linux Virtual Machine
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
      computerName: 'linuxvm'
      adminUsername: adminUsername
      adminPassword: adminPassword
      linuxConfiguration: {
        disablePasswordAuthentication: false
        provisionVMAgent: true
      }
    }
    storageProfile: {
      imageReference: {
        publisher: 'Canonical'
        offer: '0001-com-ubuntu-server-jammy'
        sku: '22_04-lts-gen2'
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
  name: 'AzureMonitorLinuxAgent'
  location: location
  properties: {
    publisher: 'Microsoft.Azure.Monitor'
    type: 'AzureMonitorLinuxAgent'
    typeHandlerVersion: '1.0'
    autoUpgradeMinorVersion: true
    enableAutomaticUpgrade: true
  }
}

// -----------------------------------------------------------------------------
// Custom Script Extension - Configure Auditd
// -----------------------------------------------------------------------------

resource auditdExtension 'Microsoft.Compute/virtualMachines/extensions@2023-09-01' = {
  parent: vm
  name: 'ConfigureAuditd'
  location: location
  dependsOn: [
    amaExtension
  ]
  properties: {
    publisher: 'Microsoft.Azure.Extensions'
    type: 'CustomScript'
    typeHandlerVersion: '2.1'
    autoUpgradeMinorVersion: true
    settings: {
      commandToExecute: 'while fuser /var/lib/dpkg/lock-frontend >/dev/null 2>&1; do sleep 5; done && apt-get update && apt-get install -y auditd audispd-plugins && echo "-a always,exit -F arch=b64 -S execve -k process_creation" >> /etc/audit/rules.d/process.rules && echo "-a always,exit -F arch=b32 -S execve -k process_creation" >> /etc/audit/rules.d/process.rules && echo "active = yes" > /etc/audit/plugins.d/syslog.conf && echo "direction = out" >> /etc/audit/plugins.d/syslog.conf && echo "path = /sbin/audisp-syslog" >> /etc/audit/plugins.d/syslog.conf && echo "type = always" >> /etc/audit/plugins.d/syslog.conf && echo "args = LOG_INFO" >> /etc/audit/plugins.d/syslog.conf && echo "format = string" >> /etc/audit/plugins.d/syslog.conf && chmod 640 /etc/audit/plugins.d/syslog.conf && systemctl restart auditd'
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
