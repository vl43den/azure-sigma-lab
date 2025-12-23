using 'main.bicep'

param baseName = 'azure-runvm-blue'
param location = 'westeurope'
param adminUsername = 'azureadmin'
param adminPassword = '' // Will be prompted during deployment
param autoShutdownTime = '2300'
param autoShutdownTimezone = 'W. Europe Standard Time'
