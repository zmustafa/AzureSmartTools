using './main.bicep'

param workspaceResourceId = '/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-monitoring/providers/Microsoft.OperationalInsights/workspaces/law-central'
param workbookDisplayName = 'Azure Storage Tier Optimization and FinOps'
param workbookResourceId = ''
param defaultObservationDays = 30
param defaultPricingRegion = 'eastus2'
param defaultRedundancy = 'LRS'
param defaultCurrency = 'USD'
param defaultMinimumMonthlySavings = '1'
