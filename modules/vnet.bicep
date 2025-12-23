// =============================================================================
// Virtual Network Module
// =============================================================================
// Creates VNet, Subnet, and NSG with NO inbound access (secure by default)
// VMs are accessed exclusively via Azure Run Command
// =============================================================================

@description('Base name for resources')
param baseName string

@description('Azure region')
param location string

@description('Resource tags')
param tags object

// -----------------------------------------------------------------------------
// Variables
// -----------------------------------------------------------------------------

var vnetName = '${baseName}-vnet'
var subnetName = '${baseName}-subnet'
var nsgName = '${baseName}-nsg'

// -----------------------------------------------------------------------------
// Network Security Group - Blocks ALL inbound traffic
// -----------------------------------------------------------------------------

resource nsg 'Microsoft.Network/networkSecurityGroups@2023-09-01' = {
  name: nsgName
  location: location
  tags: tags
  properties: {
    securityRules: [
      {
        name: 'DenyAllInbound'
        properties: {
          priority: 4096
          direction: 'Inbound'
          access: 'Deny'
          protocol: '*'
          sourcePortRange: '*'
          destinationPortRange: '*'
          sourceAddressPrefix: '*'
          destinationAddressPrefix: '*'
          description: 'Deny all inbound traffic - VMs accessed via Run Command only'
        }
      }
    ]
  }
}

// -----------------------------------------------------------------------------
// Virtual Network
// -----------------------------------------------------------------------------

resource vnet 'Microsoft.Network/virtualNetworks@2023-09-01' = {
  name: vnetName
  location: location
  tags: tags
  properties: {
    addressSpace: {
      addressPrefixes: [
        '10.0.0.0/16'
      ]
    }
    subnets: [
      {
        name: subnetName
        properties: {
          addressPrefix: '10.0.1.0/24'
          networkSecurityGroup: {
            id: nsg.id
          }
        }
      }
    ]
  }
}

// -----------------------------------------------------------------------------
// Outputs
// -----------------------------------------------------------------------------

output vnetId string = vnet.id
output subnetId string = vnet.properties.subnets[0].id
output nsgId string = nsg.id
