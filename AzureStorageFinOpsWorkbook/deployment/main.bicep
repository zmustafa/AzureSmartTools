targetScope = 'resourceGroup'

@description('Full ARM resource ID of the existing Azure Log Analytics Workspace containing StorageBlobLogs.')
param workspaceResourceId string

@description('Display name shown in the Azure Monitor Workbooks gallery.')
param workbookDisplayName string = 'Azure Storage Tier Optimization and FinOps'

@description('Optional explicit GUID for the Microsoft.Insights/workbooks resource name. Leave empty to generate a deterministic, idempotent GUID per resource group, workspace, and display name.')
param workbookResourceId string = ''

@description('Azure region for the Workbook resource. Defaults to the target Resource Group location.')
param location string = resourceGroup().location

@allowed([
  7
  30
  60
  90
  180
])
@description('Default historical observation period in days configured in the Workbook.')
param defaultObservationDays int = 30

@description('Default Azure pricing region configured in the Workbook.')
param defaultPricingRegion string = 'eastus2'

@allowed([
  'LRS'
  'ZRS'
  'GRS'
])
@description('Default storage redundancy pricing profile configured in the Workbook.')
param defaultRedundancy string = 'LRS'

@description('Default currency code displayed in the Workbook.')
param defaultCurrency string = 'USD'

@description('Default minimum monthly recurring savings threshold ($) for actionable recommendations.')
param defaultMinimumMonthlySavings string = '1'

@description('Optional resource tags applied to the Azure Monitor Workbook resource.')
param tags object = {
  solution: 'AzureStorageFinOpsWorkbook'
  finops: 'StorageTierOptimization'
}

var effectiveWorkbookGuid = empty(workbookResourceId)
  ? guid(resourceGroup().id, toLower(workspaceResourceId), workbookDisplayName)
  : workbookResourceId

var durationMsByDays = {
  '7': 604800000
  '30': 2592000000
  '60': 5184000000
  '90': 7776000000
  '180': 15552000000
}

var workbookDefinition = {
  version: 'Notebook/1.0'
  items: [
    {
      'type': 1
      content: {
        json: '# Azure Storage Tier Optimization & FinOps\n> **Read-Only Log-Based Cost Engine** — Evaluates `StorageBlobLogs` across **Hot**, **Cool**, **Cold**, and optional **Archive** tiers (**Down-Tiering** & **Up-Tiering**). *Estimates reflect observed transaction logs and configured rates, not complete blob inventory or authoritative Azure invoices.* · **[AzureSmartTools on GitHub](https://github.com/zmustafa/AzureSmartTools)**'
      }
      name: 'header-banner'
    }
    {
      'type': 9
      content: {
        version: 'KqlParameterItem/1.0'
        parameters: [
          {
            id: '691f43ff-4a2f-5b1c-a36e-9acef2021f9f'
            version: 'KqlParameterItem/1.0'
            name: 'Workspace'
            label: 'Workspace'
            'type': 5
            isRequired: true
            value: workspaceResourceId
            typeSettings: {
              resourceTypeFilter: {
                'microsoft.operationalinsights/workspaces': true
              }
              additionalResourceOptions: [
                'value::1'
              ]
            }
            queryType: 1
            resourceType: 'microsoft.resourcegraph/resources'
            query: 'Resources | where type =~ \'microsoft.operationalinsights/workspaces\' | order by name asc | project value = id, label = strcat(name, \' (\', resourceGroup, \')\')'
          }
          {
            id: 'eb8c8aa4-ee0e-5d5c-8112-8ffcb2dd64bc'
            version: 'KqlParameterItem/1.0'
            name: 'ObservationPeriod'
            label: 'Period'
            'type': 4
            isRequired: true
            value: {
              durationMs: durationMsByDays[string(defaultObservationDays)]
            }
            typeSettings: {
              selectableValues: [
                {
                  durationMs: 604800000
                }
                {
                  durationMs: 2592000000
                }
                {
                  durationMs: 5184000000
                }
                {
                  durationMs: 7776000000
                }
                {
                  durationMs: 15552000000
                }
              ]
              allowCustom: true
            }
          }
          {
            id: '070adec0-72d4-5d43-a099-5fcc9158e278'
            version: 'KqlParameterItem/1.0'
            name: 'Subscription'
            label: 'Subscription'
            'type': 2
            isRequired: true
            multiSelect: true
            quote: ''
            delimiter: ','
            value: [
              'value::all'
            ]
            typeSettings: {
              additionalResourceOptions: [
                'value::all'
              ]
              selectAllValue: '*'
            }
            timeContextFromParameter: 'ObservationPeriod'
            queryType: 0
            resourceType: 'microsoft.operationalinsights/workspaces'
            crossComponentResources: [
              '{Workspace}'
            ]
            query: 'union isfuzzy=true (datatable(_ResourceId:string)[]), (StorageBlobLogs | project _ResourceId = tolower(tostring(_ResourceId))) | extend sub = tostring(split(_ResourceId, \'/\')[2]) | where isnotempty(sub) | distinct sub | order by sub asc'
          }
          {
            id: '75c4bb7f-4bbb-53bb-bd27-f06c9949c09f'
            version: 'KqlParameterItem/1.0'
            name: 'StorageAccount'
            label: 'Storage Account'
            'type': 2
            isRequired: true
            multiSelect: true
            quote: ''
            delimiter: ','
            value: [
              'value::all'
            ]
            typeSettings: {
              additionalResourceOptions: [
                'value::all'
              ]
              selectAllValue: '*'
            }
            timeContextFromParameter: 'ObservationPeriod'
            queryType: 0
            resourceType: 'microsoft.operationalinsights/workspaces'
            crossComponentResources: [
              '{Workspace}'
            ]
            query: 'let RawSub = \'{Subscription:escape}\'; let Subs = split(RawSub, \',\'); let AllSubs = isempty(RawSub) or set_has_element(Subs, \'*\') or set_has_element(Subs, \'value::all\'); union isfuzzy=true (datatable(_ResourceId:string, AccountName:string)[]), (StorageBlobLogs | project _ResourceId = tostring(split(tolower(tostring(_ResourceId)), \'/blobservices/\')[0]), AccountName = tostring(AccountName)) | extend sub = tostring(split(_ResourceId, \'/\')[2]) | where isnotempty(_ResourceId) and (AllSubs or sub in (Subs)) | summarize AccountName = take_any(AccountName) by _ResourceId | project value = _ResourceId, label = iff(isnotempty(AccountName), AccountName, tostring(split(_ResourceId, \'/\')[8])) | order by label asc'
          }
          {
            id: '4c2c77b1-16b1-514d-b65b-268a10172e64'
            version: 'KqlParameterItem/1.0'
            name: 'Container'
            label: 'Container'
            'type': 2
            isRequired: true
            multiSelect: true
            quote: ''
            delimiter: ','
            value: [
              'value::all'
            ]
            typeSettings: {
              additionalResourceOptions: [
                'value::all'
              ]
              selectAllValue: '*'
            }
            timeContextFromParameter: 'ObservationPeriod'
            queryType: 0
            resourceType: 'microsoft.operationalinsights/workspaces'
            crossComponentResources: [
              '{Workspace}'
            ]
            query: 'let RawSub = \'{Subscription:escape}\'; let Subs = split(RawSub, \',\'); let AllSubs = isempty(RawSub) or set_has_element(Subs, \'*\') or set_has_element(Subs, \'value::all\'); let RawAcct = tolower(\'{StorageAccount:escape}\'); let Accts = split(RawAcct, \',\'); let AllAccts = isempty(RawAcct) or set_has_element(Accts, \'*\') or set_has_element(Accts, \'value::all\'); union isfuzzy=true (datatable(_ResourceId:string, AccountName:string, ObjectKey:string, OperationName:string, StatusCode:string)[]), (StorageBlobLogs | project _ResourceId = tostring(split(tolower(tostring(_ResourceId)), \'/blobservices/\')[0]), AccountName = tostring(AccountName), ObjectKey = tostring(ObjectKey), OperationName = tostring(OperationName), StatusCode = tostring(StatusCode)) | where StatusCode in (\'200\',\'201\',\'202\',\'204\',\'206\',\'304\') | extend sub = tostring(split(_ResourceId, \'/\')[2]) | where (AllSubs or sub in (Subs)) and (AllAccts or _ResourceId in (Accts) or tolower(AccountName) in (Accts)) | extend k = trim_start(\'/\', trim(@\'[\\"\\\\s]+\', ObjectKey)) | extend rel = iff(isnotempty(AccountName) and tolower(k) startswith strcat(tolower(AccountName), \'/\'), substring(k, strlen(AccountName)+1), iff(tolower(k)==tolower(AccountName), \'\', k)) | extend c = url_decode(iff(indexof(rel, \'/\') < 0, rel, substring(rel, 0, indexof(rel, \'/\')))) | where isnotempty(c) and not(c in (\'$logs\',\'$blobchangefeed\')) and not(OperationName in (\'ListContainers\',\'ListFilesystems\',\'GetAccountInformation\',\'GetBlobServiceProperties\')) | distinct c | order by c asc'
          }
          {
            id: '3bfb39a5-4f44-5146-ae8d-96741c87edc5'
            version: 'KqlParameterItem/1.0'
            name: 'CurrentTier'
            label: 'Current Tier'
            'type': 2
            isRequired: true
            value: 'All'
            jsonData: '["All", "Hot", "Cool", "Cold", "Archive", "Premium", "Unknown"]'
          }
          {
            id: '015ae5a1-16af-5bcd-a553-260e78828d2e'
            version: 'KqlParameterItem/1.0'
            name: 'RecommendedTier'
            label: 'Target Tier'
            'type': 2
            isRequired: true
            value: 'All'
            jsonData: '["All", "Hot", "Cool", "Cold", "Archive", "Insufficient Data"]'
          }
          {
            id: 'b02e9e69-7474-53d2-aeb2-00ea337bfd2a'
            version: 'KqlParameterItem/1.0'
            name: 'Region'
            label: 'Region'
            'type': 2
            isRequired: true
            value: defaultPricingRegion
            jsonData: '["eastus2", "eastus", "westus2", "centralus", "westeurope", "northeurope"]'
          }
          {
            id: '7fa56857-50c8-5c51-b91f-0afadd9f067c'
            version: 'KqlParameterItem/1.0'
            name: 'Redundancy'
            label: 'Redundancy'
            'type': 2
            isRequired: true
            value: defaultRedundancy
            jsonData: '["LRS", "ZRS", "GRS"]'
          }
          {
            id: '50c7559d-79fa-5012-bd1f-204220235ad2'
            version: 'KqlParameterItem/1.0'
            name: 'Currency'
            label: 'Currency'
            'type': 2
            isRequired: true
            value: defaultCurrency
            jsonData: '["USD"]'
          }
          {
            id: '03d83f3a-1c97-5f0c-83ea-10a9f13d2ada'
            version: 'KqlParameterItem/1.0'
            name: 'MinimumMonthlySavings'
            label: 'Min Savings ($/mo)'
            'type': 1
            isRequired: true
            value: defaultMinimumMonthlySavings
          }
          {
            id: 'e96bbb6c-b43f-51c4-887f-36a4326cc437'
            version: 'KqlParameterItem/1.0'
            name: 'ProjectionMonths'
            label: 'Horizon (Mo)'
            'type': 1
            isRequired: true
            value: '12'
          }
          {
            id: '04d7dff5-b27e-5b18-986c-72c60332a707'
            version: 'KqlParameterItem/1.0'
            name: 'ShowAdvanced'
            label: 'Advanced & Rates'
            'type': 2
            isRequired: true
            value: 'Hide'
            jsonData: '["Hide", "Show"]'
          }
          {
            id: '505bea32-9192-5841-8995-b1972968d9cf'
            version: 'KqlParameterItem/1.0'
            name: 'AccountMetadataCompact'
            'type': 1
            isRequired: false
            isHiddenWhenLocked: true
            value: ''
            queryType: 1
            resourceType: 'microsoft.resourcegraph/resources'
            crossComponentResources: [
              'value::all'
            ]
            query: 'Resources | where type =~ \'microsoft.storage/storageaccounts\' | project entry = strcat(tolower(id), \'~\', tostring(properties.accessTier), \'~\', tostring(sku.name), \'~\', tostring(kind), \'~\', tostring(properties.isHnsEnabled), \'~\', tostring(tenantId)) | summarize s = strcat_array(make_list(entry, 500), \';\') | project value = coalesce(s, \'\')'
          }
          {
            id: 'cc7a47b4-8294-5329-bde7-cdafe31bca3b'
            version: 'KqlParameterItem/1.0'
            name: 'MetricStorageAccounts'
            'type': 5
            isRequired: false
            multiSelect: true
            isHiddenWhenLocked: true
            value: [
              'value::all'
            ]
            typeSettings: {
              additionalResourceOptions: [
                'value::all'
              ]
            }
            queryType: 0
            resourceType: 'microsoft.operationalinsights/workspaces'
            crossComponentResources: [
              '{Workspace}'
            ]
            query: 'let RawSub = \'{Subscription:escape}\'; let Subs = split(RawSub, \',\'); let AllSubs = isempty(RawSub) or set_has_element(Subs, \'*\') or set_has_element(Subs, \'value::all\'); let RawAcct = tolower(\'{StorageAccount:escape}\'); let Accts = split(RawAcct, \',\'); let AllAccts = isempty(RawAcct) or set_has_element(Accts, \'*\') or set_has_element(Accts, \'value::all\'); union isfuzzy=true (datatable(_ResourceId:string)[]), (StorageBlobLogs | project _ResourceId = tostring(split(tolower(tostring(_ResourceId)), \'/blobservices/\')[0])) | extend sub = tostring(split(_ResourceId, \'/\')[2]) | where isnotempty(_ResourceId) and (AllSubs or sub in (Subs)) and (AllAccts or _ResourceId in (Accts)) | distinct value = _ResourceId'
            timeContextFromParameter: 'ObservationPeriod'
          }
        ]
        style: 'pills'
        queryType: 0
        resourceType: 'microsoft.operationalinsights/workspaces'
      }
      name: 'global-parameters'
    }
    {
      'type': 9
      content: {
        version: 'KqlParameterItem/1.0'
        parameters: [
          {
            id: '1bd70fa1-4ade-5122-a65b-a05e3a168b59'
            version: 'KqlParameterItem/1.0'
            name: 'BlobFilter'
            label: 'Blob Filter'
            'type': 1
            value: ''
          }
          {
            id: 'e0810b70-eff3-5b89-a1ff-436899444442'
            version: 'KqlParameterItem/1.0'
            name: 'MinimumSavingsPercent'
            label: 'Min Savings (%)'
            'type': 1
            isRequired: false
            value: '10'
          }
          {
            id: '976cdade-7aaf-533f-8ba3-7e4b0134c3d4'
            version: 'KqlParameterItem/1.0'
            name: 'MinimumConfidence'
            label: 'Min Confidence'
            'type': 2
            isRequired: false
            value: 'Medium'
            jsonData: '["High", "Medium", "Low"]'
          }
          {
            id: '2035dd22-9dff-549d-a1d5-e555f07eff5d'
            version: 'KqlParameterItem/1.0'
            name: 'MaximumResults'
            label: 'Max Rows'
            'type': 1
            isRequired: false
            value: '1000'
          }
          {
            id: '2b85e17c-77bf-5d84-8913-1b35e5631fe8'
            version: 'KqlParameterItem/1.0'
            name: 'NormalizationFloorDays'
            label: 'Norm Floor'
            'type': 2
            isRequired: false
            value: '1.0'
            jsonData: '[{"value":"1.0","label":"1d (Default)"},{"value":"7.0","label":"7d (Conservative)"},{"value":"0.0417","label":"1h (Lab Burst)"}]'
          }
          {
            id: 'f0955999-d289-57f6-a5cd-c7026878ef3e'
            version: 'KqlParameterItem/1.0'
            name: 'IncludeArchive'
            label: 'Archive Tier'
            'type': 2
            isRequired: false
            value: 'false'
            jsonData: '[{"value":"false","label":"Disabled"},{"value":"true","label":"Enabled"}]'
          }
          {
            id: '24fae0b2-667f-5cc9-b592-bd21e938e3e1'
            version: 'KqlParameterItem/1.0'
            name: 'IncludeUnknownTier'
            label: 'Unknown Tiers'
            'type': 2
            isRequired: false
            value: 'true'
            jsonData: '[{"value":"true","label":"Show"},{"value":"false","label":"Hide"}]'
          }
          {
            id: 'a585910e-153c-52f7-bcc7-429f57a648ad'
            version: 'KqlParameterItem/1.0'
            name: 'IncludeFailedOperations'
            label: '4xx Failures'
            'type': 2
            isRequired: false
            value: 'true'
            jsonData: '[{"value":"true","label":"Billable"},{"value":"false","label":"Exclude"}]'
          }
          {
            id: '42081ffe-9085-54fc-b138-398013ba04d6'
            version: 'KqlParameterItem/1.0'
            name: 'IncludeAssumedEstimates'
            label: 'Assumed Sizes'
            'type': 2
            isRequired: false
            value: 'false'
            jsonData: '[{"value":"false","label":"Disabled"},{"value":"true","label":"Enabled"}]'
          }
          {
            id: '689386de-16fd-5a6e-b8d8-2ff35ad2dcba'
            version: 'KqlParameterItem/1.0'
            name: 'AssumedBlobSizeGB'
            label: 'Assumed GiB'
            'type': 1
            isRequired: false
            value: '1.0'
          }
          {
            id: '41aba218-697b-5775-b2f0-abf7d9d490d2'
            version: 'KqlParameterItem/1.0'
            name: 'CustomCapRates'
            label: 'Cap $/GiB (H,C,Cd)'
            'type': 1
            isRequired: false
            value: 'Default'
          }
          {
            id: '4934b012-f222-5845-9854-aec42c28ca88'
            version: 'KqlParameterItem/1.0'
            name: 'CustomRetrRates'
            label: 'Retr $/GiB (C,Cd)'
            'type': 1
            isRequired: false
            value: 'Default'
          }
        ]
        style: 'pills'
        queryType: 0
        resourceType: 'microsoft.operationalinsights/workspaces'
      }
      conditionalVisibility: {
        parameterName: 'ShowAdvanced'
        comparison: 'isEqualTo'
        value: 'Show'
      }
      name: 'advanced-parameters'
    }
    {
      'type': 11
      content: {
        version: 'LinkItem/1.0'
        style: 'tabs'
        links: [
          {
            id: '3a707c0d-5e00-53cf-8b3e-3ef88b6a1273'
            cellValue: 'ActiveTab'
            linkTarget: 'parameter'
            linkLabel: 'Overview'
            subTarget: 'Overview'
            style: 'link'
          }
          {
            id: '0d7aa288-61f3-508b-aec9-0e725a1075c3'
            cellValue: 'ActiveTab'
            linkTarget: 'parameter'
            linkLabel: 'Down-Tiering'
            subTarget: 'DownTiering'
            style: 'link'
          }
          {
            id: '4b27cddc-5118-5e49-a732-9e23c8cb9fb1'
            cellValue: 'ActiveTab'
            linkTarget: 'parameter'
            linkLabel: 'Up-Tiering'
            subTarget: 'UpTiering'
            style: 'link'
          }
          {
            id: 'c60b0036-22a3-50d5-98c9-1c08a046f5f7'
            cellValue: 'ActiveTab'
            linkTarget: 'parameter'
            linkLabel: 'Accounts'
            subTarget: 'DrillDown'
            style: 'link'
          }
          {
            id: '6ae41b0c-6188-5439-b290-d6d17caac81d'
            cellValue: 'ActiveTab'
            linkTarget: 'parameter'
            linkLabel: 'Blobs'
            subTarget: 'BlobRecommendations'
            style: 'link'
          }
          {
            id: '3a823c84-8992-5efb-9272-6b2c5969e221'
            cellValue: 'ActiveTab'
            linkTarget: 'parameter'
            linkLabel: 'Break-Even'
            subTarget: 'AccessAndBreakEven'
            style: 'link'
          }
          {
            id: '3e57f619-475c-5731-abfb-860b01d73bbf'
            cellValue: 'ActiveTab'
            linkTarget: 'parameter'
            linkLabel: 'Pricing'
            subTarget: 'PricingConfig'
            style: 'link'
          }
          {
            id: 'abf19139-e27f-5401-883c-f35e1ea569d2'
            cellValue: 'ActiveTab'
            linkTarget: 'parameter'
            linkLabel: 'Data Quality'
            subTarget: 'DataQualityAndDocs'
            style: 'link'
          }
        ]
      }
      name: 'navigation-tabs'
    }
    {
      'type': 1
      content: {
        json: '## Section 1: Executive Summary\n*Actionable high/medium-confidence savings are separated from `Scenario Only`, `Unsupported`, and `Insufficient Data` items. Observed capacity reflects blobs active in `StorageBlobLogs` during `{ObservationPeriod:label}`.*'
      }
      name: 'sec1-header'
      conditionalVisibility: {
        parameterName: 'ActiveTab'
        comparison: 'isEqualTo'
        value: 'Overview'
      }
    }
    {
      'type': 3
      content: {
        version: 'KqlItem/1.0'
        query: 'let WindowStart = {ObservationPeriod:start};\nlet WindowEnd = {ObservationPeriod:end};\nlet RequestedDays = max_of(0.0417, todouble(datetime_diff(\'second\', WindowEnd, WindowStart)) / 86400.0);\nlet NormalizationFloorDays = coalesce(todouble(\'{NormalizationFloorDays:escape}\'), 1.0);\nlet RawSub = \'{Subscription:escape}\';\nlet SubFilter = split(RawSub, \',\');\nlet FilterAllSubs = isempty(RawSub) or RawSub == \'*\' or RawSub == \'value::all\' or set_has_element(SubFilter, \'*\') or set_has_element(SubFilter, \'value::all\');\nlet RawAcct = tolower(\'{StorageAccount:escape}\');\nlet AcctFilter = split(RawAcct, \',\');\nlet FilterAllAccts = isempty(RawAcct) or RawAcct == \'*\' or RawAcct == \'value::all\' or set_has_element(AcctFilter, \'*\') or set_has_element(AcctFilter, \'value::all\');\nlet RawCont = \'{Container:escape}\';\nlet ContFilter = split(RawCont, \',\');\nlet FilterAllConts = isempty(RawCont) or RawCont == \'*\' or RawCont == \'value::all\' or set_has_element(ContFilter, \'*\') or set_has_element(ContFilter, \'value::all\');\nlet RawBlobSearch = trim(@\'["\\s]+\', \'{BlobFilter:escape}\');\nlet BlobSearch = iff(RawBlobSearch == \'<unset>\', \'\', RawBlobSearch);\nlet CurrentTierParam = iff(isempty(\'{CurrentTier:escape}\'), \'All\', \'{CurrentTier:escape}\');\nlet RecTierParam = iff(isempty(\'{RecommendedTier:escape}\'), \'All\', \'{RecommendedTier:escape}\');\nlet DefaultRedundancy = iff(isempty(\'{Redundancy:escape}\'), \'LRS\', \'{Redundancy:escape}\');\nlet ProjectionMonths = max_of(1.0, coalesce(todouble(\'{ProjectionMonths:escape}\'), 12.0));\nlet MinimumMonthlySavings = max_of(0.0, coalesce(todouble(\'{MinimumMonthlySavings:escape}\'), 1.0));\nlet MinimumSavingsPercent = max_of(0.0, coalesce(todouble(\'{MinimumSavingsPercent:escape}\'), 10.0));\nlet MinimumConfidence = iff(isempty(\'{MinimumConfidence:escape}\'), \'Medium\', \'{MinimumConfidence:escape}\');\nlet MaximumResults = max_of(1, coalesce(toint(\'{MaximumResults:escape}\'), 1000));\nlet IncludeArchive = (\'{IncludeArchive:escape}\' == \'true\');\nlet IncludeUnknownTier = (\'{IncludeUnknownTier:escape}\' != \'false\');\nlet IncludeFailedOperations = (\'{IncludeFailedOperations:escape}\' != \'false\');\nlet IncludeAssumedEstimates = (\'{IncludeAssumedEstimates:escape}\' == \'true\');\nlet AssumedBlobSizeGB = max_of(0.001, coalesce(todouble(\'{AssumedBlobSizeGB:escape}\'), 1.0));\nlet CapParts = split(\'{CustomCapRates:escape}\', \',\');\nlet RetParts = split(\'{CustomRetrRates:escape}\', \',\');\nlet OvHotCap  = todouble(tostring(CapParts[0]));\nlet OvCoolCap = todouble(tostring(CapParts[1]));\nlet OvColdCap = todouble(tostring(CapParts[2]));\nlet OvCoolRet = todouble(tostring(RetParts[0]));\nlet OvColdRet = todouble(tostring(RetParts[1]));\nlet ConfidenceRank = (c: string) { case(c == "High", 3, c == "Medium", 2, c == "Low", 1, 0) };\nlet MinConfRank = ConfidenceRank(MinimumConfidence);\nlet AccountMeta = print s = \'{AccountMetadataCompact:escape}\'\n    | mv-expand Entry = split(s, \';\') to typeof(string)\n    | where isnotempty(Entry) and Entry contains \'~\'\n    | extend p = split(Entry, \'~\')\n    | project _ResourceId = tolower(tostring(p[0])), ArgDefaultTier = tostring(p[1]), ArgSku = tostring(p[2]), ArgKind = tostring(p[3]), ArgIsHns = tobool(p[4]), ArgTenantId = tostring(p[5]);\nlet MakePortalResUrl = (tid: string, resPath: string, suffix: string) { strcat(iff(isnotempty(tid), strcat("https://portal.azure.com/#@", tid, "/resource"), "https://portal.azure.com/#resource"), resPath, suffix) };\nlet MakeContainerUrl = (tid: string, acctId: string, contName: string) { strcat(iff(isnotempty(tid), strcat("https://portal.azure.com/#@", tid, "/view"), "https://portal.azure.com/#view"), "/Microsoft_Azure_Storage/ContainerMenuBlade/~/overview/storageAccountId/", replace_string(acctId, "/", "%2F"), "/path/", contName) };\nlet PricingByRed = datatable(EffectiveRedundancy:string, HotCap:real, HotW:real, HotR:real, HotO:real, HotRet:real, ListPer10k:real, CoolCap:real, CoolW:real, CoolR:real, CoolO:real, CoolRet:real, CoolMinDays:real, ColdCap:real, ColdW:real, ColdR:real, ColdO:real, ColdRet:real, ColdMinDays:real, ArchCap:real, ArchW:real, ArchR:real, ArchO:real, ArchRet:real, ArchMinDays:real, ArchSupported:bool)\n[\n    "LRS", 0.0208,0.055, 0.0044,0.0044,0.0,0.055,  0.0152,0.10, 0.01,  0.0044,0.01,30.0, 0.0036,0.18, 0.10, 0.0044,0.03,90.0, 0.00099,0.11,5.50,0.0044,0.02,180.0,true,\n    "ZRS", 0.0260,0.0688,0.0055,0.0055,0.0,0.0688, 0.0190,0.125,0.0125,0.0055,0.01,30.0, 0.0045,0.225,0.125,0.0055,0.03,90.0, 0.0,    0.0, 0.0, 0.0,   0.0, 180.0,false,\n    "GRS", 0.0458,0.11,  0.0044,0.0044,0.0,0.11,   0.0254,0.20, 0.01,  0.0044,0.01,30.0, 0.0081,0.36, 0.10, 0.0044,0.03,90.0, 0.00299,0.21,5.50,0.0044,0.02,180.0,true\n]\n| extend HotCap = coalesce(OvHotCap, HotCap), CoolCap = coalesce(OvCoolCap, CoolCap), ColdCap = coalesce(OvColdCap, ColdCap), CoolRet = coalesce(OvCoolRet, CoolRet), ColdRet = coalesce(OvColdRet, ColdRet);\nlet EmptyLogs = datatable(TimeGenerated:datetime, _ResourceId:string, _SubscriptionId:string, AccountName:string, Category:string, OperationName:string, ObjectKey:string, Uri:string, StatusCode:string, StatusText:string, AccessTier:string, ContentLengthHeader:long, RequestBodySize:long, ResponseBodySize:long, _BilledSize:real)[];\nlet LiveEvents = union isfuzzy=true EmptyLogs, (\n    StorageBlobLogs\n    | where TimeGenerated between (WindowStart .. WindowEnd)\n    | project TimeGenerated, _ResourceId = tostring(split(tolower(tostring(_ResourceId)), "/blobservices/")[0]), _SubscriptionId = tolower(tostring(column_ifexists("_SubscriptionId", ""))), AccountName = tostring(AccountName), Category = tostring(Category), OperationName = tostring(OperationName), ObjectKey = tostring(ObjectKey), Uri = tostring(Uri), StatusCode = tostring(StatusCode), StatusText = tostring(StatusText), AccessTier = tostring(column_ifexists("AccessTier", "")), DestinationAccessTier = tostring(column_ifexists("DestinationAccessTier", "")), ContentLengthHeader = tolong(column_ifexists("ContentLengthHeader", long(0))), RequestBodySize = tolong(RequestBodySize), ResponseBodySize = tolong(ResponseBodySize), _BilledSize = todouble(column_ifexists("_BilledSize", real(1200.0)))\n);\nlet RawEvents = LiveEvents\n| extend SubscriptionId = iff(isnotempty(_SubscriptionId), _SubscriptionId, tostring(split(_ResourceId, "/")[2])), ResourceGroup = tostring(split(_ResourceId, "/")[4]), AccountName = iff(isnotempty(AccountName), AccountName, tostring(split(_ResourceId, "/")[8])), DestinationAccessTier = tostring(column_ifexists("DestinationAccessTier", ""))\n| where (FilterAllSubs or SubscriptionId in (SubFilter) or strcat("/subscriptions/", SubscriptionId) in (SubFilter)) and (FilterAllAccts or _ResourceId in (AcctFilter) or tolower(AccountName) in (AcctFilter));\nlet AccountSpan = RawEvents | summarize E = min(TimeGenerated), L = max(TimeGenerated) by _ResourceId | extend RawSpanDays = todouble(datetime_diff(\'second\', L, E)) / 86400.0 | extend ObservationDays = max_of(NormalizationFloorDays, RawSpanDays);\nlet ParsedAll = RawEvents\n| extend HasSasToken = (Uri has "sig="), CleanKey = trim(@\'["\\s]+\', ObjectKey), ParsedUri = parse_url(Uri)\n| extend ResTypeParam = tolower(tostring(ParsedUri.["Query Parameters"].restype)), FlushPositionBytes = tolong(ParsedUri.["Query Parameters"].position), RawNoSlash = trim_start("/", CleanKey)\n| extend RelPath = iff(isnotempty(RawNoSlash) and isnotempty(AccountName) and tolower(RawNoSlash) startswith strcat(tolower(AccountName), "/"), substring(RawNoSlash, strlen(AccountName) + 1), iff(tolower(RawNoSlash) == tolower(AccountName), "", iff(isnotempty(RawNoSlash), RawNoSlash, trim_start("/", tostring(ParsedUri.Path)))))\n| extend SlashIdx = indexof(RelPath, "/")\n| extend RawContainer = iff(SlashIdx < 0, RelPath, substring(RelPath, 0, SlashIdx)), RawBlob = iff(SlashIdx < 0, "", substring(RelPath, SlashIdx + 1))\n| extend IsAccountOp = isempty(RawContainer) or OperationName in ("ListContainers","ListFilesystems","GetAccountInformation","GetBlobServiceProperties","SetBlobServiceProperties","GetBlobServiceStats","GetUserDelegationKey")\n| extend ContainerName = iff(IsAccountOp, "", url_decode(RawContainer))\n| where FilterAllConts or IsAccountOp or ContainerName in (ContFilter)\n| extend IsContainerOp = IsAccountOp or isempty(RawBlob) or ResTypeParam in ("container", "filesystem") or OperationName in ("ListBlobs","CreateContainer","DeleteContainer","RestoreContainer","FindBlobsByTags","ListFilesystemDir","ListFilesystemFile","GetContainerProperties","GetContainerMetadata","GetContainerACL","SetContainerMetadata","SetContainerACL","GetContainerServiceMetadata","SetContainerServiceMetadata","CreateFilesystem","DeleteFilesystem","GetFilesystemProperties","SetFilesystemProperties")\n| extend BlobPath = iff(IsContainerOp, "", url_decode(RawBlob))\n| where isempty(BlobSearch) or IsContainerOp or BlobPath contains BlobSearch\n| extend BillingCategory = case(\n    OperationName in ("GetBlob","QueryBlobContents","ReadFile","GetFileProperties","GetPathStatus","GetPathAccessControl"), "Read",\n    OperationName in ("PutBlob","PutBlobFromURL","PutBlock","PutBlockFromURL","PutBlockList","AppendBlock","AppendBlockThroughCopy","SealBlob","PutPage","CopyBlob","CopyBlobFromURL","UndeleteBlob","CreateFilesystem","SetFilesystemProperties","CreatePathFile","CreatePathDir","AppendFile","FlushFile","SetFileProperties","SetPathAccessControl","SetPathAccessControlRecursive","RenamePathFile","RenamePathDir"), "Write",\n    OperationName in ("ListBlobs","ListContainers","CreateContainer","RestoreContainer","FindBlobsByTags","ListFilesystems","ListFilesystemDir","ListFilesystemFile"), "List",\n    OperationName in ("GetBlobProperties","GetBlobMetadata","GetBlobTags","GetBlockList","SetBlobProperties","SetBlobMetadata","SetBlobTags","SetBlobExpiry","SnapshotBlob","AcquireBlobLease","RenewBlobLease","ReleaseBlobLease","BreakBlobLease","ChangeBlobLease","LeaseFile","AbortCopyBlob","IncrementalCopyBlob","GetAccountInformation","GetBlobServiceProperties","SetBlobServiceProperties","GetBlobServiceStats","GetUserDelegationKey","BlobPreflightRequest","GetContainerProperties","GetContainerMetadata","GetContainerACL","SetContainerMetadata","SetContainerACL","GetFilesystemProperties","AcquireContainerLease","RenewContainerLease","ReleaseContainerLease","BreakContainerLease","ChangeContainerLease","GetContainerServiceMetadata","SetContainerServiceMetadata"), "Other",\n    OperationName == "SetBlobTier", "TierChange",\n    OperationName in ("DeleteBlob","DeleteContainer","DeleteFile","DeleteDirectory","DeleteFilesystem"), "Free",\n    "Unclassified")\n| extend CountsRetrievalBytes = OperationName in ("GetBlob","QueryBlobContents","ReadFile")\n| extend IsSuccess = StatusCode in ("200", "201", "202", "204", "206", "304") or StatusText in~ ("Success", "PartialContent")\n| extend IsBillableOp = BillingCategory != "Free" and (IsSuccess or (IncludeFailedOperations and StatusCode startswith "4" and not(StatusCode in ("401", "403"))));\nlet BlobScoped = ParsedAll\n| where isnotempty(BlobPath) and not(ContainerName in ("$logs", "$blobchangefeed"))\n| extend BlobId = strcat(_ResourceId, "|", ContainerName, "|", BlobPath), UploadBytes = iff(ContentLengthHeader > 0, ContentLengthHeader, coalesce(RequestBodySize, long(0))), ExplicitBlobTier = iff(IsSuccess and OperationName in ("SetBlobTier","PutBlob","PutBlockList","CopyBlob","CopyBlobFromURL","FlushFile") and isnotempty(AccessTier), AccessTier, DestinationAccessTier)\n| extend PutBlobTs = iff(StatusCode == "201" and OperationName == "PutBlob" and UploadBytes > 0, TimeGenerated, datetime(1970-01-01)), PutBlobVal = iff(StatusCode == "201" and OperationName == "PutBlob" and UploadBytes > 0, UploadBytes, long(null)), FullReadTs = iff(StatusCode == "200" and StatusText !~ "PartialContent" and OperationName in ("GetBlob", "ReadFile") and ResponseBodySize > 0, TimeGenerated, datetime(1970-01-01)), FullReadVal = iff(StatusCode == "200" and StatusText !~ "PartialContent" and OperationName in ("GetBlob", "ReadFile") and ResponseBodySize > 0, ResponseBodySize, long(null)), FlushPosTs = iff(StatusCode in ("200", "201") and OperationName == "FlushFile" and FlushPositionBytes > 0, TimeGenerated, datetime(1970-01-01)), FlushPosVal = iff(StatusCode in ("200", "201") and OperationName == "FlushFile" and FlushPositionBytes > 0, FlushPositionBytes, long(null)), LogTierTs = iff(IsSuccess and isnotempty(AccessTier), TimeGenerated, datetime(1970-01-01)), LogTierVal = iff(IsSuccess and isnotempty(AccessTier), AccessTier, ""), DestTierTs = iff(IsSuccess and isnotempty(ExplicitBlobTier), TimeGenerated, datetime(1970-01-01)), DestTierVal = iff(IsSuccess and isnotempty(ExplicitBlobTier), ExplicitBlobTier, "");\nlet BlobAgg = BlobScoped\n| summarize SuccessfulOpCount = countif(IsSuccess), LastObservedRead = maxif(TimeGenerated, IsSuccess and BillingCategory == "Read"), LastObservedWrite = maxif(TimeGenerated, IsSuccess and BillingCategory == "Write"), ReadOps = countif(IsBillableOp and BillingCategory == "Read"), WriteOps = countif(IsBillableOp and BillingCategory == "Write"), OtherOps = countif(IsBillableOp and BillingCategory in ("Other", "TierChange", "Unclassified")), UnclassifiedOps = countif(BillingCategory == "Unclassified"), ReadBytes = sumif(coalesce(ResponseBodySize, long(0)), IsSuccess and CountsRetrievalBytes), LastDeleteTime = maxif(TimeGenerated, IsSuccess and OperationName in ("DeleteBlob", "DeleteFile")), LastMutatingWriteTime = maxif(TimeGenerated, IsSuccess and OperationName in ("PutBlob","PutBlobFromURL","PutBlockList","AppendBlock","AppendBlockThroughCopy","PutPage","CopyBlob","CopyBlobFromURL","FlushFile","RenamePathFile")), LastTierEntryOrWriteTime = maxif(TimeGenerated, IsSuccess and OperationName in ("PutBlob","PutBlobFromURL","PutBlockList","CopyBlob","CopyBlobFromURL","FlushFile","SetBlobTier")), LastPutBlobTime = maxif(TimeGenerated, StatusCode == "201" and OperationName == "PutBlob" and UploadBytes > 0), arg_max(PutBlobTs, PutBlobVal), LastFullReadTime = maxif(TimeGenerated, StatusCode == "200" and StatusText !~ "PartialContent" and OperationName in ("GetBlob", "ReadFile") and ResponseBodySize > 0), arg_max(FullReadTs, FullReadVal), LastFlushPosTime = maxif(TimeGenerated, StatusCode in ("200", "201") and OperationName == "FlushFile" and FlushPositionBytes > 0), arg_max(FlushPosTs, FlushPosVal), LastBlockCommitTime = maxif(TimeGenerated, StatusCode in ("200", "201") and OperationName in ("PutBlockList", "FlushFile")), BlockCommitCount = countif(StatusCode in ("200", "201") and OperationName in ("PutBlockList", "FlushFile")), HasPutBlockFromUrl = countif(IsSuccess and OperationName == "PutBlockFromURL") > 0, HasAppendOrPage = countif(IsSuccess and OperationName in ("AppendBlock","AppendBlockThroughCopy","SealBlob","PutPage")) > 0, LastSetBlobTierTime = maxif(TimeGenerated, IsSuccess and OperationName == "SetBlobTier"), arg_max(LogTierTs, LogTierVal), arg_max(DestTierTs, DestTierVal) by BlobId, _ResourceId, SubscriptionId, ResourceGroup, AccountName, ContainerName, BlobPath;\nlet BlockSums = BlobScoped | where StatusCode in ("200", "201", "202") and OperationName in ("PutBlock", "AppendFile") | join kind=inner (BlobAgg | where isnotnull(LastBlockCommitTime) | project BlobId, LastBlockCommitTime) on BlobId | where TimeGenerated <= LastBlockCommitTime | summarize BlockSessionBytes = sum(UploadBytes) by BlobId;\nlet ScoredBlobs = BlobAgg\n| where SuccessfulOpCount > 0\n| join kind=leftouter BlockSums on BlobId | join kind=leftouter AccountSpan on _ResourceId | join kind=leftouter AccountMeta on _ResourceId\n| where not(isnotnull(LastDeleteTime) and (isnull(LastMutatingWriteTime) or LastDeleteTime > LastMutatingWriteTime))\n| extend EffectiveRedundancy = case(ArgSku has "ZRS", "ZRS", ArgSku has "GRS", "GRS", ArgSku has "LRS", "LRS", DefaultRedundancy), IsUnsupportedConfig = (ArgSku startswith "Premium" or LogTierVal =~ "Premium" or ArgKind =~ "Storage" or HasAppendOrPage)\n| extend ValidPutBlob = isnotnull(LastPutBlobTime) and (isnull(LastMutatingWriteTime) or LastPutBlobTime >= LastMutatingWriteTime), ValidFullRead = isnotnull(LastFullReadTime) and (isnull(LastMutatingWriteTime) or LastFullReadTime >= LastMutatingWriteTime), ValidFlushPos = isnotnull(LastFlushPosTime) and (isnull(LastMutatingWriteTime) or LastFlushPosTime >= LastMutatingWriteTime), ValidBlockSession = isnotnull(LastBlockCommitTime) and coalesce(BlockSessionBytes, long(0)) > 0 and BlockCommitCount == 1 and not(HasPutBlockFromUrl) and (isnull(LastMutatingWriteTime) or LastBlockCommitTime >= LastMutatingWriteTime)\n| extend SizeBytes = case(ValidFullRead and ValidPutBlob and LastFullReadTime >= LastPutBlobTime, todouble(FullReadVal), ValidPutBlob, todouble(PutBlobVal), ValidFullRead, todouble(FullReadVal), ValidFlushPos, todouble(FlushPosVal), ValidBlockSession, todouble(BlockSessionBytes), IncludeAssumedEstimates, round(AssumedBlobSizeGB * exp2(30), 0), real(null))\n| extend SizeEstimationMethod = case(ValidFullRead and ValidPutBlob and LastFullReadTime >= LastPutBlobTime, "FullGetBlob200", ValidPutBlob, "FullPutBlob201", ValidFullRead, "FullGetBlob200", ValidFlushPos, "ADLSFlushPosition", ValidBlockSession, "BlockUploadSessionSum", IncludeAssumedEstimates, "UserAssumedSize", "Unknown")\n| extend SizeConf = case(SizeEstimationMethod in ("FullGetBlob200","FullPutBlob201","ADLSFlushPosition"), "High", SizeEstimationMethod == "BlockUploadSessionSum", "Medium", SizeEstimationMethod == "UserAssumedSize", "Low", "Insufficient Data")\n| extend HasUnresolvedSetBlobTier = isnotnull(LastSetBlobTierTime) and isempty(DestTierVal) and (isnull(LastMutatingWriteTime) or LastSetBlobTierTime > LastMutatingWriteTime)\n| extend ObservedTier = case(IsUnsupportedConfig, "Premium", DestTierVal in~ ("Hot","Cool","Cold","Archive"), strcat(toupper(substring(DestTierVal,0,1)), tolower(substring(DestTierVal,1))), HasUnresolvedSetBlobTier, "Unknown", LogTierVal in~ ("Hot","Cool","Cold","Archive"), strcat(toupper(substring(LogTierVal,0,1)), tolower(substring(LogTierVal,1))), ArgDefaultTier in~ ("Hot","Cool","Cold"), strcat(toupper(substring(ArgDefaultTier,0,1)), tolower(substring(ArgDefaultTier,1))), "Unknown")\n| extend TierConf = case(isnotempty(DestTierVal) or (not(HasUnresolvedSetBlobTier) and isnotempty(ArgDefaultTier) and LogTierVal =~ ArgDefaultTier), "High", not(HasUnresolvedSetBlobTier) and ObservedTier in ("Hot","Cool","Cold"), "Medium", "Insufficient Data")\n| where IncludeUnknownTier or ObservedTier != "Unknown"\n| join kind=leftouter PricingByRed on EffectiveRedundancy\n| extend SizeGB = SizeBytes / exp2(30), Factor = 30.4375 / coalesce(ObservationDays, RequestedDays)\n| extend pR = todouble(ReadOps)*Factor, pW = todouble(WriteOps)*Factor, pO = todouble(OtherOps)*Factor, pRetGB = (todouble(ReadBytes)/exp2(30))*Factor\n| extend HotCost = iff(isnull(SizeGB), real(null), (SizeGB*HotCap)+((pR/10000.0)*HotR)+((pW/10000.0)*HotW)+((pO/10000.0)*HotO)+(pRetGB*HotRet)), CoolCost = iff(isnull(SizeGB), real(null), (SizeGB*CoolCap)+((pR/10000.0)*CoolR)+((pW/10000.0)*CoolW)+((pO/10000.0)*CoolO)+(pRetGB*CoolRet)), ColdCost = iff(isnull(SizeGB), real(null), (SizeGB*ColdCap)+((pR/10000.0)*ColdR)+((pW/10000.0)*ColdW)+((pO/10000.0)*ColdO)+(pRetGB*ColdRet)), ArchElig = IncludeArchive and coalesce(ArchSupported, false) and not(IsUnsupportedConfig)\n| extend ArchCost = iff(not(ArchElig) or isnull(SizeGB), real(null), (SizeGB*ArchCap)+((pR/10000.0)*ArchR)+((pW/10000.0)*ArchW)+((pO/10000.0)*ArchO)+(pRetGB*ArchRet))\n| extend CurrentCost = case(ObservedTier=="Hot", HotCost, ObservedTier=="Cool", CoolCost, ObservedTier=="Cold", ColdCost, ObservedTier=="Archive", ArchCost, real(null)), SrcRank = case(ObservedTier=="Hot", 1, ObservedTier=="Cool", 2, ObservedTier=="Cold", 3, ObservedTier=="Archive", 4, 0)\n| extend SrcMinRet = case(ObservedTier=="Cool" and ArgKind !~ "BlobStorage", CoolMinDays, ObservedTier=="Cold" and ArgKind !~ "BlobStorage", ColdMinDays, ObservedTier=="Archive", ArchMinDays, 0.0), SrcCap = case(ObservedTier=="Cool", CoolCap, ObservedTier=="Cold", ColdCap, ObservedTier=="Archive", ArchCap, 0.0), SrcRead10k = case(ObservedTier=="Hot", HotR, ObservedTier=="Cool", CoolR, ObservedTier=="Cold", ColdR, ObservedTier=="Archive", ArchR, 0.0), SrcRetrGB = case(ObservedTier=="Cool", CoolRet, ObservedTier=="Cold", ColdRet, ObservedTier=="Archive", ArchRet, 0.0)\n| extend DaysInTier = iff(isnotnull(LastTierEntryOrWriteTime), todouble(datetime_diff(\'second\', WindowEnd, LastTierEntryOrWriteTime))/86400.0, real(null))\n| extend EarlyDelDays = case(SrcMinRet <= 0.0, 0.0, isnotnull(DaysInTier), max_of(0.0, SrcMinRet - DaysInTier), 0.0), HasUnprovenEarlyDel = SrcMinRet > 0.0 and isnull(DaysInTier) and coalesce(RawSpanDays, 0.0) < SrcMinRet\n| extend EarlyPenalty = iff(isnull(SizeGB), 0.0, (EarlyDelDays / 30.4375) * SrcCap * SizeGB)\n| extend tHot = iff(ObservedTier=="Hot" or SrcRank==0 or isnull(SizeGB), 0.0, (SrcRead10k/10000.0)+(SizeGB*SrcRetrGB)+EarlyPenalty), tCool = iff(ObservedTier=="Cool" or SrcRank==0 or isnull(SizeGB), 0.0, iff(2 > SrcRank, (CoolW/10000.0)+EarlyPenalty, (SrcRead10k/10000.0)+(SizeGB*SrcRetrGB)+EarlyPenalty)), tCold = iff(ObservedTier=="Cold" or SrcRank==0 or isnull(SizeGB), 0.0, iff(3 > SrcRank, (ColdW/10000.0)+EarlyPenalty, (SrcRead10k/10000.0)+(SizeGB*SrcRetrGB)+EarlyPenalty)), tArch = iff(not(ArchElig) or ObservedTier=="Archive" or SrcRank==0 or isnull(SizeGB), 0.0, (ArchW/10000.0)+EarlyPenalty)\n| extend nHot = iff(ObservedTier=="Hot" or isnull(CurrentCost), real(-1e9), ((CurrentCost-HotCost)*ProjectionMonths)-tHot), nCool = iff(ObservedTier=="Cool" or isnull(CurrentCost), real(-1e9), ((CurrentCost-CoolCost)*ProjectionMonths)-tCool), nCold = iff(ObservedTier=="Cold" or isnull(CurrentCost), real(-1e9), ((CurrentCost-ColdCost)*ProjectionMonths)-tCold), nArch = iff(not(ArchElig) or ObservedTier=="Archive" or isnull(CurrentCost), real(-1e9), ((CurrentCost-ArchCost)*ProjectionMonths)-tArch)\n| extend BestNet = max_of(nHot, nCool, nCold, nArch)\n| extend BestTier = case(BestNet <= 0.0, ObservedTier, BestNet == nHot, "Hot", BestNet == nCool, "Cool", BestNet == nCold, "Cold", BestNet == nArch, "Archive", ObservedTier), LowestScenarioTier = case(isnull(SizeGB), "Unknown", HotCost <= CoolCost and HotCost <= ColdCost, "Hot", CoolCost <= HotCost and CoolCost <= ColdCost, "Cool", "Cold")\n| extend RecommendationConfidence = case(IsUnsupportedConfig, "Low", isnull(SizeGB), "Insufficient Data", ObservedTier == "Unknown" or SizeEstimationMethod == "UserAssumedSize", "Low", SizeConf == "High" and TierConf == "High" and coalesce(RawSpanDays, 0.0) >= 14.0 and not(HasUnprovenEarlyDel) and UnclassifiedOps == 0, "High", SizeConf in ("High","Medium") and TierConf in ("High","Medium"), "Medium", "Low")\n| extend CandCost = case(BestTier=="Hot", HotCost, BestTier=="Cool", CoolCost, BestTier=="Cold", ColdCost, BestTier=="Archive", ArchCost, CurrentCost), CandTrans = case(BestTier=="Hot", tHot, BestTier=="Cool", tCool, BestTier=="Cold", tCold, BestTier=="Archive", tArch, 0.0)\n| extend mSav = iff(isnull(CurrentCost), 0.0, CurrentCost - CandCost), mPct = iff(isnull(CurrentCost) or CurrentCost <= 0.0, 0.0, ((CurrentCost - CandCost) / CurrentCost) * 100.0)\n| extend Eligible = not(IsUnsupportedConfig) and isnotnull(SizeGB) and ObservedTier in ("Hot","Cool","Cold","Archive") and SizeEstimationMethod != "UserAssumedSize" and BestTier != ObservedTier and mSav >= MinimumMonthlySavings and mPct >= MinimumSavingsPercent and BestNet > 0.0 and ConfidenceRank(RecommendationConfidence) >= MinConfRank\n| extend RecommendedTier = case(IsUnsupportedConfig, ObservedTier, isnull(SizeGB), "Insufficient Data", ObservedTier == "Unknown" or SizeEstimationMethod == "UserAssumedSize", strcat(LowestScenarioTier, " (Scenario)"), Eligible, BestTier, ObservedTier)\n| extend DstRank = case(RecommendedTier=="Hot", 1, RecommendedTier=="Cool", 2, RecommendedTier=="Cold", 3, RecommendedTier=="Archive", 4, SrcRank)\n| extend RecommendationCategory = case(IsUnsupportedConfig, "Unsupported", isnull(SizeGB), "Insufficient Data", ObservedTier == "Unknown" or SizeEstimationMethod == "UserAssumedSize", "Scenario Only", Eligible and DstRank > SrcRank, "Down-Tiering", Eligible and DstRank < SrcRank, "Up-Tiering", "Retain Current Tier")\n| extend RecommendedEstimatedCost = iff(Eligible, CandCost, CurrentCost), RecurringMonthlySavings = iff(Eligible, mSav, 0.0), OneTimeTransitionCost = iff(Eligible, CandTrans, 0.0), ProjectedNetSavings = iff(Eligible, BestNet, 0.0)\n| extend SavingsPercentage = iff(Eligible and CurrentCost > 0.0, (RecurringMonthlySavings / CurrentCost) * 100.0, 0.0), PaybackMonths = iff(Eligible and RecurringMonthlySavings > 0.0, round(OneTimeTransitionCost / RecurringMonthlySavings, 2), real(null))\n| extend RemediationCli = iff(Eligible, strcat("az storage blob set-tier --account-name ", AccountName, " --container-name \\"", ContainerName, "\\" --name \\"", BlobPath, "\\" --tier ", RecommendedTier, " --auth-mode login"), "No tier change recommended")\n| extend RecommendationReason = case(IsUnsupportedConfig, "Unsupported configuration: Premium block blob, GPv1, or Append/Page blob does not support online SetBlobTier.", isnull(SizeGB), "Insufficient data because complete blob size could not be established from observed transactions.", ObservedTier == "Unknown", strcat("Scenario only: current tier unconfirmed; ", LowestScenarioTier, " has lowest hypothetical operating cost."), SizeEstimationMethod == "UserAssumedSize", strcat("Scenario only using assumed size; ", LowestScenarioTier, " is lowest cost."), RecommendationCategory == "Down-Tiering", strcat("Move from ", ObservedTier, " to ", RecommendedTier, " because observed retrieval activity (", tostring(round(pRetGB, 3)), " GiB/mo) is low and capacity savings exceed additional transaction and retrieval costs."), RecommendationCategory == "Up-Tiering", strcat("Move from ", ObservedTier, " to ", RecommendedTier, " because historical retrieval volume (", tostring(round(pRetGB, 2)), " GiB/mo) produces higher operating costs in ", ObservedTier, " than in ", RecommendedTier, "."), BestTier != ObservedTier and BestNet <= 0.0 and mSav > 0.0, strcat("Retain ", ObservedTier, " because one-time transition/early-deletion charges ($", tostring(round(CandTrans, 2)), ") exceed ", tostring(ProjectionMonths), "-month gross savings."), strcat("Retain ", ObservedTier, " because alternative tiers do not provide sufficient projected net savings."))\n| where (CurrentTierParam == "All" or ObservedTier == CurrentTierParam) and (RecTierParam == "All" or RecommendedTier startswith RecTierParam);\nlet NonBlobCosts = ParsedAll\n| where isempty(BlobPath)\n| join kind=leftouter AccountSpan on _ResourceId\n| join kind=leftouter AccountMeta on _ResourceId\n| extend EffectiveRedundancy = case(ArgSku has "ZRS", "ZRS", ArgSku has "GRS", "GRS", DefaultRedundancy)\n| summarize ListOps = countif(IsBillableOp and BillingCategory == "List"), NonBlobOtherOps = countif(IsBillableOp and BillingCategory != "List"), ObservationDays = take_any(ObservationDays) by _ResourceId, EffectiveRedundancy\n| join kind=leftouter (PricingByRed | project EffectiveRedundancy, ListPer10k, OtherPer10k = HotO) on EffectiveRedundancy\n| extend Factor = 30.4375 / coalesce(ObservationDays, RequestedDays)\n| summarize NonBlobCost = sum((((todouble(ListOps)*Factor)/10000.0)*coalesce(ListPer10k,0.055)) + (((todouble(NonBlobOtherOps)*Factor)/10000.0)*coalesce(OtherPer10k,0.0044)));\nlet NonBlobScalar = coalesce(toscalar(NonBlobCosts | project NonBlobCost), 0.0);\nlet TotalAccts = toscalar(ParsedAll | summarize dcount(_ResourceId));\nlet TotalConts = toscalar(ParsedAll | where isnotempty(ContainerName) and IsSuccess and not(ContainerName in ("$logs", "$blobchangefeed")) | summarize dcount(strcat(_ResourceId, \'|\', ContainerName)));\nlet LogCostTbl = ParsedAll\n| join kind=leftouter AccountSpan on _ResourceId\n| summarize MonthlyLogIngestCost = sum((coalesce(_BilledSize, 1200.0) / 1e9) * (30.4375 / coalesce(ObservationDays, RequestedDays)) * 2.76);\nlet MonthlyLogCost = round(coalesce(toscalar(LogCostTbl | project MonthlyLogIngestCost), 0.0), 2);\nScoredBlobs\n| summarize\n    Blobs = count(),\n    CapGB = round(sum(coalesce(SizeGB, 0.0)), 2),\n    BlobCurr = sum(coalesce(CurrentCost, 0.0)),\n    BlobOpt = sum(coalesce(RecommendedEstimatedCost, 0.0)),\n    RecSav = sum(RecurringMonthlySavings),\n    TransCost = sum(OneTimeTransitionCost),\n    Actionable = countif(Eligible),\n    HighConf = countif(Eligible and RecommendationConfidence == "High"),\n    Insuff = countif(RecommendationCategory in ("Insufficient Data", "Unsupported") or ObservedTier == "Unknown")\n| extend CurrTotal = round(BlobCurr + NonBlobScalar, 2), OptTotal = round(BlobOpt + NonBlobScalar, 2)\n| extend GrossSav = round(RecSav * ProjectionMonths, 2), NetSav = round((RecSav * ProjectionMonths) - TransCost, 2)\n| extend SavPct = iff((BlobCurr + NonBlobScalar) > 0, round((RecSav / (BlobCurr + NonBlobScalar)) * 100.0, 1), 0.0)\n| mv-expand KPI = pack_array(\n    pack("Metric", "Storage Accounts",  "Value", todouble(TotalAccts), "Subtitle", "observed accounts"),\n    pack("Metric", "Containers",        "Value", todouble(TotalConts), "Subtitle", "active containers"),\n    pack("Metric", "Active Blobs",      "Value", todouble(Blobs),      "Subtitle", "observed blobs"),\n    pack("Metric", "Observed Capacity", "Value", CapGB,                "Subtitle", "GiB (logged blobs)"),\n    pack("Metric", "Current Cost",      "Value", CurrTotal,            "Subtitle", "{Currency} / month"),\n    pack("Metric", "Optimized Cost",    "Value", OptTotal,             "Subtitle", "{Currency} / month"),\n    pack("Metric", "Monthly Savings",   "Value", round(RecSav, 2),     "Subtitle", "{Currency} / month"),\n    pack("Metric", "Gross Savings",     "Value", GrossSav,             "Subtitle", "{Currency} ({ProjectionMonths}m)"),\n    pack("Metric", "Transition Cost",   "Value", round(TransCost, 2),  "Subtitle", "{Currency} one-time"),\n    pack("Metric", "Net Savings",       "Value", NetSav,               "Subtitle", "{Currency} ({ProjectionMonths}m)"),\n    pack("Metric", "Savings %",         "Value", SavPct,               "Subtitle", "% monthly reduction"),\n    pack("Metric", "Actionable Blobs",  "Value", todouble(Actionable), "Subtitle", "eligible migrations"),\n    pack("Metric", "High Confidence",   "Value", todouble(HighConf),   "Subtitle", ">=14d verified logs"),\n    pack("Metric", "Log Ingest Cost",   "Value", MonthlyLogCost,       "Subtitle", "est. LAW $/mo (ROI)"),\n    pack("Metric", "Excluded / Unknown","Value", todouble(Insuff),     "Subtitle", "unknown or SSD Prem")\n)\n| project Metric = tostring(KPI.Metric), Value = todouble(KPI.Value), Subtitle = tostring(KPI.Subtitle)'
        size: 0
        title: 'Executive FinOps KPIs ({Currency})'
        timeContextFromParameter: 'ObservationPeriod'
        queryType: 0
        resourceType: 'microsoft.operationalinsights/workspaces'
        crossComponentResources: [
          '{Workspace}'
        ]
        visualization: 'tiles'
        showExportToExcel: false
        tileSettings: {
          titleContent: {
            columnMatch: 'Metric'
            formatter: 1
          }
          leftContent: {
            columnMatch: 'Value'
            formatter: 12
            formatOptions: {
              palette: 'auto'
            }
            numberFormat: {
              unit: 0
              options: {
                style: 'decimal'
                useGrouping: true
                maximumFractionDigits: 2
              }
            }
          }
          secondaryContent: {
            columnMatch: 'Subtitle'
            formatter: 1
          }
          showBorder: true
        }
      }
      name: 'sec1-kpi-tiles'
      conditionalVisibility: {
        parameterName: 'ActiveTab'
        comparison: 'isEqualTo'
        value: 'Overview'
      }
    }
    {
      'type': 1
      content: {
        json: '## Section 2: Storage Tier Distribution & Dark-Data Comparison'
      }
      name: 'sec2-header'
      conditionalVisibility: {
        parameterName: 'ActiveTab'
        comparison: 'isEqualTo'
        value: 'Overview'
      }
    }
    {
      'type': 3
      content: {
        version: 'KqlItem/1.0'
        query: 'let WindowStart = {ObservationPeriod:start};\nlet WindowEnd = {ObservationPeriod:end};\nlet RequestedDays = max_of(0.0417, todouble(datetime_diff(\'second\', WindowEnd, WindowStart)) / 86400.0);\nlet NormalizationFloorDays = coalesce(todouble(\'{NormalizationFloorDays:escape}\'), 1.0);\nlet RawSub = \'{Subscription:escape}\';\nlet SubFilter = split(RawSub, \',\');\nlet FilterAllSubs = isempty(RawSub) or RawSub == \'*\' or RawSub == \'value::all\' or set_has_element(SubFilter, \'*\') or set_has_element(SubFilter, \'value::all\');\nlet RawAcct = tolower(\'{StorageAccount:escape}\');\nlet AcctFilter = split(RawAcct, \',\');\nlet FilterAllAccts = isempty(RawAcct) or RawAcct == \'*\' or RawAcct == \'value::all\' or set_has_element(AcctFilter, \'*\') or set_has_element(AcctFilter, \'value::all\');\nlet RawCont = \'{Container:escape}\';\nlet ContFilter = split(RawCont, \',\');\nlet FilterAllConts = isempty(RawCont) or RawCont == \'*\' or RawCont == \'value::all\' or set_has_element(ContFilter, \'*\') or set_has_element(ContFilter, \'value::all\');\nlet RawBlobSearch = trim(@\'["\\s]+\', \'{BlobFilter:escape}\');\nlet BlobSearch = iff(RawBlobSearch == \'<unset>\', \'\', RawBlobSearch);\nlet CurrentTierParam = iff(isempty(\'{CurrentTier:escape}\'), \'All\', \'{CurrentTier:escape}\');\nlet RecTierParam = iff(isempty(\'{RecommendedTier:escape}\'), \'All\', \'{RecommendedTier:escape}\');\nlet DefaultRedundancy = iff(isempty(\'{Redundancy:escape}\'), \'LRS\', \'{Redundancy:escape}\');\nlet ProjectionMonths = max_of(1.0, coalesce(todouble(\'{ProjectionMonths:escape}\'), 12.0));\nlet MinimumMonthlySavings = max_of(0.0, coalesce(todouble(\'{MinimumMonthlySavings:escape}\'), 1.0));\nlet MinimumSavingsPercent = max_of(0.0, coalesce(todouble(\'{MinimumSavingsPercent:escape}\'), 10.0));\nlet MinimumConfidence = iff(isempty(\'{MinimumConfidence:escape}\'), \'Medium\', \'{MinimumConfidence:escape}\');\nlet MaximumResults = max_of(1, coalesce(toint(\'{MaximumResults:escape}\'), 1000));\nlet IncludeArchive = (\'{IncludeArchive:escape}\' == \'true\');\nlet IncludeUnknownTier = (\'{IncludeUnknownTier:escape}\' != \'false\');\nlet IncludeFailedOperations = (\'{IncludeFailedOperations:escape}\' != \'false\');\nlet IncludeAssumedEstimates = (\'{IncludeAssumedEstimates:escape}\' == \'true\');\nlet AssumedBlobSizeGB = max_of(0.001, coalesce(todouble(\'{AssumedBlobSizeGB:escape}\'), 1.0));\nlet CapParts = split(\'{CustomCapRates:escape}\', \',\');\nlet RetParts = split(\'{CustomRetrRates:escape}\', \',\');\nlet OvHotCap  = todouble(tostring(CapParts[0]));\nlet OvCoolCap = todouble(tostring(CapParts[1]));\nlet OvColdCap = todouble(tostring(CapParts[2]));\nlet OvCoolRet = todouble(tostring(RetParts[0]));\nlet OvColdRet = todouble(tostring(RetParts[1]));\nlet ConfidenceRank = (c: string) { case(c == "High", 3, c == "Medium", 2, c == "Low", 1, 0) };\nlet MinConfRank = ConfidenceRank(MinimumConfidence);\nlet AccountMeta = print s = \'{AccountMetadataCompact:escape}\'\n    | mv-expand Entry = split(s, \';\') to typeof(string)\n    | where isnotempty(Entry) and Entry contains \'~\'\n    | extend p = split(Entry, \'~\')\n    | project _ResourceId = tolower(tostring(p[0])), ArgDefaultTier = tostring(p[1]), ArgSku = tostring(p[2]), ArgKind = tostring(p[3]), ArgIsHns = tobool(p[4]), ArgTenantId = tostring(p[5]);\nlet MakePortalResUrl = (tid: string, resPath: string, suffix: string) { strcat(iff(isnotempty(tid), strcat("https://portal.azure.com/#@", tid, "/resource"), "https://portal.azure.com/#resource"), resPath, suffix) };\nlet MakeContainerUrl = (tid: string, acctId: string, contName: string) { strcat(iff(isnotempty(tid), strcat("https://portal.azure.com/#@", tid, "/view"), "https://portal.azure.com/#view"), "/Microsoft_Azure_Storage/ContainerMenuBlade/~/overview/storageAccountId/", replace_string(acctId, "/", "%2F"), "/path/", contName) };\nlet PricingByRed = datatable(EffectiveRedundancy:string, HotCap:real, HotW:real, HotR:real, HotO:real, HotRet:real, ListPer10k:real, CoolCap:real, CoolW:real, CoolR:real, CoolO:real, CoolRet:real, CoolMinDays:real, ColdCap:real, ColdW:real, ColdR:real, ColdO:real, ColdRet:real, ColdMinDays:real, ArchCap:real, ArchW:real, ArchR:real, ArchO:real, ArchRet:real, ArchMinDays:real, ArchSupported:bool)\n[\n    "LRS", 0.0208,0.055, 0.0044,0.0044,0.0,0.055,  0.0152,0.10, 0.01,  0.0044,0.01,30.0, 0.0036,0.18, 0.10, 0.0044,0.03,90.0, 0.00099,0.11,5.50,0.0044,0.02,180.0,true,\n    "ZRS", 0.0260,0.0688,0.0055,0.0055,0.0,0.0688, 0.0190,0.125,0.0125,0.0055,0.01,30.0, 0.0045,0.225,0.125,0.0055,0.03,90.0, 0.0,    0.0, 0.0, 0.0,   0.0, 180.0,false,\n    "GRS", 0.0458,0.11,  0.0044,0.0044,0.0,0.11,   0.0254,0.20, 0.01,  0.0044,0.01,30.0, 0.0081,0.36, 0.10, 0.0044,0.03,90.0, 0.00299,0.21,5.50,0.0044,0.02,180.0,true\n]\n| extend HotCap = coalesce(OvHotCap, HotCap), CoolCap = coalesce(OvCoolCap, CoolCap), ColdCap = coalesce(OvColdCap, ColdCap), CoolRet = coalesce(OvCoolRet, CoolRet), ColdRet = coalesce(OvColdRet, ColdRet);\nlet EmptyLogs = datatable(TimeGenerated:datetime, _ResourceId:string, _SubscriptionId:string, AccountName:string, Category:string, OperationName:string, ObjectKey:string, Uri:string, StatusCode:string, StatusText:string, AccessTier:string, ContentLengthHeader:long, RequestBodySize:long, ResponseBodySize:long, _BilledSize:real)[];\nlet LiveEvents = union isfuzzy=true EmptyLogs, (\n    StorageBlobLogs\n    | where TimeGenerated between (WindowStart .. WindowEnd)\n    | project TimeGenerated, _ResourceId = tostring(split(tolower(tostring(_ResourceId)), "/blobservices/")[0]), _SubscriptionId = tolower(tostring(column_ifexists("_SubscriptionId", ""))), AccountName = tostring(AccountName), Category = tostring(Category), OperationName = tostring(OperationName), ObjectKey = tostring(ObjectKey), Uri = tostring(Uri), StatusCode = tostring(StatusCode), StatusText = tostring(StatusText), AccessTier = tostring(column_ifexists("AccessTier", "")), DestinationAccessTier = tostring(column_ifexists("DestinationAccessTier", "")), ContentLengthHeader = tolong(column_ifexists("ContentLengthHeader", long(0))), RequestBodySize = tolong(RequestBodySize), ResponseBodySize = tolong(ResponseBodySize), _BilledSize = todouble(column_ifexists("_BilledSize", real(1200.0)))\n);\nlet RawEvents = LiveEvents\n| extend SubscriptionId = iff(isnotempty(_SubscriptionId), _SubscriptionId, tostring(split(_ResourceId, "/")[2])), ResourceGroup = tostring(split(_ResourceId, "/")[4]), AccountName = iff(isnotempty(AccountName), AccountName, tostring(split(_ResourceId, "/")[8])), DestinationAccessTier = tostring(column_ifexists("DestinationAccessTier", ""))\n| where (FilterAllSubs or SubscriptionId in (SubFilter) or strcat("/subscriptions/", SubscriptionId) in (SubFilter)) and (FilterAllAccts or _ResourceId in (AcctFilter) or tolower(AccountName) in (AcctFilter));\nlet AccountSpan = RawEvents | summarize E = min(TimeGenerated), L = max(TimeGenerated) by _ResourceId | extend RawSpanDays = todouble(datetime_diff(\'second\', L, E)) / 86400.0 | extend ObservationDays = max_of(NormalizationFloorDays, RawSpanDays);\nlet ParsedAll = RawEvents\n| extend HasSasToken = (Uri has "sig="), CleanKey = trim(@\'["\\s]+\', ObjectKey), ParsedUri = parse_url(Uri)\n| extend ResTypeParam = tolower(tostring(ParsedUri.["Query Parameters"].restype)), FlushPositionBytes = tolong(ParsedUri.["Query Parameters"].position), RawNoSlash = trim_start("/", CleanKey)\n| extend RelPath = iff(isnotempty(RawNoSlash) and isnotempty(AccountName) and tolower(RawNoSlash) startswith strcat(tolower(AccountName), "/"), substring(RawNoSlash, strlen(AccountName) + 1), iff(tolower(RawNoSlash) == tolower(AccountName), "", iff(isnotempty(RawNoSlash), RawNoSlash, trim_start("/", tostring(ParsedUri.Path)))))\n| extend SlashIdx = indexof(RelPath, "/")\n| extend RawContainer = iff(SlashIdx < 0, RelPath, substring(RelPath, 0, SlashIdx)), RawBlob = iff(SlashIdx < 0, "", substring(RelPath, SlashIdx + 1))\n| extend IsAccountOp = isempty(RawContainer) or OperationName in ("ListContainers","ListFilesystems","GetAccountInformation","GetBlobServiceProperties","SetBlobServiceProperties","GetBlobServiceStats","GetUserDelegationKey")\n| extend ContainerName = iff(IsAccountOp, "", url_decode(RawContainer))\n| where FilterAllConts or IsAccountOp or ContainerName in (ContFilter)\n| extend IsContainerOp = IsAccountOp or isempty(RawBlob) or ResTypeParam in ("container", "filesystem") or OperationName in ("ListBlobs","CreateContainer","DeleteContainer","RestoreContainer","FindBlobsByTags","ListFilesystemDir","ListFilesystemFile","GetContainerProperties","GetContainerMetadata","GetContainerACL","SetContainerMetadata","SetContainerACL","GetContainerServiceMetadata","SetContainerServiceMetadata","CreateFilesystem","DeleteFilesystem","GetFilesystemProperties","SetFilesystemProperties")\n| extend BlobPath = iff(IsContainerOp, "", url_decode(RawBlob))\n| where isempty(BlobSearch) or IsContainerOp or BlobPath contains BlobSearch\n| extend BillingCategory = case(\n    OperationName in ("GetBlob","QueryBlobContents","ReadFile","GetFileProperties","GetPathStatus","GetPathAccessControl"), "Read",\n    OperationName in ("PutBlob","PutBlobFromURL","PutBlock","PutBlockFromURL","PutBlockList","AppendBlock","AppendBlockThroughCopy","SealBlob","PutPage","CopyBlob","CopyBlobFromURL","UndeleteBlob","CreateFilesystem","SetFilesystemProperties","CreatePathFile","CreatePathDir","AppendFile","FlushFile","SetFileProperties","SetPathAccessControl","SetPathAccessControlRecursive","RenamePathFile","RenamePathDir"), "Write",\n    OperationName in ("ListBlobs","ListContainers","CreateContainer","RestoreContainer","FindBlobsByTags","ListFilesystems","ListFilesystemDir","ListFilesystemFile"), "List",\n    OperationName in ("GetBlobProperties","GetBlobMetadata","GetBlobTags","GetBlockList","SetBlobProperties","SetBlobMetadata","SetBlobTags","SetBlobExpiry","SnapshotBlob","AcquireBlobLease","RenewBlobLease","ReleaseBlobLease","BreakBlobLease","ChangeBlobLease","LeaseFile","AbortCopyBlob","IncrementalCopyBlob","GetAccountInformation","GetBlobServiceProperties","SetBlobServiceProperties","GetBlobServiceStats","GetUserDelegationKey","BlobPreflightRequest","GetContainerProperties","GetContainerMetadata","GetContainerACL","SetContainerMetadata","SetContainerACL","GetFilesystemProperties","AcquireContainerLease","RenewContainerLease","ReleaseContainerLease","BreakContainerLease","ChangeContainerLease","GetContainerServiceMetadata","SetContainerServiceMetadata"), "Other",\n    OperationName == "SetBlobTier", "TierChange",\n    OperationName in ("DeleteBlob","DeleteContainer","DeleteFile","DeleteDirectory","DeleteFilesystem"), "Free",\n    "Unclassified")\n| extend CountsRetrievalBytes = OperationName in ("GetBlob","QueryBlobContents","ReadFile")\n| extend IsSuccess = StatusCode in ("200", "201", "202", "204", "206", "304") or StatusText in~ ("Success", "PartialContent")\n| extend IsBillableOp = BillingCategory != "Free" and (IsSuccess or (IncludeFailedOperations and StatusCode startswith "4" and not(StatusCode in ("401", "403"))));\nlet BlobScoped = ParsedAll\n| where isnotempty(BlobPath) and not(ContainerName in ("$logs", "$blobchangefeed"))\n| extend BlobId = strcat(_ResourceId, "|", ContainerName, "|", BlobPath), UploadBytes = iff(ContentLengthHeader > 0, ContentLengthHeader, coalesce(RequestBodySize, long(0))), ExplicitBlobTier = iff(IsSuccess and OperationName in ("SetBlobTier","PutBlob","PutBlockList","CopyBlob","CopyBlobFromURL","FlushFile") and isnotempty(AccessTier), AccessTier, DestinationAccessTier)\n| extend PutBlobTs = iff(StatusCode == "201" and OperationName == "PutBlob" and UploadBytes > 0, TimeGenerated, datetime(1970-01-01)), PutBlobVal = iff(StatusCode == "201" and OperationName == "PutBlob" and UploadBytes > 0, UploadBytes, long(null)), FullReadTs = iff(StatusCode == "200" and StatusText !~ "PartialContent" and OperationName in ("GetBlob", "ReadFile") and ResponseBodySize > 0, TimeGenerated, datetime(1970-01-01)), FullReadVal = iff(StatusCode == "200" and StatusText !~ "PartialContent" and OperationName in ("GetBlob", "ReadFile") and ResponseBodySize > 0, ResponseBodySize, long(null)), FlushPosTs = iff(StatusCode in ("200", "201") and OperationName == "FlushFile" and FlushPositionBytes > 0, TimeGenerated, datetime(1970-01-01)), FlushPosVal = iff(StatusCode in ("200", "201") and OperationName == "FlushFile" and FlushPositionBytes > 0, FlushPositionBytes, long(null)), LogTierTs = iff(IsSuccess and isnotempty(AccessTier), TimeGenerated, datetime(1970-01-01)), LogTierVal = iff(IsSuccess and isnotempty(AccessTier), AccessTier, ""), DestTierTs = iff(IsSuccess and isnotempty(ExplicitBlobTier), TimeGenerated, datetime(1970-01-01)), DestTierVal = iff(IsSuccess and isnotempty(ExplicitBlobTier), ExplicitBlobTier, "");\nlet BlobAgg = BlobScoped\n| summarize SuccessfulOpCount = countif(IsSuccess), LastObservedRead = maxif(TimeGenerated, IsSuccess and BillingCategory == "Read"), LastObservedWrite = maxif(TimeGenerated, IsSuccess and BillingCategory == "Write"), ReadOps = countif(IsBillableOp and BillingCategory == "Read"), WriteOps = countif(IsBillableOp and BillingCategory == "Write"), OtherOps = countif(IsBillableOp and BillingCategory in ("Other", "TierChange", "Unclassified")), UnclassifiedOps = countif(BillingCategory == "Unclassified"), ReadBytes = sumif(coalesce(ResponseBodySize, long(0)), IsSuccess and CountsRetrievalBytes), LastDeleteTime = maxif(TimeGenerated, IsSuccess and OperationName in ("DeleteBlob", "DeleteFile")), LastMutatingWriteTime = maxif(TimeGenerated, IsSuccess and OperationName in ("PutBlob","PutBlobFromURL","PutBlockList","AppendBlock","AppendBlockThroughCopy","PutPage","CopyBlob","CopyBlobFromURL","FlushFile","RenamePathFile")), LastTierEntryOrWriteTime = maxif(TimeGenerated, IsSuccess and OperationName in ("PutBlob","PutBlobFromURL","PutBlockList","CopyBlob","CopyBlobFromURL","FlushFile","SetBlobTier")), LastPutBlobTime = maxif(TimeGenerated, StatusCode == "201" and OperationName == "PutBlob" and UploadBytes > 0), arg_max(PutBlobTs, PutBlobVal), LastFullReadTime = maxif(TimeGenerated, StatusCode == "200" and StatusText !~ "PartialContent" and OperationName in ("GetBlob", "ReadFile") and ResponseBodySize > 0), arg_max(FullReadTs, FullReadVal), LastFlushPosTime = maxif(TimeGenerated, StatusCode in ("200", "201") and OperationName == "FlushFile" and FlushPositionBytes > 0), arg_max(FlushPosTs, FlushPosVal), LastBlockCommitTime = maxif(TimeGenerated, StatusCode in ("200", "201") and OperationName in ("PutBlockList", "FlushFile")), BlockCommitCount = countif(StatusCode in ("200", "201") and OperationName in ("PutBlockList", "FlushFile")), HasPutBlockFromUrl = countif(IsSuccess and OperationName == "PutBlockFromURL") > 0, HasAppendOrPage = countif(IsSuccess and OperationName in ("AppendBlock","AppendBlockThroughCopy","SealBlob","PutPage")) > 0, LastSetBlobTierTime = maxif(TimeGenerated, IsSuccess and OperationName == "SetBlobTier"), arg_max(LogTierTs, LogTierVal), arg_max(DestTierTs, DestTierVal) by BlobId, _ResourceId, SubscriptionId, ResourceGroup, AccountName, ContainerName, BlobPath;\nlet BlockSums = BlobScoped | where StatusCode in ("200", "201", "202") and OperationName in ("PutBlock", "AppendFile") | join kind=inner (BlobAgg | where isnotnull(LastBlockCommitTime) | project BlobId, LastBlockCommitTime) on BlobId | where TimeGenerated <= LastBlockCommitTime | summarize BlockSessionBytes = sum(UploadBytes) by BlobId;\nlet ScoredBlobs = BlobAgg\n| where SuccessfulOpCount > 0\n| join kind=leftouter BlockSums on BlobId | join kind=leftouter AccountSpan on _ResourceId | join kind=leftouter AccountMeta on _ResourceId\n| where not(isnotnull(LastDeleteTime) and (isnull(LastMutatingWriteTime) or LastDeleteTime > LastMutatingWriteTime))\n| extend EffectiveRedundancy = case(ArgSku has "ZRS", "ZRS", ArgSku has "GRS", "GRS", ArgSku has "LRS", "LRS", DefaultRedundancy), IsUnsupportedConfig = (ArgSku startswith "Premium" or LogTierVal =~ "Premium" or ArgKind =~ "Storage" or HasAppendOrPage)\n| extend ValidPutBlob = isnotnull(LastPutBlobTime) and (isnull(LastMutatingWriteTime) or LastPutBlobTime >= LastMutatingWriteTime), ValidFullRead = isnotnull(LastFullReadTime) and (isnull(LastMutatingWriteTime) or LastFullReadTime >= LastMutatingWriteTime), ValidFlushPos = isnotnull(LastFlushPosTime) and (isnull(LastMutatingWriteTime) or LastFlushPosTime >= LastMutatingWriteTime), ValidBlockSession = isnotnull(LastBlockCommitTime) and coalesce(BlockSessionBytes, long(0)) > 0 and BlockCommitCount == 1 and not(HasPutBlockFromUrl) and (isnull(LastMutatingWriteTime) or LastBlockCommitTime >= LastMutatingWriteTime)\n| extend SizeBytes = case(ValidFullRead and ValidPutBlob and LastFullReadTime >= LastPutBlobTime, todouble(FullReadVal), ValidPutBlob, todouble(PutBlobVal), ValidFullRead, todouble(FullReadVal), ValidFlushPos, todouble(FlushPosVal), ValidBlockSession, todouble(BlockSessionBytes), IncludeAssumedEstimates, round(AssumedBlobSizeGB * exp2(30), 0), real(null))\n| extend SizeEstimationMethod = case(ValidFullRead and ValidPutBlob and LastFullReadTime >= LastPutBlobTime, "FullGetBlob200", ValidPutBlob, "FullPutBlob201", ValidFullRead, "FullGetBlob200", ValidFlushPos, "ADLSFlushPosition", ValidBlockSession, "BlockUploadSessionSum", IncludeAssumedEstimates, "UserAssumedSize", "Unknown")\n| extend SizeConf = case(SizeEstimationMethod in ("FullGetBlob200","FullPutBlob201","ADLSFlushPosition"), "High", SizeEstimationMethod == "BlockUploadSessionSum", "Medium", SizeEstimationMethod == "UserAssumedSize", "Low", "Insufficient Data")\n| extend HasUnresolvedSetBlobTier = isnotnull(LastSetBlobTierTime) and isempty(DestTierVal) and (isnull(LastMutatingWriteTime) or LastSetBlobTierTime > LastMutatingWriteTime)\n| extend ObservedTier = case(IsUnsupportedConfig, "Premium", DestTierVal in~ ("Hot","Cool","Cold","Archive"), strcat(toupper(substring(DestTierVal,0,1)), tolower(substring(DestTierVal,1))), HasUnresolvedSetBlobTier, "Unknown", LogTierVal in~ ("Hot","Cool","Cold","Archive"), strcat(toupper(substring(LogTierVal,0,1)), tolower(substring(LogTierVal,1))), ArgDefaultTier in~ ("Hot","Cool","Cold"), strcat(toupper(substring(ArgDefaultTier,0,1)), tolower(substring(ArgDefaultTier,1))), "Unknown")\n| extend TierConf = case(isnotempty(DestTierVal) or (not(HasUnresolvedSetBlobTier) and isnotempty(ArgDefaultTier) and LogTierVal =~ ArgDefaultTier), "High", not(HasUnresolvedSetBlobTier) and ObservedTier in ("Hot","Cool","Cold"), "Medium", "Insufficient Data")\n| where IncludeUnknownTier or ObservedTier != "Unknown"\n| join kind=leftouter PricingByRed on EffectiveRedundancy\n| extend SizeGB = SizeBytes / exp2(30), Factor = 30.4375 / coalesce(ObservationDays, RequestedDays)\n| extend pR = todouble(ReadOps)*Factor, pW = todouble(WriteOps)*Factor, pO = todouble(OtherOps)*Factor, pRetGB = (todouble(ReadBytes)/exp2(30))*Factor\n| extend HotCost = iff(isnull(SizeGB), real(null), (SizeGB*HotCap)+((pR/10000.0)*HotR)+((pW/10000.0)*HotW)+((pO/10000.0)*HotO)+(pRetGB*HotRet)), CoolCost = iff(isnull(SizeGB), real(null), (SizeGB*CoolCap)+((pR/10000.0)*CoolR)+((pW/10000.0)*CoolW)+((pO/10000.0)*CoolO)+(pRetGB*CoolRet)), ColdCost = iff(isnull(SizeGB), real(null), (SizeGB*ColdCap)+((pR/10000.0)*ColdR)+((pW/10000.0)*ColdW)+((pO/10000.0)*ColdO)+(pRetGB*ColdRet)), ArchElig = IncludeArchive and coalesce(ArchSupported, false) and not(IsUnsupportedConfig)\n| extend ArchCost = iff(not(ArchElig) or isnull(SizeGB), real(null), (SizeGB*ArchCap)+((pR/10000.0)*ArchR)+((pW/10000.0)*ArchW)+((pO/10000.0)*ArchO)+(pRetGB*ArchRet))\n| extend CurrentCost = case(ObservedTier=="Hot", HotCost, ObservedTier=="Cool", CoolCost, ObservedTier=="Cold", ColdCost, ObservedTier=="Archive", ArchCost, real(null)), SrcRank = case(ObservedTier=="Hot", 1, ObservedTier=="Cool", 2, ObservedTier=="Cold", 3, ObservedTier=="Archive", 4, 0)\n| extend SrcMinRet = case(ObservedTier=="Cool" and ArgKind !~ "BlobStorage", CoolMinDays, ObservedTier=="Cold" and ArgKind !~ "BlobStorage", ColdMinDays, ObservedTier=="Archive", ArchMinDays, 0.0), SrcCap = case(ObservedTier=="Cool", CoolCap, ObservedTier=="Cold", ColdCap, ObservedTier=="Archive", ArchCap, 0.0), SrcRead10k = case(ObservedTier=="Hot", HotR, ObservedTier=="Cool", CoolR, ObservedTier=="Cold", ColdR, ObservedTier=="Archive", ArchR, 0.0), SrcRetrGB = case(ObservedTier=="Cool", CoolRet, ObservedTier=="Cold", ColdRet, ObservedTier=="Archive", ArchRet, 0.0)\n| extend DaysInTier = iff(isnotnull(LastTierEntryOrWriteTime), todouble(datetime_diff(\'second\', WindowEnd, LastTierEntryOrWriteTime))/86400.0, real(null))\n| extend EarlyDelDays = case(SrcMinRet <= 0.0, 0.0, isnotnull(DaysInTier), max_of(0.0, SrcMinRet - DaysInTier), 0.0), HasUnprovenEarlyDel = SrcMinRet > 0.0 and isnull(DaysInTier) and coalesce(RawSpanDays, 0.0) < SrcMinRet\n| extend EarlyPenalty = iff(isnull(SizeGB), 0.0, (EarlyDelDays / 30.4375) * SrcCap * SizeGB)\n| extend tHot = iff(ObservedTier=="Hot" or SrcRank==0 or isnull(SizeGB), 0.0, (SrcRead10k/10000.0)+(SizeGB*SrcRetrGB)+EarlyPenalty), tCool = iff(ObservedTier=="Cool" or SrcRank==0 or isnull(SizeGB), 0.0, iff(2 > SrcRank, (CoolW/10000.0)+EarlyPenalty, (SrcRead10k/10000.0)+(SizeGB*SrcRetrGB)+EarlyPenalty)), tCold = iff(ObservedTier=="Cold" or SrcRank==0 or isnull(SizeGB), 0.0, iff(3 > SrcRank, (ColdW/10000.0)+EarlyPenalty, (SrcRead10k/10000.0)+(SizeGB*SrcRetrGB)+EarlyPenalty)), tArch = iff(not(ArchElig) or ObservedTier=="Archive" or SrcRank==0 or isnull(SizeGB), 0.0, (ArchW/10000.0)+EarlyPenalty)\n| extend nHot = iff(ObservedTier=="Hot" or isnull(CurrentCost), real(-1e9), ((CurrentCost-HotCost)*ProjectionMonths)-tHot), nCool = iff(ObservedTier=="Cool" or isnull(CurrentCost), real(-1e9), ((CurrentCost-CoolCost)*ProjectionMonths)-tCool), nCold = iff(ObservedTier=="Cold" or isnull(CurrentCost), real(-1e9), ((CurrentCost-ColdCost)*ProjectionMonths)-tCold), nArch = iff(not(ArchElig) or ObservedTier=="Archive" or isnull(CurrentCost), real(-1e9), ((CurrentCost-ArchCost)*ProjectionMonths)-tArch)\n| extend BestNet = max_of(nHot, nCool, nCold, nArch)\n| extend BestTier = case(BestNet <= 0.0, ObservedTier, BestNet == nHot, "Hot", BestNet == nCool, "Cool", BestNet == nCold, "Cold", BestNet == nArch, "Archive", ObservedTier), LowestScenarioTier = case(isnull(SizeGB), "Unknown", HotCost <= CoolCost and HotCost <= ColdCost, "Hot", CoolCost <= HotCost and CoolCost <= ColdCost, "Cool", "Cold")\n| extend RecommendationConfidence = case(IsUnsupportedConfig, "Low", isnull(SizeGB), "Insufficient Data", ObservedTier == "Unknown" or SizeEstimationMethod == "UserAssumedSize", "Low", SizeConf == "High" and TierConf == "High" and coalesce(RawSpanDays, 0.0) >= 14.0 and not(HasUnprovenEarlyDel) and UnclassifiedOps == 0, "High", SizeConf in ("High","Medium") and TierConf in ("High","Medium"), "Medium", "Low")\n| extend CandCost = case(BestTier=="Hot", HotCost, BestTier=="Cool", CoolCost, BestTier=="Cold", ColdCost, BestTier=="Archive", ArchCost, CurrentCost), CandTrans = case(BestTier=="Hot", tHot, BestTier=="Cool", tCool, BestTier=="Cold", tCold, BestTier=="Archive", tArch, 0.0)\n| extend mSav = iff(isnull(CurrentCost), 0.0, CurrentCost - CandCost), mPct = iff(isnull(CurrentCost) or CurrentCost <= 0.0, 0.0, ((CurrentCost - CandCost) / CurrentCost) * 100.0)\n| extend Eligible = not(IsUnsupportedConfig) and isnotnull(SizeGB) and ObservedTier in ("Hot","Cool","Cold","Archive") and SizeEstimationMethod != "UserAssumedSize" and BestTier != ObservedTier and mSav >= MinimumMonthlySavings and mPct >= MinimumSavingsPercent and BestNet > 0.0 and ConfidenceRank(RecommendationConfidence) >= MinConfRank\n| extend RecommendedTier = case(IsUnsupportedConfig, ObservedTier, isnull(SizeGB), "Insufficient Data", ObservedTier == "Unknown" or SizeEstimationMethod == "UserAssumedSize", strcat(LowestScenarioTier, " (Scenario)"), Eligible, BestTier, ObservedTier)\n| extend DstRank = case(RecommendedTier=="Hot", 1, RecommendedTier=="Cool", 2, RecommendedTier=="Cold", 3, RecommendedTier=="Archive", 4, SrcRank)\n| extend RecommendationCategory = case(IsUnsupportedConfig, "Unsupported", isnull(SizeGB), "Insufficient Data", ObservedTier == "Unknown" or SizeEstimationMethod == "UserAssumedSize", "Scenario Only", Eligible and DstRank > SrcRank, "Down-Tiering", Eligible and DstRank < SrcRank, "Up-Tiering", "Retain Current Tier")\n| extend RecommendedEstimatedCost = iff(Eligible, CandCost, CurrentCost), RecurringMonthlySavings = iff(Eligible, mSav, 0.0), OneTimeTransitionCost = iff(Eligible, CandTrans, 0.0), ProjectedNetSavings = iff(Eligible, BestNet, 0.0)\n| extend SavingsPercentage = iff(Eligible and CurrentCost > 0.0, (RecurringMonthlySavings / CurrentCost) * 100.0, 0.0), PaybackMonths = iff(Eligible and RecurringMonthlySavings > 0.0, round(OneTimeTransitionCost / RecurringMonthlySavings, 2), real(null))\n| extend RemediationCli = iff(Eligible, strcat("az storage blob set-tier --account-name ", AccountName, " --container-name \\"", ContainerName, "\\" --name \\"", BlobPath, "\\" --tier ", RecommendedTier, " --auth-mode login"), "No tier change recommended")\n| extend RecommendationReason = case(IsUnsupportedConfig, "Unsupported configuration: Premium block blob, GPv1, or Append/Page blob does not support online SetBlobTier.", isnull(SizeGB), "Insufficient data because complete blob size could not be established from observed transactions.", ObservedTier == "Unknown", strcat("Scenario only: current tier unconfirmed; ", LowestScenarioTier, " has lowest hypothetical operating cost."), SizeEstimationMethod == "UserAssumedSize", strcat("Scenario only using assumed size; ", LowestScenarioTier, " is lowest cost."), RecommendationCategory == "Down-Tiering", strcat("Move from ", ObservedTier, " to ", RecommendedTier, " because observed retrieval activity (", tostring(round(pRetGB, 3)), " GiB/mo) is low and capacity savings exceed additional transaction and retrieval costs."), RecommendationCategory == "Up-Tiering", strcat("Move from ", ObservedTier, " to ", RecommendedTier, " because historical retrieval volume (", tostring(round(pRetGB, 2)), " GiB/mo) produces higher operating costs in ", ObservedTier, " than in ", RecommendedTier, "."), BestTier != ObservedTier and BestNet <= 0.0 and mSav > 0.0, strcat("Retain ", ObservedTier, " because one-time transition/early-deletion charges ($", tostring(round(CandTrans, 2)), ") exceed ", tostring(ProjectionMonths), "-month gross savings."), strcat("Retain ", ObservedTier, " because alternative tiers do not provide sufficient projected net savings."))\n| where (CurrentTierParam == "All" or ObservedTier == CurrentTierParam) and (RecTierParam == "All" or RecommendedTier startswith RecTierParam);\nScoredBlobs\n| summarize\n    Blobs = count(),\n    ObservedCapacityGiB = round(sum(coalesce(SizeGB, 0.0)), 4),\n    CurrentMonthlyCost = round(sum(coalesce(CurrentCost, 0.0)), 4),\n    OptimizedMonthlyCost = round(sum(coalesce(RecommendedEstimatedCost, 0.0)), 4),\n    MonthlySavings = round(sum(RecurringMonthlySavings), 4)\n    by CurrentTier = ObservedTier\n| order by CurrentMonthlyCost desc'
        size: 0
        title: 'Observed vs. Optimized Distribution by Current Tier'
        timeContextFromParameter: 'ObservationPeriod'
        queryType: 0
        resourceType: 'microsoft.operationalinsights/workspaces'
        crossComponentResources: [
          '{Workspace}'
        ]
        visualization: 'table'
        showExportToExcel: true
        noDataMessage: 'No observed blobs matched the selected filters during this period.'
        gridSettings: {
          formatters: [
            {
              columnMatch: '^(RecurringMonthlySavings|MonthlySavings|ProjectedNetSavings|ProjectedAnnualNetSavings|MonthlyDelta)$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'colors'
                thresholdsGrid: [
                  {
                    operator: '>'
                    thresholdValue: '0'
                    representation: 'green'
                  }
                  {
                    operator: '<'
                    thresholdValue: '0'
                    representation: 'redBright'
                  }
                  {
                    operator: 'Default'
                    representation: 'gray'
                  }
                ]
              }
              numberFormat: {
                unit: 0
                options: {
                  style: 'currency'
                  currency: 'USD'
                  minimumFractionDigits: 2
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^(CurrentMonthlyRetrievalCharges|OneTimeTransitionCost|TransitionCost)$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'colors'
                thresholdsGrid: [
                  {
                    operator: '>'
                    thresholdValue: '5'
                    representation: 'redBright'
                  }
                  {
                    operator: '>'
                    thresholdValue: '0.01'
                    representation: 'orange'
                  }
                  {
                    operator: 'Default'
                    representation: 'blue'
                  }
                ]
              }
              numberFormat: {
                unit: 0
                options: {
                  style: 'currency'
                  currency: 'USD'
                  minimumFractionDigits: 2
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^(CurrentMonthlyCost|OptimizedMonthlyCost|RecommendedMonthlyCost|CurrentEstimatedCost|RecommendedEstimatedCost|EstimatedHotCost|EstimatedCoolCost|EstimatedColdCost|WarmerMonthlyCost|ColderMonthlyCost)$'
              formatter: 0
              numberFormat: {
                unit: 0
                options: {
                  style: 'currency'
                  currency: 'USD'
                  minimumFractionDigits: 2
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^(CapacityPerGiBMonth|RetrievalPerGiB|ReadPer10k|WritePer10k|ListPer10k|OtherPer10k)$'
              formatter: 0
              numberFormat: {
                unit: 0
                options: {
                  style: 'currency'
                  currency: 'USD'
                  minimumFractionDigits: 4
                  maximumFractionDigits: 5
                }
              }
            }
            {
              columnMatch: '^(ObservedCapacityGiB|EstimatedCapacityGiB|EstimatedSizeGiB|MonthlyReadGiB|MonthlyRetrievedGiB|BreakEvenRetrievalGiB|SimulatedRetrievalGiB|RetrievedGiB)$'
              formatter: 0
              numberFormat: {
                unit: 0
                options: {
                  style: 'decimal'
                  useGrouping: true
                  minimumFractionDigits: 2
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^(SavingsPercentage|CoveragePct)$'
              formatter: 0
              numberFormat: {
                unit: 1
                options: {
                  style: 'decimal'
                  minimumFractionDigits: 1
                  maximumFractionDigits: 1
                }
              }
            }
            {
              columnMatch: '^(PaybackMonths|DaysSinceLastRead|ObservedSpanDays|RequestedDays)$'
              formatter: 0
              numberFormat: {
                unit: 0
                options: {
                  style: 'decimal'
                  useGrouping: true
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^(Blobs|ObservedBlobs|DownTier|UpTier|HighConf|ExcludedOrUnknown|ReadOps|WriteOps|ListOps|MonthlyReadOps|MonthlyWriteOps|MatchingBlobs|RowLimit|MinRetentionDays|TotalTransactions|UnknownSizeBlobs|UnknownTierBlobs|UnclassifiedTransactions|UnsupportedBlobs|SasTokensScrubbed|Transactions|Successful|Billable)$'
              formatter: 0
              numberFormat: {
                unit: 0
                options: {
                  style: 'decimal'
                  useGrouping: true
                  maximumFractionDigits: 0
                }
              }
            }
            {
              columnMatch: '^(CurrentTier|ObservedCurrentTier|RecommendedTier|Tier|EconomicalWinner|DefaultTier)$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'colors'
                thresholdsGrid: [
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Hot'
                    representation: 'orange'
                  }
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Cool'
                    representation: 'lightBlue'
                  }
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Cold'
                    representation: 'blue'
                  }
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Archive'
                    representation: 'purple'
                  }
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Premium'
                    representation: 'magenta'
                  }
                  {
                    operator: 'Default'
                    representation: 'gray'
                  }
                ]
              }
            }
            {
              columnMatch: '^(RecommendationConfidence|Confidence|CoverageConfidence)$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'icons'
                thresholdsGrid: [
                  {
                    operator: '=='
                    thresholdValue: 'High'
                    representation: 'success'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Medium'
                    representation: 'warning'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Low'
                    representation: 'orange'
                  }
                  {
                    operator: 'Default'
                    representation: 'unknown'
                  }
                ]
              }
            }
            {
              columnMatch: '^RecommendationCategory$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'colors'
                thresholdsGrid: [
                  {
                    operator: '=='
                    thresholdValue: 'Down-Tiering'
                    representation: 'green'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Up-Tiering'
                    representation: 'green'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Retain Current Tier'
                    representation: 'blue'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Scenario Only'
                    representation: 'orange'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Unsupported'
                    representation: 'redBright'
                  }
                  {
                    operator: 'Default'
                    representation: 'gray'
                  }
                ]
              }
            }
            {
              columnMatch: '^Supported$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'icons'
                thresholdsGrid: [
                  {
                    operator: '=='
                    thresholdValue: 'Supported'
                    representation: 'success'
                  }
                  {
                    operator: 'Default'
                    representation: 'disabled'
                  }
                ]
              }
            }
            {
              columnMatch: '^CompletenessStatus$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'icons'
                thresholdsGrid: [
                  {
                    operator: 'startsWith'
                    thresholdValue: 'COMPLETE'
                    representation: 'success'
                  }
                  {
                    operator: 'Default'
                    representation: 'warning'
                  }
                ]
              }
            }
            {
              columnMatch: '^(LastObservedRead|LastObservedWrite|EarliestLogUtc|LatestLogUtc)$'
              formatter: 6
              dateFormat: {
                showUtcTime: true
                formatName: 'shortDateTimePattern'
              }
            }
            {
              columnMatch: '^StorageAccountResourceId$'
              formatter: 13
              formatOptions: {
                linkColumn: 'AccountPortalUrl'
                linkTarget: 'Url'
                showIcon: true
              }
            }
            {
              columnMatch: '^(AccountPortalUrl|ContainerPortalUrl|RgPortalUrl|SubPortalUrl)$'
              formatter: 5
            }
          ]
          labelSettings: [
            {
              columnId: 'StorageAccountResourceId'
              label: 'Storage Account'
            }
            {
              columnId: 'Container'
              label: 'Container'
            }
            {
              columnId: 'BlobPath'
              label: 'Blob Path'
            }
            {
              columnId: 'AccountSku'
              label: 'Account SKU'
            }
            {
              columnId: 'DefaultTier'
              label: 'Default Tier'
            }
            {
              columnId: 'UsedCapacityBytes'
              label: 'Used Capacity (Avg)'
            }
            {
              columnId: 'TotalTransactions'
              label: 'Total Transactions'
            }
            {
              columnId: 'CurrentTier'
              label: 'Current Tier'
            }
            {
              columnId: 'ObservedCurrentTier'
              label: 'Current Tier'
            }
            {
              columnId: 'RecommendedTier'
              label: 'Recommended Tier'
            }
            {
              columnId: 'RecommendationCategory'
              label: 'Action Category'
            }
            {
              columnId: 'Blobs'
              label: 'Active Blobs'
            }
            {
              columnId: 'ObservedBlobs'
              label: 'Active Blobs'
            }
            {
              columnId: 'ObservedCapacityGiB'
              label: 'Capacity (GiB)'
            }
            {
              columnId: 'EstimatedCapacityGiB'
              label: 'Capacity (GiB)'
            }
            {
              columnId: 'EstimatedSizeGiB'
              label: 'Size (GiB)'
            }
            {
              columnId: 'SizeEstimationMethod'
              label: 'Size Method'
            }
            {
              columnId: 'MonthlyReadGiB'
              label: 'Monthly Read (GiB)'
            }
            {
              columnId: 'MonthlyRetrievedGiB'
              label: 'Monthly Read (GiB)'
            }
            {
              columnId: 'MonthlyReadOps'
              label: 'Monthly Read Ops'
            }
            {
              columnId: 'MonthlyWriteOps'
              label: 'Monthly Write Ops'
            }
            {
              columnId: 'ReadOps'
              label: 'Read Ops'
            }
            {
              columnId: 'WriteOps'
              label: 'Write Ops'
            }
            {
              columnId: 'ListOps'
              label: 'List Ops'
            }
            {
              columnId: 'CurrentMonthlyCost'
              label: 'Current ($/mo)'
            }
            {
              columnId: 'CurrentEstimatedCost'
              label: 'Current ($/mo)'
            }
            {
              columnId: 'OptimizedMonthlyCost'
              label: 'Optimized ($/mo)'
            }
            {
              columnId: 'RecommendedMonthlyCost'
              label: 'Recommended ($/mo)'
            }
            {
              columnId: 'RecommendedEstimatedCost'
              label: 'Recommended ($/mo)'
            }
            {
              columnId: 'MonthlySavings'
              label: 'Savings ($/mo)'
            }
            {
              columnId: 'RecurringMonthlySavings'
              label: 'Savings ($/mo)'
            }
            {
              columnId: 'MonthlyDelta'
              label: 'Monthly Savings ($/mo)'
            }
            {
              columnId: 'SavingsPercentage'
              label: 'Savings (%)'
            }
            {
              columnId: 'TransitionCost'
              label: 'Transition ($)'
            }
            {
              columnId: 'OneTimeTransitionCost'
              label: 'Transition ($)'
            }
            {
              columnId: 'CurrentMonthlyRetrievalCharges'
              label: 'Retrieval Bleed ($/mo)'
            }
            {
              columnId: 'ProjectedNetSavings'
              label: 'Net Savings ($)'
            }
            {
              columnId: 'ProjectedAnnualNetSavings'
              label: 'Net Savings ($)'
            }
            {
              columnId: 'PaybackMonths'
              label: 'Payback (Mo)'
            }
            {
              columnId: 'Confidence'
              label: 'Confidence'
            }
            {
              columnId: 'RecommendationConfidence'
              label: 'Confidence'
            }
            {
              columnId: 'CoverageConfidence'
              label: 'Coverage Confidence'
            }
            {
              columnId: 'RecommendedTierMix'
              label: 'Recommended Tier Mix'
            }
            {
              columnId: 'EstimatedHotCost'
              label: 'Hot ($/mo)'
            }
            {
              columnId: 'EstimatedCoolCost'
              label: 'Cool ($/mo)'
            }
            {
              columnId: 'EstimatedColdCost'
              label: 'Cold ($/mo)'
            }
            {
              columnId: 'LastObservedRead'
              label: 'Last Read (UTC)'
            }
            {
              columnId: 'LastObservedWrite'
              label: 'Last Write (UTC)'
            }
            {
              columnId: 'DaysSinceLastRead'
              label: 'Days Since Read'
            }
            {
              columnId: 'DownTier'
              label: 'Down-Tier Blobs'
            }
            {
              columnId: 'UpTier'
              label: 'Up-Tier Blobs'
            }
            {
              columnId: 'HighConf'
              label: 'High Confidence'
            }
            {
              columnId: 'ExcludedOrUnknown'
              label: 'Excluded / Unknown'
            }
            {
              columnId: 'ResourceGroup'
              label: 'Resource Group'
            }
            {
              columnId: 'Subscription'
              label: 'Subscription'
            }
            {
              columnId: 'RecommendationReason'
              label: 'Recommendation Rationale'
            }
            {
              columnId: 'RemediationCli'
              label: 'CLI Remediation Preview (Read-Only)'
            }
            {
              columnId: 'LifecyclePolicySnippet'
              label: 'Lifecycle Rule JSON (Read-Only Preview)'
            }
            {
              columnId: 'Component'
              label: 'Cost Component'
            }
            {
              columnId: 'MatchingBlobs'
              label: 'Matching Blobs'
            }
            {
              columnId: 'RowLimit'
              label: 'Row Limit'
            }
            {
              columnId: 'CompletenessStatus'
              label: 'Completeness Status'
            }
            {
              columnId: 'InactivityBucket'
              label: 'Read Inactivity Bucket'
            }
            {
              columnId: 'Comparison'
              label: 'Tier Comparison'
            }
            {
              columnId: 'BreakEvenRetrievalGiB'
              label: 'Break-Even Retrieval (GiB/mo)'
            }
            {
              columnId: 'SimulatedRetrievalGiB'
              label: 'Simulated Retrieval (GiB/mo)'
            }
            {
              columnId: 'WarmerMonthlyCost'
              label: 'Warmer Tier ($/mo)'
            }
            {
              columnId: 'ColderMonthlyCost'
              label: 'Colder Tier ($/mo)'
            }
            {
              columnId: 'EconomicalWinner'
              label: 'Recommended Tier'
            }
            {
              columnId: 'Tier'
              label: 'Access Tier'
            }
            {
              columnId: 'Supported'
              label: 'Availability'
            }
            {
              columnId: 'CapacityPerGiBMonth'
              label: 'Capacity ($/GiB-mo)'
            }
            {
              columnId: 'RetrievalPerGiB'
              label: 'Retrieval ($/GiB)'
            }
            {
              columnId: 'ReadPer10k'
              label: 'Read ($/10k)'
            }
            {
              columnId: 'WritePer10k'
              label: 'Write ($/10k)'
            }
            {
              columnId: 'ListPer10k'
              label: 'List ($/10k)'
            }
            {
              columnId: 'OtherPer10k'
              label: 'Other ($/10k)'
            }
            {
              columnId: 'MinRetentionDays'
              label: 'Min Retention (Days)'
            }
            {
              columnId: 'Region'
              label: 'Region'
            }
            {
              columnId: 'Redundancy'
              label: 'Redundancy'
            }
            {
              columnId: 'Currency'
              label: 'Currency'
            }
            {
              columnId: 'Unit'
              label: 'Billing Unit'
            }
            {
              columnId: 'EffectiveDate'
              label: 'Effective Date'
            }
            {
              columnId: 'PricingSource'
              label: 'Pricing Source'
            }
            {
              columnId: 'CoveragePct'
              label: 'Coverage (%)'
            }
            {
              columnId: 'ObservedSpanDays'
              label: 'Observed Span (Days)'
            }
            {
              columnId: 'RequestedDays'
              label: 'Window (Days)'
            }
            {
              columnId: 'UnknownSizeBlobs'
              label: 'Unknown Size'
            }
            {
              columnId: 'UnknownTierBlobs'
              label: 'Unknown Tier'
            }
            {
              columnId: 'UnclassifiedTransactions'
              label: 'Unclassified Ops'
            }
            {
              columnId: 'UnsupportedBlobs'
              label: 'Unsupported Blobs'
            }
            {
              columnId: 'SasTokensScrubbed'
              label: 'SAS URIs Scrubbed'
            }
            {
              columnId: 'EarliestLogUtc'
              label: 'Earliest Log (UTC)'
            }
            {
              columnId: 'LatestLogUtc'
              label: 'Latest Log (UTC)'
            }
            {
              columnId: 'OperationName'
              label: 'Operation Name'
            }
            {
              columnId: 'Category'
              label: 'Log Category'
            }
            {
              columnId: 'BillingCategory'
              label: 'Billing Category'
            }
            {
              columnId: 'Transactions'
              label: 'Total Ops'
            }
            {
              columnId: 'Successful'
              label: 'Successful Ops'
            }
            {
              columnId: 'Billable'
              label: 'Billable Ops'
            }
            {
              columnId: 'RetrievedGiB'
              label: 'Retrieved (GiB)'
            }
            {
              columnId: 'ColumnName'
              label: 'Column Name'
            }
            {
              columnId: 'ColumnType'
              label: 'Column Type'
            }
            {
              columnId: 'DataType'
              label: 'Data Type'
            }
          ]
          filter: true
        }
        exportToExcelOptions: 'visible'
      }
      name: 'sec2-tier-dist-table'
      customWidth: '58'
      conditionalVisibility: {
        parameterName: 'ActiveTab'
        comparison: 'isEqualTo'
        value: 'Overview'
      }
    }
    {
      'type': 3
      content: {
        version: 'KqlItem/1.0'
        query: 'let WindowStart = {ObservationPeriod:start};\nlet WindowEnd = {ObservationPeriod:end};\nlet RequestedDays = max_of(0.0417, todouble(datetime_diff(\'second\', WindowEnd, WindowStart)) / 86400.0);\nlet NormalizationFloorDays = coalesce(todouble(\'{NormalizationFloorDays:escape}\'), 1.0);\nlet RawSub = \'{Subscription:escape}\';\nlet SubFilter = split(RawSub, \',\');\nlet FilterAllSubs = isempty(RawSub) or RawSub == \'*\' or RawSub == \'value::all\' or set_has_element(SubFilter, \'*\') or set_has_element(SubFilter, \'value::all\');\nlet RawAcct = tolower(\'{StorageAccount:escape}\');\nlet AcctFilter = split(RawAcct, \',\');\nlet FilterAllAccts = isempty(RawAcct) or RawAcct == \'*\' or RawAcct == \'value::all\' or set_has_element(AcctFilter, \'*\') or set_has_element(AcctFilter, \'value::all\');\nlet RawCont = \'{Container:escape}\';\nlet ContFilter = split(RawCont, \',\');\nlet FilterAllConts = isempty(RawCont) or RawCont == \'*\' or RawCont == \'value::all\' or set_has_element(ContFilter, \'*\') or set_has_element(ContFilter, \'value::all\');\nlet RawBlobSearch = trim(@\'["\\s]+\', \'{BlobFilter:escape}\');\nlet BlobSearch = iff(RawBlobSearch == \'<unset>\', \'\', RawBlobSearch);\nlet CurrentTierParam = iff(isempty(\'{CurrentTier:escape}\'), \'All\', \'{CurrentTier:escape}\');\nlet RecTierParam = iff(isempty(\'{RecommendedTier:escape}\'), \'All\', \'{RecommendedTier:escape}\');\nlet DefaultRedundancy = iff(isempty(\'{Redundancy:escape}\'), \'LRS\', \'{Redundancy:escape}\');\nlet ProjectionMonths = max_of(1.0, coalesce(todouble(\'{ProjectionMonths:escape}\'), 12.0));\nlet MinimumMonthlySavings = max_of(0.0, coalesce(todouble(\'{MinimumMonthlySavings:escape}\'), 1.0));\nlet MinimumSavingsPercent = max_of(0.0, coalesce(todouble(\'{MinimumSavingsPercent:escape}\'), 10.0));\nlet MinimumConfidence = iff(isempty(\'{MinimumConfidence:escape}\'), \'Medium\', \'{MinimumConfidence:escape}\');\nlet MaximumResults = max_of(1, coalesce(toint(\'{MaximumResults:escape}\'), 1000));\nlet IncludeArchive = (\'{IncludeArchive:escape}\' == \'true\');\nlet IncludeUnknownTier = (\'{IncludeUnknownTier:escape}\' != \'false\');\nlet IncludeFailedOperations = (\'{IncludeFailedOperations:escape}\' != \'false\');\nlet IncludeAssumedEstimates = (\'{IncludeAssumedEstimates:escape}\' == \'true\');\nlet AssumedBlobSizeGB = max_of(0.001, coalesce(todouble(\'{AssumedBlobSizeGB:escape}\'), 1.0));\nlet CapParts = split(\'{CustomCapRates:escape}\', \',\');\nlet RetParts = split(\'{CustomRetrRates:escape}\', \',\');\nlet OvHotCap  = todouble(tostring(CapParts[0]));\nlet OvCoolCap = todouble(tostring(CapParts[1]));\nlet OvColdCap = todouble(tostring(CapParts[2]));\nlet OvCoolRet = todouble(tostring(RetParts[0]));\nlet OvColdRet = todouble(tostring(RetParts[1]));\nlet ConfidenceRank = (c: string) { case(c == "High", 3, c == "Medium", 2, c == "Low", 1, 0) };\nlet MinConfRank = ConfidenceRank(MinimumConfidence);\nlet AccountMeta = print s = \'{AccountMetadataCompact:escape}\'\n    | mv-expand Entry = split(s, \';\') to typeof(string)\n    | where isnotempty(Entry) and Entry contains \'~\'\n    | extend p = split(Entry, \'~\')\n    | project _ResourceId = tolower(tostring(p[0])), ArgDefaultTier = tostring(p[1]), ArgSku = tostring(p[2]), ArgKind = tostring(p[3]), ArgIsHns = tobool(p[4]), ArgTenantId = tostring(p[5]);\nlet MakePortalResUrl = (tid: string, resPath: string, suffix: string) { strcat(iff(isnotempty(tid), strcat("https://portal.azure.com/#@", tid, "/resource"), "https://portal.azure.com/#resource"), resPath, suffix) };\nlet MakeContainerUrl = (tid: string, acctId: string, contName: string) { strcat(iff(isnotempty(tid), strcat("https://portal.azure.com/#@", tid, "/view"), "https://portal.azure.com/#view"), "/Microsoft_Azure_Storage/ContainerMenuBlade/~/overview/storageAccountId/", replace_string(acctId, "/", "%2F"), "/path/", contName) };\nlet PricingByRed = datatable(EffectiveRedundancy:string, HotCap:real, HotW:real, HotR:real, HotO:real, HotRet:real, ListPer10k:real, CoolCap:real, CoolW:real, CoolR:real, CoolO:real, CoolRet:real, CoolMinDays:real, ColdCap:real, ColdW:real, ColdR:real, ColdO:real, ColdRet:real, ColdMinDays:real, ArchCap:real, ArchW:real, ArchR:real, ArchO:real, ArchRet:real, ArchMinDays:real, ArchSupported:bool)\n[\n    "LRS", 0.0208,0.055, 0.0044,0.0044,0.0,0.055,  0.0152,0.10, 0.01,  0.0044,0.01,30.0, 0.0036,0.18, 0.10, 0.0044,0.03,90.0, 0.00099,0.11,5.50,0.0044,0.02,180.0,true,\n    "ZRS", 0.0260,0.0688,0.0055,0.0055,0.0,0.0688, 0.0190,0.125,0.0125,0.0055,0.01,30.0, 0.0045,0.225,0.125,0.0055,0.03,90.0, 0.0,    0.0, 0.0, 0.0,   0.0, 180.0,false,\n    "GRS", 0.0458,0.11,  0.0044,0.0044,0.0,0.11,   0.0254,0.20, 0.01,  0.0044,0.01,30.0, 0.0081,0.36, 0.10, 0.0044,0.03,90.0, 0.00299,0.21,5.50,0.0044,0.02,180.0,true\n]\n| extend HotCap = coalesce(OvHotCap, HotCap), CoolCap = coalesce(OvCoolCap, CoolCap), ColdCap = coalesce(OvColdCap, ColdCap), CoolRet = coalesce(OvCoolRet, CoolRet), ColdRet = coalesce(OvColdRet, ColdRet);\nlet EmptyLogs = datatable(TimeGenerated:datetime, _ResourceId:string, _SubscriptionId:string, AccountName:string, Category:string, OperationName:string, ObjectKey:string, Uri:string, StatusCode:string, StatusText:string, AccessTier:string, ContentLengthHeader:long, RequestBodySize:long, ResponseBodySize:long, _BilledSize:real)[];\nlet LiveEvents = union isfuzzy=true EmptyLogs, (\n    StorageBlobLogs\n    | where TimeGenerated between (WindowStart .. WindowEnd)\n    | project TimeGenerated, _ResourceId = tostring(split(tolower(tostring(_ResourceId)), "/blobservices/")[0]), _SubscriptionId = tolower(tostring(column_ifexists("_SubscriptionId", ""))), AccountName = tostring(AccountName), Category = tostring(Category), OperationName = tostring(OperationName), ObjectKey = tostring(ObjectKey), Uri = tostring(Uri), StatusCode = tostring(StatusCode), StatusText = tostring(StatusText), AccessTier = tostring(column_ifexists("AccessTier", "")), DestinationAccessTier = tostring(column_ifexists("DestinationAccessTier", "")), ContentLengthHeader = tolong(column_ifexists("ContentLengthHeader", long(0))), RequestBodySize = tolong(RequestBodySize), ResponseBodySize = tolong(ResponseBodySize), _BilledSize = todouble(column_ifexists("_BilledSize", real(1200.0)))\n);\nlet RawEvents = LiveEvents\n| extend SubscriptionId = iff(isnotempty(_SubscriptionId), _SubscriptionId, tostring(split(_ResourceId, "/")[2])), ResourceGroup = tostring(split(_ResourceId, "/")[4]), AccountName = iff(isnotempty(AccountName), AccountName, tostring(split(_ResourceId, "/")[8])), DestinationAccessTier = tostring(column_ifexists("DestinationAccessTier", ""))\n| where (FilterAllSubs or SubscriptionId in (SubFilter) or strcat("/subscriptions/", SubscriptionId) in (SubFilter)) and (FilterAllAccts or _ResourceId in (AcctFilter) or tolower(AccountName) in (AcctFilter));\nlet AccountSpan = RawEvents | summarize E = min(TimeGenerated), L = max(TimeGenerated) by _ResourceId | extend RawSpanDays = todouble(datetime_diff(\'second\', L, E)) / 86400.0 | extend ObservationDays = max_of(NormalizationFloorDays, RawSpanDays);\nlet ParsedAll = RawEvents\n| extend HasSasToken = (Uri has "sig="), CleanKey = trim(@\'["\\s]+\', ObjectKey), ParsedUri = parse_url(Uri)\n| extend ResTypeParam = tolower(tostring(ParsedUri.["Query Parameters"].restype)), FlushPositionBytes = tolong(ParsedUri.["Query Parameters"].position), RawNoSlash = trim_start("/", CleanKey)\n| extend RelPath = iff(isnotempty(RawNoSlash) and isnotempty(AccountName) and tolower(RawNoSlash) startswith strcat(tolower(AccountName), "/"), substring(RawNoSlash, strlen(AccountName) + 1), iff(tolower(RawNoSlash) == tolower(AccountName), "", iff(isnotempty(RawNoSlash), RawNoSlash, trim_start("/", tostring(ParsedUri.Path)))))\n| extend SlashIdx = indexof(RelPath, "/")\n| extend RawContainer = iff(SlashIdx < 0, RelPath, substring(RelPath, 0, SlashIdx)), RawBlob = iff(SlashIdx < 0, "", substring(RelPath, SlashIdx + 1))\n| extend IsAccountOp = isempty(RawContainer) or OperationName in ("ListContainers","ListFilesystems","GetAccountInformation","GetBlobServiceProperties","SetBlobServiceProperties","GetBlobServiceStats","GetUserDelegationKey")\n| extend ContainerName = iff(IsAccountOp, "", url_decode(RawContainer))\n| where FilterAllConts or IsAccountOp or ContainerName in (ContFilter)\n| extend IsContainerOp = IsAccountOp or isempty(RawBlob) or ResTypeParam in ("container", "filesystem") or OperationName in ("ListBlobs","CreateContainer","DeleteContainer","RestoreContainer","FindBlobsByTags","ListFilesystemDir","ListFilesystemFile","GetContainerProperties","GetContainerMetadata","GetContainerACL","SetContainerMetadata","SetContainerACL","GetContainerServiceMetadata","SetContainerServiceMetadata","CreateFilesystem","DeleteFilesystem","GetFilesystemProperties","SetFilesystemProperties")\n| extend BlobPath = iff(IsContainerOp, "", url_decode(RawBlob))\n| where isempty(BlobSearch) or IsContainerOp or BlobPath contains BlobSearch\n| extend BillingCategory = case(\n    OperationName in ("GetBlob","QueryBlobContents","ReadFile","GetFileProperties","GetPathStatus","GetPathAccessControl"), "Read",\n    OperationName in ("PutBlob","PutBlobFromURL","PutBlock","PutBlockFromURL","PutBlockList","AppendBlock","AppendBlockThroughCopy","SealBlob","PutPage","CopyBlob","CopyBlobFromURL","UndeleteBlob","CreateFilesystem","SetFilesystemProperties","CreatePathFile","CreatePathDir","AppendFile","FlushFile","SetFileProperties","SetPathAccessControl","SetPathAccessControlRecursive","RenamePathFile","RenamePathDir"), "Write",\n    OperationName in ("ListBlobs","ListContainers","CreateContainer","RestoreContainer","FindBlobsByTags","ListFilesystems","ListFilesystemDir","ListFilesystemFile"), "List",\n    OperationName in ("GetBlobProperties","GetBlobMetadata","GetBlobTags","GetBlockList","SetBlobProperties","SetBlobMetadata","SetBlobTags","SetBlobExpiry","SnapshotBlob","AcquireBlobLease","RenewBlobLease","ReleaseBlobLease","BreakBlobLease","ChangeBlobLease","LeaseFile","AbortCopyBlob","IncrementalCopyBlob","GetAccountInformation","GetBlobServiceProperties","SetBlobServiceProperties","GetBlobServiceStats","GetUserDelegationKey","BlobPreflightRequest","GetContainerProperties","GetContainerMetadata","GetContainerACL","SetContainerMetadata","SetContainerACL","GetFilesystemProperties","AcquireContainerLease","RenewContainerLease","ReleaseContainerLease","BreakContainerLease","ChangeContainerLease","GetContainerServiceMetadata","SetContainerServiceMetadata"), "Other",\n    OperationName == "SetBlobTier", "TierChange",\n    OperationName in ("DeleteBlob","DeleteContainer","DeleteFile","DeleteDirectory","DeleteFilesystem"), "Free",\n    "Unclassified")\n| extend CountsRetrievalBytes = OperationName in ("GetBlob","QueryBlobContents","ReadFile")\n| extend IsSuccess = StatusCode in ("200", "201", "202", "204", "206", "304") or StatusText in~ ("Success", "PartialContent")\n| extend IsBillableOp = BillingCategory != "Free" and (IsSuccess or (IncludeFailedOperations and StatusCode startswith "4" and not(StatusCode in ("401", "403"))));\nlet BlobScoped = ParsedAll\n| where isnotempty(BlobPath) and not(ContainerName in ("$logs", "$blobchangefeed"))\n| extend BlobId = strcat(_ResourceId, "|", ContainerName, "|", BlobPath), UploadBytes = iff(ContentLengthHeader > 0, ContentLengthHeader, coalesce(RequestBodySize, long(0))), ExplicitBlobTier = iff(IsSuccess and OperationName in ("SetBlobTier","PutBlob","PutBlockList","CopyBlob","CopyBlobFromURL","FlushFile") and isnotempty(AccessTier), AccessTier, DestinationAccessTier)\n| extend PutBlobTs = iff(StatusCode == "201" and OperationName == "PutBlob" and UploadBytes > 0, TimeGenerated, datetime(1970-01-01)), PutBlobVal = iff(StatusCode == "201" and OperationName == "PutBlob" and UploadBytes > 0, UploadBytes, long(null)), FullReadTs = iff(StatusCode == "200" and StatusText !~ "PartialContent" and OperationName in ("GetBlob", "ReadFile") and ResponseBodySize > 0, TimeGenerated, datetime(1970-01-01)), FullReadVal = iff(StatusCode == "200" and StatusText !~ "PartialContent" and OperationName in ("GetBlob", "ReadFile") and ResponseBodySize > 0, ResponseBodySize, long(null)), FlushPosTs = iff(StatusCode in ("200", "201") and OperationName == "FlushFile" and FlushPositionBytes > 0, TimeGenerated, datetime(1970-01-01)), FlushPosVal = iff(StatusCode in ("200", "201") and OperationName == "FlushFile" and FlushPositionBytes > 0, FlushPositionBytes, long(null)), LogTierTs = iff(IsSuccess and isnotempty(AccessTier), TimeGenerated, datetime(1970-01-01)), LogTierVal = iff(IsSuccess and isnotempty(AccessTier), AccessTier, ""), DestTierTs = iff(IsSuccess and isnotempty(ExplicitBlobTier), TimeGenerated, datetime(1970-01-01)), DestTierVal = iff(IsSuccess and isnotempty(ExplicitBlobTier), ExplicitBlobTier, "");\nlet BlobAgg = BlobScoped\n| summarize SuccessfulOpCount = countif(IsSuccess), LastObservedRead = maxif(TimeGenerated, IsSuccess and BillingCategory == "Read"), LastObservedWrite = maxif(TimeGenerated, IsSuccess and BillingCategory == "Write"), ReadOps = countif(IsBillableOp and BillingCategory == "Read"), WriteOps = countif(IsBillableOp and BillingCategory == "Write"), OtherOps = countif(IsBillableOp and BillingCategory in ("Other", "TierChange", "Unclassified")), UnclassifiedOps = countif(BillingCategory == "Unclassified"), ReadBytes = sumif(coalesce(ResponseBodySize, long(0)), IsSuccess and CountsRetrievalBytes), LastDeleteTime = maxif(TimeGenerated, IsSuccess and OperationName in ("DeleteBlob", "DeleteFile")), LastMutatingWriteTime = maxif(TimeGenerated, IsSuccess and OperationName in ("PutBlob","PutBlobFromURL","PutBlockList","AppendBlock","AppendBlockThroughCopy","PutPage","CopyBlob","CopyBlobFromURL","FlushFile","RenamePathFile")), LastTierEntryOrWriteTime = maxif(TimeGenerated, IsSuccess and OperationName in ("PutBlob","PutBlobFromURL","PutBlockList","CopyBlob","CopyBlobFromURL","FlushFile","SetBlobTier")), LastPutBlobTime = maxif(TimeGenerated, StatusCode == "201" and OperationName == "PutBlob" and UploadBytes > 0), arg_max(PutBlobTs, PutBlobVal), LastFullReadTime = maxif(TimeGenerated, StatusCode == "200" and StatusText !~ "PartialContent" and OperationName in ("GetBlob", "ReadFile") and ResponseBodySize > 0), arg_max(FullReadTs, FullReadVal), LastFlushPosTime = maxif(TimeGenerated, StatusCode in ("200", "201") and OperationName == "FlushFile" and FlushPositionBytes > 0), arg_max(FlushPosTs, FlushPosVal), LastBlockCommitTime = maxif(TimeGenerated, StatusCode in ("200", "201") and OperationName in ("PutBlockList", "FlushFile")), BlockCommitCount = countif(StatusCode in ("200", "201") and OperationName in ("PutBlockList", "FlushFile")), HasPutBlockFromUrl = countif(IsSuccess and OperationName == "PutBlockFromURL") > 0, HasAppendOrPage = countif(IsSuccess and OperationName in ("AppendBlock","AppendBlockThroughCopy","SealBlob","PutPage")) > 0, LastSetBlobTierTime = maxif(TimeGenerated, IsSuccess and OperationName == "SetBlobTier"), arg_max(LogTierTs, LogTierVal), arg_max(DestTierTs, DestTierVal) by BlobId, _ResourceId, SubscriptionId, ResourceGroup, AccountName, ContainerName, BlobPath;\nlet BlockSums = BlobScoped | where StatusCode in ("200", "201", "202") and OperationName in ("PutBlock", "AppendFile") | join kind=inner (BlobAgg | where isnotnull(LastBlockCommitTime) | project BlobId, LastBlockCommitTime) on BlobId | where TimeGenerated <= LastBlockCommitTime | summarize BlockSessionBytes = sum(UploadBytes) by BlobId;\nlet ScoredBlobs = BlobAgg\n| where SuccessfulOpCount > 0\n| join kind=leftouter BlockSums on BlobId | join kind=leftouter AccountSpan on _ResourceId | join kind=leftouter AccountMeta on _ResourceId\n| where not(isnotnull(LastDeleteTime) and (isnull(LastMutatingWriteTime) or LastDeleteTime > LastMutatingWriteTime))\n| extend EffectiveRedundancy = case(ArgSku has "ZRS", "ZRS", ArgSku has "GRS", "GRS", ArgSku has "LRS", "LRS", DefaultRedundancy), IsUnsupportedConfig = (ArgSku startswith "Premium" or LogTierVal =~ "Premium" or ArgKind =~ "Storage" or HasAppendOrPage)\n| extend ValidPutBlob = isnotnull(LastPutBlobTime) and (isnull(LastMutatingWriteTime) or LastPutBlobTime >= LastMutatingWriteTime), ValidFullRead = isnotnull(LastFullReadTime) and (isnull(LastMutatingWriteTime) or LastFullReadTime >= LastMutatingWriteTime), ValidFlushPos = isnotnull(LastFlushPosTime) and (isnull(LastMutatingWriteTime) or LastFlushPosTime >= LastMutatingWriteTime), ValidBlockSession = isnotnull(LastBlockCommitTime) and coalesce(BlockSessionBytes, long(0)) > 0 and BlockCommitCount == 1 and not(HasPutBlockFromUrl) and (isnull(LastMutatingWriteTime) or LastBlockCommitTime >= LastMutatingWriteTime)\n| extend SizeBytes = case(ValidFullRead and ValidPutBlob and LastFullReadTime >= LastPutBlobTime, todouble(FullReadVal), ValidPutBlob, todouble(PutBlobVal), ValidFullRead, todouble(FullReadVal), ValidFlushPos, todouble(FlushPosVal), ValidBlockSession, todouble(BlockSessionBytes), IncludeAssumedEstimates, round(AssumedBlobSizeGB * exp2(30), 0), real(null))\n| extend SizeEstimationMethod = case(ValidFullRead and ValidPutBlob and LastFullReadTime >= LastPutBlobTime, "FullGetBlob200", ValidPutBlob, "FullPutBlob201", ValidFullRead, "FullGetBlob200", ValidFlushPos, "ADLSFlushPosition", ValidBlockSession, "BlockUploadSessionSum", IncludeAssumedEstimates, "UserAssumedSize", "Unknown")\n| extend SizeConf = case(SizeEstimationMethod in ("FullGetBlob200","FullPutBlob201","ADLSFlushPosition"), "High", SizeEstimationMethod == "BlockUploadSessionSum", "Medium", SizeEstimationMethod == "UserAssumedSize", "Low", "Insufficient Data")\n| extend HasUnresolvedSetBlobTier = isnotnull(LastSetBlobTierTime) and isempty(DestTierVal) and (isnull(LastMutatingWriteTime) or LastSetBlobTierTime > LastMutatingWriteTime)\n| extend ObservedTier = case(IsUnsupportedConfig, "Premium", DestTierVal in~ ("Hot","Cool","Cold","Archive"), strcat(toupper(substring(DestTierVal,0,1)), tolower(substring(DestTierVal,1))), HasUnresolvedSetBlobTier, "Unknown", LogTierVal in~ ("Hot","Cool","Cold","Archive"), strcat(toupper(substring(LogTierVal,0,1)), tolower(substring(LogTierVal,1))), ArgDefaultTier in~ ("Hot","Cool","Cold"), strcat(toupper(substring(ArgDefaultTier,0,1)), tolower(substring(ArgDefaultTier,1))), "Unknown")\n| extend TierConf = case(isnotempty(DestTierVal) or (not(HasUnresolvedSetBlobTier) and isnotempty(ArgDefaultTier) and LogTierVal =~ ArgDefaultTier), "High", not(HasUnresolvedSetBlobTier) and ObservedTier in ("Hot","Cool","Cold"), "Medium", "Insufficient Data")\n| where IncludeUnknownTier or ObservedTier != "Unknown"\n| join kind=leftouter PricingByRed on EffectiveRedundancy\n| extend SizeGB = SizeBytes / exp2(30), Factor = 30.4375 / coalesce(ObservationDays, RequestedDays)\n| extend pR = todouble(ReadOps)*Factor, pW = todouble(WriteOps)*Factor, pO = todouble(OtherOps)*Factor, pRetGB = (todouble(ReadBytes)/exp2(30))*Factor\n| extend HotCost = iff(isnull(SizeGB), real(null), (SizeGB*HotCap)+((pR/10000.0)*HotR)+((pW/10000.0)*HotW)+((pO/10000.0)*HotO)+(pRetGB*HotRet)), CoolCost = iff(isnull(SizeGB), real(null), (SizeGB*CoolCap)+((pR/10000.0)*CoolR)+((pW/10000.0)*CoolW)+((pO/10000.0)*CoolO)+(pRetGB*CoolRet)), ColdCost = iff(isnull(SizeGB), real(null), (SizeGB*ColdCap)+((pR/10000.0)*ColdR)+((pW/10000.0)*ColdW)+((pO/10000.0)*ColdO)+(pRetGB*ColdRet)), ArchElig = IncludeArchive and coalesce(ArchSupported, false) and not(IsUnsupportedConfig)\n| extend ArchCost = iff(not(ArchElig) or isnull(SizeGB), real(null), (SizeGB*ArchCap)+((pR/10000.0)*ArchR)+((pW/10000.0)*ArchW)+((pO/10000.0)*ArchO)+(pRetGB*ArchRet))\n| extend CurrentCost = case(ObservedTier=="Hot", HotCost, ObservedTier=="Cool", CoolCost, ObservedTier=="Cold", ColdCost, ObservedTier=="Archive", ArchCost, real(null)), SrcRank = case(ObservedTier=="Hot", 1, ObservedTier=="Cool", 2, ObservedTier=="Cold", 3, ObservedTier=="Archive", 4, 0)\n| extend SrcMinRet = case(ObservedTier=="Cool" and ArgKind !~ "BlobStorage", CoolMinDays, ObservedTier=="Cold" and ArgKind !~ "BlobStorage", ColdMinDays, ObservedTier=="Archive", ArchMinDays, 0.0), SrcCap = case(ObservedTier=="Cool", CoolCap, ObservedTier=="Cold", ColdCap, ObservedTier=="Archive", ArchCap, 0.0), SrcRead10k = case(ObservedTier=="Hot", HotR, ObservedTier=="Cool", CoolR, ObservedTier=="Cold", ColdR, ObservedTier=="Archive", ArchR, 0.0), SrcRetrGB = case(ObservedTier=="Cool", CoolRet, ObservedTier=="Cold", ColdRet, ObservedTier=="Archive", ArchRet, 0.0)\n| extend DaysInTier = iff(isnotnull(LastTierEntryOrWriteTime), todouble(datetime_diff(\'second\', WindowEnd, LastTierEntryOrWriteTime))/86400.0, real(null))\n| extend EarlyDelDays = case(SrcMinRet <= 0.0, 0.0, isnotnull(DaysInTier), max_of(0.0, SrcMinRet - DaysInTier), 0.0), HasUnprovenEarlyDel = SrcMinRet > 0.0 and isnull(DaysInTier) and coalesce(RawSpanDays, 0.0) < SrcMinRet\n| extend EarlyPenalty = iff(isnull(SizeGB), 0.0, (EarlyDelDays / 30.4375) * SrcCap * SizeGB)\n| extend tHot = iff(ObservedTier=="Hot" or SrcRank==0 or isnull(SizeGB), 0.0, (SrcRead10k/10000.0)+(SizeGB*SrcRetrGB)+EarlyPenalty), tCool = iff(ObservedTier=="Cool" or SrcRank==0 or isnull(SizeGB), 0.0, iff(2 > SrcRank, (CoolW/10000.0)+EarlyPenalty, (SrcRead10k/10000.0)+(SizeGB*SrcRetrGB)+EarlyPenalty)), tCold = iff(ObservedTier=="Cold" or SrcRank==0 or isnull(SizeGB), 0.0, iff(3 > SrcRank, (ColdW/10000.0)+EarlyPenalty, (SrcRead10k/10000.0)+(SizeGB*SrcRetrGB)+EarlyPenalty)), tArch = iff(not(ArchElig) or ObservedTier=="Archive" or SrcRank==0 or isnull(SizeGB), 0.0, (ArchW/10000.0)+EarlyPenalty)\n| extend nHot = iff(ObservedTier=="Hot" or isnull(CurrentCost), real(-1e9), ((CurrentCost-HotCost)*ProjectionMonths)-tHot), nCool = iff(ObservedTier=="Cool" or isnull(CurrentCost), real(-1e9), ((CurrentCost-CoolCost)*ProjectionMonths)-tCool), nCold = iff(ObservedTier=="Cold" or isnull(CurrentCost), real(-1e9), ((CurrentCost-ColdCost)*ProjectionMonths)-tCold), nArch = iff(not(ArchElig) or ObservedTier=="Archive" or isnull(CurrentCost), real(-1e9), ((CurrentCost-ArchCost)*ProjectionMonths)-tArch)\n| extend BestNet = max_of(nHot, nCool, nCold, nArch)\n| extend BestTier = case(BestNet <= 0.0, ObservedTier, BestNet == nHot, "Hot", BestNet == nCool, "Cool", BestNet == nCold, "Cold", BestNet == nArch, "Archive", ObservedTier), LowestScenarioTier = case(isnull(SizeGB), "Unknown", HotCost <= CoolCost and HotCost <= ColdCost, "Hot", CoolCost <= HotCost and CoolCost <= ColdCost, "Cool", "Cold")\n| extend RecommendationConfidence = case(IsUnsupportedConfig, "Low", isnull(SizeGB), "Insufficient Data", ObservedTier == "Unknown" or SizeEstimationMethod == "UserAssumedSize", "Low", SizeConf == "High" and TierConf == "High" and coalesce(RawSpanDays, 0.0) >= 14.0 and not(HasUnprovenEarlyDel) and UnclassifiedOps == 0, "High", SizeConf in ("High","Medium") and TierConf in ("High","Medium"), "Medium", "Low")\n| extend CandCost = case(BestTier=="Hot", HotCost, BestTier=="Cool", CoolCost, BestTier=="Cold", ColdCost, BestTier=="Archive", ArchCost, CurrentCost), CandTrans = case(BestTier=="Hot", tHot, BestTier=="Cool", tCool, BestTier=="Cold", tCold, BestTier=="Archive", tArch, 0.0)\n| extend mSav = iff(isnull(CurrentCost), 0.0, CurrentCost - CandCost), mPct = iff(isnull(CurrentCost) or CurrentCost <= 0.0, 0.0, ((CurrentCost - CandCost) / CurrentCost) * 100.0)\n| extend Eligible = not(IsUnsupportedConfig) and isnotnull(SizeGB) and ObservedTier in ("Hot","Cool","Cold","Archive") and SizeEstimationMethod != "UserAssumedSize" and BestTier != ObservedTier and mSav >= MinimumMonthlySavings and mPct >= MinimumSavingsPercent and BestNet > 0.0 and ConfidenceRank(RecommendationConfidence) >= MinConfRank\n| extend RecommendedTier = case(IsUnsupportedConfig, ObservedTier, isnull(SizeGB), "Insufficient Data", ObservedTier == "Unknown" or SizeEstimationMethod == "UserAssumedSize", strcat(LowestScenarioTier, " (Scenario)"), Eligible, BestTier, ObservedTier)\n| extend DstRank = case(RecommendedTier=="Hot", 1, RecommendedTier=="Cool", 2, RecommendedTier=="Cold", 3, RecommendedTier=="Archive", 4, SrcRank)\n| extend RecommendationCategory = case(IsUnsupportedConfig, "Unsupported", isnull(SizeGB), "Insufficient Data", ObservedTier == "Unknown" or SizeEstimationMethod == "UserAssumedSize", "Scenario Only", Eligible and DstRank > SrcRank, "Down-Tiering", Eligible and DstRank < SrcRank, "Up-Tiering", "Retain Current Tier")\n| extend RecommendedEstimatedCost = iff(Eligible, CandCost, CurrentCost), RecurringMonthlySavings = iff(Eligible, mSav, 0.0), OneTimeTransitionCost = iff(Eligible, CandTrans, 0.0), ProjectedNetSavings = iff(Eligible, BestNet, 0.0)\n| extend SavingsPercentage = iff(Eligible and CurrentCost > 0.0, (RecurringMonthlySavings / CurrentCost) * 100.0, 0.0), PaybackMonths = iff(Eligible and RecurringMonthlySavings > 0.0, round(OneTimeTransitionCost / RecurringMonthlySavings, 2), real(null))\n| extend RemediationCli = iff(Eligible, strcat("az storage blob set-tier --account-name ", AccountName, " --container-name \\"", ContainerName, "\\" --name \\"", BlobPath, "\\" --tier ", RecommendedTier, " --auth-mode login"), "No tier change recommended")\n| extend RecommendationReason = case(IsUnsupportedConfig, "Unsupported configuration: Premium block blob, GPv1, or Append/Page blob does not support online SetBlobTier.", isnull(SizeGB), "Insufficient data because complete blob size could not be established from observed transactions.", ObservedTier == "Unknown", strcat("Scenario only: current tier unconfirmed; ", LowestScenarioTier, " has lowest hypothetical operating cost."), SizeEstimationMethod == "UserAssumedSize", strcat("Scenario only using assumed size; ", LowestScenarioTier, " is lowest cost."), RecommendationCategory == "Down-Tiering", strcat("Move from ", ObservedTier, " to ", RecommendedTier, " because observed retrieval activity (", tostring(round(pRetGB, 3)), " GiB/mo) is low and capacity savings exceed additional transaction and retrieval costs."), RecommendationCategory == "Up-Tiering", strcat("Move from ", ObservedTier, " to ", RecommendedTier, " because historical retrieval volume (", tostring(round(pRetGB, 2)), " GiB/mo) produces higher operating costs in ", ObservedTier, " than in ", RecommendedTier, "."), BestTier != ObservedTier and BestNet <= 0.0 and mSav > 0.0, strcat("Retain ", ObservedTier, " because one-time transition/early-deletion charges ($", tostring(round(CandTrans, 2)), ") exceed ", tostring(ProjectionMonths), "-month gross savings."), strcat("Retain ", ObservedTier, " because alternative tiers do not provide sufficient projected net savings."))\n| where (CurrentTierParam == "All" or ObservedTier == CurrentTierParam) and (RecTierParam == "All" or RecommendedTier startswith RecTierParam);\nScoredBlobs\n| summarize RecommendedCapacityGiB = round(sum(coalesce(SizeGB, 0.0)), 4) by TargetTier = tostring(RecommendedTier)\n| order by RecommendedCapacityGiB desc'
        size: 1
        title: 'Recommended Capacity by Target Tier (GiB)'
        timeContextFromParameter: 'ObservationPeriod'
        queryType: 0
        resourceType: 'microsoft.operationalinsights/workspaces'
        crossComponentResources: [
          '{Workspace}'
        ]
        visualization: 'barchart'
        showExportToExcel: false
        chartSettings: {
          xAxis: 'TargetTier'
          yAxis: [
            'RecommendedCapacityGiB'
          ]
          seriesLabelSettings: [
            {
              seriesName: 'RecommendedCapacityGiB'
              label: 'Recommended Capacity (GiB)'
              color: 'blue'
            }
          ]
        }
      }
      name: 'sec2-rec-cap-chart'
      customWidth: '42'
      conditionalVisibility: {
        parameterName: 'ActiveTab'
        comparison: 'isEqualTo'
        value: 'Overview'
      }
    }
    {
      'type': 10
      content: {
        chartId: 'bac9f2fb-bd46-55cf-b09f-069fd2703f87'
        version: 'MetricsItem/2.0'
        size: 0
        chartType: 0
        resourceType: 'microsoft.storage/storageaccounts'
        metricScope: 0
        resourceParameter: 'MetricStorageAccounts'
        resourceIds: [
          '{MetricStorageAccounts}'
        ]
        timeContextFromParameter: 'ObservationPeriod'
        metrics: [
          {
            namespace: 'microsoft.storage/storageaccounts'
            metric: 'microsoft.storage/storageaccounts-Capacity-UsedCapacity'
            aggregation: 4
            columnName: 'UsedCapacityBytes'
          }
          {
            namespace: 'microsoft.storage/storageaccounts'
            metric: 'microsoft.storage/storageaccounts-Transaction-Transactions'
            aggregation: 1
            columnName: 'TotalTransactions'
          }
        ]
        showExportToExcel: true
      }
      conditionalVisibility: {
        parameterName: '1'
        comparison: 'isEqualTo'
        value: '2'
      }
      name: 'sec1-metrics-raw'
    }
    {
      'type': 3
      content: {
        version: 'KqlItem/1.0'
        query: 'Resources\n| where type =~ \'microsoft.storage/storageaccounts\'\n| project StorageAccountResourceId = tolower(id), AccountSku = tostring(sku.name), DefaultTier = coalesce(iff(isempty(tostring(properties.accessTier)), \'Premium / N/A\', tostring(properties.accessTier)), \'Unknown\'), AccountPortalUrl = strcat(iff(isnotempty(tostring(tenantId)), strcat(\'https://portal.azure.com/#@\', tostring(tenantId), \'/resource\'), \'https://portal.azure.com/#resource\'), tolower(id), \'/overview\')'
        size: 4
        queryType: 1
        resourceType: 'microsoft.resourcegraph/resources'
        crossComponentResources: [
          'value::all'
        ]
      }
      conditionalVisibility: {
        parameterName: '1'
        comparison: 'isEqualTo'
        value: '2'
      }
      name: 'sec1-metrics-urls'
    }
    {
      'type': 3
      content: {
        version: 'KqlItem/1.0'
        query: '{"version": "Merge/1.0", "merges": [{"id": "b7f98d41-61f2-4a2b-9f90-2410a9e04111", "mergeType": "leftouter", "leftTable": "sec1-metrics-raw", "rightTable": "sec1-metrics-urls", "leftColumn": "Name", "rightColumn": "StorageAccountResourceId"}], "projectRename": [{"originalName": "[sec1-metrics-raw].Name", "mergedName": "StorageAccountResourceId", "fromId": "b7f98d41-61f2-4a2b-9f90-2410a9e04111"}, {"originalName": "[sec1-metrics-urls].AccountSku", "mergedName": "AccountSku", "fromId": "b7f98d41-61f2-4a2b-9f90-2410a9e04111"}, {"originalName": "[sec1-metrics-urls].DefaultTier", "mergedName": "DefaultTier", "fromId": "b7f98d41-61f2-4a2b-9f90-2410a9e04111"}, {"originalName": "[sec1-metrics-raw].UsedCapacityBytes", "mergedName": "UsedCapacityBytes", "fromId": "b7f98d41-61f2-4a2b-9f90-2410a9e04111"}, {"originalName": "[sec1-metrics-raw].TotalTransactions", "mergedName": "TotalTransactions", "fromId": "b7f98d41-61f2-4a2b-9f90-2410a9e04111"}, {"originalName": "[sec1-metrics-urls].AccountPortalUrl", "mergedName": "AccountPortalUrl", "fromId": "b7f98d41-61f2-4a2b-9f90-2410a9e04111"}, {"originalName": "[sec1-metrics-raw].Subscription", "mergedName": "_Sub", "fromId": "b7f98d41-61f2-4a2b-9f90-2410a9e04111"}, {"originalName": "[sec1-metrics-urls].StorageAccountResourceId", "mergedName": "_RightId", "fromId": "b7f98d41-61f2-4a2b-9f90-2410a9e04111"}]}'
        size: 0
        title: 'Authoritative Account Capacity vs. Logged Activity (Azure Monitor Metrics — Quantifies Unlogged \'Dark Data\')'
        queryType: 7
        visualization: 'table'
        showExportToExcel: true
        exportToExcelOptions: 'visible'
        gridSettings: {
          formatters: [
            {
              columnMatch: '^StorageAccountResourceId$'
              formatter: 13
              formatOptions: {
                linkColumn: 'AccountPortalUrl'
                linkTarget: 'Url'
                showIcon: true
              }
            }
            {
              columnMatch: '^DefaultTier$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'colors'
                thresholdsGrid: [
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Hot'
                    representation: 'orange'
                  }
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Cool'
                    representation: 'lightBlue'
                  }
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Cold'
                    representation: 'blue'
                  }
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Premium'
                    representation: 'magenta'
                  }
                  {
                    operator: 'Default'
                    representation: 'gray'
                  }
                ]
              }
            }
            {
              columnMatch: '^UsedCapacityBytes$'
              formatter: 8
              formatOptions: {
                min: 0
                palette: 'blue'
              }
              numberFormat: {
                unit: 2
                options: {
                  style: 'decimal'
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^TotalTransactions$'
              formatter: 8
              formatOptions: {
                min: 0
                palette: 'green'
              }
              numberFormat: {
                unit: 17
                options: {
                  style: 'decimal'
                  maximumFractionDigits: 1
                }
              }
            }
            {
              columnMatch: '^(AccountPortalUrl|_Sub|_RightId|.*Timeline.*)$'
              formatter: 5
            }
          ]
          labelSettings: [
            {
              columnId: 'StorageAccountResourceId'
              label: 'Storage Account'
            }
            {
              columnId: 'Container'
              label: 'Container'
            }
            {
              columnId: 'BlobPath'
              label: 'Blob Path'
            }
            {
              columnId: 'AccountSku'
              label: 'Account SKU'
            }
            {
              columnId: 'DefaultTier'
              label: 'Default Tier'
            }
            {
              columnId: 'UsedCapacityBytes'
              label: 'Used Capacity (Avg)'
            }
            {
              columnId: 'TotalTransactions'
              label: 'Total Transactions'
            }
            {
              columnId: 'CurrentTier'
              label: 'Current Tier'
            }
            {
              columnId: 'ObservedCurrentTier'
              label: 'Current Tier'
            }
            {
              columnId: 'RecommendedTier'
              label: 'Recommended Tier'
            }
            {
              columnId: 'RecommendationCategory'
              label: 'Action Category'
            }
            {
              columnId: 'Blobs'
              label: 'Active Blobs'
            }
            {
              columnId: 'ObservedBlobs'
              label: 'Active Blobs'
            }
            {
              columnId: 'ObservedCapacityGiB'
              label: 'Capacity (GiB)'
            }
            {
              columnId: 'EstimatedCapacityGiB'
              label: 'Capacity (GiB)'
            }
            {
              columnId: 'EstimatedSizeGiB'
              label: 'Size (GiB)'
            }
            {
              columnId: 'SizeEstimationMethod'
              label: 'Size Method'
            }
            {
              columnId: 'MonthlyReadGiB'
              label: 'Monthly Read (GiB)'
            }
            {
              columnId: 'MonthlyRetrievedGiB'
              label: 'Monthly Read (GiB)'
            }
            {
              columnId: 'MonthlyReadOps'
              label: 'Monthly Read Ops'
            }
            {
              columnId: 'MonthlyWriteOps'
              label: 'Monthly Write Ops'
            }
            {
              columnId: 'ReadOps'
              label: 'Read Ops'
            }
            {
              columnId: 'WriteOps'
              label: 'Write Ops'
            }
            {
              columnId: 'ListOps'
              label: 'List Ops'
            }
            {
              columnId: 'CurrentMonthlyCost'
              label: 'Current ($/mo)'
            }
            {
              columnId: 'CurrentEstimatedCost'
              label: 'Current ($/mo)'
            }
            {
              columnId: 'OptimizedMonthlyCost'
              label: 'Optimized ($/mo)'
            }
            {
              columnId: 'RecommendedMonthlyCost'
              label: 'Recommended ($/mo)'
            }
            {
              columnId: 'RecommendedEstimatedCost'
              label: 'Recommended ($/mo)'
            }
            {
              columnId: 'MonthlySavings'
              label: 'Savings ($/mo)'
            }
            {
              columnId: 'RecurringMonthlySavings'
              label: 'Savings ($/mo)'
            }
            {
              columnId: 'MonthlyDelta'
              label: 'Monthly Savings ($/mo)'
            }
            {
              columnId: 'SavingsPercentage'
              label: 'Savings (%)'
            }
            {
              columnId: 'TransitionCost'
              label: 'Transition ($)'
            }
            {
              columnId: 'OneTimeTransitionCost'
              label: 'Transition ($)'
            }
            {
              columnId: 'CurrentMonthlyRetrievalCharges'
              label: 'Retrieval Bleed ($/mo)'
            }
            {
              columnId: 'ProjectedNetSavings'
              label: 'Net Savings ($)'
            }
            {
              columnId: 'ProjectedAnnualNetSavings'
              label: 'Net Savings ($)'
            }
            {
              columnId: 'PaybackMonths'
              label: 'Payback (Mo)'
            }
            {
              columnId: 'Confidence'
              label: 'Confidence'
            }
            {
              columnId: 'RecommendationConfidence'
              label: 'Confidence'
            }
            {
              columnId: 'CoverageConfidence'
              label: 'Coverage Confidence'
            }
            {
              columnId: 'RecommendedTierMix'
              label: 'Recommended Tier Mix'
            }
            {
              columnId: 'EstimatedHotCost'
              label: 'Hot ($/mo)'
            }
            {
              columnId: 'EstimatedCoolCost'
              label: 'Cool ($/mo)'
            }
            {
              columnId: 'EstimatedColdCost'
              label: 'Cold ($/mo)'
            }
            {
              columnId: 'LastObservedRead'
              label: 'Last Read (UTC)'
            }
            {
              columnId: 'LastObservedWrite'
              label: 'Last Write (UTC)'
            }
            {
              columnId: 'DaysSinceLastRead'
              label: 'Days Since Read'
            }
            {
              columnId: 'DownTier'
              label: 'Down-Tier Blobs'
            }
            {
              columnId: 'UpTier'
              label: 'Up-Tier Blobs'
            }
            {
              columnId: 'HighConf'
              label: 'High Confidence'
            }
            {
              columnId: 'ExcludedOrUnknown'
              label: 'Excluded / Unknown'
            }
            {
              columnId: 'ResourceGroup'
              label: 'Resource Group'
            }
            {
              columnId: 'Subscription'
              label: 'Subscription'
            }
            {
              columnId: 'RecommendationReason'
              label: 'Recommendation Rationale'
            }
            {
              columnId: 'RemediationCli'
              label: 'CLI Remediation Preview (Read-Only)'
            }
            {
              columnId: 'LifecyclePolicySnippet'
              label: 'Lifecycle Rule JSON (Read-Only Preview)'
            }
            {
              columnId: 'Component'
              label: 'Cost Component'
            }
            {
              columnId: 'MatchingBlobs'
              label: 'Matching Blobs'
            }
            {
              columnId: 'RowLimit'
              label: 'Row Limit'
            }
            {
              columnId: 'CompletenessStatus'
              label: 'Completeness Status'
            }
            {
              columnId: 'InactivityBucket'
              label: 'Read Inactivity Bucket'
            }
            {
              columnId: 'Comparison'
              label: 'Tier Comparison'
            }
            {
              columnId: 'BreakEvenRetrievalGiB'
              label: 'Break-Even Retrieval (GiB/mo)'
            }
            {
              columnId: 'SimulatedRetrievalGiB'
              label: 'Simulated Retrieval (GiB/mo)'
            }
            {
              columnId: 'WarmerMonthlyCost'
              label: 'Warmer Tier ($/mo)'
            }
            {
              columnId: 'ColderMonthlyCost'
              label: 'Colder Tier ($/mo)'
            }
            {
              columnId: 'EconomicalWinner'
              label: 'Recommended Tier'
            }
            {
              columnId: 'Tier'
              label: 'Access Tier'
            }
            {
              columnId: 'Supported'
              label: 'Availability'
            }
            {
              columnId: 'CapacityPerGiBMonth'
              label: 'Capacity ($/GiB-mo)'
            }
            {
              columnId: 'RetrievalPerGiB'
              label: 'Retrieval ($/GiB)'
            }
            {
              columnId: 'ReadPer10k'
              label: 'Read ($/10k)'
            }
            {
              columnId: 'WritePer10k'
              label: 'Write ($/10k)'
            }
            {
              columnId: 'ListPer10k'
              label: 'List ($/10k)'
            }
            {
              columnId: 'OtherPer10k'
              label: 'Other ($/10k)'
            }
            {
              columnId: 'MinRetentionDays'
              label: 'Min Retention (Days)'
            }
            {
              columnId: 'Region'
              label: 'Region'
            }
            {
              columnId: 'Redundancy'
              label: 'Redundancy'
            }
            {
              columnId: 'Currency'
              label: 'Currency'
            }
            {
              columnId: 'Unit'
              label: 'Billing Unit'
            }
            {
              columnId: 'EffectiveDate'
              label: 'Effective Date'
            }
            {
              columnId: 'PricingSource'
              label: 'Pricing Source'
            }
            {
              columnId: 'CoveragePct'
              label: 'Coverage (%)'
            }
            {
              columnId: 'ObservedSpanDays'
              label: 'Observed Span (Days)'
            }
            {
              columnId: 'RequestedDays'
              label: 'Window (Days)'
            }
            {
              columnId: 'UnknownSizeBlobs'
              label: 'Unknown Size'
            }
            {
              columnId: 'UnknownTierBlobs'
              label: 'Unknown Tier'
            }
            {
              columnId: 'UnclassifiedTransactions'
              label: 'Unclassified Ops'
            }
            {
              columnId: 'UnsupportedBlobs'
              label: 'Unsupported Blobs'
            }
            {
              columnId: 'SasTokensScrubbed'
              label: 'SAS URIs Scrubbed'
            }
            {
              columnId: 'EarliestLogUtc'
              label: 'Earliest Log (UTC)'
            }
            {
              columnId: 'LatestLogUtc'
              label: 'Latest Log (UTC)'
            }
            {
              columnId: 'OperationName'
              label: 'Operation Name'
            }
            {
              columnId: 'Category'
              label: 'Log Category'
            }
            {
              columnId: 'BillingCategory'
              label: 'Billing Category'
            }
            {
              columnId: 'Transactions'
              label: 'Total Ops'
            }
            {
              columnId: 'Successful'
              label: 'Successful Ops'
            }
            {
              columnId: 'Billable'
              label: 'Billable Ops'
            }
            {
              columnId: 'RetrievedGiB'
              label: 'Retrieved (GiB)'
            }
            {
              columnId: 'ColumnName'
              label: 'Column Name'
            }
            {
              columnId: 'ColumnType'
              label: 'Column Type'
            }
            {
              columnId: 'DataType'
              label: 'Data Type'
            }
          ]
          rowLimit: 100
        }
      }
      conditionalVisibility: {
        parameterName: 'ActiveTab'
        comparison: 'isEqualTo'
        value: 'Overview'
      }
      name: 'sec1-authoritative-metrics'
    }
    {
      'type': 1
      content: {
        json: '## Section 3: Cost Breakdown (Current vs. Optimized)'
      }
      name: 'sec3-header'
      conditionalVisibility: {
        parameterName: 'ActiveTab'
        comparison: 'isEqualTo'
        value: 'Overview'
      }
    }
    {
      'type': 3
      content: {
        version: 'KqlItem/1.0'
        query: 'let WindowStart = {ObservationPeriod:start};\nlet WindowEnd = {ObservationPeriod:end};\nlet RequestedDays = max_of(0.0417, todouble(datetime_diff(\'second\', WindowEnd, WindowStart)) / 86400.0);\nlet NormalizationFloorDays = coalesce(todouble(\'{NormalizationFloorDays:escape}\'), 1.0);\nlet RawSub = \'{Subscription:escape}\';\nlet SubFilter = split(RawSub, \',\');\nlet FilterAllSubs = isempty(RawSub) or RawSub == \'*\' or RawSub == \'value::all\' or set_has_element(SubFilter, \'*\') or set_has_element(SubFilter, \'value::all\');\nlet RawAcct = tolower(\'{StorageAccount:escape}\');\nlet AcctFilter = split(RawAcct, \',\');\nlet FilterAllAccts = isempty(RawAcct) or RawAcct == \'*\' or RawAcct == \'value::all\' or set_has_element(AcctFilter, \'*\') or set_has_element(AcctFilter, \'value::all\');\nlet RawCont = \'{Container:escape}\';\nlet ContFilter = split(RawCont, \',\');\nlet FilterAllConts = isempty(RawCont) or RawCont == \'*\' or RawCont == \'value::all\' or set_has_element(ContFilter, \'*\') or set_has_element(ContFilter, \'value::all\');\nlet RawBlobSearch = trim(@\'["\\s]+\', \'{BlobFilter:escape}\');\nlet BlobSearch = iff(RawBlobSearch == \'<unset>\', \'\', RawBlobSearch);\nlet CurrentTierParam = iff(isempty(\'{CurrentTier:escape}\'), \'All\', \'{CurrentTier:escape}\');\nlet RecTierParam = iff(isempty(\'{RecommendedTier:escape}\'), \'All\', \'{RecommendedTier:escape}\');\nlet DefaultRedundancy = iff(isempty(\'{Redundancy:escape}\'), \'LRS\', \'{Redundancy:escape}\');\nlet ProjectionMonths = max_of(1.0, coalesce(todouble(\'{ProjectionMonths:escape}\'), 12.0));\nlet MinimumMonthlySavings = max_of(0.0, coalesce(todouble(\'{MinimumMonthlySavings:escape}\'), 1.0));\nlet MinimumSavingsPercent = max_of(0.0, coalesce(todouble(\'{MinimumSavingsPercent:escape}\'), 10.0));\nlet MinimumConfidence = iff(isempty(\'{MinimumConfidence:escape}\'), \'Medium\', \'{MinimumConfidence:escape}\');\nlet MaximumResults = max_of(1, coalesce(toint(\'{MaximumResults:escape}\'), 1000));\nlet IncludeArchive = (\'{IncludeArchive:escape}\' == \'true\');\nlet IncludeUnknownTier = (\'{IncludeUnknownTier:escape}\' != \'false\');\nlet IncludeFailedOperations = (\'{IncludeFailedOperations:escape}\' != \'false\');\nlet IncludeAssumedEstimates = (\'{IncludeAssumedEstimates:escape}\' == \'true\');\nlet AssumedBlobSizeGB = max_of(0.001, coalesce(todouble(\'{AssumedBlobSizeGB:escape}\'), 1.0));\nlet CapParts = split(\'{CustomCapRates:escape}\', \',\');\nlet RetParts = split(\'{CustomRetrRates:escape}\', \',\');\nlet OvHotCap  = todouble(tostring(CapParts[0]));\nlet OvCoolCap = todouble(tostring(CapParts[1]));\nlet OvColdCap = todouble(tostring(CapParts[2]));\nlet OvCoolRet = todouble(tostring(RetParts[0]));\nlet OvColdRet = todouble(tostring(RetParts[1]));\nlet ConfidenceRank = (c: string) { case(c == "High", 3, c == "Medium", 2, c == "Low", 1, 0) };\nlet MinConfRank = ConfidenceRank(MinimumConfidence);\nlet AccountMeta = print s = \'{AccountMetadataCompact:escape}\'\n    | mv-expand Entry = split(s, \';\') to typeof(string)\n    | where isnotempty(Entry) and Entry contains \'~\'\n    | extend p = split(Entry, \'~\')\n    | project _ResourceId = tolower(tostring(p[0])), ArgDefaultTier = tostring(p[1]), ArgSku = tostring(p[2]), ArgKind = tostring(p[3]), ArgIsHns = tobool(p[4]), ArgTenantId = tostring(p[5]);\nlet MakePortalResUrl = (tid: string, resPath: string, suffix: string) { strcat(iff(isnotempty(tid), strcat("https://portal.azure.com/#@", tid, "/resource"), "https://portal.azure.com/#resource"), resPath, suffix) };\nlet MakeContainerUrl = (tid: string, acctId: string, contName: string) { strcat(iff(isnotempty(tid), strcat("https://portal.azure.com/#@", tid, "/view"), "https://portal.azure.com/#view"), "/Microsoft_Azure_Storage/ContainerMenuBlade/~/overview/storageAccountId/", replace_string(acctId, "/", "%2F"), "/path/", contName) };\nlet PricingByRed = datatable(EffectiveRedundancy:string, HotCap:real, HotW:real, HotR:real, HotO:real, HotRet:real, ListPer10k:real, CoolCap:real, CoolW:real, CoolR:real, CoolO:real, CoolRet:real, CoolMinDays:real, ColdCap:real, ColdW:real, ColdR:real, ColdO:real, ColdRet:real, ColdMinDays:real, ArchCap:real, ArchW:real, ArchR:real, ArchO:real, ArchRet:real, ArchMinDays:real, ArchSupported:bool)\n[\n    "LRS", 0.0208,0.055, 0.0044,0.0044,0.0,0.055,  0.0152,0.10, 0.01,  0.0044,0.01,30.0, 0.0036,0.18, 0.10, 0.0044,0.03,90.0, 0.00099,0.11,5.50,0.0044,0.02,180.0,true,\n    "ZRS", 0.0260,0.0688,0.0055,0.0055,0.0,0.0688, 0.0190,0.125,0.0125,0.0055,0.01,30.0, 0.0045,0.225,0.125,0.0055,0.03,90.0, 0.0,    0.0, 0.0, 0.0,   0.0, 180.0,false,\n    "GRS", 0.0458,0.11,  0.0044,0.0044,0.0,0.11,   0.0254,0.20, 0.01,  0.0044,0.01,30.0, 0.0081,0.36, 0.10, 0.0044,0.03,90.0, 0.00299,0.21,5.50,0.0044,0.02,180.0,true\n]\n| extend HotCap = coalesce(OvHotCap, HotCap), CoolCap = coalesce(OvCoolCap, CoolCap), ColdCap = coalesce(OvColdCap, ColdCap), CoolRet = coalesce(OvCoolRet, CoolRet), ColdRet = coalesce(OvColdRet, ColdRet);\nlet EmptyLogs = datatable(TimeGenerated:datetime, _ResourceId:string, _SubscriptionId:string, AccountName:string, Category:string, OperationName:string, ObjectKey:string, Uri:string, StatusCode:string, StatusText:string, AccessTier:string, ContentLengthHeader:long, RequestBodySize:long, ResponseBodySize:long, _BilledSize:real)[];\nlet LiveEvents = union isfuzzy=true EmptyLogs, (\n    StorageBlobLogs\n    | where TimeGenerated between (WindowStart .. WindowEnd)\n    | project TimeGenerated, _ResourceId = tostring(split(tolower(tostring(_ResourceId)), "/blobservices/")[0]), _SubscriptionId = tolower(tostring(column_ifexists("_SubscriptionId", ""))), AccountName = tostring(AccountName), Category = tostring(Category), OperationName = tostring(OperationName), ObjectKey = tostring(ObjectKey), Uri = tostring(Uri), StatusCode = tostring(StatusCode), StatusText = tostring(StatusText), AccessTier = tostring(column_ifexists("AccessTier", "")), DestinationAccessTier = tostring(column_ifexists("DestinationAccessTier", "")), ContentLengthHeader = tolong(column_ifexists("ContentLengthHeader", long(0))), RequestBodySize = tolong(RequestBodySize), ResponseBodySize = tolong(ResponseBodySize), _BilledSize = todouble(column_ifexists("_BilledSize", real(1200.0)))\n);\nlet RawEvents = LiveEvents\n| extend SubscriptionId = iff(isnotempty(_SubscriptionId), _SubscriptionId, tostring(split(_ResourceId, "/")[2])), ResourceGroup = tostring(split(_ResourceId, "/")[4]), AccountName = iff(isnotempty(AccountName), AccountName, tostring(split(_ResourceId, "/")[8])), DestinationAccessTier = tostring(column_ifexists("DestinationAccessTier", ""))\n| where (FilterAllSubs or SubscriptionId in (SubFilter) or strcat("/subscriptions/", SubscriptionId) in (SubFilter)) and (FilterAllAccts or _ResourceId in (AcctFilter) or tolower(AccountName) in (AcctFilter));\nlet AccountSpan = RawEvents | summarize E = min(TimeGenerated), L = max(TimeGenerated) by _ResourceId | extend RawSpanDays = todouble(datetime_diff(\'second\', L, E)) / 86400.0 | extend ObservationDays = max_of(NormalizationFloorDays, RawSpanDays);\nlet ParsedAll = RawEvents\n| extend HasSasToken = (Uri has "sig="), CleanKey = trim(@\'["\\s]+\', ObjectKey), ParsedUri = parse_url(Uri)\n| extend ResTypeParam = tolower(tostring(ParsedUri.["Query Parameters"].restype)), FlushPositionBytes = tolong(ParsedUri.["Query Parameters"].position), RawNoSlash = trim_start("/", CleanKey)\n| extend RelPath = iff(isnotempty(RawNoSlash) and isnotempty(AccountName) and tolower(RawNoSlash) startswith strcat(tolower(AccountName), "/"), substring(RawNoSlash, strlen(AccountName) + 1), iff(tolower(RawNoSlash) == tolower(AccountName), "", iff(isnotempty(RawNoSlash), RawNoSlash, trim_start("/", tostring(ParsedUri.Path)))))\n| extend SlashIdx = indexof(RelPath, "/")\n| extend RawContainer = iff(SlashIdx < 0, RelPath, substring(RelPath, 0, SlashIdx)), RawBlob = iff(SlashIdx < 0, "", substring(RelPath, SlashIdx + 1))\n| extend IsAccountOp = isempty(RawContainer) or OperationName in ("ListContainers","ListFilesystems","GetAccountInformation","GetBlobServiceProperties","SetBlobServiceProperties","GetBlobServiceStats","GetUserDelegationKey")\n| extend ContainerName = iff(IsAccountOp, "", url_decode(RawContainer))\n| where FilterAllConts or IsAccountOp or ContainerName in (ContFilter)\n| extend IsContainerOp = IsAccountOp or isempty(RawBlob) or ResTypeParam in ("container", "filesystem") or OperationName in ("ListBlobs","CreateContainer","DeleteContainer","RestoreContainer","FindBlobsByTags","ListFilesystemDir","ListFilesystemFile","GetContainerProperties","GetContainerMetadata","GetContainerACL","SetContainerMetadata","SetContainerACL","GetContainerServiceMetadata","SetContainerServiceMetadata","CreateFilesystem","DeleteFilesystem","GetFilesystemProperties","SetFilesystemProperties")\n| extend BlobPath = iff(IsContainerOp, "", url_decode(RawBlob))\n| where isempty(BlobSearch) or IsContainerOp or BlobPath contains BlobSearch\n| extend BillingCategory = case(\n    OperationName in ("GetBlob","QueryBlobContents","ReadFile","GetFileProperties","GetPathStatus","GetPathAccessControl"), "Read",\n    OperationName in ("PutBlob","PutBlobFromURL","PutBlock","PutBlockFromURL","PutBlockList","AppendBlock","AppendBlockThroughCopy","SealBlob","PutPage","CopyBlob","CopyBlobFromURL","UndeleteBlob","CreateFilesystem","SetFilesystemProperties","CreatePathFile","CreatePathDir","AppendFile","FlushFile","SetFileProperties","SetPathAccessControl","SetPathAccessControlRecursive","RenamePathFile","RenamePathDir"), "Write",\n    OperationName in ("ListBlobs","ListContainers","CreateContainer","RestoreContainer","FindBlobsByTags","ListFilesystems","ListFilesystemDir","ListFilesystemFile"), "List",\n    OperationName in ("GetBlobProperties","GetBlobMetadata","GetBlobTags","GetBlockList","SetBlobProperties","SetBlobMetadata","SetBlobTags","SetBlobExpiry","SnapshotBlob","AcquireBlobLease","RenewBlobLease","ReleaseBlobLease","BreakBlobLease","ChangeBlobLease","LeaseFile","AbortCopyBlob","IncrementalCopyBlob","GetAccountInformation","GetBlobServiceProperties","SetBlobServiceProperties","GetBlobServiceStats","GetUserDelegationKey","BlobPreflightRequest","GetContainerProperties","GetContainerMetadata","GetContainerACL","SetContainerMetadata","SetContainerACL","GetFilesystemProperties","AcquireContainerLease","RenewContainerLease","ReleaseContainerLease","BreakContainerLease","ChangeContainerLease","GetContainerServiceMetadata","SetContainerServiceMetadata"), "Other",\n    OperationName == "SetBlobTier", "TierChange",\n    OperationName in ("DeleteBlob","DeleteContainer","DeleteFile","DeleteDirectory","DeleteFilesystem"), "Free",\n    "Unclassified")\n| extend CountsRetrievalBytes = OperationName in ("GetBlob","QueryBlobContents","ReadFile")\n| extend IsSuccess = StatusCode in ("200", "201", "202", "204", "206", "304") or StatusText in~ ("Success", "PartialContent")\n| extend IsBillableOp = BillingCategory != "Free" and (IsSuccess or (IncludeFailedOperations and StatusCode startswith "4" and not(StatusCode in ("401", "403"))));\nlet BlobScoped = ParsedAll\n| where isnotempty(BlobPath) and not(ContainerName in ("$logs", "$blobchangefeed"))\n| extend BlobId = strcat(_ResourceId, "|", ContainerName, "|", BlobPath), UploadBytes = iff(ContentLengthHeader > 0, ContentLengthHeader, coalesce(RequestBodySize, long(0))), ExplicitBlobTier = iff(IsSuccess and OperationName in ("SetBlobTier","PutBlob","PutBlockList","CopyBlob","CopyBlobFromURL","FlushFile") and isnotempty(AccessTier), AccessTier, DestinationAccessTier)\n| extend PutBlobTs = iff(StatusCode == "201" and OperationName == "PutBlob" and UploadBytes > 0, TimeGenerated, datetime(1970-01-01)), PutBlobVal = iff(StatusCode == "201" and OperationName == "PutBlob" and UploadBytes > 0, UploadBytes, long(null)), FullReadTs = iff(StatusCode == "200" and StatusText !~ "PartialContent" and OperationName in ("GetBlob", "ReadFile") and ResponseBodySize > 0, TimeGenerated, datetime(1970-01-01)), FullReadVal = iff(StatusCode == "200" and StatusText !~ "PartialContent" and OperationName in ("GetBlob", "ReadFile") and ResponseBodySize > 0, ResponseBodySize, long(null)), FlushPosTs = iff(StatusCode in ("200", "201") and OperationName == "FlushFile" and FlushPositionBytes > 0, TimeGenerated, datetime(1970-01-01)), FlushPosVal = iff(StatusCode in ("200", "201") and OperationName == "FlushFile" and FlushPositionBytes > 0, FlushPositionBytes, long(null)), LogTierTs = iff(IsSuccess and isnotempty(AccessTier), TimeGenerated, datetime(1970-01-01)), LogTierVal = iff(IsSuccess and isnotempty(AccessTier), AccessTier, ""), DestTierTs = iff(IsSuccess and isnotempty(ExplicitBlobTier), TimeGenerated, datetime(1970-01-01)), DestTierVal = iff(IsSuccess and isnotempty(ExplicitBlobTier), ExplicitBlobTier, "");\nlet BlobAgg = BlobScoped\n| summarize SuccessfulOpCount = countif(IsSuccess), LastObservedRead = maxif(TimeGenerated, IsSuccess and BillingCategory == "Read"), LastObservedWrite = maxif(TimeGenerated, IsSuccess and BillingCategory == "Write"), ReadOps = countif(IsBillableOp and BillingCategory == "Read"), WriteOps = countif(IsBillableOp and BillingCategory == "Write"), OtherOps = countif(IsBillableOp and BillingCategory in ("Other", "TierChange", "Unclassified")), UnclassifiedOps = countif(BillingCategory == "Unclassified"), ReadBytes = sumif(coalesce(ResponseBodySize, long(0)), IsSuccess and CountsRetrievalBytes), LastDeleteTime = maxif(TimeGenerated, IsSuccess and OperationName in ("DeleteBlob", "DeleteFile")), LastMutatingWriteTime = maxif(TimeGenerated, IsSuccess and OperationName in ("PutBlob","PutBlobFromURL","PutBlockList","AppendBlock","AppendBlockThroughCopy","PutPage","CopyBlob","CopyBlobFromURL","FlushFile","RenamePathFile")), LastTierEntryOrWriteTime = maxif(TimeGenerated, IsSuccess and OperationName in ("PutBlob","PutBlobFromURL","PutBlockList","CopyBlob","CopyBlobFromURL","FlushFile","SetBlobTier")), LastPutBlobTime = maxif(TimeGenerated, StatusCode == "201" and OperationName == "PutBlob" and UploadBytes > 0), arg_max(PutBlobTs, PutBlobVal), LastFullReadTime = maxif(TimeGenerated, StatusCode == "200" and StatusText !~ "PartialContent" and OperationName in ("GetBlob", "ReadFile") and ResponseBodySize > 0), arg_max(FullReadTs, FullReadVal), LastFlushPosTime = maxif(TimeGenerated, StatusCode in ("200", "201") and OperationName == "FlushFile" and FlushPositionBytes > 0), arg_max(FlushPosTs, FlushPosVal), LastBlockCommitTime = maxif(TimeGenerated, StatusCode in ("200", "201") and OperationName in ("PutBlockList", "FlushFile")), BlockCommitCount = countif(StatusCode in ("200", "201") and OperationName in ("PutBlockList", "FlushFile")), HasPutBlockFromUrl = countif(IsSuccess and OperationName == "PutBlockFromURL") > 0, HasAppendOrPage = countif(IsSuccess and OperationName in ("AppendBlock","AppendBlockThroughCopy","SealBlob","PutPage")) > 0, LastSetBlobTierTime = maxif(TimeGenerated, IsSuccess and OperationName == "SetBlobTier"), arg_max(LogTierTs, LogTierVal), arg_max(DestTierTs, DestTierVal) by BlobId, _ResourceId, SubscriptionId, ResourceGroup, AccountName, ContainerName, BlobPath;\nlet BlockSums = BlobScoped | where StatusCode in ("200", "201", "202") and OperationName in ("PutBlock", "AppendFile") | join kind=inner (BlobAgg | where isnotnull(LastBlockCommitTime) | project BlobId, LastBlockCommitTime) on BlobId | where TimeGenerated <= LastBlockCommitTime | summarize BlockSessionBytes = sum(UploadBytes) by BlobId;\nlet ScoredBlobs = BlobAgg\n| where SuccessfulOpCount > 0\n| join kind=leftouter BlockSums on BlobId | join kind=leftouter AccountSpan on _ResourceId | join kind=leftouter AccountMeta on _ResourceId\n| where not(isnotnull(LastDeleteTime) and (isnull(LastMutatingWriteTime) or LastDeleteTime > LastMutatingWriteTime))\n| extend EffectiveRedundancy = case(ArgSku has "ZRS", "ZRS", ArgSku has "GRS", "GRS", ArgSku has "LRS", "LRS", DefaultRedundancy), IsUnsupportedConfig = (ArgSku startswith "Premium" or LogTierVal =~ "Premium" or ArgKind =~ "Storage" or HasAppendOrPage)\n| extend ValidPutBlob = isnotnull(LastPutBlobTime) and (isnull(LastMutatingWriteTime) or LastPutBlobTime >= LastMutatingWriteTime), ValidFullRead = isnotnull(LastFullReadTime) and (isnull(LastMutatingWriteTime) or LastFullReadTime >= LastMutatingWriteTime), ValidFlushPos = isnotnull(LastFlushPosTime) and (isnull(LastMutatingWriteTime) or LastFlushPosTime >= LastMutatingWriteTime), ValidBlockSession = isnotnull(LastBlockCommitTime) and coalesce(BlockSessionBytes, long(0)) > 0 and BlockCommitCount == 1 and not(HasPutBlockFromUrl) and (isnull(LastMutatingWriteTime) or LastBlockCommitTime >= LastMutatingWriteTime)\n| extend SizeBytes = case(ValidFullRead and ValidPutBlob and LastFullReadTime >= LastPutBlobTime, todouble(FullReadVal), ValidPutBlob, todouble(PutBlobVal), ValidFullRead, todouble(FullReadVal), ValidFlushPos, todouble(FlushPosVal), ValidBlockSession, todouble(BlockSessionBytes), IncludeAssumedEstimates, round(AssumedBlobSizeGB * exp2(30), 0), real(null))\n| extend SizeEstimationMethod = case(ValidFullRead and ValidPutBlob and LastFullReadTime >= LastPutBlobTime, "FullGetBlob200", ValidPutBlob, "FullPutBlob201", ValidFullRead, "FullGetBlob200", ValidFlushPos, "ADLSFlushPosition", ValidBlockSession, "BlockUploadSessionSum", IncludeAssumedEstimates, "UserAssumedSize", "Unknown")\n| extend SizeConf = case(SizeEstimationMethod in ("FullGetBlob200","FullPutBlob201","ADLSFlushPosition"), "High", SizeEstimationMethod == "BlockUploadSessionSum", "Medium", SizeEstimationMethod == "UserAssumedSize", "Low", "Insufficient Data")\n| extend HasUnresolvedSetBlobTier = isnotnull(LastSetBlobTierTime) and isempty(DestTierVal) and (isnull(LastMutatingWriteTime) or LastSetBlobTierTime > LastMutatingWriteTime)\n| extend ObservedTier = case(IsUnsupportedConfig, "Premium", DestTierVal in~ ("Hot","Cool","Cold","Archive"), strcat(toupper(substring(DestTierVal,0,1)), tolower(substring(DestTierVal,1))), HasUnresolvedSetBlobTier, "Unknown", LogTierVal in~ ("Hot","Cool","Cold","Archive"), strcat(toupper(substring(LogTierVal,0,1)), tolower(substring(LogTierVal,1))), ArgDefaultTier in~ ("Hot","Cool","Cold"), strcat(toupper(substring(ArgDefaultTier,0,1)), tolower(substring(ArgDefaultTier,1))), "Unknown")\n| extend TierConf = case(isnotempty(DestTierVal) or (not(HasUnresolvedSetBlobTier) and isnotempty(ArgDefaultTier) and LogTierVal =~ ArgDefaultTier), "High", not(HasUnresolvedSetBlobTier) and ObservedTier in ("Hot","Cool","Cold"), "Medium", "Insufficient Data")\n| where IncludeUnknownTier or ObservedTier != "Unknown"\n| join kind=leftouter PricingByRed on EffectiveRedundancy\n| extend SizeGB = SizeBytes / exp2(30), Factor = 30.4375 / coalesce(ObservationDays, RequestedDays)\n| extend pR = todouble(ReadOps)*Factor, pW = todouble(WriteOps)*Factor, pO = todouble(OtherOps)*Factor, pRetGB = (todouble(ReadBytes)/exp2(30))*Factor\n| extend HotCost = iff(isnull(SizeGB), real(null), (SizeGB*HotCap)+((pR/10000.0)*HotR)+((pW/10000.0)*HotW)+((pO/10000.0)*HotO)+(pRetGB*HotRet)), CoolCost = iff(isnull(SizeGB), real(null), (SizeGB*CoolCap)+((pR/10000.0)*CoolR)+((pW/10000.0)*CoolW)+((pO/10000.0)*CoolO)+(pRetGB*CoolRet)), ColdCost = iff(isnull(SizeGB), real(null), (SizeGB*ColdCap)+((pR/10000.0)*ColdR)+((pW/10000.0)*ColdW)+((pO/10000.0)*ColdO)+(pRetGB*ColdRet)), ArchElig = IncludeArchive and coalesce(ArchSupported, false) and not(IsUnsupportedConfig)\n| extend ArchCost = iff(not(ArchElig) or isnull(SizeGB), real(null), (SizeGB*ArchCap)+((pR/10000.0)*ArchR)+((pW/10000.0)*ArchW)+((pO/10000.0)*ArchO)+(pRetGB*ArchRet))\n| extend CurrentCost = case(ObservedTier=="Hot", HotCost, ObservedTier=="Cool", CoolCost, ObservedTier=="Cold", ColdCost, ObservedTier=="Archive", ArchCost, real(null)), SrcRank = case(ObservedTier=="Hot", 1, ObservedTier=="Cool", 2, ObservedTier=="Cold", 3, ObservedTier=="Archive", 4, 0)\n| extend SrcMinRet = case(ObservedTier=="Cool" and ArgKind !~ "BlobStorage", CoolMinDays, ObservedTier=="Cold" and ArgKind !~ "BlobStorage", ColdMinDays, ObservedTier=="Archive", ArchMinDays, 0.0), SrcCap = case(ObservedTier=="Cool", CoolCap, ObservedTier=="Cold", ColdCap, ObservedTier=="Archive", ArchCap, 0.0), SrcRead10k = case(ObservedTier=="Hot", HotR, ObservedTier=="Cool", CoolR, ObservedTier=="Cold", ColdR, ObservedTier=="Archive", ArchR, 0.0), SrcRetrGB = case(ObservedTier=="Cool", CoolRet, ObservedTier=="Cold", ColdRet, ObservedTier=="Archive", ArchRet, 0.0)\n| extend DaysInTier = iff(isnotnull(LastTierEntryOrWriteTime), todouble(datetime_diff(\'second\', WindowEnd, LastTierEntryOrWriteTime))/86400.0, real(null))\n| extend EarlyDelDays = case(SrcMinRet <= 0.0, 0.0, isnotnull(DaysInTier), max_of(0.0, SrcMinRet - DaysInTier), 0.0), HasUnprovenEarlyDel = SrcMinRet > 0.0 and isnull(DaysInTier) and coalesce(RawSpanDays, 0.0) < SrcMinRet\n| extend EarlyPenalty = iff(isnull(SizeGB), 0.0, (EarlyDelDays / 30.4375) * SrcCap * SizeGB)\n| extend tHot = iff(ObservedTier=="Hot" or SrcRank==0 or isnull(SizeGB), 0.0, (SrcRead10k/10000.0)+(SizeGB*SrcRetrGB)+EarlyPenalty), tCool = iff(ObservedTier=="Cool" or SrcRank==0 or isnull(SizeGB), 0.0, iff(2 > SrcRank, (CoolW/10000.0)+EarlyPenalty, (SrcRead10k/10000.0)+(SizeGB*SrcRetrGB)+EarlyPenalty)), tCold = iff(ObservedTier=="Cold" or SrcRank==0 or isnull(SizeGB), 0.0, iff(3 > SrcRank, (ColdW/10000.0)+EarlyPenalty, (SrcRead10k/10000.0)+(SizeGB*SrcRetrGB)+EarlyPenalty)), tArch = iff(not(ArchElig) or ObservedTier=="Archive" or SrcRank==0 or isnull(SizeGB), 0.0, (ArchW/10000.0)+EarlyPenalty)\n| extend nHot = iff(ObservedTier=="Hot" or isnull(CurrentCost), real(-1e9), ((CurrentCost-HotCost)*ProjectionMonths)-tHot), nCool = iff(ObservedTier=="Cool" or isnull(CurrentCost), real(-1e9), ((CurrentCost-CoolCost)*ProjectionMonths)-tCool), nCold = iff(ObservedTier=="Cold" or isnull(CurrentCost), real(-1e9), ((CurrentCost-ColdCost)*ProjectionMonths)-tCold), nArch = iff(not(ArchElig) or ObservedTier=="Archive" or isnull(CurrentCost), real(-1e9), ((CurrentCost-ArchCost)*ProjectionMonths)-tArch)\n| extend BestNet = max_of(nHot, nCool, nCold, nArch)\n| extend BestTier = case(BestNet <= 0.0, ObservedTier, BestNet == nHot, "Hot", BestNet == nCool, "Cool", BestNet == nCold, "Cold", BestNet == nArch, "Archive", ObservedTier), LowestScenarioTier = case(isnull(SizeGB), "Unknown", HotCost <= CoolCost and HotCost <= ColdCost, "Hot", CoolCost <= HotCost and CoolCost <= ColdCost, "Cool", "Cold")\n| extend RecommendationConfidence = case(IsUnsupportedConfig, "Low", isnull(SizeGB), "Insufficient Data", ObservedTier == "Unknown" or SizeEstimationMethod == "UserAssumedSize", "Low", SizeConf == "High" and TierConf == "High" and coalesce(RawSpanDays, 0.0) >= 14.0 and not(HasUnprovenEarlyDel) and UnclassifiedOps == 0, "High", SizeConf in ("High","Medium") and TierConf in ("High","Medium"), "Medium", "Low")\n| extend CandCost = case(BestTier=="Hot", HotCost, BestTier=="Cool", CoolCost, BestTier=="Cold", ColdCost, BestTier=="Archive", ArchCost, CurrentCost), CandTrans = case(BestTier=="Hot", tHot, BestTier=="Cool", tCool, BestTier=="Cold", tCold, BestTier=="Archive", tArch, 0.0)\n| extend mSav = iff(isnull(CurrentCost), 0.0, CurrentCost - CandCost), mPct = iff(isnull(CurrentCost) or CurrentCost <= 0.0, 0.0, ((CurrentCost - CandCost) / CurrentCost) * 100.0)\n| extend Eligible = not(IsUnsupportedConfig) and isnotnull(SizeGB) and ObservedTier in ("Hot","Cool","Cold","Archive") and SizeEstimationMethod != "UserAssumedSize" and BestTier != ObservedTier and mSav >= MinimumMonthlySavings and mPct >= MinimumSavingsPercent and BestNet > 0.0 and ConfidenceRank(RecommendationConfidence) >= MinConfRank\n| extend RecommendedTier = case(IsUnsupportedConfig, ObservedTier, isnull(SizeGB), "Insufficient Data", ObservedTier == "Unknown" or SizeEstimationMethod == "UserAssumedSize", strcat(LowestScenarioTier, " (Scenario)"), Eligible, BestTier, ObservedTier)\n| extend DstRank = case(RecommendedTier=="Hot", 1, RecommendedTier=="Cool", 2, RecommendedTier=="Cold", 3, RecommendedTier=="Archive", 4, SrcRank)\n| extend RecommendationCategory = case(IsUnsupportedConfig, "Unsupported", isnull(SizeGB), "Insufficient Data", ObservedTier == "Unknown" or SizeEstimationMethod == "UserAssumedSize", "Scenario Only", Eligible and DstRank > SrcRank, "Down-Tiering", Eligible and DstRank < SrcRank, "Up-Tiering", "Retain Current Tier")\n| extend RecommendedEstimatedCost = iff(Eligible, CandCost, CurrentCost), RecurringMonthlySavings = iff(Eligible, mSav, 0.0), OneTimeTransitionCost = iff(Eligible, CandTrans, 0.0), ProjectedNetSavings = iff(Eligible, BestNet, 0.0)\n| extend SavingsPercentage = iff(Eligible and CurrentCost > 0.0, (RecurringMonthlySavings / CurrentCost) * 100.0, 0.0), PaybackMonths = iff(Eligible and RecurringMonthlySavings > 0.0, round(OneTimeTransitionCost / RecurringMonthlySavings, 2), real(null))\n| extend RemediationCli = iff(Eligible, strcat("az storage blob set-tier --account-name ", AccountName, " --container-name \\"", ContainerName, "\\" --name \\"", BlobPath, "\\" --tier ", RecommendedTier, " --auth-mode login"), "No tier change recommended")\n| extend RecommendationReason = case(IsUnsupportedConfig, "Unsupported configuration: Premium block blob, GPv1, or Append/Page blob does not support online SetBlobTier.", isnull(SizeGB), "Insufficient data because complete blob size could not be established from observed transactions.", ObservedTier == "Unknown", strcat("Scenario only: current tier unconfirmed; ", LowestScenarioTier, " has lowest hypothetical operating cost."), SizeEstimationMethod == "UserAssumedSize", strcat("Scenario only using assumed size; ", LowestScenarioTier, " is lowest cost."), RecommendationCategory == "Down-Tiering", strcat("Move from ", ObservedTier, " to ", RecommendedTier, " because observed retrieval activity (", tostring(round(pRetGB, 3)), " GiB/mo) is low and capacity savings exceed additional transaction and retrieval costs."), RecommendationCategory == "Up-Tiering", strcat("Move from ", ObservedTier, " to ", RecommendedTier, " because historical retrieval volume (", tostring(round(pRetGB, 2)), " GiB/mo) produces higher operating costs in ", ObservedTier, " than in ", RecommendedTier, "."), BestTier != ObservedTier and BestNet <= 0.0 and mSav > 0.0, strcat("Retain ", ObservedTier, " because one-time transition/early-deletion charges ($", tostring(round(CandTrans, 2)), ") exceed ", tostring(ProjectionMonths), "-month gross savings."), strcat("Retain ", ObservedTier, " because alternative tiers do not provide sufficient projected net savings."))\n| where (CurrentTierParam == "All" or ObservedTier == CurrentTierParam) and (RecTierParam == "All" or RecommendedTier startswith RecTierParam);\nlet NonBlob = ParsedAll\n| where isempty(BlobPath)\n| join kind=leftouter AccountSpan on _ResourceId\n| join kind=leftouter AccountMeta on _ResourceId\n| extend EffectiveRedundancy = case(ArgSku has "ZRS", "ZRS", ArgSku has "GRS", "GRS", DefaultRedundancy)\n| summarize ListOps = countif(IsBillableOp and BillingCategory == "List"), OtherOps = countif(IsBillableOp and BillingCategory != "List"), ObservationDays = take_any(ObservationDays) by _ResourceId, EffectiveRedundancy\n| join kind=leftouter (PricingByRed | project EffectiveRedundancy, ListPer10k, OtherPer10k = HotO) on EffectiveRedundancy\n| extend Factor = 30.4375 / coalesce(ObservationDays, RequestedDays)\n| summarize ListCost = sum(((todouble(ListOps)*Factor)/10000.0)*coalesce(ListPer10k,0.055)), AcctOtherCost = sum(((todouble(OtherOps)*Factor)/10000.0)*coalesce(OtherPer10k,0.0044));\nlet ListScalar = coalesce(toscalar(NonBlob | project ListCost), 0.0);\nlet AcctOtherScalar = coalesce(toscalar(NonBlob | project AcctOtherCost), 0.0);\nScoredBlobs\n| extend\n    CurrCap = case(ObservedTier=="Hot", SizeGB*HotCap, ObservedTier=="Cool", SizeGB*CoolCap, ObservedTier=="Cold", SizeGB*ColdCap, ObservedTier=="Archive", SizeGB*ArchCap, 0.0),\n    CurrRead = case(ObservedTier=="Hot", (pR/10000.0)*HotR, ObservedTier=="Cool", (pR/10000.0)*CoolR, ObservedTier=="Cold", (pR/10000.0)*ColdR, ObservedTier=="Archive", (pR/10000.0)*ArchR, 0.0),\n    CurrWrite = case(ObservedTier=="Hot", (pW/10000.0)*HotW, ObservedTier=="Cool", (pW/10000.0)*CoolW, ObservedTier=="Cold", (pW/10000.0)*ColdW, ObservedTier=="Archive", (pW/10000.0)*ArchW, 0.0),\n    CurrOther = case(ObservedTier=="Hot", (pO/10000.0)*HotO, ObservedTier=="Cool", (pO/10000.0)*CoolO, ObservedTier=="Cold", (pO/10000.0)*ColdO, ObservedTier=="Archive", (pO/10000.0)*ArchO, 0.0),\n    CurrRetr = case(ObservedTier=="Cool", pRetGB*CoolRet, ObservedTier=="Cold", pRetGB*ColdRet, ObservedTier=="Archive", pRetGB*ArchRet, 0.0),\n    OptTierEff = iff(Eligible, RecommendedTier, ObservedTier)\n| extend\n    OptCap = case(OptTierEff=="Hot", SizeGB*HotCap, OptTierEff=="Cool", SizeGB*CoolCap, OptTierEff=="Cold", SizeGB*ColdCap, OptTierEff=="Archive", SizeGB*ArchCap, 0.0),\n    OptRead = case(OptTierEff=="Hot", (pR/10000.0)*HotR, OptTierEff=="Cool", (pR/10000.0)*CoolR, OptTierEff=="Cold", (pR/10000.0)*ColdR, OptTierEff=="Archive", (pR/10000.0)*ArchR, 0.0),\n    OptWrite = case(OptTierEff=="Hot", (pW/10000.0)*HotW, OptTierEff=="Cool", (pW/10000.0)*CoolW, OptTierEff=="Cold", (pW/10000.0)*ColdW, OptTierEff=="Archive", (pW/10000.0)*ArchW, 0.0),\n    OptOther = case(OptTierEff=="Hot", (pO/10000.0)*HotO, OptTierEff=="Cool", (pO/10000.0)*CoolO, OptTierEff=="Cold", (pO/10000.0)*ColdO, OptTierEff=="Archive", (pO/10000.0)*ArchO, 0.0),\n    OptRetr = case(OptTierEff=="Cool", pRetGB*CoolRet, OptTierEff=="Cold", pRetGB*ColdRet, OptTierEff=="Archive", pRetGB*ArchRet, 0.0)\n| summarize\n    cCap = sum(coalesce(CurrCap,0.0)), oCap = sum(coalesce(OptCap,0.0)),\n    cRead = sum(coalesce(CurrRead,0.0)), oRead = sum(coalesce(OptRead,0.0)),\n    cWrite = sum(coalesce(CurrWrite,0.0)), oWrite = sum(coalesce(OptWrite,0.0)),\n    cOther = sum(coalesce(CurrOther,0.0)) + AcctOtherScalar, oOther = sum(coalesce(OptOther,0.0)) + AcctOtherScalar,\n    cRetr = sum(coalesce(CurrRetr,0.0)), oRetr = sum(coalesce(OptRetr,0.0))\n| mv-expand Row = pack_array(\n    pack("Component", "Capacity",           "CurrentMonthlyCost", round(cCap,4),       "OptimizedMonthlyCost", round(oCap,4)),\n    pack("Component", "Data Retrieval",     "CurrentMonthlyCost", round(cRetr,4),      "OptimizedMonthlyCost", round(oRetr,4)),\n    pack("Component", "Read Transactions",  "CurrentMonthlyCost", round(cRead,4),      "OptimizedMonthlyCost", round(oRead,4)),\n    pack("Component", "Write Transactions", "CurrentMonthlyCost", round(cWrite,4),     "OptimizedMonthlyCost", round(oWrite,4)),\n    pack("Component", "List Transactions",  "CurrentMonthlyCost", round(ListScalar,4), "OptimizedMonthlyCost", round(ListScalar,4)),\n    pack("Component", "Other Operations",   "CurrentMonthlyCost", round(cOther,4),     "OptimizedMonthlyCost", round(oOther,4))\n)\n| project Component = tostring(Row.Component), CurrentMonthlyCost = todouble(Row.CurrentMonthlyCost), OptimizedMonthlyCost = todouble(Row.OptimizedMonthlyCost), MonthlyDelta = round(todouble(Row.CurrentMonthlyCost) - todouble(Row.OptimizedMonthlyCost), 4)'
        size: 0
        title: 'Monthly Operating Cost Components ({Currency}/month)'
        timeContextFromParameter: 'ObservationPeriod'
        queryType: 0
        resourceType: 'microsoft.operationalinsights/workspaces'
        crossComponentResources: [
          '{Workspace}'
        ]
        visualization: 'table'
        showExportToExcel: true
        gridSettings: {
          formatters: [
            {
              columnMatch: '^(RecurringMonthlySavings|MonthlySavings|ProjectedNetSavings|ProjectedAnnualNetSavings|MonthlyDelta)$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'colors'
                thresholdsGrid: [
                  {
                    operator: '>'
                    thresholdValue: '0'
                    representation: 'green'
                  }
                  {
                    operator: '<'
                    thresholdValue: '0'
                    representation: 'redBright'
                  }
                  {
                    operator: 'Default'
                    representation: 'gray'
                  }
                ]
              }
              numberFormat: {
                unit: 0
                options: {
                  style: 'currency'
                  currency: 'USD'
                  minimumFractionDigits: 2
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^(CurrentMonthlyRetrievalCharges|OneTimeTransitionCost|TransitionCost)$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'colors'
                thresholdsGrid: [
                  {
                    operator: '>'
                    thresholdValue: '5'
                    representation: 'redBright'
                  }
                  {
                    operator: '>'
                    thresholdValue: '0.01'
                    representation: 'orange'
                  }
                  {
                    operator: 'Default'
                    representation: 'blue'
                  }
                ]
              }
              numberFormat: {
                unit: 0
                options: {
                  style: 'currency'
                  currency: 'USD'
                  minimumFractionDigits: 2
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^(CurrentMonthlyCost|OptimizedMonthlyCost|RecommendedMonthlyCost|CurrentEstimatedCost|RecommendedEstimatedCost|EstimatedHotCost|EstimatedCoolCost|EstimatedColdCost|WarmerMonthlyCost|ColderMonthlyCost)$'
              formatter: 0
              numberFormat: {
                unit: 0
                options: {
                  style: 'currency'
                  currency: 'USD'
                  minimumFractionDigits: 2
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^(CapacityPerGiBMonth|RetrievalPerGiB|ReadPer10k|WritePer10k|ListPer10k|OtherPer10k)$'
              formatter: 0
              numberFormat: {
                unit: 0
                options: {
                  style: 'currency'
                  currency: 'USD'
                  minimumFractionDigits: 4
                  maximumFractionDigits: 5
                }
              }
            }
            {
              columnMatch: '^(ObservedCapacityGiB|EstimatedCapacityGiB|EstimatedSizeGiB|MonthlyReadGiB|MonthlyRetrievedGiB|BreakEvenRetrievalGiB|SimulatedRetrievalGiB|RetrievedGiB)$'
              formatter: 0
              numberFormat: {
                unit: 0
                options: {
                  style: 'decimal'
                  useGrouping: true
                  minimumFractionDigits: 2
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^(SavingsPercentage|CoveragePct)$'
              formatter: 0
              numberFormat: {
                unit: 1
                options: {
                  style: 'decimal'
                  minimumFractionDigits: 1
                  maximumFractionDigits: 1
                }
              }
            }
            {
              columnMatch: '^(PaybackMonths|DaysSinceLastRead|ObservedSpanDays|RequestedDays)$'
              formatter: 0
              numberFormat: {
                unit: 0
                options: {
                  style: 'decimal'
                  useGrouping: true
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^(Blobs|ObservedBlobs|DownTier|UpTier|HighConf|ExcludedOrUnknown|ReadOps|WriteOps|ListOps|MonthlyReadOps|MonthlyWriteOps|MatchingBlobs|RowLimit|MinRetentionDays|TotalTransactions|UnknownSizeBlobs|UnknownTierBlobs|UnclassifiedTransactions|UnsupportedBlobs|SasTokensScrubbed|Transactions|Successful|Billable)$'
              formatter: 0
              numberFormat: {
                unit: 0
                options: {
                  style: 'decimal'
                  useGrouping: true
                  maximumFractionDigits: 0
                }
              }
            }
            {
              columnMatch: '^(CurrentTier|ObservedCurrentTier|RecommendedTier|Tier|EconomicalWinner|DefaultTier)$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'colors'
                thresholdsGrid: [
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Hot'
                    representation: 'orange'
                  }
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Cool'
                    representation: 'lightBlue'
                  }
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Cold'
                    representation: 'blue'
                  }
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Archive'
                    representation: 'purple'
                  }
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Premium'
                    representation: 'magenta'
                  }
                  {
                    operator: 'Default'
                    representation: 'gray'
                  }
                ]
              }
            }
            {
              columnMatch: '^(RecommendationConfidence|Confidence|CoverageConfidence)$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'icons'
                thresholdsGrid: [
                  {
                    operator: '=='
                    thresholdValue: 'High'
                    representation: 'success'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Medium'
                    representation: 'warning'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Low'
                    representation: 'orange'
                  }
                  {
                    operator: 'Default'
                    representation: 'unknown'
                  }
                ]
              }
            }
            {
              columnMatch: '^RecommendationCategory$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'colors'
                thresholdsGrid: [
                  {
                    operator: '=='
                    thresholdValue: 'Down-Tiering'
                    representation: 'green'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Up-Tiering'
                    representation: 'green'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Retain Current Tier'
                    representation: 'blue'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Scenario Only'
                    representation: 'orange'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Unsupported'
                    representation: 'redBright'
                  }
                  {
                    operator: 'Default'
                    representation: 'gray'
                  }
                ]
              }
            }
            {
              columnMatch: '^Supported$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'icons'
                thresholdsGrid: [
                  {
                    operator: '=='
                    thresholdValue: 'Supported'
                    representation: 'success'
                  }
                  {
                    operator: 'Default'
                    representation: 'disabled'
                  }
                ]
              }
            }
            {
              columnMatch: '^CompletenessStatus$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'icons'
                thresholdsGrid: [
                  {
                    operator: 'startsWith'
                    thresholdValue: 'COMPLETE'
                    representation: 'success'
                  }
                  {
                    operator: 'Default'
                    representation: 'warning'
                  }
                ]
              }
            }
            {
              columnMatch: '^(LastObservedRead|LastObservedWrite|EarliestLogUtc|LatestLogUtc)$'
              formatter: 6
              dateFormat: {
                showUtcTime: true
                formatName: 'shortDateTimePattern'
              }
            }
            {
              columnMatch: '^StorageAccountResourceId$'
              formatter: 13
              formatOptions: {
                linkColumn: 'AccountPortalUrl'
                linkTarget: 'Url'
                showIcon: true
              }
            }
            {
              columnMatch: '^(AccountPortalUrl|ContainerPortalUrl|RgPortalUrl|SubPortalUrl)$'
              formatter: 5
            }
          ]
          labelSettings: [
            {
              columnId: 'StorageAccountResourceId'
              label: 'Storage Account'
            }
            {
              columnId: 'Container'
              label: 'Container'
            }
            {
              columnId: 'BlobPath'
              label: 'Blob Path'
            }
            {
              columnId: 'AccountSku'
              label: 'Account SKU'
            }
            {
              columnId: 'DefaultTier'
              label: 'Default Tier'
            }
            {
              columnId: 'UsedCapacityBytes'
              label: 'Used Capacity (Avg)'
            }
            {
              columnId: 'TotalTransactions'
              label: 'Total Transactions'
            }
            {
              columnId: 'CurrentTier'
              label: 'Current Tier'
            }
            {
              columnId: 'ObservedCurrentTier'
              label: 'Current Tier'
            }
            {
              columnId: 'RecommendedTier'
              label: 'Recommended Tier'
            }
            {
              columnId: 'RecommendationCategory'
              label: 'Action Category'
            }
            {
              columnId: 'Blobs'
              label: 'Active Blobs'
            }
            {
              columnId: 'ObservedBlobs'
              label: 'Active Blobs'
            }
            {
              columnId: 'ObservedCapacityGiB'
              label: 'Capacity (GiB)'
            }
            {
              columnId: 'EstimatedCapacityGiB'
              label: 'Capacity (GiB)'
            }
            {
              columnId: 'EstimatedSizeGiB'
              label: 'Size (GiB)'
            }
            {
              columnId: 'SizeEstimationMethod'
              label: 'Size Method'
            }
            {
              columnId: 'MonthlyReadGiB'
              label: 'Monthly Read (GiB)'
            }
            {
              columnId: 'MonthlyRetrievedGiB'
              label: 'Monthly Read (GiB)'
            }
            {
              columnId: 'MonthlyReadOps'
              label: 'Monthly Read Ops'
            }
            {
              columnId: 'MonthlyWriteOps'
              label: 'Monthly Write Ops'
            }
            {
              columnId: 'ReadOps'
              label: 'Read Ops'
            }
            {
              columnId: 'WriteOps'
              label: 'Write Ops'
            }
            {
              columnId: 'ListOps'
              label: 'List Ops'
            }
            {
              columnId: 'CurrentMonthlyCost'
              label: 'Current ($/mo)'
            }
            {
              columnId: 'CurrentEstimatedCost'
              label: 'Current ($/mo)'
            }
            {
              columnId: 'OptimizedMonthlyCost'
              label: 'Optimized ($/mo)'
            }
            {
              columnId: 'RecommendedMonthlyCost'
              label: 'Recommended ($/mo)'
            }
            {
              columnId: 'RecommendedEstimatedCost'
              label: 'Recommended ($/mo)'
            }
            {
              columnId: 'MonthlySavings'
              label: 'Savings ($/mo)'
            }
            {
              columnId: 'RecurringMonthlySavings'
              label: 'Savings ($/mo)'
            }
            {
              columnId: 'MonthlyDelta'
              label: 'Monthly Savings ($/mo)'
            }
            {
              columnId: 'SavingsPercentage'
              label: 'Savings (%)'
            }
            {
              columnId: 'TransitionCost'
              label: 'Transition ($)'
            }
            {
              columnId: 'OneTimeTransitionCost'
              label: 'Transition ($)'
            }
            {
              columnId: 'CurrentMonthlyRetrievalCharges'
              label: 'Retrieval Bleed ($/mo)'
            }
            {
              columnId: 'ProjectedNetSavings'
              label: 'Net Savings ($)'
            }
            {
              columnId: 'ProjectedAnnualNetSavings'
              label: 'Net Savings ($)'
            }
            {
              columnId: 'PaybackMonths'
              label: 'Payback (Mo)'
            }
            {
              columnId: 'Confidence'
              label: 'Confidence'
            }
            {
              columnId: 'RecommendationConfidence'
              label: 'Confidence'
            }
            {
              columnId: 'CoverageConfidence'
              label: 'Coverage Confidence'
            }
            {
              columnId: 'RecommendedTierMix'
              label: 'Recommended Tier Mix'
            }
            {
              columnId: 'EstimatedHotCost'
              label: 'Hot ($/mo)'
            }
            {
              columnId: 'EstimatedCoolCost'
              label: 'Cool ($/mo)'
            }
            {
              columnId: 'EstimatedColdCost'
              label: 'Cold ($/mo)'
            }
            {
              columnId: 'LastObservedRead'
              label: 'Last Read (UTC)'
            }
            {
              columnId: 'LastObservedWrite'
              label: 'Last Write (UTC)'
            }
            {
              columnId: 'DaysSinceLastRead'
              label: 'Days Since Read'
            }
            {
              columnId: 'DownTier'
              label: 'Down-Tier Blobs'
            }
            {
              columnId: 'UpTier'
              label: 'Up-Tier Blobs'
            }
            {
              columnId: 'HighConf'
              label: 'High Confidence'
            }
            {
              columnId: 'ExcludedOrUnknown'
              label: 'Excluded / Unknown'
            }
            {
              columnId: 'ResourceGroup'
              label: 'Resource Group'
            }
            {
              columnId: 'Subscription'
              label: 'Subscription'
            }
            {
              columnId: 'RecommendationReason'
              label: 'Recommendation Rationale'
            }
            {
              columnId: 'RemediationCli'
              label: 'CLI Remediation Preview (Read-Only)'
            }
            {
              columnId: 'LifecyclePolicySnippet'
              label: 'Lifecycle Rule JSON (Read-Only Preview)'
            }
            {
              columnId: 'Component'
              label: 'Cost Component'
            }
            {
              columnId: 'MatchingBlobs'
              label: 'Matching Blobs'
            }
            {
              columnId: 'RowLimit'
              label: 'Row Limit'
            }
            {
              columnId: 'CompletenessStatus'
              label: 'Completeness Status'
            }
            {
              columnId: 'InactivityBucket'
              label: 'Read Inactivity Bucket'
            }
            {
              columnId: 'Comparison'
              label: 'Tier Comparison'
            }
            {
              columnId: 'BreakEvenRetrievalGiB'
              label: 'Break-Even Retrieval (GiB/mo)'
            }
            {
              columnId: 'SimulatedRetrievalGiB'
              label: 'Simulated Retrieval (GiB/mo)'
            }
            {
              columnId: 'WarmerMonthlyCost'
              label: 'Warmer Tier ($/mo)'
            }
            {
              columnId: 'ColderMonthlyCost'
              label: 'Colder Tier ($/mo)'
            }
            {
              columnId: 'EconomicalWinner'
              label: 'Recommended Tier'
            }
            {
              columnId: 'Tier'
              label: 'Access Tier'
            }
            {
              columnId: 'Supported'
              label: 'Availability'
            }
            {
              columnId: 'CapacityPerGiBMonth'
              label: 'Capacity ($/GiB-mo)'
            }
            {
              columnId: 'RetrievalPerGiB'
              label: 'Retrieval ($/GiB)'
            }
            {
              columnId: 'ReadPer10k'
              label: 'Read ($/10k)'
            }
            {
              columnId: 'WritePer10k'
              label: 'Write ($/10k)'
            }
            {
              columnId: 'ListPer10k'
              label: 'List ($/10k)'
            }
            {
              columnId: 'OtherPer10k'
              label: 'Other ($/10k)'
            }
            {
              columnId: 'MinRetentionDays'
              label: 'Min Retention (Days)'
            }
            {
              columnId: 'Region'
              label: 'Region'
            }
            {
              columnId: 'Redundancy'
              label: 'Redundancy'
            }
            {
              columnId: 'Currency'
              label: 'Currency'
            }
            {
              columnId: 'Unit'
              label: 'Billing Unit'
            }
            {
              columnId: 'EffectiveDate'
              label: 'Effective Date'
            }
            {
              columnId: 'PricingSource'
              label: 'Pricing Source'
            }
            {
              columnId: 'CoveragePct'
              label: 'Coverage (%)'
            }
            {
              columnId: 'ObservedSpanDays'
              label: 'Observed Span (Days)'
            }
            {
              columnId: 'RequestedDays'
              label: 'Window (Days)'
            }
            {
              columnId: 'UnknownSizeBlobs'
              label: 'Unknown Size'
            }
            {
              columnId: 'UnknownTierBlobs'
              label: 'Unknown Tier'
            }
            {
              columnId: 'UnclassifiedTransactions'
              label: 'Unclassified Ops'
            }
            {
              columnId: 'UnsupportedBlobs'
              label: 'Unsupported Blobs'
            }
            {
              columnId: 'SasTokensScrubbed'
              label: 'SAS URIs Scrubbed'
            }
            {
              columnId: 'EarliestLogUtc'
              label: 'Earliest Log (UTC)'
            }
            {
              columnId: 'LatestLogUtc'
              label: 'Latest Log (UTC)'
            }
            {
              columnId: 'OperationName'
              label: 'Operation Name'
            }
            {
              columnId: 'Category'
              label: 'Log Category'
            }
            {
              columnId: 'BillingCategory'
              label: 'Billing Category'
            }
            {
              columnId: 'Transactions'
              label: 'Total Ops'
            }
            {
              columnId: 'Successful'
              label: 'Successful Ops'
            }
            {
              columnId: 'Billable'
              label: 'Billable Ops'
            }
            {
              columnId: 'RetrievedGiB'
              label: 'Retrieved (GiB)'
            }
            {
              columnId: 'ColumnName'
              label: 'Column Name'
            }
            {
              columnId: 'ColumnType'
              label: 'Column Type'
            }
            {
              columnId: 'DataType'
              label: 'Data Type'
            }
          ]
          filter: true
        }
        exportToExcelOptions: 'visible'
      }
      name: 'sec3-cost-breakdown'
      customWidth: '58'
      conditionalVisibility: {
        parameterName: 'ActiveTab'
        comparison: 'isEqualTo'
        value: 'Overview'
      }
    }
    {
      'type': 3
      content: {
        version: 'KqlItem/1.0'
        query: 'let WindowStart = {ObservationPeriod:start};\nlet WindowEnd = {ObservationPeriod:end};\nlet RequestedDays = max_of(0.0417, todouble(datetime_diff(\'second\', WindowEnd, WindowStart)) / 86400.0);\nlet NormalizationFloorDays = coalesce(todouble(\'{NormalizationFloorDays:escape}\'), 1.0);\nlet RawSub = \'{Subscription:escape}\';\nlet SubFilter = split(RawSub, \',\');\nlet FilterAllSubs = isempty(RawSub) or RawSub == \'*\' or RawSub == \'value::all\' or set_has_element(SubFilter, \'*\') or set_has_element(SubFilter, \'value::all\');\nlet RawAcct = tolower(\'{StorageAccount:escape}\');\nlet AcctFilter = split(RawAcct, \',\');\nlet FilterAllAccts = isempty(RawAcct) or RawAcct == \'*\' or RawAcct == \'value::all\' or set_has_element(AcctFilter, \'*\') or set_has_element(AcctFilter, \'value::all\');\nlet RawCont = \'{Container:escape}\';\nlet ContFilter = split(RawCont, \',\');\nlet FilterAllConts = isempty(RawCont) or RawCont == \'*\' or RawCont == \'value::all\' or set_has_element(ContFilter, \'*\') or set_has_element(ContFilter, \'value::all\');\nlet RawBlobSearch = trim(@\'["\\s]+\', \'{BlobFilter:escape}\');\nlet BlobSearch = iff(RawBlobSearch == \'<unset>\', \'\', RawBlobSearch);\nlet CurrentTierParam = iff(isempty(\'{CurrentTier:escape}\'), \'All\', \'{CurrentTier:escape}\');\nlet RecTierParam = iff(isempty(\'{RecommendedTier:escape}\'), \'All\', \'{RecommendedTier:escape}\');\nlet DefaultRedundancy = iff(isempty(\'{Redundancy:escape}\'), \'LRS\', \'{Redundancy:escape}\');\nlet ProjectionMonths = max_of(1.0, coalesce(todouble(\'{ProjectionMonths:escape}\'), 12.0));\nlet MinimumMonthlySavings = max_of(0.0, coalesce(todouble(\'{MinimumMonthlySavings:escape}\'), 1.0));\nlet MinimumSavingsPercent = max_of(0.0, coalesce(todouble(\'{MinimumSavingsPercent:escape}\'), 10.0));\nlet MinimumConfidence = iff(isempty(\'{MinimumConfidence:escape}\'), \'Medium\', \'{MinimumConfidence:escape}\');\nlet MaximumResults = max_of(1, coalesce(toint(\'{MaximumResults:escape}\'), 1000));\nlet IncludeArchive = (\'{IncludeArchive:escape}\' == \'true\');\nlet IncludeUnknownTier = (\'{IncludeUnknownTier:escape}\' != \'false\');\nlet IncludeFailedOperations = (\'{IncludeFailedOperations:escape}\' != \'false\');\nlet IncludeAssumedEstimates = (\'{IncludeAssumedEstimates:escape}\' == \'true\');\nlet AssumedBlobSizeGB = max_of(0.001, coalesce(todouble(\'{AssumedBlobSizeGB:escape}\'), 1.0));\nlet CapParts = split(\'{CustomCapRates:escape}\', \',\');\nlet RetParts = split(\'{CustomRetrRates:escape}\', \',\');\nlet OvHotCap  = todouble(tostring(CapParts[0]));\nlet OvCoolCap = todouble(tostring(CapParts[1]));\nlet OvColdCap = todouble(tostring(CapParts[2]));\nlet OvCoolRet = todouble(tostring(RetParts[0]));\nlet OvColdRet = todouble(tostring(RetParts[1]));\nlet ConfidenceRank = (c: string) { case(c == "High", 3, c == "Medium", 2, c == "Low", 1, 0) };\nlet MinConfRank = ConfidenceRank(MinimumConfidence);\nlet AccountMeta = print s = \'{AccountMetadataCompact:escape}\'\n    | mv-expand Entry = split(s, \';\') to typeof(string)\n    | where isnotempty(Entry) and Entry contains \'~\'\n    | extend p = split(Entry, \'~\')\n    | project _ResourceId = tolower(tostring(p[0])), ArgDefaultTier = tostring(p[1]), ArgSku = tostring(p[2]), ArgKind = tostring(p[3]), ArgIsHns = tobool(p[4]), ArgTenantId = tostring(p[5]);\nlet MakePortalResUrl = (tid: string, resPath: string, suffix: string) { strcat(iff(isnotempty(tid), strcat("https://portal.azure.com/#@", tid, "/resource"), "https://portal.azure.com/#resource"), resPath, suffix) };\nlet MakeContainerUrl = (tid: string, acctId: string, contName: string) { strcat(iff(isnotempty(tid), strcat("https://portal.azure.com/#@", tid, "/view"), "https://portal.azure.com/#view"), "/Microsoft_Azure_Storage/ContainerMenuBlade/~/overview/storageAccountId/", replace_string(acctId, "/", "%2F"), "/path/", contName) };\nlet PricingByRed = datatable(EffectiveRedundancy:string, HotCap:real, HotW:real, HotR:real, HotO:real, HotRet:real, ListPer10k:real, CoolCap:real, CoolW:real, CoolR:real, CoolO:real, CoolRet:real, CoolMinDays:real, ColdCap:real, ColdW:real, ColdR:real, ColdO:real, ColdRet:real, ColdMinDays:real, ArchCap:real, ArchW:real, ArchR:real, ArchO:real, ArchRet:real, ArchMinDays:real, ArchSupported:bool)\n[\n    "LRS", 0.0208,0.055, 0.0044,0.0044,0.0,0.055,  0.0152,0.10, 0.01,  0.0044,0.01,30.0, 0.0036,0.18, 0.10, 0.0044,0.03,90.0, 0.00099,0.11,5.50,0.0044,0.02,180.0,true,\n    "ZRS", 0.0260,0.0688,0.0055,0.0055,0.0,0.0688, 0.0190,0.125,0.0125,0.0055,0.01,30.0, 0.0045,0.225,0.125,0.0055,0.03,90.0, 0.0,    0.0, 0.0, 0.0,   0.0, 180.0,false,\n    "GRS", 0.0458,0.11,  0.0044,0.0044,0.0,0.11,   0.0254,0.20, 0.01,  0.0044,0.01,30.0, 0.0081,0.36, 0.10, 0.0044,0.03,90.0, 0.00299,0.21,5.50,0.0044,0.02,180.0,true\n]\n| extend HotCap = coalesce(OvHotCap, HotCap), CoolCap = coalesce(OvCoolCap, CoolCap), ColdCap = coalesce(OvColdCap, ColdCap), CoolRet = coalesce(OvCoolRet, CoolRet), ColdRet = coalesce(OvColdRet, ColdRet);\nlet EmptyLogs = datatable(TimeGenerated:datetime, _ResourceId:string, _SubscriptionId:string, AccountName:string, Category:string, OperationName:string, ObjectKey:string, Uri:string, StatusCode:string, StatusText:string, AccessTier:string, ContentLengthHeader:long, RequestBodySize:long, ResponseBodySize:long, _BilledSize:real)[];\nlet LiveEvents = union isfuzzy=true EmptyLogs, (\n    StorageBlobLogs\n    | where TimeGenerated between (WindowStart .. WindowEnd)\n    | project TimeGenerated, _ResourceId = tostring(split(tolower(tostring(_ResourceId)), "/blobservices/")[0]), _SubscriptionId = tolower(tostring(column_ifexists("_SubscriptionId", ""))), AccountName = tostring(AccountName), Category = tostring(Category), OperationName = tostring(OperationName), ObjectKey = tostring(ObjectKey), Uri = tostring(Uri), StatusCode = tostring(StatusCode), StatusText = tostring(StatusText), AccessTier = tostring(column_ifexists("AccessTier", "")), DestinationAccessTier = tostring(column_ifexists("DestinationAccessTier", "")), ContentLengthHeader = tolong(column_ifexists("ContentLengthHeader", long(0))), RequestBodySize = tolong(RequestBodySize), ResponseBodySize = tolong(ResponseBodySize), _BilledSize = todouble(column_ifexists("_BilledSize", real(1200.0)))\n);\nlet RawEvents = LiveEvents\n| extend SubscriptionId = iff(isnotempty(_SubscriptionId), _SubscriptionId, tostring(split(_ResourceId, "/")[2])), ResourceGroup = tostring(split(_ResourceId, "/")[4]), AccountName = iff(isnotempty(AccountName), AccountName, tostring(split(_ResourceId, "/")[8])), DestinationAccessTier = tostring(column_ifexists("DestinationAccessTier", ""))\n| where (FilterAllSubs or SubscriptionId in (SubFilter) or strcat("/subscriptions/", SubscriptionId) in (SubFilter)) and (FilterAllAccts or _ResourceId in (AcctFilter) or tolower(AccountName) in (AcctFilter));\nlet AccountSpan = RawEvents | summarize E = min(TimeGenerated), L = max(TimeGenerated) by _ResourceId | extend RawSpanDays = todouble(datetime_diff(\'second\', L, E)) / 86400.0 | extend ObservationDays = max_of(NormalizationFloorDays, RawSpanDays);\nlet ParsedAll = RawEvents\n| extend HasSasToken = (Uri has "sig="), CleanKey = trim(@\'["\\s]+\', ObjectKey), ParsedUri = parse_url(Uri)\n| extend ResTypeParam = tolower(tostring(ParsedUri.["Query Parameters"].restype)), FlushPositionBytes = tolong(ParsedUri.["Query Parameters"].position), RawNoSlash = trim_start("/", CleanKey)\n| extend RelPath = iff(isnotempty(RawNoSlash) and isnotempty(AccountName) and tolower(RawNoSlash) startswith strcat(tolower(AccountName), "/"), substring(RawNoSlash, strlen(AccountName) + 1), iff(tolower(RawNoSlash) == tolower(AccountName), "", iff(isnotempty(RawNoSlash), RawNoSlash, trim_start("/", tostring(ParsedUri.Path)))))\n| extend SlashIdx = indexof(RelPath, "/")\n| extend RawContainer = iff(SlashIdx < 0, RelPath, substring(RelPath, 0, SlashIdx)), RawBlob = iff(SlashIdx < 0, "", substring(RelPath, SlashIdx + 1))\n| extend IsAccountOp = isempty(RawContainer) or OperationName in ("ListContainers","ListFilesystems","GetAccountInformation","GetBlobServiceProperties","SetBlobServiceProperties","GetBlobServiceStats","GetUserDelegationKey")\n| extend ContainerName = iff(IsAccountOp, "", url_decode(RawContainer))\n| where FilterAllConts or IsAccountOp or ContainerName in (ContFilter)\n| extend IsContainerOp = IsAccountOp or isempty(RawBlob) or ResTypeParam in ("container", "filesystem") or OperationName in ("ListBlobs","CreateContainer","DeleteContainer","RestoreContainer","FindBlobsByTags","ListFilesystemDir","ListFilesystemFile","GetContainerProperties","GetContainerMetadata","GetContainerACL","SetContainerMetadata","SetContainerACL","GetContainerServiceMetadata","SetContainerServiceMetadata","CreateFilesystem","DeleteFilesystem","GetFilesystemProperties","SetFilesystemProperties")\n| extend BlobPath = iff(IsContainerOp, "", url_decode(RawBlob))\n| where isempty(BlobSearch) or IsContainerOp or BlobPath contains BlobSearch\n| extend BillingCategory = case(\n    OperationName in ("GetBlob","QueryBlobContents","ReadFile","GetFileProperties","GetPathStatus","GetPathAccessControl"), "Read",\n    OperationName in ("PutBlob","PutBlobFromURL","PutBlock","PutBlockFromURL","PutBlockList","AppendBlock","AppendBlockThroughCopy","SealBlob","PutPage","CopyBlob","CopyBlobFromURL","UndeleteBlob","CreateFilesystem","SetFilesystemProperties","CreatePathFile","CreatePathDir","AppendFile","FlushFile","SetFileProperties","SetPathAccessControl","SetPathAccessControlRecursive","RenamePathFile","RenamePathDir"), "Write",\n    OperationName in ("ListBlobs","ListContainers","CreateContainer","RestoreContainer","FindBlobsByTags","ListFilesystems","ListFilesystemDir","ListFilesystemFile"), "List",\n    OperationName in ("GetBlobProperties","GetBlobMetadata","GetBlobTags","GetBlockList","SetBlobProperties","SetBlobMetadata","SetBlobTags","SetBlobExpiry","SnapshotBlob","AcquireBlobLease","RenewBlobLease","ReleaseBlobLease","BreakBlobLease","ChangeBlobLease","LeaseFile","AbortCopyBlob","IncrementalCopyBlob","GetAccountInformation","GetBlobServiceProperties","SetBlobServiceProperties","GetBlobServiceStats","GetUserDelegationKey","BlobPreflightRequest","GetContainerProperties","GetContainerMetadata","GetContainerACL","SetContainerMetadata","SetContainerACL","GetFilesystemProperties","AcquireContainerLease","RenewContainerLease","ReleaseContainerLease","BreakContainerLease","ChangeContainerLease","GetContainerServiceMetadata","SetContainerServiceMetadata"), "Other",\n    OperationName == "SetBlobTier", "TierChange",\n    OperationName in ("DeleteBlob","DeleteContainer","DeleteFile","DeleteDirectory","DeleteFilesystem"), "Free",\n    "Unclassified")\n| extend CountsRetrievalBytes = OperationName in ("GetBlob","QueryBlobContents","ReadFile")\n| extend IsSuccess = StatusCode in ("200", "201", "202", "204", "206", "304") or StatusText in~ ("Success", "PartialContent")\n| extend IsBillableOp = BillingCategory != "Free" and (IsSuccess or (IncludeFailedOperations and StatusCode startswith "4" and not(StatusCode in ("401", "403"))));\nlet BlobScoped = ParsedAll\n| where isnotempty(BlobPath) and not(ContainerName in ("$logs", "$blobchangefeed"))\n| extend BlobId = strcat(_ResourceId, "|", ContainerName, "|", BlobPath), UploadBytes = iff(ContentLengthHeader > 0, ContentLengthHeader, coalesce(RequestBodySize, long(0))), ExplicitBlobTier = iff(IsSuccess and OperationName in ("SetBlobTier","PutBlob","PutBlockList","CopyBlob","CopyBlobFromURL","FlushFile") and isnotempty(AccessTier), AccessTier, DestinationAccessTier)\n| extend PutBlobTs = iff(StatusCode == "201" and OperationName == "PutBlob" and UploadBytes > 0, TimeGenerated, datetime(1970-01-01)), PutBlobVal = iff(StatusCode == "201" and OperationName == "PutBlob" and UploadBytes > 0, UploadBytes, long(null)), FullReadTs = iff(StatusCode == "200" and StatusText !~ "PartialContent" and OperationName in ("GetBlob", "ReadFile") and ResponseBodySize > 0, TimeGenerated, datetime(1970-01-01)), FullReadVal = iff(StatusCode == "200" and StatusText !~ "PartialContent" and OperationName in ("GetBlob", "ReadFile") and ResponseBodySize > 0, ResponseBodySize, long(null)), FlushPosTs = iff(StatusCode in ("200", "201") and OperationName == "FlushFile" and FlushPositionBytes > 0, TimeGenerated, datetime(1970-01-01)), FlushPosVal = iff(StatusCode in ("200", "201") and OperationName == "FlushFile" and FlushPositionBytes > 0, FlushPositionBytes, long(null)), LogTierTs = iff(IsSuccess and isnotempty(AccessTier), TimeGenerated, datetime(1970-01-01)), LogTierVal = iff(IsSuccess and isnotempty(AccessTier), AccessTier, ""), DestTierTs = iff(IsSuccess and isnotempty(ExplicitBlobTier), TimeGenerated, datetime(1970-01-01)), DestTierVal = iff(IsSuccess and isnotempty(ExplicitBlobTier), ExplicitBlobTier, "");\nlet BlobAgg = BlobScoped\n| summarize SuccessfulOpCount = countif(IsSuccess), LastObservedRead = maxif(TimeGenerated, IsSuccess and BillingCategory == "Read"), LastObservedWrite = maxif(TimeGenerated, IsSuccess and BillingCategory == "Write"), ReadOps = countif(IsBillableOp and BillingCategory == "Read"), WriteOps = countif(IsBillableOp and BillingCategory == "Write"), OtherOps = countif(IsBillableOp and BillingCategory in ("Other", "TierChange", "Unclassified")), UnclassifiedOps = countif(BillingCategory == "Unclassified"), ReadBytes = sumif(coalesce(ResponseBodySize, long(0)), IsSuccess and CountsRetrievalBytes), LastDeleteTime = maxif(TimeGenerated, IsSuccess and OperationName in ("DeleteBlob", "DeleteFile")), LastMutatingWriteTime = maxif(TimeGenerated, IsSuccess and OperationName in ("PutBlob","PutBlobFromURL","PutBlockList","AppendBlock","AppendBlockThroughCopy","PutPage","CopyBlob","CopyBlobFromURL","FlushFile","RenamePathFile")), LastTierEntryOrWriteTime = maxif(TimeGenerated, IsSuccess and OperationName in ("PutBlob","PutBlobFromURL","PutBlockList","CopyBlob","CopyBlobFromURL","FlushFile","SetBlobTier")), LastPutBlobTime = maxif(TimeGenerated, StatusCode == "201" and OperationName == "PutBlob" and UploadBytes > 0), arg_max(PutBlobTs, PutBlobVal), LastFullReadTime = maxif(TimeGenerated, StatusCode == "200" and StatusText !~ "PartialContent" and OperationName in ("GetBlob", "ReadFile") and ResponseBodySize > 0), arg_max(FullReadTs, FullReadVal), LastFlushPosTime = maxif(TimeGenerated, StatusCode in ("200", "201") and OperationName == "FlushFile" and FlushPositionBytes > 0), arg_max(FlushPosTs, FlushPosVal), LastBlockCommitTime = maxif(TimeGenerated, StatusCode in ("200", "201") and OperationName in ("PutBlockList", "FlushFile")), BlockCommitCount = countif(StatusCode in ("200", "201") and OperationName in ("PutBlockList", "FlushFile")), HasPutBlockFromUrl = countif(IsSuccess and OperationName == "PutBlockFromURL") > 0, HasAppendOrPage = countif(IsSuccess and OperationName in ("AppendBlock","AppendBlockThroughCopy","SealBlob","PutPage")) > 0, LastSetBlobTierTime = maxif(TimeGenerated, IsSuccess and OperationName == "SetBlobTier"), arg_max(LogTierTs, LogTierVal), arg_max(DestTierTs, DestTierVal) by BlobId, _ResourceId, SubscriptionId, ResourceGroup, AccountName, ContainerName, BlobPath;\nlet BlockSums = BlobScoped | where StatusCode in ("200", "201", "202") and OperationName in ("PutBlock", "AppendFile") | join kind=inner (BlobAgg | where isnotnull(LastBlockCommitTime) | project BlobId, LastBlockCommitTime) on BlobId | where TimeGenerated <= LastBlockCommitTime | summarize BlockSessionBytes = sum(UploadBytes) by BlobId;\nlet ScoredBlobs = BlobAgg\n| where SuccessfulOpCount > 0\n| join kind=leftouter BlockSums on BlobId | join kind=leftouter AccountSpan on _ResourceId | join kind=leftouter AccountMeta on _ResourceId\n| where not(isnotnull(LastDeleteTime) and (isnull(LastMutatingWriteTime) or LastDeleteTime > LastMutatingWriteTime))\n| extend EffectiveRedundancy = case(ArgSku has "ZRS", "ZRS", ArgSku has "GRS", "GRS", ArgSku has "LRS", "LRS", DefaultRedundancy), IsUnsupportedConfig = (ArgSku startswith "Premium" or LogTierVal =~ "Premium" or ArgKind =~ "Storage" or HasAppendOrPage)\n| extend ValidPutBlob = isnotnull(LastPutBlobTime) and (isnull(LastMutatingWriteTime) or LastPutBlobTime >= LastMutatingWriteTime), ValidFullRead = isnotnull(LastFullReadTime) and (isnull(LastMutatingWriteTime) or LastFullReadTime >= LastMutatingWriteTime), ValidFlushPos = isnotnull(LastFlushPosTime) and (isnull(LastMutatingWriteTime) or LastFlushPosTime >= LastMutatingWriteTime), ValidBlockSession = isnotnull(LastBlockCommitTime) and coalesce(BlockSessionBytes, long(0)) > 0 and BlockCommitCount == 1 and not(HasPutBlockFromUrl) and (isnull(LastMutatingWriteTime) or LastBlockCommitTime >= LastMutatingWriteTime)\n| extend SizeBytes = case(ValidFullRead and ValidPutBlob and LastFullReadTime >= LastPutBlobTime, todouble(FullReadVal), ValidPutBlob, todouble(PutBlobVal), ValidFullRead, todouble(FullReadVal), ValidFlushPos, todouble(FlushPosVal), ValidBlockSession, todouble(BlockSessionBytes), IncludeAssumedEstimates, round(AssumedBlobSizeGB * exp2(30), 0), real(null))\n| extend SizeEstimationMethod = case(ValidFullRead and ValidPutBlob and LastFullReadTime >= LastPutBlobTime, "FullGetBlob200", ValidPutBlob, "FullPutBlob201", ValidFullRead, "FullGetBlob200", ValidFlushPos, "ADLSFlushPosition", ValidBlockSession, "BlockUploadSessionSum", IncludeAssumedEstimates, "UserAssumedSize", "Unknown")\n| extend SizeConf = case(SizeEstimationMethod in ("FullGetBlob200","FullPutBlob201","ADLSFlushPosition"), "High", SizeEstimationMethod == "BlockUploadSessionSum", "Medium", SizeEstimationMethod == "UserAssumedSize", "Low", "Insufficient Data")\n| extend HasUnresolvedSetBlobTier = isnotnull(LastSetBlobTierTime) and isempty(DestTierVal) and (isnull(LastMutatingWriteTime) or LastSetBlobTierTime > LastMutatingWriteTime)\n| extend ObservedTier = case(IsUnsupportedConfig, "Premium", DestTierVal in~ ("Hot","Cool","Cold","Archive"), strcat(toupper(substring(DestTierVal,0,1)), tolower(substring(DestTierVal,1))), HasUnresolvedSetBlobTier, "Unknown", LogTierVal in~ ("Hot","Cool","Cold","Archive"), strcat(toupper(substring(LogTierVal,0,1)), tolower(substring(LogTierVal,1))), ArgDefaultTier in~ ("Hot","Cool","Cold"), strcat(toupper(substring(ArgDefaultTier,0,1)), tolower(substring(ArgDefaultTier,1))), "Unknown")\n| extend TierConf = case(isnotempty(DestTierVal) or (not(HasUnresolvedSetBlobTier) and isnotempty(ArgDefaultTier) and LogTierVal =~ ArgDefaultTier), "High", not(HasUnresolvedSetBlobTier) and ObservedTier in ("Hot","Cool","Cold"), "Medium", "Insufficient Data")\n| where IncludeUnknownTier or ObservedTier != "Unknown"\n| join kind=leftouter PricingByRed on EffectiveRedundancy\n| extend SizeGB = SizeBytes / exp2(30), Factor = 30.4375 / coalesce(ObservationDays, RequestedDays)\n| extend pR = todouble(ReadOps)*Factor, pW = todouble(WriteOps)*Factor, pO = todouble(OtherOps)*Factor, pRetGB = (todouble(ReadBytes)/exp2(30))*Factor\n| extend HotCost = iff(isnull(SizeGB), real(null), (SizeGB*HotCap)+((pR/10000.0)*HotR)+((pW/10000.0)*HotW)+((pO/10000.0)*HotO)+(pRetGB*HotRet)), CoolCost = iff(isnull(SizeGB), real(null), (SizeGB*CoolCap)+((pR/10000.0)*CoolR)+((pW/10000.0)*CoolW)+((pO/10000.0)*CoolO)+(pRetGB*CoolRet)), ColdCost = iff(isnull(SizeGB), real(null), (SizeGB*ColdCap)+((pR/10000.0)*ColdR)+((pW/10000.0)*ColdW)+((pO/10000.0)*ColdO)+(pRetGB*ColdRet)), ArchElig = IncludeArchive and coalesce(ArchSupported, false) and not(IsUnsupportedConfig)\n| extend ArchCost = iff(not(ArchElig) or isnull(SizeGB), real(null), (SizeGB*ArchCap)+((pR/10000.0)*ArchR)+((pW/10000.0)*ArchW)+((pO/10000.0)*ArchO)+(pRetGB*ArchRet))\n| extend CurrentCost = case(ObservedTier=="Hot", HotCost, ObservedTier=="Cool", CoolCost, ObservedTier=="Cold", ColdCost, ObservedTier=="Archive", ArchCost, real(null)), SrcRank = case(ObservedTier=="Hot", 1, ObservedTier=="Cool", 2, ObservedTier=="Cold", 3, ObservedTier=="Archive", 4, 0)\n| extend SrcMinRet = case(ObservedTier=="Cool" and ArgKind !~ "BlobStorage", CoolMinDays, ObservedTier=="Cold" and ArgKind !~ "BlobStorage", ColdMinDays, ObservedTier=="Archive", ArchMinDays, 0.0), SrcCap = case(ObservedTier=="Cool", CoolCap, ObservedTier=="Cold", ColdCap, ObservedTier=="Archive", ArchCap, 0.0), SrcRead10k = case(ObservedTier=="Hot", HotR, ObservedTier=="Cool", CoolR, ObservedTier=="Cold", ColdR, ObservedTier=="Archive", ArchR, 0.0), SrcRetrGB = case(ObservedTier=="Cool", CoolRet, ObservedTier=="Cold", ColdRet, ObservedTier=="Archive", ArchRet, 0.0)\n| extend DaysInTier = iff(isnotnull(LastTierEntryOrWriteTime), todouble(datetime_diff(\'second\', WindowEnd, LastTierEntryOrWriteTime))/86400.0, real(null))\n| extend EarlyDelDays = case(SrcMinRet <= 0.0, 0.0, isnotnull(DaysInTier), max_of(0.0, SrcMinRet - DaysInTier), 0.0), HasUnprovenEarlyDel = SrcMinRet > 0.0 and isnull(DaysInTier) and coalesce(RawSpanDays, 0.0) < SrcMinRet\n| extend EarlyPenalty = iff(isnull(SizeGB), 0.0, (EarlyDelDays / 30.4375) * SrcCap * SizeGB)\n| extend tHot = iff(ObservedTier=="Hot" or SrcRank==0 or isnull(SizeGB), 0.0, (SrcRead10k/10000.0)+(SizeGB*SrcRetrGB)+EarlyPenalty), tCool = iff(ObservedTier=="Cool" or SrcRank==0 or isnull(SizeGB), 0.0, iff(2 > SrcRank, (CoolW/10000.0)+EarlyPenalty, (SrcRead10k/10000.0)+(SizeGB*SrcRetrGB)+EarlyPenalty)), tCold = iff(ObservedTier=="Cold" or SrcRank==0 or isnull(SizeGB), 0.0, iff(3 > SrcRank, (ColdW/10000.0)+EarlyPenalty, (SrcRead10k/10000.0)+(SizeGB*SrcRetrGB)+EarlyPenalty)), tArch = iff(not(ArchElig) or ObservedTier=="Archive" or SrcRank==0 or isnull(SizeGB), 0.0, (ArchW/10000.0)+EarlyPenalty)\n| extend nHot = iff(ObservedTier=="Hot" or isnull(CurrentCost), real(-1e9), ((CurrentCost-HotCost)*ProjectionMonths)-tHot), nCool = iff(ObservedTier=="Cool" or isnull(CurrentCost), real(-1e9), ((CurrentCost-CoolCost)*ProjectionMonths)-tCool), nCold = iff(ObservedTier=="Cold" or isnull(CurrentCost), real(-1e9), ((CurrentCost-ColdCost)*ProjectionMonths)-tCold), nArch = iff(not(ArchElig) or ObservedTier=="Archive" or isnull(CurrentCost), real(-1e9), ((CurrentCost-ArchCost)*ProjectionMonths)-tArch)\n| extend BestNet = max_of(nHot, nCool, nCold, nArch)\n| extend BestTier = case(BestNet <= 0.0, ObservedTier, BestNet == nHot, "Hot", BestNet == nCool, "Cool", BestNet == nCold, "Cold", BestNet == nArch, "Archive", ObservedTier), LowestScenarioTier = case(isnull(SizeGB), "Unknown", HotCost <= CoolCost and HotCost <= ColdCost, "Hot", CoolCost <= HotCost and CoolCost <= ColdCost, "Cool", "Cold")\n| extend RecommendationConfidence = case(IsUnsupportedConfig, "Low", isnull(SizeGB), "Insufficient Data", ObservedTier == "Unknown" or SizeEstimationMethod == "UserAssumedSize", "Low", SizeConf == "High" and TierConf == "High" and coalesce(RawSpanDays, 0.0) >= 14.0 and not(HasUnprovenEarlyDel) and UnclassifiedOps == 0, "High", SizeConf in ("High","Medium") and TierConf in ("High","Medium"), "Medium", "Low")\n| extend CandCost = case(BestTier=="Hot", HotCost, BestTier=="Cool", CoolCost, BestTier=="Cold", ColdCost, BestTier=="Archive", ArchCost, CurrentCost), CandTrans = case(BestTier=="Hot", tHot, BestTier=="Cool", tCool, BestTier=="Cold", tCold, BestTier=="Archive", tArch, 0.0)\n| extend mSav = iff(isnull(CurrentCost), 0.0, CurrentCost - CandCost), mPct = iff(isnull(CurrentCost) or CurrentCost <= 0.0, 0.0, ((CurrentCost - CandCost) / CurrentCost) * 100.0)\n| extend Eligible = not(IsUnsupportedConfig) and isnotnull(SizeGB) and ObservedTier in ("Hot","Cool","Cold","Archive") and SizeEstimationMethod != "UserAssumedSize" and BestTier != ObservedTier and mSav >= MinimumMonthlySavings and mPct >= MinimumSavingsPercent and BestNet > 0.0 and ConfidenceRank(RecommendationConfidence) >= MinConfRank\n| extend RecommendedTier = case(IsUnsupportedConfig, ObservedTier, isnull(SizeGB), "Insufficient Data", ObservedTier == "Unknown" or SizeEstimationMethod == "UserAssumedSize", strcat(LowestScenarioTier, " (Scenario)"), Eligible, BestTier, ObservedTier)\n| extend DstRank = case(RecommendedTier=="Hot", 1, RecommendedTier=="Cool", 2, RecommendedTier=="Cold", 3, RecommendedTier=="Archive", 4, SrcRank)\n| extend RecommendationCategory = case(IsUnsupportedConfig, "Unsupported", isnull(SizeGB), "Insufficient Data", ObservedTier == "Unknown" or SizeEstimationMethod == "UserAssumedSize", "Scenario Only", Eligible and DstRank > SrcRank, "Down-Tiering", Eligible and DstRank < SrcRank, "Up-Tiering", "Retain Current Tier")\n| extend RecommendedEstimatedCost = iff(Eligible, CandCost, CurrentCost), RecurringMonthlySavings = iff(Eligible, mSav, 0.0), OneTimeTransitionCost = iff(Eligible, CandTrans, 0.0), ProjectedNetSavings = iff(Eligible, BestNet, 0.0)\n| extend SavingsPercentage = iff(Eligible and CurrentCost > 0.0, (RecurringMonthlySavings / CurrentCost) * 100.0, 0.0), PaybackMonths = iff(Eligible and RecurringMonthlySavings > 0.0, round(OneTimeTransitionCost / RecurringMonthlySavings, 2), real(null))\n| extend RemediationCli = iff(Eligible, strcat("az storage blob set-tier --account-name ", AccountName, " --container-name \\"", ContainerName, "\\" --name \\"", BlobPath, "\\" --tier ", RecommendedTier, " --auth-mode login"), "No tier change recommended")\n| extend RecommendationReason = case(IsUnsupportedConfig, "Unsupported configuration: Premium block blob, GPv1, or Append/Page blob does not support online SetBlobTier.", isnull(SizeGB), "Insufficient data because complete blob size could not be established from observed transactions.", ObservedTier == "Unknown", strcat("Scenario only: current tier unconfirmed; ", LowestScenarioTier, " has lowest hypothetical operating cost."), SizeEstimationMethod == "UserAssumedSize", strcat("Scenario only using assumed size; ", LowestScenarioTier, " is lowest cost."), RecommendationCategory == "Down-Tiering", strcat("Move from ", ObservedTier, " to ", RecommendedTier, " because observed retrieval activity (", tostring(round(pRetGB, 3)), " GiB/mo) is low and capacity savings exceed additional transaction and retrieval costs."), RecommendationCategory == "Up-Tiering", strcat("Move from ", ObservedTier, " to ", RecommendedTier, " because historical retrieval volume (", tostring(round(pRetGB, 2)), " GiB/mo) produces higher operating costs in ", ObservedTier, " than in ", RecommendedTier, "."), BestTier != ObservedTier and BestNet <= 0.0 and mSav > 0.0, strcat("Retain ", ObservedTier, " because one-time transition/early-deletion charges ($", tostring(round(CandTrans, 2)), ") exceed ", tostring(ProjectionMonths), "-month gross savings."), strcat("Retain ", ObservedTier, " because alternative tiers do not provide sufficient projected net savings."))\n| where (CurrentTierParam == "All" or ObservedTier == CurrentTierParam) and (RecTierParam == "All" or RecommendedTier startswith RecTierParam);\nScoredBlobs\n| extend\n    CurrCap = case(ObservedTier=="Hot", SizeGB*HotCap, ObservedTier=="Cool", SizeGB*CoolCap, ObservedTier=="Cold", SizeGB*ColdCap, ObservedTier=="Archive", SizeGB*ArchCap, 0.0),\n    CurrRetr = case(ObservedTier=="Cool", pRetGB*CoolRet, ObservedTier=="Cold", pRetGB*ColdRet, ObservedTier=="Archive", pRetGB*ArchRet, 0.0),\n    CurrTx = case(ObservedTier=="Hot", (pR/10000.0)*HotR+(pW/10000.0)*HotW+(pO/10000.0)*HotO, ObservedTier=="Cool", (pR/10000.0)*CoolR+(pW/10000.0)*CoolW+(pO/10000.0)*CoolO, ObservedTier=="Cold", (pR/10000.0)*ColdR+(pW/10000.0)*ColdW+(pO/10000.0)*ColdO, 0.0),\n    OptTierEff = iff(Eligible, RecommendedTier, ObservedTier)\n| extend\n    OptCap = case(OptTierEff=="Hot", SizeGB*HotCap, OptTierEff=="Cool", SizeGB*CoolCap, OptTierEff=="Cold", SizeGB*ColdCap, OptTierEff=="Archive", SizeGB*ArchCap, 0.0),\n    OptRetr = case(OptTierEff=="Cool", pRetGB*CoolRet, OptTierEff=="Cold", pRetGB*ColdRet, OptTierEff=="Archive", pRetGB*ArchRet, 0.0),\n    OptTx = case(OptTierEff=="Hot", (pR/10000.0)*HotR+(pW/10000.0)*HotW+(pO/10000.0)*HotO, OptTierEff=="Cool", (pR/10000.0)*CoolR+(pW/10000.0)*CoolW+(pO/10000.0)*CoolO, OptTierEff=="Cold", (pR/10000.0)*ColdR+(pW/10000.0)*ColdW+(pO/10000.0)*ColdO, 0.0)\n| summarize cCap = sum(coalesce(CurrCap,0.0)), oCap = sum(coalesce(OptCap,0.0)), cRetr = sum(coalesce(CurrRetr,0.0)), oRetr = sum(coalesce(OptRetr,0.0)), cTx = sum(coalesce(CurrTx,0.0)), oTx = sum(coalesce(OptTx,0.0))\n| mv-expand Row = pack_array(\n    pack("Category", "Capacity",       "CurrentCost", round(cCap,4),  "OptimizedCost", round(oCap,4)),\n    pack("Category", "Data Retrieval", "CurrentCost", round(cRetr,4), "OptimizedCost", round(oRetr,4)),\n    pack("Category", "Transactions",   "CurrentCost", round(cTx,4),   "OptimizedCost", round(oTx,4))\n)\n| project Category = tostring(Row.Category), CurrentCost = todouble(Row.CurrentCost), OptimizedCost = todouble(Row.OptimizedCost)'
        size: 1
        title: 'Current vs. Optimized Monthly Cost by Component'
        timeContextFromParameter: 'ObservationPeriod'
        queryType: 0
        resourceType: 'microsoft.operationalinsights/workspaces'
        crossComponentResources: [
          '{Workspace}'
        ]
        visualization: 'barchart'
        showExportToExcel: false
        chartSettings: {
          xAxis: 'Category'
          yAxis: [
            'CurrentCost'
            'OptimizedCost'
          ]
          seriesLabelSettings: [
            {
              seriesName: 'CurrentCost'
              label: 'Current Cost ($/mo)'
              color: 'blue'
            }
            {
              seriesName: 'OptimizedCost'
              label: 'Optimized Cost ($/mo)'
              color: 'green'
            }
          ]
        }
      }
      name: 'sec3-cost-chart'
      customWidth: '42'
      conditionalVisibility: {
        parameterName: 'ActiveTab'
        comparison: 'isEqualTo'
        value: 'Overview'
      }
    }
    {
      'type': 1
      content: {
        json: '## Section 4: Down-Tiering Opportunities (`Hot -> Cool`, `Hot -> Cold`, `Cool -> Cold`)\n*Blobs in warmer storage with low retrieval volume where capacity savings exceed cold transaction, retrieval, and write-transition charges. Includes read-only Azure CLI remediation commands.*'
      }
      name: 'sec4-header'
      conditionalVisibility: {
        parameterName: 'ActiveTab'
        comparison: 'isEqualTo'
        value: 'DownTiering'
      }
    }
    {
      'type': 3
      content: {
        version: 'KqlItem/1.0'
        query: 'let WindowStart = {ObservationPeriod:start};\nlet WindowEnd = {ObservationPeriod:end};\nlet RequestedDays = max_of(0.0417, todouble(datetime_diff(\'second\', WindowEnd, WindowStart)) / 86400.0);\nlet NormalizationFloorDays = coalesce(todouble(\'{NormalizationFloorDays:escape}\'), 1.0);\nlet RawSub = \'{Subscription:escape}\';\nlet SubFilter = split(RawSub, \',\');\nlet FilterAllSubs = isempty(RawSub) or RawSub == \'*\' or RawSub == \'value::all\' or set_has_element(SubFilter, \'*\') or set_has_element(SubFilter, \'value::all\');\nlet RawAcct = tolower(\'{StorageAccount:escape}\');\nlet AcctFilter = split(RawAcct, \',\');\nlet FilterAllAccts = isempty(RawAcct) or RawAcct == \'*\' or RawAcct == \'value::all\' or set_has_element(AcctFilter, \'*\') or set_has_element(AcctFilter, \'value::all\');\nlet RawCont = \'{Container:escape}\';\nlet ContFilter = split(RawCont, \',\');\nlet FilterAllConts = isempty(RawCont) or RawCont == \'*\' or RawCont == \'value::all\' or set_has_element(ContFilter, \'*\') or set_has_element(ContFilter, \'value::all\');\nlet RawBlobSearch = trim(@\'["\\s]+\', \'{BlobFilter:escape}\');\nlet BlobSearch = iff(RawBlobSearch == \'<unset>\', \'\', RawBlobSearch);\nlet CurrentTierParam = iff(isempty(\'{CurrentTier:escape}\'), \'All\', \'{CurrentTier:escape}\');\nlet RecTierParam = iff(isempty(\'{RecommendedTier:escape}\'), \'All\', \'{RecommendedTier:escape}\');\nlet DefaultRedundancy = iff(isempty(\'{Redundancy:escape}\'), \'LRS\', \'{Redundancy:escape}\');\nlet ProjectionMonths = max_of(1.0, coalesce(todouble(\'{ProjectionMonths:escape}\'), 12.0));\nlet MinimumMonthlySavings = max_of(0.0, coalesce(todouble(\'{MinimumMonthlySavings:escape}\'), 1.0));\nlet MinimumSavingsPercent = max_of(0.0, coalesce(todouble(\'{MinimumSavingsPercent:escape}\'), 10.0));\nlet MinimumConfidence = iff(isempty(\'{MinimumConfidence:escape}\'), \'Medium\', \'{MinimumConfidence:escape}\');\nlet MaximumResults = max_of(1, coalesce(toint(\'{MaximumResults:escape}\'), 1000));\nlet IncludeArchive = (\'{IncludeArchive:escape}\' == \'true\');\nlet IncludeUnknownTier = (\'{IncludeUnknownTier:escape}\' != \'false\');\nlet IncludeFailedOperations = (\'{IncludeFailedOperations:escape}\' != \'false\');\nlet IncludeAssumedEstimates = (\'{IncludeAssumedEstimates:escape}\' == \'true\');\nlet AssumedBlobSizeGB = max_of(0.001, coalesce(todouble(\'{AssumedBlobSizeGB:escape}\'), 1.0));\nlet CapParts = split(\'{CustomCapRates:escape}\', \',\');\nlet RetParts = split(\'{CustomRetrRates:escape}\', \',\');\nlet OvHotCap  = todouble(tostring(CapParts[0]));\nlet OvCoolCap = todouble(tostring(CapParts[1]));\nlet OvColdCap = todouble(tostring(CapParts[2]));\nlet OvCoolRet = todouble(tostring(RetParts[0]));\nlet OvColdRet = todouble(tostring(RetParts[1]));\nlet ConfidenceRank = (c: string) { case(c == "High", 3, c == "Medium", 2, c == "Low", 1, 0) };\nlet MinConfRank = ConfidenceRank(MinimumConfidence);\nlet AccountMeta = print s = \'{AccountMetadataCompact:escape}\'\n    | mv-expand Entry = split(s, \';\') to typeof(string)\n    | where isnotempty(Entry) and Entry contains \'~\'\n    | extend p = split(Entry, \'~\')\n    | project _ResourceId = tolower(tostring(p[0])), ArgDefaultTier = tostring(p[1]), ArgSku = tostring(p[2]), ArgKind = tostring(p[3]), ArgIsHns = tobool(p[4]), ArgTenantId = tostring(p[5]);\nlet MakePortalResUrl = (tid: string, resPath: string, suffix: string) { strcat(iff(isnotempty(tid), strcat("https://portal.azure.com/#@", tid, "/resource"), "https://portal.azure.com/#resource"), resPath, suffix) };\nlet MakeContainerUrl = (tid: string, acctId: string, contName: string) { strcat(iff(isnotempty(tid), strcat("https://portal.azure.com/#@", tid, "/view"), "https://portal.azure.com/#view"), "/Microsoft_Azure_Storage/ContainerMenuBlade/~/overview/storageAccountId/", replace_string(acctId, "/", "%2F"), "/path/", contName) };\nlet PricingByRed = datatable(EffectiveRedundancy:string, HotCap:real, HotW:real, HotR:real, HotO:real, HotRet:real, ListPer10k:real, CoolCap:real, CoolW:real, CoolR:real, CoolO:real, CoolRet:real, CoolMinDays:real, ColdCap:real, ColdW:real, ColdR:real, ColdO:real, ColdRet:real, ColdMinDays:real, ArchCap:real, ArchW:real, ArchR:real, ArchO:real, ArchRet:real, ArchMinDays:real, ArchSupported:bool)\n[\n    "LRS", 0.0208,0.055, 0.0044,0.0044,0.0,0.055,  0.0152,0.10, 0.01,  0.0044,0.01,30.0, 0.0036,0.18, 0.10, 0.0044,0.03,90.0, 0.00099,0.11,5.50,0.0044,0.02,180.0,true,\n    "ZRS", 0.0260,0.0688,0.0055,0.0055,0.0,0.0688, 0.0190,0.125,0.0125,0.0055,0.01,30.0, 0.0045,0.225,0.125,0.0055,0.03,90.0, 0.0,    0.0, 0.0, 0.0,   0.0, 180.0,false,\n    "GRS", 0.0458,0.11,  0.0044,0.0044,0.0,0.11,   0.0254,0.20, 0.01,  0.0044,0.01,30.0, 0.0081,0.36, 0.10, 0.0044,0.03,90.0, 0.00299,0.21,5.50,0.0044,0.02,180.0,true\n]\n| extend HotCap = coalesce(OvHotCap, HotCap), CoolCap = coalesce(OvCoolCap, CoolCap), ColdCap = coalesce(OvColdCap, ColdCap), CoolRet = coalesce(OvCoolRet, CoolRet), ColdRet = coalesce(OvColdRet, ColdRet);\nlet EmptyLogs = datatable(TimeGenerated:datetime, _ResourceId:string, _SubscriptionId:string, AccountName:string, Category:string, OperationName:string, ObjectKey:string, Uri:string, StatusCode:string, StatusText:string, AccessTier:string, ContentLengthHeader:long, RequestBodySize:long, ResponseBodySize:long, _BilledSize:real)[];\nlet LiveEvents = union isfuzzy=true EmptyLogs, (\n    StorageBlobLogs\n    | where TimeGenerated between (WindowStart .. WindowEnd)\n    | project TimeGenerated, _ResourceId = tostring(split(tolower(tostring(_ResourceId)), "/blobservices/")[0]), _SubscriptionId = tolower(tostring(column_ifexists("_SubscriptionId", ""))), AccountName = tostring(AccountName), Category = tostring(Category), OperationName = tostring(OperationName), ObjectKey = tostring(ObjectKey), Uri = tostring(Uri), StatusCode = tostring(StatusCode), StatusText = tostring(StatusText), AccessTier = tostring(column_ifexists("AccessTier", "")), DestinationAccessTier = tostring(column_ifexists("DestinationAccessTier", "")), ContentLengthHeader = tolong(column_ifexists("ContentLengthHeader", long(0))), RequestBodySize = tolong(RequestBodySize), ResponseBodySize = tolong(ResponseBodySize), _BilledSize = todouble(column_ifexists("_BilledSize", real(1200.0)))\n);\nlet RawEvents = LiveEvents\n| extend SubscriptionId = iff(isnotempty(_SubscriptionId), _SubscriptionId, tostring(split(_ResourceId, "/")[2])), ResourceGroup = tostring(split(_ResourceId, "/")[4]), AccountName = iff(isnotempty(AccountName), AccountName, tostring(split(_ResourceId, "/")[8])), DestinationAccessTier = tostring(column_ifexists("DestinationAccessTier", ""))\n| where (FilterAllSubs or SubscriptionId in (SubFilter) or strcat("/subscriptions/", SubscriptionId) in (SubFilter)) and (FilterAllAccts or _ResourceId in (AcctFilter) or tolower(AccountName) in (AcctFilter));\nlet AccountSpan = RawEvents | summarize E = min(TimeGenerated), L = max(TimeGenerated) by _ResourceId | extend RawSpanDays = todouble(datetime_diff(\'second\', L, E)) / 86400.0 | extend ObservationDays = max_of(NormalizationFloorDays, RawSpanDays);\nlet ParsedAll = RawEvents\n| extend HasSasToken = (Uri has "sig="), CleanKey = trim(@\'["\\s]+\', ObjectKey), ParsedUri = parse_url(Uri)\n| extend ResTypeParam = tolower(tostring(ParsedUri.["Query Parameters"].restype)), FlushPositionBytes = tolong(ParsedUri.["Query Parameters"].position), RawNoSlash = trim_start("/", CleanKey)\n| extend RelPath = iff(isnotempty(RawNoSlash) and isnotempty(AccountName) and tolower(RawNoSlash) startswith strcat(tolower(AccountName), "/"), substring(RawNoSlash, strlen(AccountName) + 1), iff(tolower(RawNoSlash) == tolower(AccountName), "", iff(isnotempty(RawNoSlash), RawNoSlash, trim_start("/", tostring(ParsedUri.Path)))))\n| extend SlashIdx = indexof(RelPath, "/")\n| extend RawContainer = iff(SlashIdx < 0, RelPath, substring(RelPath, 0, SlashIdx)), RawBlob = iff(SlashIdx < 0, "", substring(RelPath, SlashIdx + 1))\n| extend IsAccountOp = isempty(RawContainer) or OperationName in ("ListContainers","ListFilesystems","GetAccountInformation","GetBlobServiceProperties","SetBlobServiceProperties","GetBlobServiceStats","GetUserDelegationKey")\n| extend ContainerName = iff(IsAccountOp, "", url_decode(RawContainer))\n| where FilterAllConts or IsAccountOp or ContainerName in (ContFilter)\n| extend IsContainerOp = IsAccountOp or isempty(RawBlob) or ResTypeParam in ("container", "filesystem") or OperationName in ("ListBlobs","CreateContainer","DeleteContainer","RestoreContainer","FindBlobsByTags","ListFilesystemDir","ListFilesystemFile","GetContainerProperties","GetContainerMetadata","GetContainerACL","SetContainerMetadata","SetContainerACL","GetContainerServiceMetadata","SetContainerServiceMetadata","CreateFilesystem","DeleteFilesystem","GetFilesystemProperties","SetFilesystemProperties")\n| extend BlobPath = iff(IsContainerOp, "", url_decode(RawBlob))\n| where isempty(BlobSearch) or IsContainerOp or BlobPath contains BlobSearch\n| extend BillingCategory = case(\n    OperationName in ("GetBlob","QueryBlobContents","ReadFile","GetFileProperties","GetPathStatus","GetPathAccessControl"), "Read",\n    OperationName in ("PutBlob","PutBlobFromURL","PutBlock","PutBlockFromURL","PutBlockList","AppendBlock","AppendBlockThroughCopy","SealBlob","PutPage","CopyBlob","CopyBlobFromURL","UndeleteBlob","CreateFilesystem","SetFilesystemProperties","CreatePathFile","CreatePathDir","AppendFile","FlushFile","SetFileProperties","SetPathAccessControl","SetPathAccessControlRecursive","RenamePathFile","RenamePathDir"), "Write",\n    OperationName in ("ListBlobs","ListContainers","CreateContainer","RestoreContainer","FindBlobsByTags","ListFilesystems","ListFilesystemDir","ListFilesystemFile"), "List",\n    OperationName in ("GetBlobProperties","GetBlobMetadata","GetBlobTags","GetBlockList","SetBlobProperties","SetBlobMetadata","SetBlobTags","SetBlobExpiry","SnapshotBlob","AcquireBlobLease","RenewBlobLease","ReleaseBlobLease","BreakBlobLease","ChangeBlobLease","LeaseFile","AbortCopyBlob","IncrementalCopyBlob","GetAccountInformation","GetBlobServiceProperties","SetBlobServiceProperties","GetBlobServiceStats","GetUserDelegationKey","BlobPreflightRequest","GetContainerProperties","GetContainerMetadata","GetContainerACL","SetContainerMetadata","SetContainerACL","GetFilesystemProperties","AcquireContainerLease","RenewContainerLease","ReleaseContainerLease","BreakContainerLease","ChangeContainerLease","GetContainerServiceMetadata","SetContainerServiceMetadata"), "Other",\n    OperationName == "SetBlobTier", "TierChange",\n    OperationName in ("DeleteBlob","DeleteContainer","DeleteFile","DeleteDirectory","DeleteFilesystem"), "Free",\n    "Unclassified")\n| extend CountsRetrievalBytes = OperationName in ("GetBlob","QueryBlobContents","ReadFile")\n| extend IsSuccess = StatusCode in ("200", "201", "202", "204", "206", "304") or StatusText in~ ("Success", "PartialContent")\n| extend IsBillableOp = BillingCategory != "Free" and (IsSuccess or (IncludeFailedOperations and StatusCode startswith "4" and not(StatusCode in ("401", "403"))));\nlet BlobScoped = ParsedAll\n| where isnotempty(BlobPath) and not(ContainerName in ("$logs", "$blobchangefeed"))\n| extend BlobId = strcat(_ResourceId, "|", ContainerName, "|", BlobPath), UploadBytes = iff(ContentLengthHeader > 0, ContentLengthHeader, coalesce(RequestBodySize, long(0))), ExplicitBlobTier = iff(IsSuccess and OperationName in ("SetBlobTier","PutBlob","PutBlockList","CopyBlob","CopyBlobFromURL","FlushFile") and isnotempty(AccessTier), AccessTier, DestinationAccessTier)\n| extend PutBlobTs = iff(StatusCode == "201" and OperationName == "PutBlob" and UploadBytes > 0, TimeGenerated, datetime(1970-01-01)), PutBlobVal = iff(StatusCode == "201" and OperationName == "PutBlob" and UploadBytes > 0, UploadBytes, long(null)), FullReadTs = iff(StatusCode == "200" and StatusText !~ "PartialContent" and OperationName in ("GetBlob", "ReadFile") and ResponseBodySize > 0, TimeGenerated, datetime(1970-01-01)), FullReadVal = iff(StatusCode == "200" and StatusText !~ "PartialContent" and OperationName in ("GetBlob", "ReadFile") and ResponseBodySize > 0, ResponseBodySize, long(null)), FlushPosTs = iff(StatusCode in ("200", "201") and OperationName == "FlushFile" and FlushPositionBytes > 0, TimeGenerated, datetime(1970-01-01)), FlushPosVal = iff(StatusCode in ("200", "201") and OperationName == "FlushFile" and FlushPositionBytes > 0, FlushPositionBytes, long(null)), LogTierTs = iff(IsSuccess and isnotempty(AccessTier), TimeGenerated, datetime(1970-01-01)), LogTierVal = iff(IsSuccess and isnotempty(AccessTier), AccessTier, ""), DestTierTs = iff(IsSuccess and isnotempty(ExplicitBlobTier), TimeGenerated, datetime(1970-01-01)), DestTierVal = iff(IsSuccess and isnotempty(ExplicitBlobTier), ExplicitBlobTier, "");\nlet BlobAgg = BlobScoped\n| summarize SuccessfulOpCount = countif(IsSuccess), LastObservedRead = maxif(TimeGenerated, IsSuccess and BillingCategory == "Read"), LastObservedWrite = maxif(TimeGenerated, IsSuccess and BillingCategory == "Write"), ReadOps = countif(IsBillableOp and BillingCategory == "Read"), WriteOps = countif(IsBillableOp and BillingCategory == "Write"), OtherOps = countif(IsBillableOp and BillingCategory in ("Other", "TierChange", "Unclassified")), UnclassifiedOps = countif(BillingCategory == "Unclassified"), ReadBytes = sumif(coalesce(ResponseBodySize, long(0)), IsSuccess and CountsRetrievalBytes), LastDeleteTime = maxif(TimeGenerated, IsSuccess and OperationName in ("DeleteBlob", "DeleteFile")), LastMutatingWriteTime = maxif(TimeGenerated, IsSuccess and OperationName in ("PutBlob","PutBlobFromURL","PutBlockList","AppendBlock","AppendBlockThroughCopy","PutPage","CopyBlob","CopyBlobFromURL","FlushFile","RenamePathFile")), LastTierEntryOrWriteTime = maxif(TimeGenerated, IsSuccess and OperationName in ("PutBlob","PutBlobFromURL","PutBlockList","CopyBlob","CopyBlobFromURL","FlushFile","SetBlobTier")), LastPutBlobTime = maxif(TimeGenerated, StatusCode == "201" and OperationName == "PutBlob" and UploadBytes > 0), arg_max(PutBlobTs, PutBlobVal), LastFullReadTime = maxif(TimeGenerated, StatusCode == "200" and StatusText !~ "PartialContent" and OperationName in ("GetBlob", "ReadFile") and ResponseBodySize > 0), arg_max(FullReadTs, FullReadVal), LastFlushPosTime = maxif(TimeGenerated, StatusCode in ("200", "201") and OperationName == "FlushFile" and FlushPositionBytes > 0), arg_max(FlushPosTs, FlushPosVal), LastBlockCommitTime = maxif(TimeGenerated, StatusCode in ("200", "201") and OperationName in ("PutBlockList", "FlushFile")), BlockCommitCount = countif(StatusCode in ("200", "201") and OperationName in ("PutBlockList", "FlushFile")), HasPutBlockFromUrl = countif(IsSuccess and OperationName == "PutBlockFromURL") > 0, HasAppendOrPage = countif(IsSuccess and OperationName in ("AppendBlock","AppendBlockThroughCopy","SealBlob","PutPage")) > 0, LastSetBlobTierTime = maxif(TimeGenerated, IsSuccess and OperationName == "SetBlobTier"), arg_max(LogTierTs, LogTierVal), arg_max(DestTierTs, DestTierVal) by BlobId, _ResourceId, SubscriptionId, ResourceGroup, AccountName, ContainerName, BlobPath;\nlet BlockSums = BlobScoped | where StatusCode in ("200", "201", "202") and OperationName in ("PutBlock", "AppendFile") | join kind=inner (BlobAgg | where isnotnull(LastBlockCommitTime) | project BlobId, LastBlockCommitTime) on BlobId | where TimeGenerated <= LastBlockCommitTime | summarize BlockSessionBytes = sum(UploadBytes) by BlobId;\nlet ScoredBlobs = BlobAgg\n| where SuccessfulOpCount > 0\n| join kind=leftouter BlockSums on BlobId | join kind=leftouter AccountSpan on _ResourceId | join kind=leftouter AccountMeta on _ResourceId\n| where not(isnotnull(LastDeleteTime) and (isnull(LastMutatingWriteTime) or LastDeleteTime > LastMutatingWriteTime))\n| extend EffectiveRedundancy = case(ArgSku has "ZRS", "ZRS", ArgSku has "GRS", "GRS", ArgSku has "LRS", "LRS", DefaultRedundancy), IsUnsupportedConfig = (ArgSku startswith "Premium" or LogTierVal =~ "Premium" or ArgKind =~ "Storage" or HasAppendOrPage)\n| extend ValidPutBlob = isnotnull(LastPutBlobTime) and (isnull(LastMutatingWriteTime) or LastPutBlobTime >= LastMutatingWriteTime), ValidFullRead = isnotnull(LastFullReadTime) and (isnull(LastMutatingWriteTime) or LastFullReadTime >= LastMutatingWriteTime), ValidFlushPos = isnotnull(LastFlushPosTime) and (isnull(LastMutatingWriteTime) or LastFlushPosTime >= LastMutatingWriteTime), ValidBlockSession = isnotnull(LastBlockCommitTime) and coalesce(BlockSessionBytes, long(0)) > 0 and BlockCommitCount == 1 and not(HasPutBlockFromUrl) and (isnull(LastMutatingWriteTime) or LastBlockCommitTime >= LastMutatingWriteTime)\n| extend SizeBytes = case(ValidFullRead and ValidPutBlob and LastFullReadTime >= LastPutBlobTime, todouble(FullReadVal), ValidPutBlob, todouble(PutBlobVal), ValidFullRead, todouble(FullReadVal), ValidFlushPos, todouble(FlushPosVal), ValidBlockSession, todouble(BlockSessionBytes), IncludeAssumedEstimates, round(AssumedBlobSizeGB * exp2(30), 0), real(null))\n| extend SizeEstimationMethod = case(ValidFullRead and ValidPutBlob and LastFullReadTime >= LastPutBlobTime, "FullGetBlob200", ValidPutBlob, "FullPutBlob201", ValidFullRead, "FullGetBlob200", ValidFlushPos, "ADLSFlushPosition", ValidBlockSession, "BlockUploadSessionSum", IncludeAssumedEstimates, "UserAssumedSize", "Unknown")\n| extend SizeConf = case(SizeEstimationMethod in ("FullGetBlob200","FullPutBlob201","ADLSFlushPosition"), "High", SizeEstimationMethod == "BlockUploadSessionSum", "Medium", SizeEstimationMethod == "UserAssumedSize", "Low", "Insufficient Data")\n| extend HasUnresolvedSetBlobTier = isnotnull(LastSetBlobTierTime) and isempty(DestTierVal) and (isnull(LastMutatingWriteTime) or LastSetBlobTierTime > LastMutatingWriteTime)\n| extend ObservedTier = case(IsUnsupportedConfig, "Premium", DestTierVal in~ ("Hot","Cool","Cold","Archive"), strcat(toupper(substring(DestTierVal,0,1)), tolower(substring(DestTierVal,1))), HasUnresolvedSetBlobTier, "Unknown", LogTierVal in~ ("Hot","Cool","Cold","Archive"), strcat(toupper(substring(LogTierVal,0,1)), tolower(substring(LogTierVal,1))), ArgDefaultTier in~ ("Hot","Cool","Cold"), strcat(toupper(substring(ArgDefaultTier,0,1)), tolower(substring(ArgDefaultTier,1))), "Unknown")\n| extend TierConf = case(isnotempty(DestTierVal) or (not(HasUnresolvedSetBlobTier) and isnotempty(ArgDefaultTier) and LogTierVal =~ ArgDefaultTier), "High", not(HasUnresolvedSetBlobTier) and ObservedTier in ("Hot","Cool","Cold"), "Medium", "Insufficient Data")\n| where IncludeUnknownTier or ObservedTier != "Unknown"\n| join kind=leftouter PricingByRed on EffectiveRedundancy\n| extend SizeGB = SizeBytes / exp2(30), Factor = 30.4375 / coalesce(ObservationDays, RequestedDays)\n| extend pR = todouble(ReadOps)*Factor, pW = todouble(WriteOps)*Factor, pO = todouble(OtherOps)*Factor, pRetGB = (todouble(ReadBytes)/exp2(30))*Factor\n| extend HotCost = iff(isnull(SizeGB), real(null), (SizeGB*HotCap)+((pR/10000.0)*HotR)+((pW/10000.0)*HotW)+((pO/10000.0)*HotO)+(pRetGB*HotRet)), CoolCost = iff(isnull(SizeGB), real(null), (SizeGB*CoolCap)+((pR/10000.0)*CoolR)+((pW/10000.0)*CoolW)+((pO/10000.0)*CoolO)+(pRetGB*CoolRet)), ColdCost = iff(isnull(SizeGB), real(null), (SizeGB*ColdCap)+((pR/10000.0)*ColdR)+((pW/10000.0)*ColdW)+((pO/10000.0)*ColdO)+(pRetGB*ColdRet)), ArchElig = IncludeArchive and coalesce(ArchSupported, false) and not(IsUnsupportedConfig)\n| extend ArchCost = iff(not(ArchElig) or isnull(SizeGB), real(null), (SizeGB*ArchCap)+((pR/10000.0)*ArchR)+((pW/10000.0)*ArchW)+((pO/10000.0)*ArchO)+(pRetGB*ArchRet))\n| extend CurrentCost = case(ObservedTier=="Hot", HotCost, ObservedTier=="Cool", CoolCost, ObservedTier=="Cold", ColdCost, ObservedTier=="Archive", ArchCost, real(null)), SrcRank = case(ObservedTier=="Hot", 1, ObservedTier=="Cool", 2, ObservedTier=="Cold", 3, ObservedTier=="Archive", 4, 0)\n| extend SrcMinRet = case(ObservedTier=="Cool" and ArgKind !~ "BlobStorage", CoolMinDays, ObservedTier=="Cold" and ArgKind !~ "BlobStorage", ColdMinDays, ObservedTier=="Archive", ArchMinDays, 0.0), SrcCap = case(ObservedTier=="Cool", CoolCap, ObservedTier=="Cold", ColdCap, ObservedTier=="Archive", ArchCap, 0.0), SrcRead10k = case(ObservedTier=="Hot", HotR, ObservedTier=="Cool", CoolR, ObservedTier=="Cold", ColdR, ObservedTier=="Archive", ArchR, 0.0), SrcRetrGB = case(ObservedTier=="Cool", CoolRet, ObservedTier=="Cold", ColdRet, ObservedTier=="Archive", ArchRet, 0.0)\n| extend DaysInTier = iff(isnotnull(LastTierEntryOrWriteTime), todouble(datetime_diff(\'second\', WindowEnd, LastTierEntryOrWriteTime))/86400.0, real(null))\n| extend EarlyDelDays = case(SrcMinRet <= 0.0, 0.0, isnotnull(DaysInTier), max_of(0.0, SrcMinRet - DaysInTier), 0.0), HasUnprovenEarlyDel = SrcMinRet > 0.0 and isnull(DaysInTier) and coalesce(RawSpanDays, 0.0) < SrcMinRet\n| extend EarlyPenalty = iff(isnull(SizeGB), 0.0, (EarlyDelDays / 30.4375) * SrcCap * SizeGB)\n| extend tHot = iff(ObservedTier=="Hot" or SrcRank==0 or isnull(SizeGB), 0.0, (SrcRead10k/10000.0)+(SizeGB*SrcRetrGB)+EarlyPenalty), tCool = iff(ObservedTier=="Cool" or SrcRank==0 or isnull(SizeGB), 0.0, iff(2 > SrcRank, (CoolW/10000.0)+EarlyPenalty, (SrcRead10k/10000.0)+(SizeGB*SrcRetrGB)+EarlyPenalty)), tCold = iff(ObservedTier=="Cold" or SrcRank==0 or isnull(SizeGB), 0.0, iff(3 > SrcRank, (ColdW/10000.0)+EarlyPenalty, (SrcRead10k/10000.0)+(SizeGB*SrcRetrGB)+EarlyPenalty)), tArch = iff(not(ArchElig) or ObservedTier=="Archive" or SrcRank==0 or isnull(SizeGB), 0.0, (ArchW/10000.0)+EarlyPenalty)\n| extend nHot = iff(ObservedTier=="Hot" or isnull(CurrentCost), real(-1e9), ((CurrentCost-HotCost)*ProjectionMonths)-tHot), nCool = iff(ObservedTier=="Cool" or isnull(CurrentCost), real(-1e9), ((CurrentCost-CoolCost)*ProjectionMonths)-tCool), nCold = iff(ObservedTier=="Cold" or isnull(CurrentCost), real(-1e9), ((CurrentCost-ColdCost)*ProjectionMonths)-tCold), nArch = iff(not(ArchElig) or ObservedTier=="Archive" or isnull(CurrentCost), real(-1e9), ((CurrentCost-ArchCost)*ProjectionMonths)-tArch)\n| extend BestNet = max_of(nHot, nCool, nCold, nArch)\n| extend BestTier = case(BestNet <= 0.0, ObservedTier, BestNet == nHot, "Hot", BestNet == nCool, "Cool", BestNet == nCold, "Cold", BestNet == nArch, "Archive", ObservedTier), LowestScenarioTier = case(isnull(SizeGB), "Unknown", HotCost <= CoolCost and HotCost <= ColdCost, "Hot", CoolCost <= HotCost and CoolCost <= ColdCost, "Cool", "Cold")\n| extend RecommendationConfidence = case(IsUnsupportedConfig, "Low", isnull(SizeGB), "Insufficient Data", ObservedTier == "Unknown" or SizeEstimationMethod == "UserAssumedSize", "Low", SizeConf == "High" and TierConf == "High" and coalesce(RawSpanDays, 0.0) >= 14.0 and not(HasUnprovenEarlyDel) and UnclassifiedOps == 0, "High", SizeConf in ("High","Medium") and TierConf in ("High","Medium"), "Medium", "Low")\n| extend CandCost = case(BestTier=="Hot", HotCost, BestTier=="Cool", CoolCost, BestTier=="Cold", ColdCost, BestTier=="Archive", ArchCost, CurrentCost), CandTrans = case(BestTier=="Hot", tHot, BestTier=="Cool", tCool, BestTier=="Cold", tCold, BestTier=="Archive", tArch, 0.0)\n| extend mSav = iff(isnull(CurrentCost), 0.0, CurrentCost - CandCost), mPct = iff(isnull(CurrentCost) or CurrentCost <= 0.0, 0.0, ((CurrentCost - CandCost) / CurrentCost) * 100.0)\n| extend Eligible = not(IsUnsupportedConfig) and isnotnull(SizeGB) and ObservedTier in ("Hot","Cool","Cold","Archive") and SizeEstimationMethod != "UserAssumedSize" and BestTier != ObservedTier and mSav >= MinimumMonthlySavings and mPct >= MinimumSavingsPercent and BestNet > 0.0 and ConfidenceRank(RecommendationConfidence) >= MinConfRank\n| extend RecommendedTier = case(IsUnsupportedConfig, ObservedTier, isnull(SizeGB), "Insufficient Data", ObservedTier == "Unknown" or SizeEstimationMethod == "UserAssumedSize", strcat(LowestScenarioTier, " (Scenario)"), Eligible, BestTier, ObservedTier)\n| extend DstRank = case(RecommendedTier=="Hot", 1, RecommendedTier=="Cool", 2, RecommendedTier=="Cold", 3, RecommendedTier=="Archive", 4, SrcRank)\n| extend RecommendationCategory = case(IsUnsupportedConfig, "Unsupported", isnull(SizeGB), "Insufficient Data", ObservedTier == "Unknown" or SizeEstimationMethod == "UserAssumedSize", "Scenario Only", Eligible and DstRank > SrcRank, "Down-Tiering", Eligible and DstRank < SrcRank, "Up-Tiering", "Retain Current Tier")\n| extend RecommendedEstimatedCost = iff(Eligible, CandCost, CurrentCost), RecurringMonthlySavings = iff(Eligible, mSav, 0.0), OneTimeTransitionCost = iff(Eligible, CandTrans, 0.0), ProjectedNetSavings = iff(Eligible, BestNet, 0.0)\n| extend SavingsPercentage = iff(Eligible and CurrentCost > 0.0, (RecurringMonthlySavings / CurrentCost) * 100.0, 0.0), PaybackMonths = iff(Eligible and RecurringMonthlySavings > 0.0, round(OneTimeTransitionCost / RecurringMonthlySavings, 2), real(null))\n| extend RemediationCli = iff(Eligible, strcat("az storage blob set-tier --account-name ", AccountName, " --container-name \\"", ContainerName, "\\" --name \\"", BlobPath, "\\" --tier ", RecommendedTier, " --auth-mode login"), "No tier change recommended")\n| extend RecommendationReason = case(IsUnsupportedConfig, "Unsupported configuration: Premium block blob, GPv1, or Append/Page blob does not support online SetBlobTier.", isnull(SizeGB), "Insufficient data because complete blob size could not be established from observed transactions.", ObservedTier == "Unknown", strcat("Scenario only: current tier unconfirmed; ", LowestScenarioTier, " has lowest hypothetical operating cost."), SizeEstimationMethod == "UserAssumedSize", strcat("Scenario only using assumed size; ", LowestScenarioTier, " is lowest cost."), RecommendationCategory == "Down-Tiering", strcat("Move from ", ObservedTier, " to ", RecommendedTier, " because observed retrieval activity (", tostring(round(pRetGB, 3)), " GiB/mo) is low and capacity savings exceed additional transaction and retrieval costs."), RecommendationCategory == "Up-Tiering", strcat("Move from ", ObservedTier, " to ", RecommendedTier, " because historical retrieval volume (", tostring(round(pRetGB, 2)), " GiB/mo) produces higher operating costs in ", ObservedTier, " than in ", RecommendedTier, "."), BestTier != ObservedTier and BestNet <= 0.0 and mSav > 0.0, strcat("Retain ", ObservedTier, " because one-time transition/early-deletion charges ($", tostring(round(CandTrans, 2)), ") exceed ", tostring(ProjectionMonths), "-month gross savings."), strcat("Retain ", ObservedTier, " because alternative tiers do not provide sufficient projected net savings."))\n| where (CurrentTierParam == "All" or ObservedTier == CurrentTierParam) and (RecTierParam == "All" or RecommendedTier startswith RecTierParam);\nScoredBlobs\n| where RecommendationCategory == "Down-Tiering"\n| sort by ProjectedNetSavings desc\n| take MaximumResults\n| project\n    StorageAccountResourceId = _ResourceId,\n    AccountPortalUrl = MakePortalResUrl(ArgTenantId, _ResourceId, "/overview"),\n    Container = ContainerName,\n    ContainerPortalUrl = MakeContainerUrl(ArgTenantId, _ResourceId, ContainerName),\n    BlobPath,\n    EstimatedSizeGiB = round(SizeGB, 4),\n    CurrentTier = ObservedTier,\n    RecommendedTier,\n    MonthlyReadGiB = round(pRetGB, 4),\n    CurrentMonthlyCost = round(CurrentCost, 4),\n    RecommendedMonthlyCost = round(RecommendedEstimatedCost, 4),\n    MonthlySavings = round(RecurringMonthlySavings, 4),\n    TransitionCost = round(OneTimeTransitionCost, 4),\n    ProjectedNetSavings = round(ProjectedNetSavings, 4),\n    PaybackMonths,\n    Confidence = RecommendationConfidence,\n    RecommendationReason,\n    RemediationCli'
        size: 0
        title: 'Eligible Down-Tiering Candidates'
        timeContextFromParameter: 'ObservationPeriod'
        queryType: 0
        resourceType: 'microsoft.operationalinsights/workspaces'
        crossComponentResources: [
          '{Workspace}'
        ]
        visualization: 'table'
        showExportToExcel: true
        noDataMessage: 'No down-tiering candidates meet the current Min Savings ($/mo) and Min Confidence thresholds. Lower Min Savings ($/mo) to inspect smaller sub-GiB blobs.'
        gridSettings: {
          formatters: [
            {
              columnMatch: '^(RecurringMonthlySavings|MonthlySavings|ProjectedNetSavings|ProjectedAnnualNetSavings|MonthlyDelta)$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'colors'
                thresholdsGrid: [
                  {
                    operator: '>'
                    thresholdValue: '0'
                    representation: 'green'
                  }
                  {
                    operator: '<'
                    thresholdValue: '0'
                    representation: 'redBright'
                  }
                  {
                    operator: 'Default'
                    representation: 'gray'
                  }
                ]
              }
              numberFormat: {
                unit: 0
                options: {
                  style: 'currency'
                  currency: 'USD'
                  minimumFractionDigits: 2
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^(CurrentMonthlyRetrievalCharges|OneTimeTransitionCost|TransitionCost)$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'colors'
                thresholdsGrid: [
                  {
                    operator: '>'
                    thresholdValue: '5'
                    representation: 'redBright'
                  }
                  {
                    operator: '>'
                    thresholdValue: '0.01'
                    representation: 'orange'
                  }
                  {
                    operator: 'Default'
                    representation: 'blue'
                  }
                ]
              }
              numberFormat: {
                unit: 0
                options: {
                  style: 'currency'
                  currency: 'USD'
                  minimumFractionDigits: 2
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^(CurrentMonthlyCost|OptimizedMonthlyCost|RecommendedMonthlyCost|CurrentEstimatedCost|RecommendedEstimatedCost|EstimatedHotCost|EstimatedCoolCost|EstimatedColdCost|WarmerMonthlyCost|ColderMonthlyCost)$'
              formatter: 0
              numberFormat: {
                unit: 0
                options: {
                  style: 'currency'
                  currency: 'USD'
                  minimumFractionDigits: 2
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^(CapacityPerGiBMonth|RetrievalPerGiB|ReadPer10k|WritePer10k|ListPer10k|OtherPer10k)$'
              formatter: 0
              numberFormat: {
                unit: 0
                options: {
                  style: 'currency'
                  currency: 'USD'
                  minimumFractionDigits: 4
                  maximumFractionDigits: 5
                }
              }
            }
            {
              columnMatch: '^(ObservedCapacityGiB|EstimatedCapacityGiB|EstimatedSizeGiB|MonthlyReadGiB|MonthlyRetrievedGiB|BreakEvenRetrievalGiB|SimulatedRetrievalGiB|RetrievedGiB)$'
              formatter: 0
              numberFormat: {
                unit: 0
                options: {
                  style: 'decimal'
                  useGrouping: true
                  minimumFractionDigits: 2
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^(SavingsPercentage|CoveragePct)$'
              formatter: 0
              numberFormat: {
                unit: 1
                options: {
                  style: 'decimal'
                  minimumFractionDigits: 1
                  maximumFractionDigits: 1
                }
              }
            }
            {
              columnMatch: '^(PaybackMonths|DaysSinceLastRead|ObservedSpanDays|RequestedDays)$'
              formatter: 0
              numberFormat: {
                unit: 0
                options: {
                  style: 'decimal'
                  useGrouping: true
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^(Blobs|ObservedBlobs|DownTier|UpTier|HighConf|ExcludedOrUnknown|ReadOps|WriteOps|ListOps|MonthlyReadOps|MonthlyWriteOps|MatchingBlobs|RowLimit|MinRetentionDays|TotalTransactions|UnknownSizeBlobs|UnknownTierBlobs|UnclassifiedTransactions|UnsupportedBlobs|SasTokensScrubbed|Transactions|Successful|Billable)$'
              formatter: 0
              numberFormat: {
                unit: 0
                options: {
                  style: 'decimal'
                  useGrouping: true
                  maximumFractionDigits: 0
                }
              }
            }
            {
              columnMatch: '^(CurrentTier|ObservedCurrentTier|RecommendedTier|Tier|EconomicalWinner|DefaultTier)$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'colors'
                thresholdsGrid: [
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Hot'
                    representation: 'orange'
                  }
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Cool'
                    representation: 'lightBlue'
                  }
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Cold'
                    representation: 'blue'
                  }
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Archive'
                    representation: 'purple'
                  }
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Premium'
                    representation: 'magenta'
                  }
                  {
                    operator: 'Default'
                    representation: 'gray'
                  }
                ]
              }
            }
            {
              columnMatch: '^(RecommendationConfidence|Confidence|CoverageConfidence)$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'icons'
                thresholdsGrid: [
                  {
                    operator: '=='
                    thresholdValue: 'High'
                    representation: 'success'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Medium'
                    representation: 'warning'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Low'
                    representation: 'orange'
                  }
                  {
                    operator: 'Default'
                    representation: 'unknown'
                  }
                ]
              }
            }
            {
              columnMatch: '^RecommendationCategory$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'colors'
                thresholdsGrid: [
                  {
                    operator: '=='
                    thresholdValue: 'Down-Tiering'
                    representation: 'green'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Up-Tiering'
                    representation: 'green'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Retain Current Tier'
                    representation: 'blue'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Scenario Only'
                    representation: 'orange'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Unsupported'
                    representation: 'redBright'
                  }
                  {
                    operator: 'Default'
                    representation: 'gray'
                  }
                ]
              }
            }
            {
              columnMatch: '^Supported$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'icons'
                thresholdsGrid: [
                  {
                    operator: '=='
                    thresholdValue: 'Supported'
                    representation: 'success'
                  }
                  {
                    operator: 'Default'
                    representation: 'disabled'
                  }
                ]
              }
            }
            {
              columnMatch: '^CompletenessStatus$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'icons'
                thresholdsGrid: [
                  {
                    operator: 'startsWith'
                    thresholdValue: 'COMPLETE'
                    representation: 'success'
                  }
                  {
                    operator: 'Default'
                    representation: 'warning'
                  }
                ]
              }
            }
            {
              columnMatch: '^(LastObservedRead|LastObservedWrite|EarliestLogUtc|LatestLogUtc)$'
              formatter: 6
              dateFormat: {
                showUtcTime: true
                formatName: 'shortDateTimePattern'
              }
            }
            {
              columnMatch: '^StorageAccountResourceId$'
              formatter: 13
              formatOptions: {
                linkColumn: 'AccountPortalUrl'
                linkTarget: 'Url'
                showIcon: true
              }
            }
            {
              columnMatch: '^Container$'
              formatter: 1
              formatOptions: {
                linkColumn: 'ContainerPortalUrl'
                linkTarget: 'Url'
              }
            }
            {
              columnMatch: '^(AccountPortalUrl|ContainerPortalUrl|RgPortalUrl|SubPortalUrl)$'
              formatter: 5
            }
          ]
          labelSettings: [
            {
              columnId: 'StorageAccountResourceId'
              label: 'Storage Account'
            }
            {
              columnId: 'Container'
              label: 'Container'
            }
            {
              columnId: 'BlobPath'
              label: 'Blob Path'
            }
            {
              columnId: 'AccountSku'
              label: 'Account SKU'
            }
            {
              columnId: 'DefaultTier'
              label: 'Default Tier'
            }
            {
              columnId: 'UsedCapacityBytes'
              label: 'Used Capacity (Avg)'
            }
            {
              columnId: 'TotalTransactions'
              label: 'Total Transactions'
            }
            {
              columnId: 'CurrentTier'
              label: 'Current Tier'
            }
            {
              columnId: 'ObservedCurrentTier'
              label: 'Current Tier'
            }
            {
              columnId: 'RecommendedTier'
              label: 'Recommended Tier'
            }
            {
              columnId: 'RecommendationCategory'
              label: 'Action Category'
            }
            {
              columnId: 'Blobs'
              label: 'Active Blobs'
            }
            {
              columnId: 'ObservedBlobs'
              label: 'Active Blobs'
            }
            {
              columnId: 'ObservedCapacityGiB'
              label: 'Capacity (GiB)'
            }
            {
              columnId: 'EstimatedCapacityGiB'
              label: 'Capacity (GiB)'
            }
            {
              columnId: 'EstimatedSizeGiB'
              label: 'Size (GiB)'
            }
            {
              columnId: 'SizeEstimationMethod'
              label: 'Size Method'
            }
            {
              columnId: 'MonthlyReadGiB'
              label: 'Monthly Read (GiB)'
            }
            {
              columnId: 'MonthlyRetrievedGiB'
              label: 'Monthly Read (GiB)'
            }
            {
              columnId: 'MonthlyReadOps'
              label: 'Monthly Read Ops'
            }
            {
              columnId: 'MonthlyWriteOps'
              label: 'Monthly Write Ops'
            }
            {
              columnId: 'ReadOps'
              label: 'Read Ops'
            }
            {
              columnId: 'WriteOps'
              label: 'Write Ops'
            }
            {
              columnId: 'ListOps'
              label: 'List Ops'
            }
            {
              columnId: 'CurrentMonthlyCost'
              label: 'Current ($/mo)'
            }
            {
              columnId: 'CurrentEstimatedCost'
              label: 'Current ($/mo)'
            }
            {
              columnId: 'OptimizedMonthlyCost'
              label: 'Optimized ($/mo)'
            }
            {
              columnId: 'RecommendedMonthlyCost'
              label: 'Recommended ($/mo)'
            }
            {
              columnId: 'RecommendedEstimatedCost'
              label: 'Recommended ($/mo)'
            }
            {
              columnId: 'MonthlySavings'
              label: 'Savings ($/mo)'
            }
            {
              columnId: 'RecurringMonthlySavings'
              label: 'Savings ($/mo)'
            }
            {
              columnId: 'MonthlyDelta'
              label: 'Monthly Savings ($/mo)'
            }
            {
              columnId: 'SavingsPercentage'
              label: 'Savings (%)'
            }
            {
              columnId: 'TransitionCost'
              label: 'Transition ($)'
            }
            {
              columnId: 'OneTimeTransitionCost'
              label: 'Transition ($)'
            }
            {
              columnId: 'CurrentMonthlyRetrievalCharges'
              label: 'Retrieval Bleed ($/mo)'
            }
            {
              columnId: 'ProjectedNetSavings'
              label: 'Net Savings ($)'
            }
            {
              columnId: 'ProjectedAnnualNetSavings'
              label: 'Net Savings ($)'
            }
            {
              columnId: 'PaybackMonths'
              label: 'Payback (Mo)'
            }
            {
              columnId: 'Confidence'
              label: 'Confidence'
            }
            {
              columnId: 'RecommendationConfidence'
              label: 'Confidence'
            }
            {
              columnId: 'CoverageConfidence'
              label: 'Coverage Confidence'
            }
            {
              columnId: 'RecommendedTierMix'
              label: 'Recommended Tier Mix'
            }
            {
              columnId: 'EstimatedHotCost'
              label: 'Hot ($/mo)'
            }
            {
              columnId: 'EstimatedCoolCost'
              label: 'Cool ($/mo)'
            }
            {
              columnId: 'EstimatedColdCost'
              label: 'Cold ($/mo)'
            }
            {
              columnId: 'LastObservedRead'
              label: 'Last Read (UTC)'
            }
            {
              columnId: 'LastObservedWrite'
              label: 'Last Write (UTC)'
            }
            {
              columnId: 'DaysSinceLastRead'
              label: 'Days Since Read'
            }
            {
              columnId: 'DownTier'
              label: 'Down-Tier Blobs'
            }
            {
              columnId: 'UpTier'
              label: 'Up-Tier Blobs'
            }
            {
              columnId: 'HighConf'
              label: 'High Confidence'
            }
            {
              columnId: 'ExcludedOrUnknown'
              label: 'Excluded / Unknown'
            }
            {
              columnId: 'ResourceGroup'
              label: 'Resource Group'
            }
            {
              columnId: 'Subscription'
              label: 'Subscription'
            }
            {
              columnId: 'RecommendationReason'
              label: 'Recommendation Rationale'
            }
            {
              columnId: 'RemediationCli'
              label: 'CLI Remediation Preview (Read-Only)'
            }
            {
              columnId: 'LifecyclePolicySnippet'
              label: 'Lifecycle Rule JSON (Read-Only Preview)'
            }
            {
              columnId: 'Component'
              label: 'Cost Component'
            }
            {
              columnId: 'MatchingBlobs'
              label: 'Matching Blobs'
            }
            {
              columnId: 'RowLimit'
              label: 'Row Limit'
            }
            {
              columnId: 'CompletenessStatus'
              label: 'Completeness Status'
            }
            {
              columnId: 'InactivityBucket'
              label: 'Read Inactivity Bucket'
            }
            {
              columnId: 'Comparison'
              label: 'Tier Comparison'
            }
            {
              columnId: 'BreakEvenRetrievalGiB'
              label: 'Break-Even Retrieval (GiB/mo)'
            }
            {
              columnId: 'SimulatedRetrievalGiB'
              label: 'Simulated Retrieval (GiB/mo)'
            }
            {
              columnId: 'WarmerMonthlyCost'
              label: 'Warmer Tier ($/mo)'
            }
            {
              columnId: 'ColderMonthlyCost'
              label: 'Colder Tier ($/mo)'
            }
            {
              columnId: 'EconomicalWinner'
              label: 'Recommended Tier'
            }
            {
              columnId: 'Tier'
              label: 'Access Tier'
            }
            {
              columnId: 'Supported'
              label: 'Availability'
            }
            {
              columnId: 'CapacityPerGiBMonth'
              label: 'Capacity ($/GiB-mo)'
            }
            {
              columnId: 'RetrievalPerGiB'
              label: 'Retrieval ($/GiB)'
            }
            {
              columnId: 'ReadPer10k'
              label: 'Read ($/10k)'
            }
            {
              columnId: 'WritePer10k'
              label: 'Write ($/10k)'
            }
            {
              columnId: 'ListPer10k'
              label: 'List ($/10k)'
            }
            {
              columnId: 'OtherPer10k'
              label: 'Other ($/10k)'
            }
            {
              columnId: 'MinRetentionDays'
              label: 'Min Retention (Days)'
            }
            {
              columnId: 'Region'
              label: 'Region'
            }
            {
              columnId: 'Redundancy'
              label: 'Redundancy'
            }
            {
              columnId: 'Currency'
              label: 'Currency'
            }
            {
              columnId: 'Unit'
              label: 'Billing Unit'
            }
            {
              columnId: 'EffectiveDate'
              label: 'Effective Date'
            }
            {
              columnId: 'PricingSource'
              label: 'Pricing Source'
            }
            {
              columnId: 'CoveragePct'
              label: 'Coverage (%)'
            }
            {
              columnId: 'ObservedSpanDays'
              label: 'Observed Span (Days)'
            }
            {
              columnId: 'RequestedDays'
              label: 'Window (Days)'
            }
            {
              columnId: 'UnknownSizeBlobs'
              label: 'Unknown Size'
            }
            {
              columnId: 'UnknownTierBlobs'
              label: 'Unknown Tier'
            }
            {
              columnId: 'UnclassifiedTransactions'
              label: 'Unclassified Ops'
            }
            {
              columnId: 'UnsupportedBlobs'
              label: 'Unsupported Blobs'
            }
            {
              columnId: 'SasTokensScrubbed'
              label: 'SAS URIs Scrubbed'
            }
            {
              columnId: 'EarliestLogUtc'
              label: 'Earliest Log (UTC)'
            }
            {
              columnId: 'LatestLogUtc'
              label: 'Latest Log (UTC)'
            }
            {
              columnId: 'OperationName'
              label: 'Operation Name'
            }
            {
              columnId: 'Category'
              label: 'Log Category'
            }
            {
              columnId: 'BillingCategory'
              label: 'Billing Category'
            }
            {
              columnId: 'Transactions'
              label: 'Total Ops'
            }
            {
              columnId: 'Successful'
              label: 'Successful Ops'
            }
            {
              columnId: 'Billable'
              label: 'Billable Ops'
            }
            {
              columnId: 'RetrievedGiB'
              label: 'Retrieved (GiB)'
            }
            {
              columnId: 'ColumnName'
              label: 'Column Name'
            }
            {
              columnId: 'ColumnType'
              label: 'Column Type'
            }
            {
              columnId: 'DataType'
              label: 'Data Type'
            }
          ]
          filter: true
        }
        exportToExcelOptions: 'visible'
      }
      name: 'sec4-downtier-table'
      conditionalVisibility: {
        parameterName: 'ActiveTab'
        comparison: 'isEqualTo'
        value: 'DownTiering'
      }
    }
    {
      'type': 1
      content: {
        json: '## Section 5: Up-Tiering Opportunities (`Cold -> Hot`, `Cold -> Cool`, `Cool -> Hot`)\n*Frequently accessed blobs in colder tiers where data retrieval and cold read transaction charges exceed the additional capacity cost of warmer storage.*'
      }
      name: 'sec5-header'
      conditionalVisibility: {
        parameterName: 'ActiveTab'
        comparison: 'isEqualTo'
        value: 'UpTiering'
      }
    }
    {
      'type': 3
      content: {
        version: 'KqlItem/1.0'
        query: 'let WindowStart = {ObservationPeriod:start};\nlet WindowEnd = {ObservationPeriod:end};\nlet RequestedDays = max_of(0.0417, todouble(datetime_diff(\'second\', WindowEnd, WindowStart)) / 86400.0);\nlet NormalizationFloorDays = coalesce(todouble(\'{NormalizationFloorDays:escape}\'), 1.0);\nlet RawSub = \'{Subscription:escape}\';\nlet SubFilter = split(RawSub, \',\');\nlet FilterAllSubs = isempty(RawSub) or RawSub == \'*\' or RawSub == \'value::all\' or set_has_element(SubFilter, \'*\') or set_has_element(SubFilter, \'value::all\');\nlet RawAcct = tolower(\'{StorageAccount:escape}\');\nlet AcctFilter = split(RawAcct, \',\');\nlet FilterAllAccts = isempty(RawAcct) or RawAcct == \'*\' or RawAcct == \'value::all\' or set_has_element(AcctFilter, \'*\') or set_has_element(AcctFilter, \'value::all\');\nlet RawCont = \'{Container:escape}\';\nlet ContFilter = split(RawCont, \',\');\nlet FilterAllConts = isempty(RawCont) or RawCont == \'*\' or RawCont == \'value::all\' or set_has_element(ContFilter, \'*\') or set_has_element(ContFilter, \'value::all\');\nlet RawBlobSearch = trim(@\'["\\s]+\', \'{BlobFilter:escape}\');\nlet BlobSearch = iff(RawBlobSearch == \'<unset>\', \'\', RawBlobSearch);\nlet CurrentTierParam = iff(isempty(\'{CurrentTier:escape}\'), \'All\', \'{CurrentTier:escape}\');\nlet RecTierParam = iff(isempty(\'{RecommendedTier:escape}\'), \'All\', \'{RecommendedTier:escape}\');\nlet DefaultRedundancy = iff(isempty(\'{Redundancy:escape}\'), \'LRS\', \'{Redundancy:escape}\');\nlet ProjectionMonths = max_of(1.0, coalesce(todouble(\'{ProjectionMonths:escape}\'), 12.0));\nlet MinimumMonthlySavings = max_of(0.0, coalesce(todouble(\'{MinimumMonthlySavings:escape}\'), 1.0));\nlet MinimumSavingsPercent = max_of(0.0, coalesce(todouble(\'{MinimumSavingsPercent:escape}\'), 10.0));\nlet MinimumConfidence = iff(isempty(\'{MinimumConfidence:escape}\'), \'Medium\', \'{MinimumConfidence:escape}\');\nlet MaximumResults = max_of(1, coalesce(toint(\'{MaximumResults:escape}\'), 1000));\nlet IncludeArchive = (\'{IncludeArchive:escape}\' == \'true\');\nlet IncludeUnknownTier = (\'{IncludeUnknownTier:escape}\' != \'false\');\nlet IncludeFailedOperations = (\'{IncludeFailedOperations:escape}\' != \'false\');\nlet IncludeAssumedEstimates = (\'{IncludeAssumedEstimates:escape}\' == \'true\');\nlet AssumedBlobSizeGB = max_of(0.001, coalesce(todouble(\'{AssumedBlobSizeGB:escape}\'), 1.0));\nlet CapParts = split(\'{CustomCapRates:escape}\', \',\');\nlet RetParts = split(\'{CustomRetrRates:escape}\', \',\');\nlet OvHotCap  = todouble(tostring(CapParts[0]));\nlet OvCoolCap = todouble(tostring(CapParts[1]));\nlet OvColdCap = todouble(tostring(CapParts[2]));\nlet OvCoolRet = todouble(tostring(RetParts[0]));\nlet OvColdRet = todouble(tostring(RetParts[1]));\nlet ConfidenceRank = (c: string) { case(c == "High", 3, c == "Medium", 2, c == "Low", 1, 0) };\nlet MinConfRank = ConfidenceRank(MinimumConfidence);\nlet AccountMeta = print s = \'{AccountMetadataCompact:escape}\'\n    | mv-expand Entry = split(s, \';\') to typeof(string)\n    | where isnotempty(Entry) and Entry contains \'~\'\n    | extend p = split(Entry, \'~\')\n    | project _ResourceId = tolower(tostring(p[0])), ArgDefaultTier = tostring(p[1]), ArgSku = tostring(p[2]), ArgKind = tostring(p[3]), ArgIsHns = tobool(p[4]), ArgTenantId = tostring(p[5]);\nlet MakePortalResUrl = (tid: string, resPath: string, suffix: string) { strcat(iff(isnotempty(tid), strcat("https://portal.azure.com/#@", tid, "/resource"), "https://portal.azure.com/#resource"), resPath, suffix) };\nlet MakeContainerUrl = (tid: string, acctId: string, contName: string) { strcat(iff(isnotempty(tid), strcat("https://portal.azure.com/#@", tid, "/view"), "https://portal.azure.com/#view"), "/Microsoft_Azure_Storage/ContainerMenuBlade/~/overview/storageAccountId/", replace_string(acctId, "/", "%2F"), "/path/", contName) };\nlet PricingByRed = datatable(EffectiveRedundancy:string, HotCap:real, HotW:real, HotR:real, HotO:real, HotRet:real, ListPer10k:real, CoolCap:real, CoolW:real, CoolR:real, CoolO:real, CoolRet:real, CoolMinDays:real, ColdCap:real, ColdW:real, ColdR:real, ColdO:real, ColdRet:real, ColdMinDays:real, ArchCap:real, ArchW:real, ArchR:real, ArchO:real, ArchRet:real, ArchMinDays:real, ArchSupported:bool)\n[\n    "LRS", 0.0208,0.055, 0.0044,0.0044,0.0,0.055,  0.0152,0.10, 0.01,  0.0044,0.01,30.0, 0.0036,0.18, 0.10, 0.0044,0.03,90.0, 0.00099,0.11,5.50,0.0044,0.02,180.0,true,\n    "ZRS", 0.0260,0.0688,0.0055,0.0055,0.0,0.0688, 0.0190,0.125,0.0125,0.0055,0.01,30.0, 0.0045,0.225,0.125,0.0055,0.03,90.0, 0.0,    0.0, 0.0, 0.0,   0.0, 180.0,false,\n    "GRS", 0.0458,0.11,  0.0044,0.0044,0.0,0.11,   0.0254,0.20, 0.01,  0.0044,0.01,30.0, 0.0081,0.36, 0.10, 0.0044,0.03,90.0, 0.00299,0.21,5.50,0.0044,0.02,180.0,true\n]\n| extend HotCap = coalesce(OvHotCap, HotCap), CoolCap = coalesce(OvCoolCap, CoolCap), ColdCap = coalesce(OvColdCap, ColdCap), CoolRet = coalesce(OvCoolRet, CoolRet), ColdRet = coalesce(OvColdRet, ColdRet);\nlet EmptyLogs = datatable(TimeGenerated:datetime, _ResourceId:string, _SubscriptionId:string, AccountName:string, Category:string, OperationName:string, ObjectKey:string, Uri:string, StatusCode:string, StatusText:string, AccessTier:string, ContentLengthHeader:long, RequestBodySize:long, ResponseBodySize:long, _BilledSize:real)[];\nlet LiveEvents = union isfuzzy=true EmptyLogs, (\n    StorageBlobLogs\n    | where TimeGenerated between (WindowStart .. WindowEnd)\n    | project TimeGenerated, _ResourceId = tostring(split(tolower(tostring(_ResourceId)), "/blobservices/")[0]), _SubscriptionId = tolower(tostring(column_ifexists("_SubscriptionId", ""))), AccountName = tostring(AccountName), Category = tostring(Category), OperationName = tostring(OperationName), ObjectKey = tostring(ObjectKey), Uri = tostring(Uri), StatusCode = tostring(StatusCode), StatusText = tostring(StatusText), AccessTier = tostring(column_ifexists("AccessTier", "")), DestinationAccessTier = tostring(column_ifexists("DestinationAccessTier", "")), ContentLengthHeader = tolong(column_ifexists("ContentLengthHeader", long(0))), RequestBodySize = tolong(RequestBodySize), ResponseBodySize = tolong(ResponseBodySize), _BilledSize = todouble(column_ifexists("_BilledSize", real(1200.0)))\n);\nlet RawEvents = LiveEvents\n| extend SubscriptionId = iff(isnotempty(_SubscriptionId), _SubscriptionId, tostring(split(_ResourceId, "/")[2])), ResourceGroup = tostring(split(_ResourceId, "/")[4]), AccountName = iff(isnotempty(AccountName), AccountName, tostring(split(_ResourceId, "/")[8])), DestinationAccessTier = tostring(column_ifexists("DestinationAccessTier", ""))\n| where (FilterAllSubs or SubscriptionId in (SubFilter) or strcat("/subscriptions/", SubscriptionId) in (SubFilter)) and (FilterAllAccts or _ResourceId in (AcctFilter) or tolower(AccountName) in (AcctFilter));\nlet AccountSpan = RawEvents | summarize E = min(TimeGenerated), L = max(TimeGenerated) by _ResourceId | extend RawSpanDays = todouble(datetime_diff(\'second\', L, E)) / 86400.0 | extend ObservationDays = max_of(NormalizationFloorDays, RawSpanDays);\nlet ParsedAll = RawEvents\n| extend HasSasToken = (Uri has "sig="), CleanKey = trim(@\'["\\s]+\', ObjectKey), ParsedUri = parse_url(Uri)\n| extend ResTypeParam = tolower(tostring(ParsedUri.["Query Parameters"].restype)), FlushPositionBytes = tolong(ParsedUri.["Query Parameters"].position), RawNoSlash = trim_start("/", CleanKey)\n| extend RelPath = iff(isnotempty(RawNoSlash) and isnotempty(AccountName) and tolower(RawNoSlash) startswith strcat(tolower(AccountName), "/"), substring(RawNoSlash, strlen(AccountName) + 1), iff(tolower(RawNoSlash) == tolower(AccountName), "", iff(isnotempty(RawNoSlash), RawNoSlash, trim_start("/", tostring(ParsedUri.Path)))))\n| extend SlashIdx = indexof(RelPath, "/")\n| extend RawContainer = iff(SlashIdx < 0, RelPath, substring(RelPath, 0, SlashIdx)), RawBlob = iff(SlashIdx < 0, "", substring(RelPath, SlashIdx + 1))\n| extend IsAccountOp = isempty(RawContainer) or OperationName in ("ListContainers","ListFilesystems","GetAccountInformation","GetBlobServiceProperties","SetBlobServiceProperties","GetBlobServiceStats","GetUserDelegationKey")\n| extend ContainerName = iff(IsAccountOp, "", url_decode(RawContainer))\n| where FilterAllConts or IsAccountOp or ContainerName in (ContFilter)\n| extend IsContainerOp = IsAccountOp or isempty(RawBlob) or ResTypeParam in ("container", "filesystem") or OperationName in ("ListBlobs","CreateContainer","DeleteContainer","RestoreContainer","FindBlobsByTags","ListFilesystemDir","ListFilesystemFile","GetContainerProperties","GetContainerMetadata","GetContainerACL","SetContainerMetadata","SetContainerACL","GetContainerServiceMetadata","SetContainerServiceMetadata","CreateFilesystem","DeleteFilesystem","GetFilesystemProperties","SetFilesystemProperties")\n| extend BlobPath = iff(IsContainerOp, "", url_decode(RawBlob))\n| where isempty(BlobSearch) or IsContainerOp or BlobPath contains BlobSearch\n| extend BillingCategory = case(\n    OperationName in ("GetBlob","QueryBlobContents","ReadFile","GetFileProperties","GetPathStatus","GetPathAccessControl"), "Read",\n    OperationName in ("PutBlob","PutBlobFromURL","PutBlock","PutBlockFromURL","PutBlockList","AppendBlock","AppendBlockThroughCopy","SealBlob","PutPage","CopyBlob","CopyBlobFromURL","UndeleteBlob","CreateFilesystem","SetFilesystemProperties","CreatePathFile","CreatePathDir","AppendFile","FlushFile","SetFileProperties","SetPathAccessControl","SetPathAccessControlRecursive","RenamePathFile","RenamePathDir"), "Write",\n    OperationName in ("ListBlobs","ListContainers","CreateContainer","RestoreContainer","FindBlobsByTags","ListFilesystems","ListFilesystemDir","ListFilesystemFile"), "List",\n    OperationName in ("GetBlobProperties","GetBlobMetadata","GetBlobTags","GetBlockList","SetBlobProperties","SetBlobMetadata","SetBlobTags","SetBlobExpiry","SnapshotBlob","AcquireBlobLease","RenewBlobLease","ReleaseBlobLease","BreakBlobLease","ChangeBlobLease","LeaseFile","AbortCopyBlob","IncrementalCopyBlob","GetAccountInformation","GetBlobServiceProperties","SetBlobServiceProperties","GetBlobServiceStats","GetUserDelegationKey","BlobPreflightRequest","GetContainerProperties","GetContainerMetadata","GetContainerACL","SetContainerMetadata","SetContainerACL","GetFilesystemProperties","AcquireContainerLease","RenewContainerLease","ReleaseContainerLease","BreakContainerLease","ChangeContainerLease","GetContainerServiceMetadata","SetContainerServiceMetadata"), "Other",\n    OperationName == "SetBlobTier", "TierChange",\n    OperationName in ("DeleteBlob","DeleteContainer","DeleteFile","DeleteDirectory","DeleteFilesystem"), "Free",\n    "Unclassified")\n| extend CountsRetrievalBytes = OperationName in ("GetBlob","QueryBlobContents","ReadFile")\n| extend IsSuccess = StatusCode in ("200", "201", "202", "204", "206", "304") or StatusText in~ ("Success", "PartialContent")\n| extend IsBillableOp = BillingCategory != "Free" and (IsSuccess or (IncludeFailedOperations and StatusCode startswith "4" and not(StatusCode in ("401", "403"))));\nlet BlobScoped = ParsedAll\n| where isnotempty(BlobPath) and not(ContainerName in ("$logs", "$blobchangefeed"))\n| extend BlobId = strcat(_ResourceId, "|", ContainerName, "|", BlobPath), UploadBytes = iff(ContentLengthHeader > 0, ContentLengthHeader, coalesce(RequestBodySize, long(0))), ExplicitBlobTier = iff(IsSuccess and OperationName in ("SetBlobTier","PutBlob","PutBlockList","CopyBlob","CopyBlobFromURL","FlushFile") and isnotempty(AccessTier), AccessTier, DestinationAccessTier)\n| extend PutBlobTs = iff(StatusCode == "201" and OperationName == "PutBlob" and UploadBytes > 0, TimeGenerated, datetime(1970-01-01)), PutBlobVal = iff(StatusCode == "201" and OperationName == "PutBlob" and UploadBytes > 0, UploadBytes, long(null)), FullReadTs = iff(StatusCode == "200" and StatusText !~ "PartialContent" and OperationName in ("GetBlob", "ReadFile") and ResponseBodySize > 0, TimeGenerated, datetime(1970-01-01)), FullReadVal = iff(StatusCode == "200" and StatusText !~ "PartialContent" and OperationName in ("GetBlob", "ReadFile") and ResponseBodySize > 0, ResponseBodySize, long(null)), FlushPosTs = iff(StatusCode in ("200", "201") and OperationName == "FlushFile" and FlushPositionBytes > 0, TimeGenerated, datetime(1970-01-01)), FlushPosVal = iff(StatusCode in ("200", "201") and OperationName == "FlushFile" and FlushPositionBytes > 0, FlushPositionBytes, long(null)), LogTierTs = iff(IsSuccess and isnotempty(AccessTier), TimeGenerated, datetime(1970-01-01)), LogTierVal = iff(IsSuccess and isnotempty(AccessTier), AccessTier, ""), DestTierTs = iff(IsSuccess and isnotempty(ExplicitBlobTier), TimeGenerated, datetime(1970-01-01)), DestTierVal = iff(IsSuccess and isnotempty(ExplicitBlobTier), ExplicitBlobTier, "");\nlet BlobAgg = BlobScoped\n| summarize SuccessfulOpCount = countif(IsSuccess), LastObservedRead = maxif(TimeGenerated, IsSuccess and BillingCategory == "Read"), LastObservedWrite = maxif(TimeGenerated, IsSuccess and BillingCategory == "Write"), ReadOps = countif(IsBillableOp and BillingCategory == "Read"), WriteOps = countif(IsBillableOp and BillingCategory == "Write"), OtherOps = countif(IsBillableOp and BillingCategory in ("Other", "TierChange", "Unclassified")), UnclassifiedOps = countif(BillingCategory == "Unclassified"), ReadBytes = sumif(coalesce(ResponseBodySize, long(0)), IsSuccess and CountsRetrievalBytes), LastDeleteTime = maxif(TimeGenerated, IsSuccess and OperationName in ("DeleteBlob", "DeleteFile")), LastMutatingWriteTime = maxif(TimeGenerated, IsSuccess and OperationName in ("PutBlob","PutBlobFromURL","PutBlockList","AppendBlock","AppendBlockThroughCopy","PutPage","CopyBlob","CopyBlobFromURL","FlushFile","RenamePathFile")), LastTierEntryOrWriteTime = maxif(TimeGenerated, IsSuccess and OperationName in ("PutBlob","PutBlobFromURL","PutBlockList","CopyBlob","CopyBlobFromURL","FlushFile","SetBlobTier")), LastPutBlobTime = maxif(TimeGenerated, StatusCode == "201" and OperationName == "PutBlob" and UploadBytes > 0), arg_max(PutBlobTs, PutBlobVal), LastFullReadTime = maxif(TimeGenerated, StatusCode == "200" and StatusText !~ "PartialContent" and OperationName in ("GetBlob", "ReadFile") and ResponseBodySize > 0), arg_max(FullReadTs, FullReadVal), LastFlushPosTime = maxif(TimeGenerated, StatusCode in ("200", "201") and OperationName == "FlushFile" and FlushPositionBytes > 0), arg_max(FlushPosTs, FlushPosVal), LastBlockCommitTime = maxif(TimeGenerated, StatusCode in ("200", "201") and OperationName in ("PutBlockList", "FlushFile")), BlockCommitCount = countif(StatusCode in ("200", "201") and OperationName in ("PutBlockList", "FlushFile")), HasPutBlockFromUrl = countif(IsSuccess and OperationName == "PutBlockFromURL") > 0, HasAppendOrPage = countif(IsSuccess and OperationName in ("AppendBlock","AppendBlockThroughCopy","SealBlob","PutPage")) > 0, LastSetBlobTierTime = maxif(TimeGenerated, IsSuccess and OperationName == "SetBlobTier"), arg_max(LogTierTs, LogTierVal), arg_max(DestTierTs, DestTierVal) by BlobId, _ResourceId, SubscriptionId, ResourceGroup, AccountName, ContainerName, BlobPath;\nlet BlockSums = BlobScoped | where StatusCode in ("200", "201", "202") and OperationName in ("PutBlock", "AppendFile") | join kind=inner (BlobAgg | where isnotnull(LastBlockCommitTime) | project BlobId, LastBlockCommitTime) on BlobId | where TimeGenerated <= LastBlockCommitTime | summarize BlockSessionBytes = sum(UploadBytes) by BlobId;\nlet ScoredBlobs = BlobAgg\n| where SuccessfulOpCount > 0\n| join kind=leftouter BlockSums on BlobId | join kind=leftouter AccountSpan on _ResourceId | join kind=leftouter AccountMeta on _ResourceId\n| where not(isnotnull(LastDeleteTime) and (isnull(LastMutatingWriteTime) or LastDeleteTime > LastMutatingWriteTime))\n| extend EffectiveRedundancy = case(ArgSku has "ZRS", "ZRS", ArgSku has "GRS", "GRS", ArgSku has "LRS", "LRS", DefaultRedundancy), IsUnsupportedConfig = (ArgSku startswith "Premium" or LogTierVal =~ "Premium" or ArgKind =~ "Storage" or HasAppendOrPage)\n| extend ValidPutBlob = isnotnull(LastPutBlobTime) and (isnull(LastMutatingWriteTime) or LastPutBlobTime >= LastMutatingWriteTime), ValidFullRead = isnotnull(LastFullReadTime) and (isnull(LastMutatingWriteTime) or LastFullReadTime >= LastMutatingWriteTime), ValidFlushPos = isnotnull(LastFlushPosTime) and (isnull(LastMutatingWriteTime) or LastFlushPosTime >= LastMutatingWriteTime), ValidBlockSession = isnotnull(LastBlockCommitTime) and coalesce(BlockSessionBytes, long(0)) > 0 and BlockCommitCount == 1 and not(HasPutBlockFromUrl) and (isnull(LastMutatingWriteTime) or LastBlockCommitTime >= LastMutatingWriteTime)\n| extend SizeBytes = case(ValidFullRead and ValidPutBlob and LastFullReadTime >= LastPutBlobTime, todouble(FullReadVal), ValidPutBlob, todouble(PutBlobVal), ValidFullRead, todouble(FullReadVal), ValidFlushPos, todouble(FlushPosVal), ValidBlockSession, todouble(BlockSessionBytes), IncludeAssumedEstimates, round(AssumedBlobSizeGB * exp2(30), 0), real(null))\n| extend SizeEstimationMethod = case(ValidFullRead and ValidPutBlob and LastFullReadTime >= LastPutBlobTime, "FullGetBlob200", ValidPutBlob, "FullPutBlob201", ValidFullRead, "FullGetBlob200", ValidFlushPos, "ADLSFlushPosition", ValidBlockSession, "BlockUploadSessionSum", IncludeAssumedEstimates, "UserAssumedSize", "Unknown")\n| extend SizeConf = case(SizeEstimationMethod in ("FullGetBlob200","FullPutBlob201","ADLSFlushPosition"), "High", SizeEstimationMethod == "BlockUploadSessionSum", "Medium", SizeEstimationMethod == "UserAssumedSize", "Low", "Insufficient Data")\n| extend HasUnresolvedSetBlobTier = isnotnull(LastSetBlobTierTime) and isempty(DestTierVal) and (isnull(LastMutatingWriteTime) or LastSetBlobTierTime > LastMutatingWriteTime)\n| extend ObservedTier = case(IsUnsupportedConfig, "Premium", DestTierVal in~ ("Hot","Cool","Cold","Archive"), strcat(toupper(substring(DestTierVal,0,1)), tolower(substring(DestTierVal,1))), HasUnresolvedSetBlobTier, "Unknown", LogTierVal in~ ("Hot","Cool","Cold","Archive"), strcat(toupper(substring(LogTierVal,0,1)), tolower(substring(LogTierVal,1))), ArgDefaultTier in~ ("Hot","Cool","Cold"), strcat(toupper(substring(ArgDefaultTier,0,1)), tolower(substring(ArgDefaultTier,1))), "Unknown")\n| extend TierConf = case(isnotempty(DestTierVal) or (not(HasUnresolvedSetBlobTier) and isnotempty(ArgDefaultTier) and LogTierVal =~ ArgDefaultTier), "High", not(HasUnresolvedSetBlobTier) and ObservedTier in ("Hot","Cool","Cold"), "Medium", "Insufficient Data")\n| where IncludeUnknownTier or ObservedTier != "Unknown"\n| join kind=leftouter PricingByRed on EffectiveRedundancy\n| extend SizeGB = SizeBytes / exp2(30), Factor = 30.4375 / coalesce(ObservationDays, RequestedDays)\n| extend pR = todouble(ReadOps)*Factor, pW = todouble(WriteOps)*Factor, pO = todouble(OtherOps)*Factor, pRetGB = (todouble(ReadBytes)/exp2(30))*Factor\n| extend HotCost = iff(isnull(SizeGB), real(null), (SizeGB*HotCap)+((pR/10000.0)*HotR)+((pW/10000.0)*HotW)+((pO/10000.0)*HotO)+(pRetGB*HotRet)), CoolCost = iff(isnull(SizeGB), real(null), (SizeGB*CoolCap)+((pR/10000.0)*CoolR)+((pW/10000.0)*CoolW)+((pO/10000.0)*CoolO)+(pRetGB*CoolRet)), ColdCost = iff(isnull(SizeGB), real(null), (SizeGB*ColdCap)+((pR/10000.0)*ColdR)+((pW/10000.0)*ColdW)+((pO/10000.0)*ColdO)+(pRetGB*ColdRet)), ArchElig = IncludeArchive and coalesce(ArchSupported, false) and not(IsUnsupportedConfig)\n| extend ArchCost = iff(not(ArchElig) or isnull(SizeGB), real(null), (SizeGB*ArchCap)+((pR/10000.0)*ArchR)+((pW/10000.0)*ArchW)+((pO/10000.0)*ArchO)+(pRetGB*ArchRet))\n| extend CurrentCost = case(ObservedTier=="Hot", HotCost, ObservedTier=="Cool", CoolCost, ObservedTier=="Cold", ColdCost, ObservedTier=="Archive", ArchCost, real(null)), SrcRank = case(ObservedTier=="Hot", 1, ObservedTier=="Cool", 2, ObservedTier=="Cold", 3, ObservedTier=="Archive", 4, 0)\n| extend SrcMinRet = case(ObservedTier=="Cool" and ArgKind !~ "BlobStorage", CoolMinDays, ObservedTier=="Cold" and ArgKind !~ "BlobStorage", ColdMinDays, ObservedTier=="Archive", ArchMinDays, 0.0), SrcCap = case(ObservedTier=="Cool", CoolCap, ObservedTier=="Cold", ColdCap, ObservedTier=="Archive", ArchCap, 0.0), SrcRead10k = case(ObservedTier=="Hot", HotR, ObservedTier=="Cool", CoolR, ObservedTier=="Cold", ColdR, ObservedTier=="Archive", ArchR, 0.0), SrcRetrGB = case(ObservedTier=="Cool", CoolRet, ObservedTier=="Cold", ColdRet, ObservedTier=="Archive", ArchRet, 0.0)\n| extend DaysInTier = iff(isnotnull(LastTierEntryOrWriteTime), todouble(datetime_diff(\'second\', WindowEnd, LastTierEntryOrWriteTime))/86400.0, real(null))\n| extend EarlyDelDays = case(SrcMinRet <= 0.0, 0.0, isnotnull(DaysInTier), max_of(0.0, SrcMinRet - DaysInTier), 0.0), HasUnprovenEarlyDel = SrcMinRet > 0.0 and isnull(DaysInTier) and coalesce(RawSpanDays, 0.0) < SrcMinRet\n| extend EarlyPenalty = iff(isnull(SizeGB), 0.0, (EarlyDelDays / 30.4375) * SrcCap * SizeGB)\n| extend tHot = iff(ObservedTier=="Hot" or SrcRank==0 or isnull(SizeGB), 0.0, (SrcRead10k/10000.0)+(SizeGB*SrcRetrGB)+EarlyPenalty), tCool = iff(ObservedTier=="Cool" or SrcRank==0 or isnull(SizeGB), 0.0, iff(2 > SrcRank, (CoolW/10000.0)+EarlyPenalty, (SrcRead10k/10000.0)+(SizeGB*SrcRetrGB)+EarlyPenalty)), tCold = iff(ObservedTier=="Cold" or SrcRank==0 or isnull(SizeGB), 0.0, iff(3 > SrcRank, (ColdW/10000.0)+EarlyPenalty, (SrcRead10k/10000.0)+(SizeGB*SrcRetrGB)+EarlyPenalty)), tArch = iff(not(ArchElig) or ObservedTier=="Archive" or SrcRank==0 or isnull(SizeGB), 0.0, (ArchW/10000.0)+EarlyPenalty)\n| extend nHot = iff(ObservedTier=="Hot" or isnull(CurrentCost), real(-1e9), ((CurrentCost-HotCost)*ProjectionMonths)-tHot), nCool = iff(ObservedTier=="Cool" or isnull(CurrentCost), real(-1e9), ((CurrentCost-CoolCost)*ProjectionMonths)-tCool), nCold = iff(ObservedTier=="Cold" or isnull(CurrentCost), real(-1e9), ((CurrentCost-ColdCost)*ProjectionMonths)-tCold), nArch = iff(not(ArchElig) or ObservedTier=="Archive" or isnull(CurrentCost), real(-1e9), ((CurrentCost-ArchCost)*ProjectionMonths)-tArch)\n| extend BestNet = max_of(nHot, nCool, nCold, nArch)\n| extend BestTier = case(BestNet <= 0.0, ObservedTier, BestNet == nHot, "Hot", BestNet == nCool, "Cool", BestNet == nCold, "Cold", BestNet == nArch, "Archive", ObservedTier), LowestScenarioTier = case(isnull(SizeGB), "Unknown", HotCost <= CoolCost and HotCost <= ColdCost, "Hot", CoolCost <= HotCost and CoolCost <= ColdCost, "Cool", "Cold")\n| extend RecommendationConfidence = case(IsUnsupportedConfig, "Low", isnull(SizeGB), "Insufficient Data", ObservedTier == "Unknown" or SizeEstimationMethod == "UserAssumedSize", "Low", SizeConf == "High" and TierConf == "High" and coalesce(RawSpanDays, 0.0) >= 14.0 and not(HasUnprovenEarlyDel) and UnclassifiedOps == 0, "High", SizeConf in ("High","Medium") and TierConf in ("High","Medium"), "Medium", "Low")\n| extend CandCost = case(BestTier=="Hot", HotCost, BestTier=="Cool", CoolCost, BestTier=="Cold", ColdCost, BestTier=="Archive", ArchCost, CurrentCost), CandTrans = case(BestTier=="Hot", tHot, BestTier=="Cool", tCool, BestTier=="Cold", tCold, BestTier=="Archive", tArch, 0.0)\n| extend mSav = iff(isnull(CurrentCost), 0.0, CurrentCost - CandCost), mPct = iff(isnull(CurrentCost) or CurrentCost <= 0.0, 0.0, ((CurrentCost - CandCost) / CurrentCost) * 100.0)\n| extend Eligible = not(IsUnsupportedConfig) and isnotnull(SizeGB) and ObservedTier in ("Hot","Cool","Cold","Archive") and SizeEstimationMethod != "UserAssumedSize" and BestTier != ObservedTier and mSav >= MinimumMonthlySavings and mPct >= MinimumSavingsPercent and BestNet > 0.0 and ConfidenceRank(RecommendationConfidence) >= MinConfRank\n| extend RecommendedTier = case(IsUnsupportedConfig, ObservedTier, isnull(SizeGB), "Insufficient Data", ObservedTier == "Unknown" or SizeEstimationMethod == "UserAssumedSize", strcat(LowestScenarioTier, " (Scenario)"), Eligible, BestTier, ObservedTier)\n| extend DstRank = case(RecommendedTier=="Hot", 1, RecommendedTier=="Cool", 2, RecommendedTier=="Cold", 3, RecommendedTier=="Archive", 4, SrcRank)\n| extend RecommendationCategory = case(IsUnsupportedConfig, "Unsupported", isnull(SizeGB), "Insufficient Data", ObservedTier == "Unknown" or SizeEstimationMethod == "UserAssumedSize", "Scenario Only", Eligible and DstRank > SrcRank, "Down-Tiering", Eligible and DstRank < SrcRank, "Up-Tiering", "Retain Current Tier")\n| extend RecommendedEstimatedCost = iff(Eligible, CandCost, CurrentCost), RecurringMonthlySavings = iff(Eligible, mSav, 0.0), OneTimeTransitionCost = iff(Eligible, CandTrans, 0.0), ProjectedNetSavings = iff(Eligible, BestNet, 0.0)\n| extend SavingsPercentage = iff(Eligible and CurrentCost > 0.0, (RecurringMonthlySavings / CurrentCost) * 100.0, 0.0), PaybackMonths = iff(Eligible and RecurringMonthlySavings > 0.0, round(OneTimeTransitionCost / RecurringMonthlySavings, 2), real(null))\n| extend RemediationCli = iff(Eligible, strcat("az storage blob set-tier --account-name ", AccountName, " --container-name \\"", ContainerName, "\\" --name \\"", BlobPath, "\\" --tier ", RecommendedTier, " --auth-mode login"), "No tier change recommended")\n| extend RecommendationReason = case(IsUnsupportedConfig, "Unsupported configuration: Premium block blob, GPv1, or Append/Page blob does not support online SetBlobTier.", isnull(SizeGB), "Insufficient data because complete blob size could not be established from observed transactions.", ObservedTier == "Unknown", strcat("Scenario only: current tier unconfirmed; ", LowestScenarioTier, " has lowest hypothetical operating cost."), SizeEstimationMethod == "UserAssumedSize", strcat("Scenario only using assumed size; ", LowestScenarioTier, " is lowest cost."), RecommendationCategory == "Down-Tiering", strcat("Move from ", ObservedTier, " to ", RecommendedTier, " because observed retrieval activity (", tostring(round(pRetGB, 3)), " GiB/mo) is low and capacity savings exceed additional transaction and retrieval costs."), RecommendationCategory == "Up-Tiering", strcat("Move from ", ObservedTier, " to ", RecommendedTier, " because historical retrieval volume (", tostring(round(pRetGB, 2)), " GiB/mo) produces higher operating costs in ", ObservedTier, " than in ", RecommendedTier, "."), BestTier != ObservedTier and BestNet <= 0.0 and mSav > 0.0, strcat("Retain ", ObservedTier, " because one-time transition/early-deletion charges ($", tostring(round(CandTrans, 2)), ") exceed ", tostring(ProjectionMonths), "-month gross savings."), strcat("Retain ", ObservedTier, " because alternative tiers do not provide sufficient projected net savings."))\n| where (CurrentTierParam == "All" or ObservedTier == CurrentTierParam) and (RecTierParam == "All" or RecommendedTier startswith RecTierParam);\nScoredBlobs\n| where RecommendationCategory == "Up-Tiering"\n| extend CurrentMonthlyRetrievalCharges = round(case(ObservedTier=="Cold", pRetGB*ColdRet, ObservedTier=="Cool", pRetGB*CoolRet, ObservedTier=="Archive", pRetGB*ArchRet, 0.0), 4)\n| sort by ProjectedNetSavings desc\n| take MaximumResults\n| project\n    StorageAccountResourceId = _ResourceId,\n    AccountPortalUrl = MakePortalResUrl(ArgTenantId, _ResourceId, "/overview"),\n    Container = ContainerName,\n    ContainerPortalUrl = MakeContainerUrl(ArgTenantId, _ResourceId, ContainerName),\n    BlobPath,\n    EstimatedSizeGiB = round(SizeGB, 4),\n    CurrentTier = ObservedTier,\n    RecommendedTier,\n    MonthlyReadOps = round(pR, 1),\n    MonthlyReadGiB = round(pRetGB, 4),\n    CurrentMonthlyRetrievalCharges,\n    CurrentMonthlyCost = round(CurrentCost, 4),\n    RecommendedMonthlyCost = round(RecommendedEstimatedCost, 4),\n    MonthlySavings = round(RecurringMonthlySavings, 4),\n    TransitionCost = round(OneTimeTransitionCost, 4),\n    ProjectedNetSavings = round(ProjectedNetSavings, 4),\n    PaybackMonths,\n    Confidence = RecommendationConfidence,\n    RecommendationReason,\n    RemediationCli'
        size: 0
        title: 'Eligible Up-Tiering Candidates (High Retrieval / Transaction Bleed)'
        timeContextFromParameter: 'ObservationPeriod'
        queryType: 0
        resourceType: 'microsoft.operationalinsights/workspaces'
        crossComponentResources: [
          '{Workspace}'
        ]
        visualization: 'table'
        showExportToExcel: true
        noDataMessage: 'No up-tiering candidates meet the current Min Savings ($/mo) and Min Confidence thresholds.'
        gridSettings: {
          formatters: [
            {
              columnMatch: '^(RecurringMonthlySavings|MonthlySavings|ProjectedNetSavings|ProjectedAnnualNetSavings|MonthlyDelta)$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'colors'
                thresholdsGrid: [
                  {
                    operator: '>'
                    thresholdValue: '0'
                    representation: 'green'
                  }
                  {
                    operator: '<'
                    thresholdValue: '0'
                    representation: 'redBright'
                  }
                  {
                    operator: 'Default'
                    representation: 'gray'
                  }
                ]
              }
              numberFormat: {
                unit: 0
                options: {
                  style: 'currency'
                  currency: 'USD'
                  minimumFractionDigits: 2
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^(CurrentMonthlyRetrievalCharges|OneTimeTransitionCost|TransitionCost)$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'colors'
                thresholdsGrid: [
                  {
                    operator: '>'
                    thresholdValue: '5'
                    representation: 'redBright'
                  }
                  {
                    operator: '>'
                    thresholdValue: '0.01'
                    representation: 'orange'
                  }
                  {
                    operator: 'Default'
                    representation: 'blue'
                  }
                ]
              }
              numberFormat: {
                unit: 0
                options: {
                  style: 'currency'
                  currency: 'USD'
                  minimumFractionDigits: 2
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^(CurrentMonthlyCost|OptimizedMonthlyCost|RecommendedMonthlyCost|CurrentEstimatedCost|RecommendedEstimatedCost|EstimatedHotCost|EstimatedCoolCost|EstimatedColdCost|WarmerMonthlyCost|ColderMonthlyCost)$'
              formatter: 0
              numberFormat: {
                unit: 0
                options: {
                  style: 'currency'
                  currency: 'USD'
                  minimumFractionDigits: 2
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^(CapacityPerGiBMonth|RetrievalPerGiB|ReadPer10k|WritePer10k|ListPer10k|OtherPer10k)$'
              formatter: 0
              numberFormat: {
                unit: 0
                options: {
                  style: 'currency'
                  currency: 'USD'
                  minimumFractionDigits: 4
                  maximumFractionDigits: 5
                }
              }
            }
            {
              columnMatch: '^(ObservedCapacityGiB|EstimatedCapacityGiB|EstimatedSizeGiB|MonthlyReadGiB|MonthlyRetrievedGiB|BreakEvenRetrievalGiB|SimulatedRetrievalGiB|RetrievedGiB)$'
              formatter: 0
              numberFormat: {
                unit: 0
                options: {
                  style: 'decimal'
                  useGrouping: true
                  minimumFractionDigits: 2
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^(SavingsPercentage|CoveragePct)$'
              formatter: 0
              numberFormat: {
                unit: 1
                options: {
                  style: 'decimal'
                  minimumFractionDigits: 1
                  maximumFractionDigits: 1
                }
              }
            }
            {
              columnMatch: '^(PaybackMonths|DaysSinceLastRead|ObservedSpanDays|RequestedDays)$'
              formatter: 0
              numberFormat: {
                unit: 0
                options: {
                  style: 'decimal'
                  useGrouping: true
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^(Blobs|ObservedBlobs|DownTier|UpTier|HighConf|ExcludedOrUnknown|ReadOps|WriteOps|ListOps|MonthlyReadOps|MonthlyWriteOps|MatchingBlobs|RowLimit|MinRetentionDays|TotalTransactions|UnknownSizeBlobs|UnknownTierBlobs|UnclassifiedTransactions|UnsupportedBlobs|SasTokensScrubbed|Transactions|Successful|Billable)$'
              formatter: 0
              numberFormat: {
                unit: 0
                options: {
                  style: 'decimal'
                  useGrouping: true
                  maximumFractionDigits: 0
                }
              }
            }
            {
              columnMatch: '^(CurrentTier|ObservedCurrentTier|RecommendedTier|Tier|EconomicalWinner|DefaultTier)$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'colors'
                thresholdsGrid: [
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Hot'
                    representation: 'orange'
                  }
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Cool'
                    representation: 'lightBlue'
                  }
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Cold'
                    representation: 'blue'
                  }
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Archive'
                    representation: 'purple'
                  }
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Premium'
                    representation: 'magenta'
                  }
                  {
                    operator: 'Default'
                    representation: 'gray'
                  }
                ]
              }
            }
            {
              columnMatch: '^(RecommendationConfidence|Confidence|CoverageConfidence)$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'icons'
                thresholdsGrid: [
                  {
                    operator: '=='
                    thresholdValue: 'High'
                    representation: 'success'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Medium'
                    representation: 'warning'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Low'
                    representation: 'orange'
                  }
                  {
                    operator: 'Default'
                    representation: 'unknown'
                  }
                ]
              }
            }
            {
              columnMatch: '^RecommendationCategory$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'colors'
                thresholdsGrid: [
                  {
                    operator: '=='
                    thresholdValue: 'Down-Tiering'
                    representation: 'green'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Up-Tiering'
                    representation: 'green'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Retain Current Tier'
                    representation: 'blue'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Scenario Only'
                    representation: 'orange'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Unsupported'
                    representation: 'redBright'
                  }
                  {
                    operator: 'Default'
                    representation: 'gray'
                  }
                ]
              }
            }
            {
              columnMatch: '^Supported$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'icons'
                thresholdsGrid: [
                  {
                    operator: '=='
                    thresholdValue: 'Supported'
                    representation: 'success'
                  }
                  {
                    operator: 'Default'
                    representation: 'disabled'
                  }
                ]
              }
            }
            {
              columnMatch: '^CompletenessStatus$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'icons'
                thresholdsGrid: [
                  {
                    operator: 'startsWith'
                    thresholdValue: 'COMPLETE'
                    representation: 'success'
                  }
                  {
                    operator: 'Default'
                    representation: 'warning'
                  }
                ]
              }
            }
            {
              columnMatch: '^(LastObservedRead|LastObservedWrite|EarliestLogUtc|LatestLogUtc)$'
              formatter: 6
              dateFormat: {
                showUtcTime: true
                formatName: 'shortDateTimePattern'
              }
            }
            {
              columnMatch: '^StorageAccountResourceId$'
              formatter: 13
              formatOptions: {
                linkColumn: 'AccountPortalUrl'
                linkTarget: 'Url'
                showIcon: true
              }
            }
            {
              columnMatch: '^Container$'
              formatter: 1
              formatOptions: {
                linkColumn: 'ContainerPortalUrl'
                linkTarget: 'Url'
              }
            }
            {
              columnMatch: '^(AccountPortalUrl|ContainerPortalUrl|RgPortalUrl|SubPortalUrl)$'
              formatter: 5
            }
          ]
          labelSettings: [
            {
              columnId: 'StorageAccountResourceId'
              label: 'Storage Account'
            }
            {
              columnId: 'Container'
              label: 'Container'
            }
            {
              columnId: 'BlobPath'
              label: 'Blob Path'
            }
            {
              columnId: 'AccountSku'
              label: 'Account SKU'
            }
            {
              columnId: 'DefaultTier'
              label: 'Default Tier'
            }
            {
              columnId: 'UsedCapacityBytes'
              label: 'Used Capacity (Avg)'
            }
            {
              columnId: 'TotalTransactions'
              label: 'Total Transactions'
            }
            {
              columnId: 'CurrentTier'
              label: 'Current Tier'
            }
            {
              columnId: 'ObservedCurrentTier'
              label: 'Current Tier'
            }
            {
              columnId: 'RecommendedTier'
              label: 'Recommended Tier'
            }
            {
              columnId: 'RecommendationCategory'
              label: 'Action Category'
            }
            {
              columnId: 'Blobs'
              label: 'Active Blobs'
            }
            {
              columnId: 'ObservedBlobs'
              label: 'Active Blobs'
            }
            {
              columnId: 'ObservedCapacityGiB'
              label: 'Capacity (GiB)'
            }
            {
              columnId: 'EstimatedCapacityGiB'
              label: 'Capacity (GiB)'
            }
            {
              columnId: 'EstimatedSizeGiB'
              label: 'Size (GiB)'
            }
            {
              columnId: 'SizeEstimationMethod'
              label: 'Size Method'
            }
            {
              columnId: 'MonthlyReadGiB'
              label: 'Monthly Read (GiB)'
            }
            {
              columnId: 'MonthlyRetrievedGiB'
              label: 'Monthly Read (GiB)'
            }
            {
              columnId: 'MonthlyReadOps'
              label: 'Monthly Read Ops'
            }
            {
              columnId: 'MonthlyWriteOps'
              label: 'Monthly Write Ops'
            }
            {
              columnId: 'ReadOps'
              label: 'Read Ops'
            }
            {
              columnId: 'WriteOps'
              label: 'Write Ops'
            }
            {
              columnId: 'ListOps'
              label: 'List Ops'
            }
            {
              columnId: 'CurrentMonthlyCost'
              label: 'Current ($/mo)'
            }
            {
              columnId: 'CurrentEstimatedCost'
              label: 'Current ($/mo)'
            }
            {
              columnId: 'OptimizedMonthlyCost'
              label: 'Optimized ($/mo)'
            }
            {
              columnId: 'RecommendedMonthlyCost'
              label: 'Recommended ($/mo)'
            }
            {
              columnId: 'RecommendedEstimatedCost'
              label: 'Recommended ($/mo)'
            }
            {
              columnId: 'MonthlySavings'
              label: 'Savings ($/mo)'
            }
            {
              columnId: 'RecurringMonthlySavings'
              label: 'Savings ($/mo)'
            }
            {
              columnId: 'MonthlyDelta'
              label: 'Monthly Savings ($/mo)'
            }
            {
              columnId: 'SavingsPercentage'
              label: 'Savings (%)'
            }
            {
              columnId: 'TransitionCost'
              label: 'Transition ($)'
            }
            {
              columnId: 'OneTimeTransitionCost'
              label: 'Transition ($)'
            }
            {
              columnId: 'CurrentMonthlyRetrievalCharges'
              label: 'Retrieval Bleed ($/mo)'
            }
            {
              columnId: 'ProjectedNetSavings'
              label: 'Net Savings ($)'
            }
            {
              columnId: 'ProjectedAnnualNetSavings'
              label: 'Net Savings ($)'
            }
            {
              columnId: 'PaybackMonths'
              label: 'Payback (Mo)'
            }
            {
              columnId: 'Confidence'
              label: 'Confidence'
            }
            {
              columnId: 'RecommendationConfidence'
              label: 'Confidence'
            }
            {
              columnId: 'CoverageConfidence'
              label: 'Coverage Confidence'
            }
            {
              columnId: 'RecommendedTierMix'
              label: 'Recommended Tier Mix'
            }
            {
              columnId: 'EstimatedHotCost'
              label: 'Hot ($/mo)'
            }
            {
              columnId: 'EstimatedCoolCost'
              label: 'Cool ($/mo)'
            }
            {
              columnId: 'EstimatedColdCost'
              label: 'Cold ($/mo)'
            }
            {
              columnId: 'LastObservedRead'
              label: 'Last Read (UTC)'
            }
            {
              columnId: 'LastObservedWrite'
              label: 'Last Write (UTC)'
            }
            {
              columnId: 'DaysSinceLastRead'
              label: 'Days Since Read'
            }
            {
              columnId: 'DownTier'
              label: 'Down-Tier Blobs'
            }
            {
              columnId: 'UpTier'
              label: 'Up-Tier Blobs'
            }
            {
              columnId: 'HighConf'
              label: 'High Confidence'
            }
            {
              columnId: 'ExcludedOrUnknown'
              label: 'Excluded / Unknown'
            }
            {
              columnId: 'ResourceGroup'
              label: 'Resource Group'
            }
            {
              columnId: 'Subscription'
              label: 'Subscription'
            }
            {
              columnId: 'RecommendationReason'
              label: 'Recommendation Rationale'
            }
            {
              columnId: 'RemediationCli'
              label: 'CLI Remediation Preview (Read-Only)'
            }
            {
              columnId: 'LifecyclePolicySnippet'
              label: 'Lifecycle Rule JSON (Read-Only Preview)'
            }
            {
              columnId: 'Component'
              label: 'Cost Component'
            }
            {
              columnId: 'MatchingBlobs'
              label: 'Matching Blobs'
            }
            {
              columnId: 'RowLimit'
              label: 'Row Limit'
            }
            {
              columnId: 'CompletenessStatus'
              label: 'Completeness Status'
            }
            {
              columnId: 'InactivityBucket'
              label: 'Read Inactivity Bucket'
            }
            {
              columnId: 'Comparison'
              label: 'Tier Comparison'
            }
            {
              columnId: 'BreakEvenRetrievalGiB'
              label: 'Break-Even Retrieval (GiB/mo)'
            }
            {
              columnId: 'SimulatedRetrievalGiB'
              label: 'Simulated Retrieval (GiB/mo)'
            }
            {
              columnId: 'WarmerMonthlyCost'
              label: 'Warmer Tier ($/mo)'
            }
            {
              columnId: 'ColderMonthlyCost'
              label: 'Colder Tier ($/mo)'
            }
            {
              columnId: 'EconomicalWinner'
              label: 'Recommended Tier'
            }
            {
              columnId: 'Tier'
              label: 'Access Tier'
            }
            {
              columnId: 'Supported'
              label: 'Availability'
            }
            {
              columnId: 'CapacityPerGiBMonth'
              label: 'Capacity ($/GiB-mo)'
            }
            {
              columnId: 'RetrievalPerGiB'
              label: 'Retrieval ($/GiB)'
            }
            {
              columnId: 'ReadPer10k'
              label: 'Read ($/10k)'
            }
            {
              columnId: 'WritePer10k'
              label: 'Write ($/10k)'
            }
            {
              columnId: 'ListPer10k'
              label: 'List ($/10k)'
            }
            {
              columnId: 'OtherPer10k'
              label: 'Other ($/10k)'
            }
            {
              columnId: 'MinRetentionDays'
              label: 'Min Retention (Days)'
            }
            {
              columnId: 'Region'
              label: 'Region'
            }
            {
              columnId: 'Redundancy'
              label: 'Redundancy'
            }
            {
              columnId: 'Currency'
              label: 'Currency'
            }
            {
              columnId: 'Unit'
              label: 'Billing Unit'
            }
            {
              columnId: 'EffectiveDate'
              label: 'Effective Date'
            }
            {
              columnId: 'PricingSource'
              label: 'Pricing Source'
            }
            {
              columnId: 'CoveragePct'
              label: 'Coverage (%)'
            }
            {
              columnId: 'ObservedSpanDays'
              label: 'Observed Span (Days)'
            }
            {
              columnId: 'RequestedDays'
              label: 'Window (Days)'
            }
            {
              columnId: 'UnknownSizeBlobs'
              label: 'Unknown Size'
            }
            {
              columnId: 'UnknownTierBlobs'
              label: 'Unknown Tier'
            }
            {
              columnId: 'UnclassifiedTransactions'
              label: 'Unclassified Ops'
            }
            {
              columnId: 'UnsupportedBlobs'
              label: 'Unsupported Blobs'
            }
            {
              columnId: 'SasTokensScrubbed'
              label: 'SAS URIs Scrubbed'
            }
            {
              columnId: 'EarliestLogUtc'
              label: 'Earliest Log (UTC)'
            }
            {
              columnId: 'LatestLogUtc'
              label: 'Latest Log (UTC)'
            }
            {
              columnId: 'OperationName'
              label: 'Operation Name'
            }
            {
              columnId: 'Category'
              label: 'Log Category'
            }
            {
              columnId: 'BillingCategory'
              label: 'Billing Category'
            }
            {
              columnId: 'Transactions'
              label: 'Total Ops'
            }
            {
              columnId: 'Successful'
              label: 'Successful Ops'
            }
            {
              columnId: 'Billable'
              label: 'Billable Ops'
            }
            {
              columnId: 'RetrievedGiB'
              label: 'Retrieved (GiB)'
            }
            {
              columnId: 'ColumnName'
              label: 'Column Name'
            }
            {
              columnId: 'ColumnType'
              label: 'Column Type'
            }
            {
              columnId: 'DataType'
              label: 'Data Type'
            }
          ]
          filter: true
        }
        exportToExcelOptions: 'visible'
      }
      name: 'sec5-uptier-table'
      conditionalVisibility: {
        parameterName: 'ActiveTab'
        comparison: 'isEqualTo'
        value: 'UpTiering'
      }
    }
    {
      'type': 1
      content: {
        json: '## Section 6: Storage Account Analysis\n*Click any Storage Account row below to filter Section 7 (Container Analysis & Lifecycle Policy Preview).*'
      }
      name: 'sec6-header'
      conditionalVisibility: {
        parameterName: 'ActiveTab'
        comparison: 'isEqualTo'
        value: 'DrillDown'
      }
    }
    {
      'type': 3
      content: {
        version: 'KqlItem/1.0'
        query: 'let WindowStart = {ObservationPeriod:start};\nlet WindowEnd = {ObservationPeriod:end};\nlet RequestedDays = max_of(0.0417, todouble(datetime_diff(\'second\', WindowEnd, WindowStart)) / 86400.0);\nlet NormalizationFloorDays = coalesce(todouble(\'{NormalizationFloorDays:escape}\'), 1.0);\nlet RawSub = \'{Subscription:escape}\';\nlet SubFilter = split(RawSub, \',\');\nlet FilterAllSubs = isempty(RawSub) or RawSub == \'*\' or RawSub == \'value::all\' or set_has_element(SubFilter, \'*\') or set_has_element(SubFilter, \'value::all\');\nlet RawAcct = tolower(\'{StorageAccount:escape}\');\nlet AcctFilter = split(RawAcct, \',\');\nlet FilterAllAccts = isempty(RawAcct) or RawAcct == \'*\' or RawAcct == \'value::all\' or set_has_element(AcctFilter, \'*\') or set_has_element(AcctFilter, \'value::all\');\nlet RawCont = \'{Container:escape}\';\nlet ContFilter = split(RawCont, \',\');\nlet FilterAllConts = isempty(RawCont) or RawCont == \'*\' or RawCont == \'value::all\' or set_has_element(ContFilter, \'*\') or set_has_element(ContFilter, \'value::all\');\nlet RawBlobSearch = trim(@\'["\\s]+\', \'{BlobFilter:escape}\');\nlet BlobSearch = iff(RawBlobSearch == \'<unset>\', \'\', RawBlobSearch);\nlet CurrentTierParam = iff(isempty(\'{CurrentTier:escape}\'), \'All\', \'{CurrentTier:escape}\');\nlet RecTierParam = iff(isempty(\'{RecommendedTier:escape}\'), \'All\', \'{RecommendedTier:escape}\');\nlet DefaultRedundancy = iff(isempty(\'{Redundancy:escape}\'), \'LRS\', \'{Redundancy:escape}\');\nlet ProjectionMonths = max_of(1.0, coalesce(todouble(\'{ProjectionMonths:escape}\'), 12.0));\nlet MinimumMonthlySavings = max_of(0.0, coalesce(todouble(\'{MinimumMonthlySavings:escape}\'), 1.0));\nlet MinimumSavingsPercent = max_of(0.0, coalesce(todouble(\'{MinimumSavingsPercent:escape}\'), 10.0));\nlet MinimumConfidence = iff(isempty(\'{MinimumConfidence:escape}\'), \'Medium\', \'{MinimumConfidence:escape}\');\nlet MaximumResults = max_of(1, coalesce(toint(\'{MaximumResults:escape}\'), 1000));\nlet IncludeArchive = (\'{IncludeArchive:escape}\' == \'true\');\nlet IncludeUnknownTier = (\'{IncludeUnknownTier:escape}\' != \'false\');\nlet IncludeFailedOperations = (\'{IncludeFailedOperations:escape}\' != \'false\');\nlet IncludeAssumedEstimates = (\'{IncludeAssumedEstimates:escape}\' == \'true\');\nlet AssumedBlobSizeGB = max_of(0.001, coalesce(todouble(\'{AssumedBlobSizeGB:escape}\'), 1.0));\nlet CapParts = split(\'{CustomCapRates:escape}\', \',\');\nlet RetParts = split(\'{CustomRetrRates:escape}\', \',\');\nlet OvHotCap  = todouble(tostring(CapParts[0]));\nlet OvCoolCap = todouble(tostring(CapParts[1]));\nlet OvColdCap = todouble(tostring(CapParts[2]));\nlet OvCoolRet = todouble(tostring(RetParts[0]));\nlet OvColdRet = todouble(tostring(RetParts[1]));\nlet ConfidenceRank = (c: string) { case(c == "High", 3, c == "Medium", 2, c == "Low", 1, 0) };\nlet MinConfRank = ConfidenceRank(MinimumConfidence);\nlet AccountMeta = print s = \'{AccountMetadataCompact:escape}\'\n    | mv-expand Entry = split(s, \';\') to typeof(string)\n    | where isnotempty(Entry) and Entry contains \'~\'\n    | extend p = split(Entry, \'~\')\n    | project _ResourceId = tolower(tostring(p[0])), ArgDefaultTier = tostring(p[1]), ArgSku = tostring(p[2]), ArgKind = tostring(p[3]), ArgIsHns = tobool(p[4]), ArgTenantId = tostring(p[5]);\nlet MakePortalResUrl = (tid: string, resPath: string, suffix: string) { strcat(iff(isnotempty(tid), strcat("https://portal.azure.com/#@", tid, "/resource"), "https://portal.azure.com/#resource"), resPath, suffix) };\nlet MakeContainerUrl = (tid: string, acctId: string, contName: string) { strcat(iff(isnotempty(tid), strcat("https://portal.azure.com/#@", tid, "/view"), "https://portal.azure.com/#view"), "/Microsoft_Azure_Storage/ContainerMenuBlade/~/overview/storageAccountId/", replace_string(acctId, "/", "%2F"), "/path/", contName) };\nlet PricingByRed = datatable(EffectiveRedundancy:string, HotCap:real, HotW:real, HotR:real, HotO:real, HotRet:real, ListPer10k:real, CoolCap:real, CoolW:real, CoolR:real, CoolO:real, CoolRet:real, CoolMinDays:real, ColdCap:real, ColdW:real, ColdR:real, ColdO:real, ColdRet:real, ColdMinDays:real, ArchCap:real, ArchW:real, ArchR:real, ArchO:real, ArchRet:real, ArchMinDays:real, ArchSupported:bool)\n[\n    "LRS", 0.0208,0.055, 0.0044,0.0044,0.0,0.055,  0.0152,0.10, 0.01,  0.0044,0.01,30.0, 0.0036,0.18, 0.10, 0.0044,0.03,90.0, 0.00099,0.11,5.50,0.0044,0.02,180.0,true,\n    "ZRS", 0.0260,0.0688,0.0055,0.0055,0.0,0.0688, 0.0190,0.125,0.0125,0.0055,0.01,30.0, 0.0045,0.225,0.125,0.0055,0.03,90.0, 0.0,    0.0, 0.0, 0.0,   0.0, 180.0,false,\n    "GRS", 0.0458,0.11,  0.0044,0.0044,0.0,0.11,   0.0254,0.20, 0.01,  0.0044,0.01,30.0, 0.0081,0.36, 0.10, 0.0044,0.03,90.0, 0.00299,0.21,5.50,0.0044,0.02,180.0,true\n]\n| extend HotCap = coalesce(OvHotCap, HotCap), CoolCap = coalesce(OvCoolCap, CoolCap), ColdCap = coalesce(OvColdCap, ColdCap), CoolRet = coalesce(OvCoolRet, CoolRet), ColdRet = coalesce(OvColdRet, ColdRet);\nlet EmptyLogs = datatable(TimeGenerated:datetime, _ResourceId:string, _SubscriptionId:string, AccountName:string, Category:string, OperationName:string, ObjectKey:string, Uri:string, StatusCode:string, StatusText:string, AccessTier:string, ContentLengthHeader:long, RequestBodySize:long, ResponseBodySize:long, _BilledSize:real)[];\nlet LiveEvents = union isfuzzy=true EmptyLogs, (\n    StorageBlobLogs\n    | where TimeGenerated between (WindowStart .. WindowEnd)\n    | project TimeGenerated, _ResourceId = tostring(split(tolower(tostring(_ResourceId)), "/blobservices/")[0]), _SubscriptionId = tolower(tostring(column_ifexists("_SubscriptionId", ""))), AccountName = tostring(AccountName), Category = tostring(Category), OperationName = tostring(OperationName), ObjectKey = tostring(ObjectKey), Uri = tostring(Uri), StatusCode = tostring(StatusCode), StatusText = tostring(StatusText), AccessTier = tostring(column_ifexists("AccessTier", "")), DestinationAccessTier = tostring(column_ifexists("DestinationAccessTier", "")), ContentLengthHeader = tolong(column_ifexists("ContentLengthHeader", long(0))), RequestBodySize = tolong(RequestBodySize), ResponseBodySize = tolong(ResponseBodySize), _BilledSize = todouble(column_ifexists("_BilledSize", real(1200.0)))\n);\nlet RawEvents = LiveEvents\n| extend SubscriptionId = iff(isnotempty(_SubscriptionId), _SubscriptionId, tostring(split(_ResourceId, "/")[2])), ResourceGroup = tostring(split(_ResourceId, "/")[4]), AccountName = iff(isnotempty(AccountName), AccountName, tostring(split(_ResourceId, "/")[8])), DestinationAccessTier = tostring(column_ifexists("DestinationAccessTier", ""))\n| where (FilterAllSubs or SubscriptionId in (SubFilter) or strcat("/subscriptions/", SubscriptionId) in (SubFilter)) and (FilterAllAccts or _ResourceId in (AcctFilter) or tolower(AccountName) in (AcctFilter));\nlet AccountSpan = RawEvents | summarize E = min(TimeGenerated), L = max(TimeGenerated) by _ResourceId | extend RawSpanDays = todouble(datetime_diff(\'second\', L, E)) / 86400.0 | extend ObservationDays = max_of(NormalizationFloorDays, RawSpanDays);\nlet ParsedAll = RawEvents\n| extend HasSasToken = (Uri has "sig="), CleanKey = trim(@\'["\\s]+\', ObjectKey), ParsedUri = parse_url(Uri)\n| extend ResTypeParam = tolower(tostring(ParsedUri.["Query Parameters"].restype)), FlushPositionBytes = tolong(ParsedUri.["Query Parameters"].position), RawNoSlash = trim_start("/", CleanKey)\n| extend RelPath = iff(isnotempty(RawNoSlash) and isnotempty(AccountName) and tolower(RawNoSlash) startswith strcat(tolower(AccountName), "/"), substring(RawNoSlash, strlen(AccountName) + 1), iff(tolower(RawNoSlash) == tolower(AccountName), "", iff(isnotempty(RawNoSlash), RawNoSlash, trim_start("/", tostring(ParsedUri.Path)))))\n| extend SlashIdx = indexof(RelPath, "/")\n| extend RawContainer = iff(SlashIdx < 0, RelPath, substring(RelPath, 0, SlashIdx)), RawBlob = iff(SlashIdx < 0, "", substring(RelPath, SlashIdx + 1))\n| extend IsAccountOp = isempty(RawContainer) or OperationName in ("ListContainers","ListFilesystems","GetAccountInformation","GetBlobServiceProperties","SetBlobServiceProperties","GetBlobServiceStats","GetUserDelegationKey")\n| extend ContainerName = iff(IsAccountOp, "", url_decode(RawContainer))\n| where FilterAllConts or IsAccountOp or ContainerName in (ContFilter)\n| extend IsContainerOp = IsAccountOp or isempty(RawBlob) or ResTypeParam in ("container", "filesystem") or OperationName in ("ListBlobs","CreateContainer","DeleteContainer","RestoreContainer","FindBlobsByTags","ListFilesystemDir","ListFilesystemFile","GetContainerProperties","GetContainerMetadata","GetContainerACL","SetContainerMetadata","SetContainerACL","GetContainerServiceMetadata","SetContainerServiceMetadata","CreateFilesystem","DeleteFilesystem","GetFilesystemProperties","SetFilesystemProperties")\n| extend BlobPath = iff(IsContainerOp, "", url_decode(RawBlob))\n| where isempty(BlobSearch) or IsContainerOp or BlobPath contains BlobSearch\n| extend BillingCategory = case(\n    OperationName in ("GetBlob","QueryBlobContents","ReadFile","GetFileProperties","GetPathStatus","GetPathAccessControl"), "Read",\n    OperationName in ("PutBlob","PutBlobFromURL","PutBlock","PutBlockFromURL","PutBlockList","AppendBlock","AppendBlockThroughCopy","SealBlob","PutPage","CopyBlob","CopyBlobFromURL","UndeleteBlob","CreateFilesystem","SetFilesystemProperties","CreatePathFile","CreatePathDir","AppendFile","FlushFile","SetFileProperties","SetPathAccessControl","SetPathAccessControlRecursive","RenamePathFile","RenamePathDir"), "Write",\n    OperationName in ("ListBlobs","ListContainers","CreateContainer","RestoreContainer","FindBlobsByTags","ListFilesystems","ListFilesystemDir","ListFilesystemFile"), "List",\n    OperationName in ("GetBlobProperties","GetBlobMetadata","GetBlobTags","GetBlockList","SetBlobProperties","SetBlobMetadata","SetBlobTags","SetBlobExpiry","SnapshotBlob","AcquireBlobLease","RenewBlobLease","ReleaseBlobLease","BreakBlobLease","ChangeBlobLease","LeaseFile","AbortCopyBlob","IncrementalCopyBlob","GetAccountInformation","GetBlobServiceProperties","SetBlobServiceProperties","GetBlobServiceStats","GetUserDelegationKey","BlobPreflightRequest","GetContainerProperties","GetContainerMetadata","GetContainerACL","SetContainerMetadata","SetContainerACL","GetFilesystemProperties","AcquireContainerLease","RenewContainerLease","ReleaseContainerLease","BreakContainerLease","ChangeContainerLease","GetContainerServiceMetadata","SetContainerServiceMetadata"), "Other",\n    OperationName == "SetBlobTier", "TierChange",\n    OperationName in ("DeleteBlob","DeleteContainer","DeleteFile","DeleteDirectory","DeleteFilesystem"), "Free",\n    "Unclassified")\n| extend CountsRetrievalBytes = OperationName in ("GetBlob","QueryBlobContents","ReadFile")\n| extend IsSuccess = StatusCode in ("200", "201", "202", "204", "206", "304") or StatusText in~ ("Success", "PartialContent")\n| extend IsBillableOp = BillingCategory != "Free" and (IsSuccess or (IncludeFailedOperations and StatusCode startswith "4" and not(StatusCode in ("401", "403"))));\nlet BlobScoped = ParsedAll\n| where isnotempty(BlobPath) and not(ContainerName in ("$logs", "$blobchangefeed"))\n| extend BlobId = strcat(_ResourceId, "|", ContainerName, "|", BlobPath), UploadBytes = iff(ContentLengthHeader > 0, ContentLengthHeader, coalesce(RequestBodySize, long(0))), ExplicitBlobTier = iff(IsSuccess and OperationName in ("SetBlobTier","PutBlob","PutBlockList","CopyBlob","CopyBlobFromURL","FlushFile") and isnotempty(AccessTier), AccessTier, DestinationAccessTier)\n| extend PutBlobTs = iff(StatusCode == "201" and OperationName == "PutBlob" and UploadBytes > 0, TimeGenerated, datetime(1970-01-01)), PutBlobVal = iff(StatusCode == "201" and OperationName == "PutBlob" and UploadBytes > 0, UploadBytes, long(null)), FullReadTs = iff(StatusCode == "200" and StatusText !~ "PartialContent" and OperationName in ("GetBlob", "ReadFile") and ResponseBodySize > 0, TimeGenerated, datetime(1970-01-01)), FullReadVal = iff(StatusCode == "200" and StatusText !~ "PartialContent" and OperationName in ("GetBlob", "ReadFile") and ResponseBodySize > 0, ResponseBodySize, long(null)), FlushPosTs = iff(StatusCode in ("200", "201") and OperationName == "FlushFile" and FlushPositionBytes > 0, TimeGenerated, datetime(1970-01-01)), FlushPosVal = iff(StatusCode in ("200", "201") and OperationName == "FlushFile" and FlushPositionBytes > 0, FlushPositionBytes, long(null)), LogTierTs = iff(IsSuccess and isnotempty(AccessTier), TimeGenerated, datetime(1970-01-01)), LogTierVal = iff(IsSuccess and isnotempty(AccessTier), AccessTier, ""), DestTierTs = iff(IsSuccess and isnotempty(ExplicitBlobTier), TimeGenerated, datetime(1970-01-01)), DestTierVal = iff(IsSuccess and isnotempty(ExplicitBlobTier), ExplicitBlobTier, "");\nlet BlobAgg = BlobScoped\n| summarize SuccessfulOpCount = countif(IsSuccess), LastObservedRead = maxif(TimeGenerated, IsSuccess and BillingCategory == "Read"), LastObservedWrite = maxif(TimeGenerated, IsSuccess and BillingCategory == "Write"), ReadOps = countif(IsBillableOp and BillingCategory == "Read"), WriteOps = countif(IsBillableOp and BillingCategory == "Write"), OtherOps = countif(IsBillableOp and BillingCategory in ("Other", "TierChange", "Unclassified")), UnclassifiedOps = countif(BillingCategory == "Unclassified"), ReadBytes = sumif(coalesce(ResponseBodySize, long(0)), IsSuccess and CountsRetrievalBytes), LastDeleteTime = maxif(TimeGenerated, IsSuccess and OperationName in ("DeleteBlob", "DeleteFile")), LastMutatingWriteTime = maxif(TimeGenerated, IsSuccess and OperationName in ("PutBlob","PutBlobFromURL","PutBlockList","AppendBlock","AppendBlockThroughCopy","PutPage","CopyBlob","CopyBlobFromURL","FlushFile","RenamePathFile")), LastTierEntryOrWriteTime = maxif(TimeGenerated, IsSuccess and OperationName in ("PutBlob","PutBlobFromURL","PutBlockList","CopyBlob","CopyBlobFromURL","FlushFile","SetBlobTier")), LastPutBlobTime = maxif(TimeGenerated, StatusCode == "201" and OperationName == "PutBlob" and UploadBytes > 0), arg_max(PutBlobTs, PutBlobVal), LastFullReadTime = maxif(TimeGenerated, StatusCode == "200" and StatusText !~ "PartialContent" and OperationName in ("GetBlob", "ReadFile") and ResponseBodySize > 0), arg_max(FullReadTs, FullReadVal), LastFlushPosTime = maxif(TimeGenerated, StatusCode in ("200", "201") and OperationName == "FlushFile" and FlushPositionBytes > 0), arg_max(FlushPosTs, FlushPosVal), LastBlockCommitTime = maxif(TimeGenerated, StatusCode in ("200", "201") and OperationName in ("PutBlockList", "FlushFile")), BlockCommitCount = countif(StatusCode in ("200", "201") and OperationName in ("PutBlockList", "FlushFile")), HasPutBlockFromUrl = countif(IsSuccess and OperationName == "PutBlockFromURL") > 0, HasAppendOrPage = countif(IsSuccess and OperationName in ("AppendBlock","AppendBlockThroughCopy","SealBlob","PutPage")) > 0, LastSetBlobTierTime = maxif(TimeGenerated, IsSuccess and OperationName == "SetBlobTier"), arg_max(LogTierTs, LogTierVal), arg_max(DestTierTs, DestTierVal) by BlobId, _ResourceId, SubscriptionId, ResourceGroup, AccountName, ContainerName, BlobPath;\nlet BlockSums = BlobScoped | where StatusCode in ("200", "201", "202") and OperationName in ("PutBlock", "AppendFile") | join kind=inner (BlobAgg | where isnotnull(LastBlockCommitTime) | project BlobId, LastBlockCommitTime) on BlobId | where TimeGenerated <= LastBlockCommitTime | summarize BlockSessionBytes = sum(UploadBytes) by BlobId;\nlet ScoredBlobs = BlobAgg\n| where SuccessfulOpCount > 0\n| join kind=leftouter BlockSums on BlobId | join kind=leftouter AccountSpan on _ResourceId | join kind=leftouter AccountMeta on _ResourceId\n| where not(isnotnull(LastDeleteTime) and (isnull(LastMutatingWriteTime) or LastDeleteTime > LastMutatingWriteTime))\n| extend EffectiveRedundancy = case(ArgSku has "ZRS", "ZRS", ArgSku has "GRS", "GRS", ArgSku has "LRS", "LRS", DefaultRedundancy), IsUnsupportedConfig = (ArgSku startswith "Premium" or LogTierVal =~ "Premium" or ArgKind =~ "Storage" or HasAppendOrPage)\n| extend ValidPutBlob = isnotnull(LastPutBlobTime) and (isnull(LastMutatingWriteTime) or LastPutBlobTime >= LastMutatingWriteTime), ValidFullRead = isnotnull(LastFullReadTime) and (isnull(LastMutatingWriteTime) or LastFullReadTime >= LastMutatingWriteTime), ValidFlushPos = isnotnull(LastFlushPosTime) and (isnull(LastMutatingWriteTime) or LastFlushPosTime >= LastMutatingWriteTime), ValidBlockSession = isnotnull(LastBlockCommitTime) and coalesce(BlockSessionBytes, long(0)) > 0 and BlockCommitCount == 1 and not(HasPutBlockFromUrl) and (isnull(LastMutatingWriteTime) or LastBlockCommitTime >= LastMutatingWriteTime)\n| extend SizeBytes = case(ValidFullRead and ValidPutBlob and LastFullReadTime >= LastPutBlobTime, todouble(FullReadVal), ValidPutBlob, todouble(PutBlobVal), ValidFullRead, todouble(FullReadVal), ValidFlushPos, todouble(FlushPosVal), ValidBlockSession, todouble(BlockSessionBytes), IncludeAssumedEstimates, round(AssumedBlobSizeGB * exp2(30), 0), real(null))\n| extend SizeEstimationMethod = case(ValidFullRead and ValidPutBlob and LastFullReadTime >= LastPutBlobTime, "FullGetBlob200", ValidPutBlob, "FullPutBlob201", ValidFullRead, "FullGetBlob200", ValidFlushPos, "ADLSFlushPosition", ValidBlockSession, "BlockUploadSessionSum", IncludeAssumedEstimates, "UserAssumedSize", "Unknown")\n| extend SizeConf = case(SizeEstimationMethod in ("FullGetBlob200","FullPutBlob201","ADLSFlushPosition"), "High", SizeEstimationMethod == "BlockUploadSessionSum", "Medium", SizeEstimationMethod == "UserAssumedSize", "Low", "Insufficient Data")\n| extend HasUnresolvedSetBlobTier = isnotnull(LastSetBlobTierTime) and isempty(DestTierVal) and (isnull(LastMutatingWriteTime) or LastSetBlobTierTime > LastMutatingWriteTime)\n| extend ObservedTier = case(IsUnsupportedConfig, "Premium", DestTierVal in~ ("Hot","Cool","Cold","Archive"), strcat(toupper(substring(DestTierVal,0,1)), tolower(substring(DestTierVal,1))), HasUnresolvedSetBlobTier, "Unknown", LogTierVal in~ ("Hot","Cool","Cold","Archive"), strcat(toupper(substring(LogTierVal,0,1)), tolower(substring(LogTierVal,1))), ArgDefaultTier in~ ("Hot","Cool","Cold"), strcat(toupper(substring(ArgDefaultTier,0,1)), tolower(substring(ArgDefaultTier,1))), "Unknown")\n| extend TierConf = case(isnotempty(DestTierVal) or (not(HasUnresolvedSetBlobTier) and isnotempty(ArgDefaultTier) and LogTierVal =~ ArgDefaultTier), "High", not(HasUnresolvedSetBlobTier) and ObservedTier in ("Hot","Cool","Cold"), "Medium", "Insufficient Data")\n| where IncludeUnknownTier or ObservedTier != "Unknown"\n| join kind=leftouter PricingByRed on EffectiveRedundancy\n| extend SizeGB = SizeBytes / exp2(30), Factor = 30.4375 / coalesce(ObservationDays, RequestedDays)\n| extend pR = todouble(ReadOps)*Factor, pW = todouble(WriteOps)*Factor, pO = todouble(OtherOps)*Factor, pRetGB = (todouble(ReadBytes)/exp2(30))*Factor\n| extend HotCost = iff(isnull(SizeGB), real(null), (SizeGB*HotCap)+((pR/10000.0)*HotR)+((pW/10000.0)*HotW)+((pO/10000.0)*HotO)+(pRetGB*HotRet)), CoolCost = iff(isnull(SizeGB), real(null), (SizeGB*CoolCap)+((pR/10000.0)*CoolR)+((pW/10000.0)*CoolW)+((pO/10000.0)*CoolO)+(pRetGB*CoolRet)), ColdCost = iff(isnull(SizeGB), real(null), (SizeGB*ColdCap)+((pR/10000.0)*ColdR)+((pW/10000.0)*ColdW)+((pO/10000.0)*ColdO)+(pRetGB*ColdRet)), ArchElig = IncludeArchive and coalesce(ArchSupported, false) and not(IsUnsupportedConfig)\n| extend ArchCost = iff(not(ArchElig) or isnull(SizeGB), real(null), (SizeGB*ArchCap)+((pR/10000.0)*ArchR)+((pW/10000.0)*ArchW)+((pO/10000.0)*ArchO)+(pRetGB*ArchRet))\n| extend CurrentCost = case(ObservedTier=="Hot", HotCost, ObservedTier=="Cool", CoolCost, ObservedTier=="Cold", ColdCost, ObservedTier=="Archive", ArchCost, real(null)), SrcRank = case(ObservedTier=="Hot", 1, ObservedTier=="Cool", 2, ObservedTier=="Cold", 3, ObservedTier=="Archive", 4, 0)\n| extend SrcMinRet = case(ObservedTier=="Cool" and ArgKind !~ "BlobStorage", CoolMinDays, ObservedTier=="Cold" and ArgKind !~ "BlobStorage", ColdMinDays, ObservedTier=="Archive", ArchMinDays, 0.0), SrcCap = case(ObservedTier=="Cool", CoolCap, ObservedTier=="Cold", ColdCap, ObservedTier=="Archive", ArchCap, 0.0), SrcRead10k = case(ObservedTier=="Hot", HotR, ObservedTier=="Cool", CoolR, ObservedTier=="Cold", ColdR, ObservedTier=="Archive", ArchR, 0.0), SrcRetrGB = case(ObservedTier=="Cool", CoolRet, ObservedTier=="Cold", ColdRet, ObservedTier=="Archive", ArchRet, 0.0)\n| extend DaysInTier = iff(isnotnull(LastTierEntryOrWriteTime), todouble(datetime_diff(\'second\', WindowEnd, LastTierEntryOrWriteTime))/86400.0, real(null))\n| extend EarlyDelDays = case(SrcMinRet <= 0.0, 0.0, isnotnull(DaysInTier), max_of(0.0, SrcMinRet - DaysInTier), 0.0), HasUnprovenEarlyDel = SrcMinRet > 0.0 and isnull(DaysInTier) and coalesce(RawSpanDays, 0.0) < SrcMinRet\n| extend EarlyPenalty = iff(isnull(SizeGB), 0.0, (EarlyDelDays / 30.4375) * SrcCap * SizeGB)\n| extend tHot = iff(ObservedTier=="Hot" or SrcRank==0 or isnull(SizeGB), 0.0, (SrcRead10k/10000.0)+(SizeGB*SrcRetrGB)+EarlyPenalty), tCool = iff(ObservedTier=="Cool" or SrcRank==0 or isnull(SizeGB), 0.0, iff(2 > SrcRank, (CoolW/10000.0)+EarlyPenalty, (SrcRead10k/10000.0)+(SizeGB*SrcRetrGB)+EarlyPenalty)), tCold = iff(ObservedTier=="Cold" or SrcRank==0 or isnull(SizeGB), 0.0, iff(3 > SrcRank, (ColdW/10000.0)+EarlyPenalty, (SrcRead10k/10000.0)+(SizeGB*SrcRetrGB)+EarlyPenalty)), tArch = iff(not(ArchElig) or ObservedTier=="Archive" or SrcRank==0 or isnull(SizeGB), 0.0, (ArchW/10000.0)+EarlyPenalty)\n| extend nHot = iff(ObservedTier=="Hot" or isnull(CurrentCost), real(-1e9), ((CurrentCost-HotCost)*ProjectionMonths)-tHot), nCool = iff(ObservedTier=="Cool" or isnull(CurrentCost), real(-1e9), ((CurrentCost-CoolCost)*ProjectionMonths)-tCool), nCold = iff(ObservedTier=="Cold" or isnull(CurrentCost), real(-1e9), ((CurrentCost-ColdCost)*ProjectionMonths)-tCold), nArch = iff(not(ArchElig) or ObservedTier=="Archive" or isnull(CurrentCost), real(-1e9), ((CurrentCost-ArchCost)*ProjectionMonths)-tArch)\n| extend BestNet = max_of(nHot, nCool, nCold, nArch)\n| extend BestTier = case(BestNet <= 0.0, ObservedTier, BestNet == nHot, "Hot", BestNet == nCool, "Cool", BestNet == nCold, "Cold", BestNet == nArch, "Archive", ObservedTier), LowestScenarioTier = case(isnull(SizeGB), "Unknown", HotCost <= CoolCost and HotCost <= ColdCost, "Hot", CoolCost <= HotCost and CoolCost <= ColdCost, "Cool", "Cold")\n| extend RecommendationConfidence = case(IsUnsupportedConfig, "Low", isnull(SizeGB), "Insufficient Data", ObservedTier == "Unknown" or SizeEstimationMethod == "UserAssumedSize", "Low", SizeConf == "High" and TierConf == "High" and coalesce(RawSpanDays, 0.0) >= 14.0 and not(HasUnprovenEarlyDel) and UnclassifiedOps == 0, "High", SizeConf in ("High","Medium") and TierConf in ("High","Medium"), "Medium", "Low")\n| extend CandCost = case(BestTier=="Hot", HotCost, BestTier=="Cool", CoolCost, BestTier=="Cold", ColdCost, BestTier=="Archive", ArchCost, CurrentCost), CandTrans = case(BestTier=="Hot", tHot, BestTier=="Cool", tCool, BestTier=="Cold", tCold, BestTier=="Archive", tArch, 0.0)\n| extend mSav = iff(isnull(CurrentCost), 0.0, CurrentCost - CandCost), mPct = iff(isnull(CurrentCost) or CurrentCost <= 0.0, 0.0, ((CurrentCost - CandCost) / CurrentCost) * 100.0)\n| extend Eligible = not(IsUnsupportedConfig) and isnotnull(SizeGB) and ObservedTier in ("Hot","Cool","Cold","Archive") and SizeEstimationMethod != "UserAssumedSize" and BestTier != ObservedTier and mSav >= MinimumMonthlySavings and mPct >= MinimumSavingsPercent and BestNet > 0.0 and ConfidenceRank(RecommendationConfidence) >= MinConfRank\n| extend RecommendedTier = case(IsUnsupportedConfig, ObservedTier, isnull(SizeGB), "Insufficient Data", ObservedTier == "Unknown" or SizeEstimationMethod == "UserAssumedSize", strcat(LowestScenarioTier, " (Scenario)"), Eligible, BestTier, ObservedTier)\n| extend DstRank = case(RecommendedTier=="Hot", 1, RecommendedTier=="Cool", 2, RecommendedTier=="Cold", 3, RecommendedTier=="Archive", 4, SrcRank)\n| extend RecommendationCategory = case(IsUnsupportedConfig, "Unsupported", isnull(SizeGB), "Insufficient Data", ObservedTier == "Unknown" or SizeEstimationMethod == "UserAssumedSize", "Scenario Only", Eligible and DstRank > SrcRank, "Down-Tiering", Eligible and DstRank < SrcRank, "Up-Tiering", "Retain Current Tier")\n| extend RecommendedEstimatedCost = iff(Eligible, CandCost, CurrentCost), RecurringMonthlySavings = iff(Eligible, mSav, 0.0), OneTimeTransitionCost = iff(Eligible, CandTrans, 0.0), ProjectedNetSavings = iff(Eligible, BestNet, 0.0)\n| extend SavingsPercentage = iff(Eligible and CurrentCost > 0.0, (RecurringMonthlySavings / CurrentCost) * 100.0, 0.0), PaybackMonths = iff(Eligible and RecurringMonthlySavings > 0.0, round(OneTimeTransitionCost / RecurringMonthlySavings, 2), real(null))\n| extend RemediationCli = iff(Eligible, strcat("az storage blob set-tier --account-name ", AccountName, " --container-name \\"", ContainerName, "\\" --name \\"", BlobPath, "\\" --tier ", RecommendedTier, " --auth-mode login"), "No tier change recommended")\n| extend RecommendationReason = case(IsUnsupportedConfig, "Unsupported configuration: Premium block blob, GPv1, or Append/Page blob does not support online SetBlobTier.", isnull(SizeGB), "Insufficient data because complete blob size could not be established from observed transactions.", ObservedTier == "Unknown", strcat("Scenario only: current tier unconfirmed; ", LowestScenarioTier, " has lowest hypothetical operating cost."), SizeEstimationMethod == "UserAssumedSize", strcat("Scenario only using assumed size; ", LowestScenarioTier, " is lowest cost."), RecommendationCategory == "Down-Tiering", strcat("Move from ", ObservedTier, " to ", RecommendedTier, " because observed retrieval activity (", tostring(round(pRetGB, 3)), " GiB/mo) is low and capacity savings exceed additional transaction and retrieval costs."), RecommendationCategory == "Up-Tiering", strcat("Move from ", ObservedTier, " to ", RecommendedTier, " because historical retrieval volume (", tostring(round(pRetGB, 2)), " GiB/mo) produces higher operating costs in ", ObservedTier, " than in ", RecommendedTier, "."), BestTier != ObservedTier and BestNet <= 0.0 and mSav > 0.0, strcat("Retain ", ObservedTier, " because one-time transition/early-deletion charges ($", tostring(round(CandTrans, 2)), ") exceed ", tostring(ProjectionMonths), "-month gross savings."), strcat("Retain ", ObservedTier, " because alternative tiers do not provide sufficient projected net savings."))\n| where (CurrentTierParam == "All" or ObservedTier == CurrentTierParam) and (RecTierParam == "All" or RecommendedTier startswith RecTierParam);\nlet AcctNonBlob = ParsedAll\n| summarize SubscriptionId = take_any(SubscriptionId), ResourceGroup = take_any(ResourceGroup), AccountName = take_any(AccountName), ListOps = countif(isempty(BlobPath) and IsBillableOp and BillingCategory == "List"), OtherOps = countif(isempty(BlobPath) and IsBillableOp and BillingCategory != "List") by _ResourceId\n| join kind=leftouter AccountSpan on _ResourceId | join kind=leftouter AccountMeta on _ResourceId\n| extend EffectiveRedundancy = case(ArgSku has "ZRS", "ZRS", ArgSku has "GRS", "GRS", DefaultRedundancy), SkuLabel = iff(isnotempty(ArgSku), ArgSku, DefaultRedundancy)\n| join kind=leftouter (PricingByRed | project EffectiveRedundancy, ListPer10k, OtherPer10k = HotO) on EffectiveRedundancy\n| extend Factor = 30.4375 / coalesce(ObservationDays, RequestedDays)\n| extend NonBlobMonthly = (((todouble(ListOps)*Factor)/10000.0)*coalesce(ListPer10k,0.055)) + (((todouble(OtherOps)*Factor)/10000.0)*coalesce(OtherPer10k,0.0044));\nlet BlobRoll = ScoredBlobs\n| summarize\n    ObservedBlobs = count(),\n    ObservedCapacityGiB = sum(coalesce(SizeGB, 0.0)),\n    BlobCurr = sum(coalesce(CurrentCost, 0.0)),\n    BlobOpt = sum(coalesce(RecommendedEstimatedCost, 0.0)),\n    MonthlySavings = sum(RecurringMonthlySavings),\n    TransCost = sum(OneTimeTransitionCost),\n    DownTierCount = countif(RecommendationCategory == "Down-Tiering"),\n    UpTierCount = countif(RecommendationCategory == "Up-Tiering"),\n    HighConfCount = countif(Eligible and RecommendationConfidence == "High"),\n    InsuffCount = countif(RecommendationCategory in ("Insufficient Data", "Unsupported"))\n    by _ResourceId;\nAcctNonBlob\n| join kind=leftouter BlobRoll on _ResourceId\n| extend CurrentMonthlyCost = round(coalesce(BlobCurr,0.0) + coalesce(NonBlobMonthly,0.0), 4),\n         OptimizedMonthlyCost = round(coalesce(BlobOpt,0.0) + coalesce(NonBlobMonthly,0.0), 4),\n         MonthlySavings = round(coalesce(MonthlySavings,0.0), 4)\n| extend ProjectedAnnualNetSavings = round((MonthlySavings * ProjectionMonths) - coalesce(TransCost,0.0), 4)\n| project\n    StorageAccountResourceId = _ResourceId,\n    AccountPortalUrl = MakePortalResUrl(ArgTenantId, _ResourceId, "/overview"),\n    AccountSku = SkuLabel,\n    ObservedBlobs = coalesce(ObservedBlobs, 0),\n    ObservedCapacityGiB = round(coalesce(ObservedCapacityGiB,0.0), 4),\n    CurrentMonthlyCost,\n    OptimizedMonthlyCost,\n    MonthlySavings,\n    ProjectedAnnualNetSavings,\n    DownTier = coalesce(DownTierCount, 0),\n    UpTier = coalesce(UpTierCount, 0),\n    HighConf = coalesce(HighConfCount, 0),\n    ExcludedOrUnknown = coalesce(InsuffCount, 0),\n    ResourceGroup,\n    RgPortalUrl = MakePortalResUrl(ArgTenantId, strcat("/subscriptions/", SubscriptionId, "/resourcegroups/", ResourceGroup), "/overview"),\n    Subscription = SubscriptionId,\n    SubPortalUrl = MakePortalResUrl(ArgTenantId, strcat("/subscriptions/", SubscriptionId), "/overview")\n| order by ProjectedAnnualNetSavings desc, CurrentMonthlyCost desc'
        size: 0
        title: 'Storage Account FinOps Summary (Select Row to Drill into Containers)'
        timeContextFromParameter: 'ObservationPeriod'
        queryType: 0
        resourceType: 'microsoft.operationalinsights/workspaces'
        crossComponentResources: [
          '{Workspace}'
        ]
        visualization: 'table'
        showExportToExcel: true
        gridSettings: {
          formatters: [
            {
              columnMatch: '^(RecurringMonthlySavings|MonthlySavings|ProjectedNetSavings|ProjectedAnnualNetSavings|MonthlyDelta)$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'colors'
                thresholdsGrid: [
                  {
                    operator: '>'
                    thresholdValue: '0'
                    representation: 'green'
                  }
                  {
                    operator: '<'
                    thresholdValue: '0'
                    representation: 'redBright'
                  }
                  {
                    operator: 'Default'
                    representation: 'gray'
                  }
                ]
              }
              numberFormat: {
                unit: 0
                options: {
                  style: 'currency'
                  currency: 'USD'
                  minimumFractionDigits: 2
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^(CurrentMonthlyRetrievalCharges|OneTimeTransitionCost|TransitionCost)$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'colors'
                thresholdsGrid: [
                  {
                    operator: '>'
                    thresholdValue: '5'
                    representation: 'redBright'
                  }
                  {
                    operator: '>'
                    thresholdValue: '0.01'
                    representation: 'orange'
                  }
                  {
                    operator: 'Default'
                    representation: 'blue'
                  }
                ]
              }
              numberFormat: {
                unit: 0
                options: {
                  style: 'currency'
                  currency: 'USD'
                  minimumFractionDigits: 2
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^(CurrentMonthlyCost|OptimizedMonthlyCost|RecommendedMonthlyCost|CurrentEstimatedCost|RecommendedEstimatedCost|EstimatedHotCost|EstimatedCoolCost|EstimatedColdCost|WarmerMonthlyCost|ColderMonthlyCost)$'
              formatter: 0
              numberFormat: {
                unit: 0
                options: {
                  style: 'currency'
                  currency: 'USD'
                  minimumFractionDigits: 2
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^(CapacityPerGiBMonth|RetrievalPerGiB|ReadPer10k|WritePer10k|ListPer10k|OtherPer10k)$'
              formatter: 0
              numberFormat: {
                unit: 0
                options: {
                  style: 'currency'
                  currency: 'USD'
                  minimumFractionDigits: 4
                  maximumFractionDigits: 5
                }
              }
            }
            {
              columnMatch: '^(ObservedCapacityGiB|EstimatedCapacityGiB|EstimatedSizeGiB|MonthlyReadGiB|MonthlyRetrievedGiB|BreakEvenRetrievalGiB|SimulatedRetrievalGiB|RetrievedGiB)$'
              formatter: 0
              numberFormat: {
                unit: 0
                options: {
                  style: 'decimal'
                  useGrouping: true
                  minimumFractionDigits: 2
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^(SavingsPercentage|CoveragePct)$'
              formatter: 0
              numberFormat: {
                unit: 1
                options: {
                  style: 'decimal'
                  minimumFractionDigits: 1
                  maximumFractionDigits: 1
                }
              }
            }
            {
              columnMatch: '^(PaybackMonths|DaysSinceLastRead|ObservedSpanDays|RequestedDays)$'
              formatter: 0
              numberFormat: {
                unit: 0
                options: {
                  style: 'decimal'
                  useGrouping: true
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^(Blobs|ObservedBlobs|DownTier|UpTier|HighConf|ExcludedOrUnknown|ReadOps|WriteOps|ListOps|MonthlyReadOps|MonthlyWriteOps|MatchingBlobs|RowLimit|MinRetentionDays|TotalTransactions|UnknownSizeBlobs|UnknownTierBlobs|UnclassifiedTransactions|UnsupportedBlobs|SasTokensScrubbed|Transactions|Successful|Billable)$'
              formatter: 0
              numberFormat: {
                unit: 0
                options: {
                  style: 'decimal'
                  useGrouping: true
                  maximumFractionDigits: 0
                }
              }
            }
            {
              columnMatch: '^(CurrentTier|ObservedCurrentTier|RecommendedTier|Tier|EconomicalWinner|DefaultTier)$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'colors'
                thresholdsGrid: [
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Hot'
                    representation: 'orange'
                  }
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Cool'
                    representation: 'lightBlue'
                  }
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Cold'
                    representation: 'blue'
                  }
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Archive'
                    representation: 'purple'
                  }
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Premium'
                    representation: 'magenta'
                  }
                  {
                    operator: 'Default'
                    representation: 'gray'
                  }
                ]
              }
            }
            {
              columnMatch: '^(RecommendationConfidence|Confidence|CoverageConfidence)$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'icons'
                thresholdsGrid: [
                  {
                    operator: '=='
                    thresholdValue: 'High'
                    representation: 'success'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Medium'
                    representation: 'warning'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Low'
                    representation: 'orange'
                  }
                  {
                    operator: 'Default'
                    representation: 'unknown'
                  }
                ]
              }
            }
            {
              columnMatch: '^RecommendationCategory$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'colors'
                thresholdsGrid: [
                  {
                    operator: '=='
                    thresholdValue: 'Down-Tiering'
                    representation: 'green'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Up-Tiering'
                    representation: 'green'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Retain Current Tier'
                    representation: 'blue'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Scenario Only'
                    representation: 'orange'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Unsupported'
                    representation: 'redBright'
                  }
                  {
                    operator: 'Default'
                    representation: 'gray'
                  }
                ]
              }
            }
            {
              columnMatch: '^Supported$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'icons'
                thresholdsGrid: [
                  {
                    operator: '=='
                    thresholdValue: 'Supported'
                    representation: 'success'
                  }
                  {
                    operator: 'Default'
                    representation: 'disabled'
                  }
                ]
              }
            }
            {
              columnMatch: '^CompletenessStatus$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'icons'
                thresholdsGrid: [
                  {
                    operator: 'startsWith'
                    thresholdValue: 'COMPLETE'
                    representation: 'success'
                  }
                  {
                    operator: 'Default'
                    representation: 'warning'
                  }
                ]
              }
            }
            {
              columnMatch: '^(LastObservedRead|LastObservedWrite|EarliestLogUtc|LatestLogUtc)$'
              formatter: 6
              dateFormat: {
                showUtcTime: true
                formatName: 'shortDateTimePattern'
              }
            }
            {
              columnMatch: '^StorageAccountResourceId$'
              formatter: 13
              formatOptions: {
                linkColumn: 'AccountPortalUrl'
                linkTarget: 'Url'
                showIcon: true
              }
            }
            {
              columnMatch: '^ResourceGroup$'
              formatter: 1
              formatOptions: {
                linkColumn: 'RgPortalUrl'
                linkTarget: 'Url'
              }
            }
            {
              columnMatch: '^Subscription$'
              formatter: 15
              formatOptions: {
                linkColumn: 'SubPortalUrl'
                linkTarget: 'Url'
                showIcon: true
              }
            }
            {
              columnMatch: '^(AccountPortalUrl|ContainerPortalUrl|RgPortalUrl|SubPortalUrl)$'
              formatter: 5
            }
          ]
          labelSettings: [
            {
              columnId: 'StorageAccountResourceId'
              label: 'Storage Account'
            }
            {
              columnId: 'Container'
              label: 'Container'
            }
            {
              columnId: 'BlobPath'
              label: 'Blob Path'
            }
            {
              columnId: 'AccountSku'
              label: 'Account SKU'
            }
            {
              columnId: 'DefaultTier'
              label: 'Default Tier'
            }
            {
              columnId: 'UsedCapacityBytes'
              label: 'Used Capacity (Avg)'
            }
            {
              columnId: 'TotalTransactions'
              label: 'Total Transactions'
            }
            {
              columnId: 'CurrentTier'
              label: 'Current Tier'
            }
            {
              columnId: 'ObservedCurrentTier'
              label: 'Current Tier'
            }
            {
              columnId: 'RecommendedTier'
              label: 'Recommended Tier'
            }
            {
              columnId: 'RecommendationCategory'
              label: 'Action Category'
            }
            {
              columnId: 'Blobs'
              label: 'Active Blobs'
            }
            {
              columnId: 'ObservedBlobs'
              label: 'Active Blobs'
            }
            {
              columnId: 'ObservedCapacityGiB'
              label: 'Capacity (GiB)'
            }
            {
              columnId: 'EstimatedCapacityGiB'
              label: 'Capacity (GiB)'
            }
            {
              columnId: 'EstimatedSizeGiB'
              label: 'Size (GiB)'
            }
            {
              columnId: 'SizeEstimationMethod'
              label: 'Size Method'
            }
            {
              columnId: 'MonthlyReadGiB'
              label: 'Monthly Read (GiB)'
            }
            {
              columnId: 'MonthlyRetrievedGiB'
              label: 'Monthly Read (GiB)'
            }
            {
              columnId: 'MonthlyReadOps'
              label: 'Monthly Read Ops'
            }
            {
              columnId: 'MonthlyWriteOps'
              label: 'Monthly Write Ops'
            }
            {
              columnId: 'ReadOps'
              label: 'Read Ops'
            }
            {
              columnId: 'WriteOps'
              label: 'Write Ops'
            }
            {
              columnId: 'ListOps'
              label: 'List Ops'
            }
            {
              columnId: 'CurrentMonthlyCost'
              label: 'Current ($/mo)'
            }
            {
              columnId: 'CurrentEstimatedCost'
              label: 'Current ($/mo)'
            }
            {
              columnId: 'OptimizedMonthlyCost'
              label: 'Optimized ($/mo)'
            }
            {
              columnId: 'RecommendedMonthlyCost'
              label: 'Recommended ($/mo)'
            }
            {
              columnId: 'RecommendedEstimatedCost'
              label: 'Recommended ($/mo)'
            }
            {
              columnId: 'MonthlySavings'
              label: 'Savings ($/mo)'
            }
            {
              columnId: 'RecurringMonthlySavings'
              label: 'Savings ($/mo)'
            }
            {
              columnId: 'MonthlyDelta'
              label: 'Monthly Savings ($/mo)'
            }
            {
              columnId: 'SavingsPercentage'
              label: 'Savings (%)'
            }
            {
              columnId: 'TransitionCost'
              label: 'Transition ($)'
            }
            {
              columnId: 'OneTimeTransitionCost'
              label: 'Transition ($)'
            }
            {
              columnId: 'CurrentMonthlyRetrievalCharges'
              label: 'Retrieval Bleed ($/mo)'
            }
            {
              columnId: 'ProjectedNetSavings'
              label: 'Net Savings ($)'
            }
            {
              columnId: 'ProjectedAnnualNetSavings'
              label: 'Net Savings ($)'
            }
            {
              columnId: 'PaybackMonths'
              label: 'Payback (Mo)'
            }
            {
              columnId: 'Confidence'
              label: 'Confidence'
            }
            {
              columnId: 'RecommendationConfidence'
              label: 'Confidence'
            }
            {
              columnId: 'CoverageConfidence'
              label: 'Coverage Confidence'
            }
            {
              columnId: 'RecommendedTierMix'
              label: 'Recommended Tier Mix'
            }
            {
              columnId: 'EstimatedHotCost'
              label: 'Hot ($/mo)'
            }
            {
              columnId: 'EstimatedCoolCost'
              label: 'Cool ($/mo)'
            }
            {
              columnId: 'EstimatedColdCost'
              label: 'Cold ($/mo)'
            }
            {
              columnId: 'LastObservedRead'
              label: 'Last Read (UTC)'
            }
            {
              columnId: 'LastObservedWrite'
              label: 'Last Write (UTC)'
            }
            {
              columnId: 'DaysSinceLastRead'
              label: 'Days Since Read'
            }
            {
              columnId: 'DownTier'
              label: 'Down-Tier Blobs'
            }
            {
              columnId: 'UpTier'
              label: 'Up-Tier Blobs'
            }
            {
              columnId: 'HighConf'
              label: 'High Confidence'
            }
            {
              columnId: 'ExcludedOrUnknown'
              label: 'Excluded / Unknown'
            }
            {
              columnId: 'ResourceGroup'
              label: 'Resource Group'
            }
            {
              columnId: 'Subscription'
              label: 'Subscription'
            }
            {
              columnId: 'RecommendationReason'
              label: 'Recommendation Rationale'
            }
            {
              columnId: 'RemediationCli'
              label: 'CLI Remediation Preview (Read-Only)'
            }
            {
              columnId: 'LifecyclePolicySnippet'
              label: 'Lifecycle Rule JSON (Read-Only Preview)'
            }
            {
              columnId: 'Component'
              label: 'Cost Component'
            }
            {
              columnId: 'MatchingBlobs'
              label: 'Matching Blobs'
            }
            {
              columnId: 'RowLimit'
              label: 'Row Limit'
            }
            {
              columnId: 'CompletenessStatus'
              label: 'Completeness Status'
            }
            {
              columnId: 'InactivityBucket'
              label: 'Read Inactivity Bucket'
            }
            {
              columnId: 'Comparison'
              label: 'Tier Comparison'
            }
            {
              columnId: 'BreakEvenRetrievalGiB'
              label: 'Break-Even Retrieval (GiB/mo)'
            }
            {
              columnId: 'SimulatedRetrievalGiB'
              label: 'Simulated Retrieval (GiB/mo)'
            }
            {
              columnId: 'WarmerMonthlyCost'
              label: 'Warmer Tier ($/mo)'
            }
            {
              columnId: 'ColderMonthlyCost'
              label: 'Colder Tier ($/mo)'
            }
            {
              columnId: 'EconomicalWinner'
              label: 'Recommended Tier'
            }
            {
              columnId: 'Tier'
              label: 'Access Tier'
            }
            {
              columnId: 'Supported'
              label: 'Availability'
            }
            {
              columnId: 'CapacityPerGiBMonth'
              label: 'Capacity ($/GiB-mo)'
            }
            {
              columnId: 'RetrievalPerGiB'
              label: 'Retrieval ($/GiB)'
            }
            {
              columnId: 'ReadPer10k'
              label: 'Read ($/10k)'
            }
            {
              columnId: 'WritePer10k'
              label: 'Write ($/10k)'
            }
            {
              columnId: 'ListPer10k'
              label: 'List ($/10k)'
            }
            {
              columnId: 'OtherPer10k'
              label: 'Other ($/10k)'
            }
            {
              columnId: 'MinRetentionDays'
              label: 'Min Retention (Days)'
            }
            {
              columnId: 'Region'
              label: 'Region'
            }
            {
              columnId: 'Redundancy'
              label: 'Redundancy'
            }
            {
              columnId: 'Currency'
              label: 'Currency'
            }
            {
              columnId: 'Unit'
              label: 'Billing Unit'
            }
            {
              columnId: 'EffectiveDate'
              label: 'Effective Date'
            }
            {
              columnId: 'PricingSource'
              label: 'Pricing Source'
            }
            {
              columnId: 'CoveragePct'
              label: 'Coverage (%)'
            }
            {
              columnId: 'ObservedSpanDays'
              label: 'Observed Span (Days)'
            }
            {
              columnId: 'RequestedDays'
              label: 'Window (Days)'
            }
            {
              columnId: 'UnknownSizeBlobs'
              label: 'Unknown Size'
            }
            {
              columnId: 'UnknownTierBlobs'
              label: 'Unknown Tier'
            }
            {
              columnId: 'UnclassifiedTransactions'
              label: 'Unclassified Ops'
            }
            {
              columnId: 'UnsupportedBlobs'
              label: 'Unsupported Blobs'
            }
            {
              columnId: 'SasTokensScrubbed'
              label: 'SAS URIs Scrubbed'
            }
            {
              columnId: 'EarliestLogUtc'
              label: 'Earliest Log (UTC)'
            }
            {
              columnId: 'LatestLogUtc'
              label: 'Latest Log (UTC)'
            }
            {
              columnId: 'OperationName'
              label: 'Operation Name'
            }
            {
              columnId: 'Category'
              label: 'Log Category'
            }
            {
              columnId: 'BillingCategory'
              label: 'Billing Category'
            }
            {
              columnId: 'Transactions'
              label: 'Total Ops'
            }
            {
              columnId: 'Successful'
              label: 'Successful Ops'
            }
            {
              columnId: 'Billable'
              label: 'Billable Ops'
            }
            {
              columnId: 'RetrievedGiB'
              label: 'Retrieved (GiB)'
            }
            {
              columnId: 'ColumnName'
              label: 'Column Name'
            }
            {
              columnId: 'ColumnType'
              label: 'Column Type'
            }
            {
              columnId: 'DataType'
              label: 'Data Type'
            }
          ]
          filter: true
        }
        exportFieldName: 'StorageAccountResourceId'
        exportParameterName: 'DrillAccount'
        exportDefaultValue: '*'
        exportedParameters: [
          {
            fieldName: 'StorageAccountResourceId'
            parameterName: 'DrillAccount'
            parameterType: 1
            defaultValue: '*'
          }
        ]
        exportToExcelOptions: 'visible'
      }
      name: 'sec6-account-grid'
      conditionalVisibility: {
        parameterName: 'ActiveTab'
        comparison: 'isEqualTo'
        value: 'DrillDown'
      }
    }
    {
      'type': 1
      content: {
        json: '## Section 7: Container Analysis, Lifecycle Policy Preview & Blob Drill-Down\n*Click any Container row below to filter the Contextual Blob Drill-Down table underneath.*'
      }
      name: 'sec7-header'
      conditionalVisibility: {
        parameterName: 'ActiveTab'
        comparison: 'isEqualTo'
        value: 'DrillDown'
      }
    }
    {
      'type': 3
      content: {
        version: 'KqlItem/1.0'
        query: 'let WindowStart = {ObservationPeriod:start};\nlet WindowEnd = {ObservationPeriod:end};\nlet RequestedDays = max_of(0.0417, todouble(datetime_diff(\'second\', WindowEnd, WindowStart)) / 86400.0);\nlet NormalizationFloorDays = coalesce(todouble(\'{NormalizationFloorDays:escape}\'), 1.0);\nlet RawSub = \'{Subscription:escape}\';\nlet SubFilter = split(RawSub, \',\');\nlet FilterAllSubs = isempty(RawSub) or RawSub == \'*\' or RawSub == \'value::all\' or set_has_element(SubFilter, \'*\') or set_has_element(SubFilter, \'value::all\');\nlet RawAcct = tolower(\'{StorageAccount:escape}\');\nlet AcctFilter = split(RawAcct, \',\');\nlet FilterAllAccts = isempty(RawAcct) or RawAcct == \'*\' or RawAcct == \'value::all\' or set_has_element(AcctFilter, \'*\') or set_has_element(AcctFilter, \'value::all\');\nlet RawCont = \'{Container:escape}\';\nlet ContFilter = split(RawCont, \',\');\nlet FilterAllConts = isempty(RawCont) or RawCont == \'*\' or RawCont == \'value::all\' or set_has_element(ContFilter, \'*\') or set_has_element(ContFilter, \'value::all\');\nlet RawBlobSearch = trim(@\'["\\s]+\', \'{BlobFilter:escape}\');\nlet BlobSearch = iff(RawBlobSearch == \'<unset>\', \'\', RawBlobSearch);\nlet CurrentTierParam = iff(isempty(\'{CurrentTier:escape}\'), \'All\', \'{CurrentTier:escape}\');\nlet RecTierParam = iff(isempty(\'{RecommendedTier:escape}\'), \'All\', \'{RecommendedTier:escape}\');\nlet DefaultRedundancy = iff(isempty(\'{Redundancy:escape}\'), \'LRS\', \'{Redundancy:escape}\');\nlet ProjectionMonths = max_of(1.0, coalesce(todouble(\'{ProjectionMonths:escape}\'), 12.0));\nlet MinimumMonthlySavings = max_of(0.0, coalesce(todouble(\'{MinimumMonthlySavings:escape}\'), 1.0));\nlet MinimumSavingsPercent = max_of(0.0, coalesce(todouble(\'{MinimumSavingsPercent:escape}\'), 10.0));\nlet MinimumConfidence = iff(isempty(\'{MinimumConfidence:escape}\'), \'Medium\', \'{MinimumConfidence:escape}\');\nlet MaximumResults = max_of(1, coalesce(toint(\'{MaximumResults:escape}\'), 1000));\nlet IncludeArchive = (\'{IncludeArchive:escape}\' == \'true\');\nlet IncludeUnknownTier = (\'{IncludeUnknownTier:escape}\' != \'false\');\nlet IncludeFailedOperations = (\'{IncludeFailedOperations:escape}\' != \'false\');\nlet IncludeAssumedEstimates = (\'{IncludeAssumedEstimates:escape}\' == \'true\');\nlet AssumedBlobSizeGB = max_of(0.001, coalesce(todouble(\'{AssumedBlobSizeGB:escape}\'), 1.0));\nlet CapParts = split(\'{CustomCapRates:escape}\', \',\');\nlet RetParts = split(\'{CustomRetrRates:escape}\', \',\');\nlet OvHotCap  = todouble(tostring(CapParts[0]));\nlet OvCoolCap = todouble(tostring(CapParts[1]));\nlet OvColdCap = todouble(tostring(CapParts[2]));\nlet OvCoolRet = todouble(tostring(RetParts[0]));\nlet OvColdRet = todouble(tostring(RetParts[1]));\nlet ConfidenceRank = (c: string) { case(c == "High", 3, c == "Medium", 2, c == "Low", 1, 0) };\nlet MinConfRank = ConfidenceRank(MinimumConfidence);\nlet AccountMeta = print s = \'{AccountMetadataCompact:escape}\'\n    | mv-expand Entry = split(s, \';\') to typeof(string)\n    | where isnotempty(Entry) and Entry contains \'~\'\n    | extend p = split(Entry, \'~\')\n    | project _ResourceId = tolower(tostring(p[0])), ArgDefaultTier = tostring(p[1]), ArgSku = tostring(p[2]), ArgKind = tostring(p[3]), ArgIsHns = tobool(p[4]), ArgTenantId = tostring(p[5]);\nlet MakePortalResUrl = (tid: string, resPath: string, suffix: string) { strcat(iff(isnotempty(tid), strcat("https://portal.azure.com/#@", tid, "/resource"), "https://portal.azure.com/#resource"), resPath, suffix) };\nlet MakeContainerUrl = (tid: string, acctId: string, contName: string) { strcat(iff(isnotempty(tid), strcat("https://portal.azure.com/#@", tid, "/view"), "https://portal.azure.com/#view"), "/Microsoft_Azure_Storage/ContainerMenuBlade/~/overview/storageAccountId/", replace_string(acctId, "/", "%2F"), "/path/", contName) };\nlet PricingByRed = datatable(EffectiveRedundancy:string, HotCap:real, HotW:real, HotR:real, HotO:real, HotRet:real, ListPer10k:real, CoolCap:real, CoolW:real, CoolR:real, CoolO:real, CoolRet:real, CoolMinDays:real, ColdCap:real, ColdW:real, ColdR:real, ColdO:real, ColdRet:real, ColdMinDays:real, ArchCap:real, ArchW:real, ArchR:real, ArchO:real, ArchRet:real, ArchMinDays:real, ArchSupported:bool)\n[\n    "LRS", 0.0208,0.055, 0.0044,0.0044,0.0,0.055,  0.0152,0.10, 0.01,  0.0044,0.01,30.0, 0.0036,0.18, 0.10, 0.0044,0.03,90.0, 0.00099,0.11,5.50,0.0044,0.02,180.0,true,\n    "ZRS", 0.0260,0.0688,0.0055,0.0055,0.0,0.0688, 0.0190,0.125,0.0125,0.0055,0.01,30.0, 0.0045,0.225,0.125,0.0055,0.03,90.0, 0.0,    0.0, 0.0, 0.0,   0.0, 180.0,false,\n    "GRS", 0.0458,0.11,  0.0044,0.0044,0.0,0.11,   0.0254,0.20, 0.01,  0.0044,0.01,30.0, 0.0081,0.36, 0.10, 0.0044,0.03,90.0, 0.00299,0.21,5.50,0.0044,0.02,180.0,true\n]\n| extend HotCap = coalesce(OvHotCap, HotCap), CoolCap = coalesce(OvCoolCap, CoolCap), ColdCap = coalesce(OvColdCap, ColdCap), CoolRet = coalesce(OvCoolRet, CoolRet), ColdRet = coalesce(OvColdRet, ColdRet);\nlet EmptyLogs = datatable(TimeGenerated:datetime, _ResourceId:string, _SubscriptionId:string, AccountName:string, Category:string, OperationName:string, ObjectKey:string, Uri:string, StatusCode:string, StatusText:string, AccessTier:string, ContentLengthHeader:long, RequestBodySize:long, ResponseBodySize:long, _BilledSize:real)[];\nlet LiveEvents = union isfuzzy=true EmptyLogs, (\n    StorageBlobLogs\n    | where TimeGenerated between (WindowStart .. WindowEnd)\n    | project TimeGenerated, _ResourceId = tostring(split(tolower(tostring(_ResourceId)), "/blobservices/")[0]), _SubscriptionId = tolower(tostring(column_ifexists("_SubscriptionId", ""))), AccountName = tostring(AccountName), Category = tostring(Category), OperationName = tostring(OperationName), ObjectKey = tostring(ObjectKey), Uri = tostring(Uri), StatusCode = tostring(StatusCode), StatusText = tostring(StatusText), AccessTier = tostring(column_ifexists("AccessTier", "")), DestinationAccessTier = tostring(column_ifexists("DestinationAccessTier", "")), ContentLengthHeader = tolong(column_ifexists("ContentLengthHeader", long(0))), RequestBodySize = tolong(RequestBodySize), ResponseBodySize = tolong(ResponseBodySize), _BilledSize = todouble(column_ifexists("_BilledSize", real(1200.0)))\n);\nlet RawEvents = LiveEvents\n| extend SubscriptionId = iff(isnotempty(_SubscriptionId), _SubscriptionId, tostring(split(_ResourceId, "/")[2])), ResourceGroup = tostring(split(_ResourceId, "/")[4]), AccountName = iff(isnotempty(AccountName), AccountName, tostring(split(_ResourceId, "/")[8])), DestinationAccessTier = tostring(column_ifexists("DestinationAccessTier", ""))\n| where (FilterAllSubs or SubscriptionId in (SubFilter) or strcat("/subscriptions/", SubscriptionId) in (SubFilter)) and (FilterAllAccts or _ResourceId in (AcctFilter) or tolower(AccountName) in (AcctFilter));\nlet AccountSpan = RawEvents | summarize E = min(TimeGenerated), L = max(TimeGenerated) by _ResourceId | extend RawSpanDays = todouble(datetime_diff(\'second\', L, E)) / 86400.0 | extend ObservationDays = max_of(NormalizationFloorDays, RawSpanDays);\nlet ParsedAll = RawEvents\n| extend HasSasToken = (Uri has "sig="), CleanKey = trim(@\'["\\s]+\', ObjectKey), ParsedUri = parse_url(Uri)\n| extend ResTypeParam = tolower(tostring(ParsedUri.["Query Parameters"].restype)), FlushPositionBytes = tolong(ParsedUri.["Query Parameters"].position), RawNoSlash = trim_start("/", CleanKey)\n| extend RelPath = iff(isnotempty(RawNoSlash) and isnotempty(AccountName) and tolower(RawNoSlash) startswith strcat(tolower(AccountName), "/"), substring(RawNoSlash, strlen(AccountName) + 1), iff(tolower(RawNoSlash) == tolower(AccountName), "", iff(isnotempty(RawNoSlash), RawNoSlash, trim_start("/", tostring(ParsedUri.Path)))))\n| extend SlashIdx = indexof(RelPath, "/")\n| extend RawContainer = iff(SlashIdx < 0, RelPath, substring(RelPath, 0, SlashIdx)), RawBlob = iff(SlashIdx < 0, "", substring(RelPath, SlashIdx + 1))\n| extend IsAccountOp = isempty(RawContainer) or OperationName in ("ListContainers","ListFilesystems","GetAccountInformation","GetBlobServiceProperties","SetBlobServiceProperties","GetBlobServiceStats","GetUserDelegationKey")\n| extend ContainerName = iff(IsAccountOp, "", url_decode(RawContainer))\n| where FilterAllConts or IsAccountOp or ContainerName in (ContFilter)\n| extend IsContainerOp = IsAccountOp or isempty(RawBlob) or ResTypeParam in ("container", "filesystem") or OperationName in ("ListBlobs","CreateContainer","DeleteContainer","RestoreContainer","FindBlobsByTags","ListFilesystemDir","ListFilesystemFile","GetContainerProperties","GetContainerMetadata","GetContainerACL","SetContainerMetadata","SetContainerACL","GetContainerServiceMetadata","SetContainerServiceMetadata","CreateFilesystem","DeleteFilesystem","GetFilesystemProperties","SetFilesystemProperties")\n| extend BlobPath = iff(IsContainerOp, "", url_decode(RawBlob))\n| where isempty(BlobSearch) or IsContainerOp or BlobPath contains BlobSearch\n| extend BillingCategory = case(\n    OperationName in ("GetBlob","QueryBlobContents","ReadFile","GetFileProperties","GetPathStatus","GetPathAccessControl"), "Read",\n    OperationName in ("PutBlob","PutBlobFromURL","PutBlock","PutBlockFromURL","PutBlockList","AppendBlock","AppendBlockThroughCopy","SealBlob","PutPage","CopyBlob","CopyBlobFromURL","UndeleteBlob","CreateFilesystem","SetFilesystemProperties","CreatePathFile","CreatePathDir","AppendFile","FlushFile","SetFileProperties","SetPathAccessControl","SetPathAccessControlRecursive","RenamePathFile","RenamePathDir"), "Write",\n    OperationName in ("ListBlobs","ListContainers","CreateContainer","RestoreContainer","FindBlobsByTags","ListFilesystems","ListFilesystemDir","ListFilesystemFile"), "List",\n    OperationName in ("GetBlobProperties","GetBlobMetadata","GetBlobTags","GetBlockList","SetBlobProperties","SetBlobMetadata","SetBlobTags","SetBlobExpiry","SnapshotBlob","AcquireBlobLease","RenewBlobLease","ReleaseBlobLease","BreakBlobLease","ChangeBlobLease","LeaseFile","AbortCopyBlob","IncrementalCopyBlob","GetAccountInformation","GetBlobServiceProperties","SetBlobServiceProperties","GetBlobServiceStats","GetUserDelegationKey","BlobPreflightRequest","GetContainerProperties","GetContainerMetadata","GetContainerACL","SetContainerMetadata","SetContainerACL","GetFilesystemProperties","AcquireContainerLease","RenewContainerLease","ReleaseContainerLease","BreakContainerLease","ChangeContainerLease","GetContainerServiceMetadata","SetContainerServiceMetadata"), "Other",\n    OperationName == "SetBlobTier", "TierChange",\n    OperationName in ("DeleteBlob","DeleteContainer","DeleteFile","DeleteDirectory","DeleteFilesystem"), "Free",\n    "Unclassified")\n| extend CountsRetrievalBytes = OperationName in ("GetBlob","QueryBlobContents","ReadFile")\n| extend IsSuccess = StatusCode in ("200", "201", "202", "204", "206", "304") or StatusText in~ ("Success", "PartialContent")\n| extend IsBillableOp = BillingCategory != "Free" and (IsSuccess or (IncludeFailedOperations and StatusCode startswith "4" and not(StatusCode in ("401", "403"))));\nlet BlobScoped = ParsedAll\n| where isnotempty(BlobPath) and not(ContainerName in ("$logs", "$blobchangefeed"))\n| extend BlobId = strcat(_ResourceId, "|", ContainerName, "|", BlobPath), UploadBytes = iff(ContentLengthHeader > 0, ContentLengthHeader, coalesce(RequestBodySize, long(0))), ExplicitBlobTier = iff(IsSuccess and OperationName in ("SetBlobTier","PutBlob","PutBlockList","CopyBlob","CopyBlobFromURL","FlushFile") and isnotempty(AccessTier), AccessTier, DestinationAccessTier)\n| extend PutBlobTs = iff(StatusCode == "201" and OperationName == "PutBlob" and UploadBytes > 0, TimeGenerated, datetime(1970-01-01)), PutBlobVal = iff(StatusCode == "201" and OperationName == "PutBlob" and UploadBytes > 0, UploadBytes, long(null)), FullReadTs = iff(StatusCode == "200" and StatusText !~ "PartialContent" and OperationName in ("GetBlob", "ReadFile") and ResponseBodySize > 0, TimeGenerated, datetime(1970-01-01)), FullReadVal = iff(StatusCode == "200" and StatusText !~ "PartialContent" and OperationName in ("GetBlob", "ReadFile") and ResponseBodySize > 0, ResponseBodySize, long(null)), FlushPosTs = iff(StatusCode in ("200", "201") and OperationName == "FlushFile" and FlushPositionBytes > 0, TimeGenerated, datetime(1970-01-01)), FlushPosVal = iff(StatusCode in ("200", "201") and OperationName == "FlushFile" and FlushPositionBytes > 0, FlushPositionBytes, long(null)), LogTierTs = iff(IsSuccess and isnotempty(AccessTier), TimeGenerated, datetime(1970-01-01)), LogTierVal = iff(IsSuccess and isnotempty(AccessTier), AccessTier, ""), DestTierTs = iff(IsSuccess and isnotempty(ExplicitBlobTier), TimeGenerated, datetime(1970-01-01)), DestTierVal = iff(IsSuccess and isnotempty(ExplicitBlobTier), ExplicitBlobTier, "");\nlet BlobAgg = BlobScoped\n| summarize SuccessfulOpCount = countif(IsSuccess), LastObservedRead = maxif(TimeGenerated, IsSuccess and BillingCategory == "Read"), LastObservedWrite = maxif(TimeGenerated, IsSuccess and BillingCategory == "Write"), ReadOps = countif(IsBillableOp and BillingCategory == "Read"), WriteOps = countif(IsBillableOp and BillingCategory == "Write"), OtherOps = countif(IsBillableOp and BillingCategory in ("Other", "TierChange", "Unclassified")), UnclassifiedOps = countif(BillingCategory == "Unclassified"), ReadBytes = sumif(coalesce(ResponseBodySize, long(0)), IsSuccess and CountsRetrievalBytes), LastDeleteTime = maxif(TimeGenerated, IsSuccess and OperationName in ("DeleteBlob", "DeleteFile")), LastMutatingWriteTime = maxif(TimeGenerated, IsSuccess and OperationName in ("PutBlob","PutBlobFromURL","PutBlockList","AppendBlock","AppendBlockThroughCopy","PutPage","CopyBlob","CopyBlobFromURL","FlushFile","RenamePathFile")), LastTierEntryOrWriteTime = maxif(TimeGenerated, IsSuccess and OperationName in ("PutBlob","PutBlobFromURL","PutBlockList","CopyBlob","CopyBlobFromURL","FlushFile","SetBlobTier")), LastPutBlobTime = maxif(TimeGenerated, StatusCode == "201" and OperationName == "PutBlob" and UploadBytes > 0), arg_max(PutBlobTs, PutBlobVal), LastFullReadTime = maxif(TimeGenerated, StatusCode == "200" and StatusText !~ "PartialContent" and OperationName in ("GetBlob", "ReadFile") and ResponseBodySize > 0), arg_max(FullReadTs, FullReadVal), LastFlushPosTime = maxif(TimeGenerated, StatusCode in ("200", "201") and OperationName == "FlushFile" and FlushPositionBytes > 0), arg_max(FlushPosTs, FlushPosVal), LastBlockCommitTime = maxif(TimeGenerated, StatusCode in ("200", "201") and OperationName in ("PutBlockList", "FlushFile")), BlockCommitCount = countif(StatusCode in ("200", "201") and OperationName in ("PutBlockList", "FlushFile")), HasPutBlockFromUrl = countif(IsSuccess and OperationName == "PutBlockFromURL") > 0, HasAppendOrPage = countif(IsSuccess and OperationName in ("AppendBlock","AppendBlockThroughCopy","SealBlob","PutPage")) > 0, LastSetBlobTierTime = maxif(TimeGenerated, IsSuccess and OperationName == "SetBlobTier"), arg_max(LogTierTs, LogTierVal), arg_max(DestTierTs, DestTierVal) by BlobId, _ResourceId, SubscriptionId, ResourceGroup, AccountName, ContainerName, BlobPath;\nlet BlockSums = BlobScoped | where StatusCode in ("200", "201", "202") and OperationName in ("PutBlock", "AppendFile") | join kind=inner (BlobAgg | where isnotnull(LastBlockCommitTime) | project BlobId, LastBlockCommitTime) on BlobId | where TimeGenerated <= LastBlockCommitTime | summarize BlockSessionBytes = sum(UploadBytes) by BlobId;\nlet ScoredBlobs = BlobAgg\n| where SuccessfulOpCount > 0\n| join kind=leftouter BlockSums on BlobId | join kind=leftouter AccountSpan on _ResourceId | join kind=leftouter AccountMeta on _ResourceId\n| where not(isnotnull(LastDeleteTime) and (isnull(LastMutatingWriteTime) or LastDeleteTime > LastMutatingWriteTime))\n| extend EffectiveRedundancy = case(ArgSku has "ZRS", "ZRS", ArgSku has "GRS", "GRS", ArgSku has "LRS", "LRS", DefaultRedundancy), IsUnsupportedConfig = (ArgSku startswith "Premium" or LogTierVal =~ "Premium" or ArgKind =~ "Storage" or HasAppendOrPage)\n| extend ValidPutBlob = isnotnull(LastPutBlobTime) and (isnull(LastMutatingWriteTime) or LastPutBlobTime >= LastMutatingWriteTime), ValidFullRead = isnotnull(LastFullReadTime) and (isnull(LastMutatingWriteTime) or LastFullReadTime >= LastMutatingWriteTime), ValidFlushPos = isnotnull(LastFlushPosTime) and (isnull(LastMutatingWriteTime) or LastFlushPosTime >= LastMutatingWriteTime), ValidBlockSession = isnotnull(LastBlockCommitTime) and coalesce(BlockSessionBytes, long(0)) > 0 and BlockCommitCount == 1 and not(HasPutBlockFromUrl) and (isnull(LastMutatingWriteTime) or LastBlockCommitTime >= LastMutatingWriteTime)\n| extend SizeBytes = case(ValidFullRead and ValidPutBlob and LastFullReadTime >= LastPutBlobTime, todouble(FullReadVal), ValidPutBlob, todouble(PutBlobVal), ValidFullRead, todouble(FullReadVal), ValidFlushPos, todouble(FlushPosVal), ValidBlockSession, todouble(BlockSessionBytes), IncludeAssumedEstimates, round(AssumedBlobSizeGB * exp2(30), 0), real(null))\n| extend SizeEstimationMethod = case(ValidFullRead and ValidPutBlob and LastFullReadTime >= LastPutBlobTime, "FullGetBlob200", ValidPutBlob, "FullPutBlob201", ValidFullRead, "FullGetBlob200", ValidFlushPos, "ADLSFlushPosition", ValidBlockSession, "BlockUploadSessionSum", IncludeAssumedEstimates, "UserAssumedSize", "Unknown")\n| extend SizeConf = case(SizeEstimationMethod in ("FullGetBlob200","FullPutBlob201","ADLSFlushPosition"), "High", SizeEstimationMethod == "BlockUploadSessionSum", "Medium", SizeEstimationMethod == "UserAssumedSize", "Low", "Insufficient Data")\n| extend HasUnresolvedSetBlobTier = isnotnull(LastSetBlobTierTime) and isempty(DestTierVal) and (isnull(LastMutatingWriteTime) or LastSetBlobTierTime > LastMutatingWriteTime)\n| extend ObservedTier = case(IsUnsupportedConfig, "Premium", DestTierVal in~ ("Hot","Cool","Cold","Archive"), strcat(toupper(substring(DestTierVal,0,1)), tolower(substring(DestTierVal,1))), HasUnresolvedSetBlobTier, "Unknown", LogTierVal in~ ("Hot","Cool","Cold","Archive"), strcat(toupper(substring(LogTierVal,0,1)), tolower(substring(LogTierVal,1))), ArgDefaultTier in~ ("Hot","Cool","Cold"), strcat(toupper(substring(ArgDefaultTier,0,1)), tolower(substring(ArgDefaultTier,1))), "Unknown")\n| extend TierConf = case(isnotempty(DestTierVal) or (not(HasUnresolvedSetBlobTier) and isnotempty(ArgDefaultTier) and LogTierVal =~ ArgDefaultTier), "High", not(HasUnresolvedSetBlobTier) and ObservedTier in ("Hot","Cool","Cold"), "Medium", "Insufficient Data")\n| where IncludeUnknownTier or ObservedTier != "Unknown"\n| join kind=leftouter PricingByRed on EffectiveRedundancy\n| extend SizeGB = SizeBytes / exp2(30), Factor = 30.4375 / coalesce(ObservationDays, RequestedDays)\n| extend pR = todouble(ReadOps)*Factor, pW = todouble(WriteOps)*Factor, pO = todouble(OtherOps)*Factor, pRetGB = (todouble(ReadBytes)/exp2(30))*Factor\n| extend HotCost = iff(isnull(SizeGB), real(null), (SizeGB*HotCap)+((pR/10000.0)*HotR)+((pW/10000.0)*HotW)+((pO/10000.0)*HotO)+(pRetGB*HotRet)), CoolCost = iff(isnull(SizeGB), real(null), (SizeGB*CoolCap)+((pR/10000.0)*CoolR)+((pW/10000.0)*CoolW)+((pO/10000.0)*CoolO)+(pRetGB*CoolRet)), ColdCost = iff(isnull(SizeGB), real(null), (SizeGB*ColdCap)+((pR/10000.0)*ColdR)+((pW/10000.0)*ColdW)+((pO/10000.0)*ColdO)+(pRetGB*ColdRet)), ArchElig = IncludeArchive and coalesce(ArchSupported, false) and not(IsUnsupportedConfig)\n| extend ArchCost = iff(not(ArchElig) or isnull(SizeGB), real(null), (SizeGB*ArchCap)+((pR/10000.0)*ArchR)+((pW/10000.0)*ArchW)+((pO/10000.0)*ArchO)+(pRetGB*ArchRet))\n| extend CurrentCost = case(ObservedTier=="Hot", HotCost, ObservedTier=="Cool", CoolCost, ObservedTier=="Cold", ColdCost, ObservedTier=="Archive", ArchCost, real(null)), SrcRank = case(ObservedTier=="Hot", 1, ObservedTier=="Cool", 2, ObservedTier=="Cold", 3, ObservedTier=="Archive", 4, 0)\n| extend SrcMinRet = case(ObservedTier=="Cool" and ArgKind !~ "BlobStorage", CoolMinDays, ObservedTier=="Cold" and ArgKind !~ "BlobStorage", ColdMinDays, ObservedTier=="Archive", ArchMinDays, 0.0), SrcCap = case(ObservedTier=="Cool", CoolCap, ObservedTier=="Cold", ColdCap, ObservedTier=="Archive", ArchCap, 0.0), SrcRead10k = case(ObservedTier=="Hot", HotR, ObservedTier=="Cool", CoolR, ObservedTier=="Cold", ColdR, ObservedTier=="Archive", ArchR, 0.0), SrcRetrGB = case(ObservedTier=="Cool", CoolRet, ObservedTier=="Cold", ColdRet, ObservedTier=="Archive", ArchRet, 0.0)\n| extend DaysInTier = iff(isnotnull(LastTierEntryOrWriteTime), todouble(datetime_diff(\'second\', WindowEnd, LastTierEntryOrWriteTime))/86400.0, real(null))\n| extend EarlyDelDays = case(SrcMinRet <= 0.0, 0.0, isnotnull(DaysInTier), max_of(0.0, SrcMinRet - DaysInTier), 0.0), HasUnprovenEarlyDel = SrcMinRet > 0.0 and isnull(DaysInTier) and coalesce(RawSpanDays, 0.0) < SrcMinRet\n| extend EarlyPenalty = iff(isnull(SizeGB), 0.0, (EarlyDelDays / 30.4375) * SrcCap * SizeGB)\n| extend tHot = iff(ObservedTier=="Hot" or SrcRank==0 or isnull(SizeGB), 0.0, (SrcRead10k/10000.0)+(SizeGB*SrcRetrGB)+EarlyPenalty), tCool = iff(ObservedTier=="Cool" or SrcRank==0 or isnull(SizeGB), 0.0, iff(2 > SrcRank, (CoolW/10000.0)+EarlyPenalty, (SrcRead10k/10000.0)+(SizeGB*SrcRetrGB)+EarlyPenalty)), tCold = iff(ObservedTier=="Cold" or SrcRank==0 or isnull(SizeGB), 0.0, iff(3 > SrcRank, (ColdW/10000.0)+EarlyPenalty, (SrcRead10k/10000.0)+(SizeGB*SrcRetrGB)+EarlyPenalty)), tArch = iff(not(ArchElig) or ObservedTier=="Archive" or SrcRank==0 or isnull(SizeGB), 0.0, (ArchW/10000.0)+EarlyPenalty)\n| extend nHot = iff(ObservedTier=="Hot" or isnull(CurrentCost), real(-1e9), ((CurrentCost-HotCost)*ProjectionMonths)-tHot), nCool = iff(ObservedTier=="Cool" or isnull(CurrentCost), real(-1e9), ((CurrentCost-CoolCost)*ProjectionMonths)-tCool), nCold = iff(ObservedTier=="Cold" or isnull(CurrentCost), real(-1e9), ((CurrentCost-ColdCost)*ProjectionMonths)-tCold), nArch = iff(not(ArchElig) or ObservedTier=="Archive" or isnull(CurrentCost), real(-1e9), ((CurrentCost-ArchCost)*ProjectionMonths)-tArch)\n| extend BestNet = max_of(nHot, nCool, nCold, nArch)\n| extend BestTier = case(BestNet <= 0.0, ObservedTier, BestNet == nHot, "Hot", BestNet == nCool, "Cool", BestNet == nCold, "Cold", BestNet == nArch, "Archive", ObservedTier), LowestScenarioTier = case(isnull(SizeGB), "Unknown", HotCost <= CoolCost and HotCost <= ColdCost, "Hot", CoolCost <= HotCost and CoolCost <= ColdCost, "Cool", "Cold")\n| extend RecommendationConfidence = case(IsUnsupportedConfig, "Low", isnull(SizeGB), "Insufficient Data", ObservedTier == "Unknown" or SizeEstimationMethod == "UserAssumedSize", "Low", SizeConf == "High" and TierConf == "High" and coalesce(RawSpanDays, 0.0) >= 14.0 and not(HasUnprovenEarlyDel) and UnclassifiedOps == 0, "High", SizeConf in ("High","Medium") and TierConf in ("High","Medium"), "Medium", "Low")\n| extend CandCost = case(BestTier=="Hot", HotCost, BestTier=="Cool", CoolCost, BestTier=="Cold", ColdCost, BestTier=="Archive", ArchCost, CurrentCost), CandTrans = case(BestTier=="Hot", tHot, BestTier=="Cool", tCool, BestTier=="Cold", tCold, BestTier=="Archive", tArch, 0.0)\n| extend mSav = iff(isnull(CurrentCost), 0.0, CurrentCost - CandCost), mPct = iff(isnull(CurrentCost) or CurrentCost <= 0.0, 0.0, ((CurrentCost - CandCost) / CurrentCost) * 100.0)\n| extend Eligible = not(IsUnsupportedConfig) and isnotnull(SizeGB) and ObservedTier in ("Hot","Cool","Cold","Archive") and SizeEstimationMethod != "UserAssumedSize" and BestTier != ObservedTier and mSav >= MinimumMonthlySavings and mPct >= MinimumSavingsPercent and BestNet > 0.0 and ConfidenceRank(RecommendationConfidence) >= MinConfRank\n| extend RecommendedTier = case(IsUnsupportedConfig, ObservedTier, isnull(SizeGB), "Insufficient Data", ObservedTier == "Unknown" or SizeEstimationMethod == "UserAssumedSize", strcat(LowestScenarioTier, " (Scenario)"), Eligible, BestTier, ObservedTier)\n| extend DstRank = case(RecommendedTier=="Hot", 1, RecommendedTier=="Cool", 2, RecommendedTier=="Cold", 3, RecommendedTier=="Archive", 4, SrcRank)\n| extend RecommendationCategory = case(IsUnsupportedConfig, "Unsupported", isnull(SizeGB), "Insufficient Data", ObservedTier == "Unknown" or SizeEstimationMethod == "UserAssumedSize", "Scenario Only", Eligible and DstRank > SrcRank, "Down-Tiering", Eligible and DstRank < SrcRank, "Up-Tiering", "Retain Current Tier")\n| extend RecommendedEstimatedCost = iff(Eligible, CandCost, CurrentCost), RecurringMonthlySavings = iff(Eligible, mSav, 0.0), OneTimeTransitionCost = iff(Eligible, CandTrans, 0.0), ProjectedNetSavings = iff(Eligible, BestNet, 0.0)\n| extend SavingsPercentage = iff(Eligible and CurrentCost > 0.0, (RecurringMonthlySavings / CurrentCost) * 100.0, 0.0), PaybackMonths = iff(Eligible and RecurringMonthlySavings > 0.0, round(OneTimeTransitionCost / RecurringMonthlySavings, 2), real(null))\n| extend RemediationCli = iff(Eligible, strcat("az storage blob set-tier --account-name ", AccountName, " --container-name \\"", ContainerName, "\\" --name \\"", BlobPath, "\\" --tier ", RecommendedTier, " --auth-mode login"), "No tier change recommended")\n| extend RecommendationReason = case(IsUnsupportedConfig, "Unsupported configuration: Premium block blob, GPv1, or Append/Page blob does not support online SetBlobTier.", isnull(SizeGB), "Insufficient data because complete blob size could not be established from observed transactions.", ObservedTier == "Unknown", strcat("Scenario only: current tier unconfirmed; ", LowestScenarioTier, " has lowest hypothetical operating cost."), SizeEstimationMethod == "UserAssumedSize", strcat("Scenario only using assumed size; ", LowestScenarioTier, " is lowest cost."), RecommendationCategory == "Down-Tiering", strcat("Move from ", ObservedTier, " to ", RecommendedTier, " because observed retrieval activity (", tostring(round(pRetGB, 3)), " GiB/mo) is low and capacity savings exceed additional transaction and retrieval costs."), RecommendationCategory == "Up-Tiering", strcat("Move from ", ObservedTier, " to ", RecommendedTier, " because historical retrieval volume (", tostring(round(pRetGB, 2)), " GiB/mo) produces higher operating costs in ", ObservedTier, " than in ", RecommendedTier, "."), BestTier != ObservedTier and BestNet <= 0.0 and mSav > 0.0, strcat("Retain ", ObservedTier, " because one-time transition/early-deletion charges ($", tostring(round(CandTrans, 2)), ") exceed ", tostring(ProjectionMonths), "-month gross savings."), strcat("Retain ", ObservedTier, " because alternative tiers do not provide sufficient projected net savings."))\n| where (CurrentTierParam == "All" or ObservedTier == CurrentTierParam) and (RecTierParam == "All" or RecommendedTier startswith RecTierParam);\nlet RawSelAcct = tolower(\'{DrillAccount:escape}\');\nlet SelAcctAll = isempty(RawSelAcct) or RawSelAcct == \'*\' or RawSelAcct == \'<unset>\';\nlet ContNonBlob = ParsedAll\n| where isnotempty(ContainerName) and IsSuccess and not(ContainerName in ("$logs", "$blobchangefeed")) and (SelAcctAll or _ResourceId == RawSelAcct)\n| summarize AccountName = take_any(AccountName), ListOps = countif(isempty(BlobPath) and IsBillableOp and BillingCategory == "List") by _ResourceId, ContainerName\n| join kind=leftouter AccountSpan on _ResourceId\n| extend ListCost = (((todouble(ListOps) * (30.4375 / coalesce(ObservationDays, RequestedDays))) / 10000.0) * 0.055);\nlet ContBlobs = ScoredBlobs\n| where SelAcctAll or _ResourceId == RawSelAcct\n| summarize\n    ObservedBlobs = count(),\n    EstimatedCapacityGiB = sum(coalesce(SizeGB, 0.0)),\n    ReadOps = sum(ReadOps),\n    WriteOps = sum(WriteOps),\n    MonthlyRetrievedGiB = sum(pRetGB),\n    BlobCurr = sum(coalesce(CurrentCost, 0.0)),\n    BlobOpt = sum(coalesce(RecommendedEstimatedCost, 0.0)),\n    MonthlySavings = sum(RecurringMonthlySavings),\n    DownSav = sumif(RecurringMonthlySavings, RecommendationCategory == "Down-Tiering"),\n    RecHot = countif(RecommendedTier startswith "Hot"),\n    RecCool = countif(RecommendedTier startswith "Cool"),\n    RecCold = countif(RecommendedTier startswith "Cold"),\n    Conf = take_any(RecommendationConfidence)\n    by _ResourceId, ContainerName;\nContNonBlob\n| join kind=leftouter ContBlobs on _ResourceId, ContainerName\n| join kind=leftouter AccountMeta on _ResourceId\n| extend LifecyclePolicySnippet = iff(\n    coalesce(DownSav, 0.0) > 0.0,\n    strcat(\'{"name":"finops-\', ContainerName, \'-to-cold","enabled":true,"type":"Lifecycle","definition":{"filters":{"blobTypes":["blockBlob"],"prefixMatch":["\', ContainerName, \'/"]},"actions":{"baseBlob":{"tierToCool":{"daysAfterLastAccessTimeGreaterThan":30},"tierToCold":{"daysAfterLastAccessTimeGreaterThan":90},"enableAutoTierToHotFromCool":true}}}}\'),\n    "Active / Cold-optimal container (use per-blob CLI for Up-Tiering)"\n)\n| project\n    StorageAccountResourceId = _ResourceId,\n    AccountPortalUrl = MakePortalResUrl(ArgTenantId, _ResourceId, "/overview"),\n    Container = ContainerName,\n    ContainerPortalUrl = MakeContainerUrl(ArgTenantId, _ResourceId, ContainerName),\n    ObservedBlobs = coalesce(ObservedBlobs, 0),\n    EstimatedCapacityGiB = round(coalesce(EstimatedCapacityGiB, 0.0), 4),\n    ReadOps = coalesce(ReadOps, 0),\n    WriteOps = coalesce(WriteOps, 0),\n    ListOps,\n    MonthlyRetrievedGiB = round(coalesce(MonthlyRetrievedGiB, 0.0), 4),\n    CurrentMonthlyCost = round(coalesce(BlobCurr, 0.0) + coalesce(ListCost, 0.0), 4),\n    OptimizedMonthlyCost = round(coalesce(BlobOpt, 0.0) + coalesce(ListCost, 0.0), 4),\n    MonthlySavings = round(coalesce(MonthlySavings, 0.0), 4),\n    RecommendedTierMix = strcat("Hot:", coalesce(RecHot,0), " | Cool:", coalesce(RecCool,0), " | Cold:", coalesce(RecCold,0)),\n    Confidence = coalesce(Conf, "Medium"),\n    LifecyclePolicySnippet\n| order by MonthlySavings desc, CurrentMonthlyCost desc'
        size: 0
        title: 'Container FinOps Summary & Read-Only Lifecycle Rule Generator'
        timeContextFromParameter: 'ObservationPeriod'
        queryType: 0
        resourceType: 'microsoft.operationalinsights/workspaces'
        crossComponentResources: [
          '{Workspace}'
        ]
        visualization: 'table'
        showExportToExcel: true
        gridSettings: {
          formatters: [
            {
              columnMatch: '^(RecurringMonthlySavings|MonthlySavings|ProjectedNetSavings|ProjectedAnnualNetSavings|MonthlyDelta)$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'colors'
                thresholdsGrid: [
                  {
                    operator: '>'
                    thresholdValue: '0'
                    representation: 'green'
                  }
                  {
                    operator: '<'
                    thresholdValue: '0'
                    representation: 'redBright'
                  }
                  {
                    operator: 'Default'
                    representation: 'gray'
                  }
                ]
              }
              numberFormat: {
                unit: 0
                options: {
                  style: 'currency'
                  currency: 'USD'
                  minimumFractionDigits: 2
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^(CurrentMonthlyRetrievalCharges|OneTimeTransitionCost|TransitionCost)$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'colors'
                thresholdsGrid: [
                  {
                    operator: '>'
                    thresholdValue: '5'
                    representation: 'redBright'
                  }
                  {
                    operator: '>'
                    thresholdValue: '0.01'
                    representation: 'orange'
                  }
                  {
                    operator: 'Default'
                    representation: 'blue'
                  }
                ]
              }
              numberFormat: {
                unit: 0
                options: {
                  style: 'currency'
                  currency: 'USD'
                  minimumFractionDigits: 2
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^(CurrentMonthlyCost|OptimizedMonthlyCost|RecommendedMonthlyCost|CurrentEstimatedCost|RecommendedEstimatedCost|EstimatedHotCost|EstimatedCoolCost|EstimatedColdCost|WarmerMonthlyCost|ColderMonthlyCost)$'
              formatter: 0
              numberFormat: {
                unit: 0
                options: {
                  style: 'currency'
                  currency: 'USD'
                  minimumFractionDigits: 2
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^(CapacityPerGiBMonth|RetrievalPerGiB|ReadPer10k|WritePer10k|ListPer10k|OtherPer10k)$'
              formatter: 0
              numberFormat: {
                unit: 0
                options: {
                  style: 'currency'
                  currency: 'USD'
                  minimumFractionDigits: 4
                  maximumFractionDigits: 5
                }
              }
            }
            {
              columnMatch: '^(ObservedCapacityGiB|EstimatedCapacityGiB|EstimatedSizeGiB|MonthlyReadGiB|MonthlyRetrievedGiB|BreakEvenRetrievalGiB|SimulatedRetrievalGiB|RetrievedGiB)$'
              formatter: 0
              numberFormat: {
                unit: 0
                options: {
                  style: 'decimal'
                  useGrouping: true
                  minimumFractionDigits: 2
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^(SavingsPercentage|CoveragePct)$'
              formatter: 0
              numberFormat: {
                unit: 1
                options: {
                  style: 'decimal'
                  minimumFractionDigits: 1
                  maximumFractionDigits: 1
                }
              }
            }
            {
              columnMatch: '^(PaybackMonths|DaysSinceLastRead|ObservedSpanDays|RequestedDays)$'
              formatter: 0
              numberFormat: {
                unit: 0
                options: {
                  style: 'decimal'
                  useGrouping: true
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^(Blobs|ObservedBlobs|DownTier|UpTier|HighConf|ExcludedOrUnknown|ReadOps|WriteOps|ListOps|MonthlyReadOps|MonthlyWriteOps|MatchingBlobs|RowLimit|MinRetentionDays|TotalTransactions|UnknownSizeBlobs|UnknownTierBlobs|UnclassifiedTransactions|UnsupportedBlobs|SasTokensScrubbed|Transactions|Successful|Billable)$'
              formatter: 0
              numberFormat: {
                unit: 0
                options: {
                  style: 'decimal'
                  useGrouping: true
                  maximumFractionDigits: 0
                }
              }
            }
            {
              columnMatch: '^(CurrentTier|ObservedCurrentTier|RecommendedTier|Tier|EconomicalWinner|DefaultTier)$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'colors'
                thresholdsGrid: [
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Hot'
                    representation: 'orange'
                  }
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Cool'
                    representation: 'lightBlue'
                  }
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Cold'
                    representation: 'blue'
                  }
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Archive'
                    representation: 'purple'
                  }
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Premium'
                    representation: 'magenta'
                  }
                  {
                    operator: 'Default'
                    representation: 'gray'
                  }
                ]
              }
            }
            {
              columnMatch: '^(RecommendationConfidence|Confidence|CoverageConfidence)$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'icons'
                thresholdsGrid: [
                  {
                    operator: '=='
                    thresholdValue: 'High'
                    representation: 'success'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Medium'
                    representation: 'warning'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Low'
                    representation: 'orange'
                  }
                  {
                    operator: 'Default'
                    representation: 'unknown'
                  }
                ]
              }
            }
            {
              columnMatch: '^RecommendationCategory$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'colors'
                thresholdsGrid: [
                  {
                    operator: '=='
                    thresholdValue: 'Down-Tiering'
                    representation: 'green'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Up-Tiering'
                    representation: 'green'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Retain Current Tier'
                    representation: 'blue'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Scenario Only'
                    representation: 'orange'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Unsupported'
                    representation: 'redBright'
                  }
                  {
                    operator: 'Default'
                    representation: 'gray'
                  }
                ]
              }
            }
            {
              columnMatch: '^Supported$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'icons'
                thresholdsGrid: [
                  {
                    operator: '=='
                    thresholdValue: 'Supported'
                    representation: 'success'
                  }
                  {
                    operator: 'Default'
                    representation: 'disabled'
                  }
                ]
              }
            }
            {
              columnMatch: '^CompletenessStatus$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'icons'
                thresholdsGrid: [
                  {
                    operator: 'startsWith'
                    thresholdValue: 'COMPLETE'
                    representation: 'success'
                  }
                  {
                    operator: 'Default'
                    representation: 'warning'
                  }
                ]
              }
            }
            {
              columnMatch: '^(LastObservedRead|LastObservedWrite|EarliestLogUtc|LatestLogUtc)$'
              formatter: 6
              dateFormat: {
                showUtcTime: true
                formatName: 'shortDateTimePattern'
              }
            }
            {
              columnMatch: '^StorageAccountResourceId$'
              formatter: 13
              formatOptions: {
                linkColumn: 'AccountPortalUrl'
                linkTarget: 'Url'
                showIcon: true
              }
            }
            {
              columnMatch: '^Container$'
              formatter: 1
              formatOptions: {
                linkColumn: 'ContainerPortalUrl'
                linkTarget: 'Url'
              }
            }
            {
              columnMatch: '^(AccountPortalUrl|ContainerPortalUrl|RgPortalUrl|SubPortalUrl)$'
              formatter: 5
            }
          ]
          labelSettings: [
            {
              columnId: 'StorageAccountResourceId'
              label: 'Storage Account'
            }
            {
              columnId: 'Container'
              label: 'Container'
            }
            {
              columnId: 'BlobPath'
              label: 'Blob Path'
            }
            {
              columnId: 'AccountSku'
              label: 'Account SKU'
            }
            {
              columnId: 'DefaultTier'
              label: 'Default Tier'
            }
            {
              columnId: 'UsedCapacityBytes'
              label: 'Used Capacity (Avg)'
            }
            {
              columnId: 'TotalTransactions'
              label: 'Total Transactions'
            }
            {
              columnId: 'CurrentTier'
              label: 'Current Tier'
            }
            {
              columnId: 'ObservedCurrentTier'
              label: 'Current Tier'
            }
            {
              columnId: 'RecommendedTier'
              label: 'Recommended Tier'
            }
            {
              columnId: 'RecommendationCategory'
              label: 'Action Category'
            }
            {
              columnId: 'Blobs'
              label: 'Active Blobs'
            }
            {
              columnId: 'ObservedBlobs'
              label: 'Active Blobs'
            }
            {
              columnId: 'ObservedCapacityGiB'
              label: 'Capacity (GiB)'
            }
            {
              columnId: 'EstimatedCapacityGiB'
              label: 'Capacity (GiB)'
            }
            {
              columnId: 'EstimatedSizeGiB'
              label: 'Size (GiB)'
            }
            {
              columnId: 'SizeEstimationMethod'
              label: 'Size Method'
            }
            {
              columnId: 'MonthlyReadGiB'
              label: 'Monthly Read (GiB)'
            }
            {
              columnId: 'MonthlyRetrievedGiB'
              label: 'Monthly Read (GiB)'
            }
            {
              columnId: 'MonthlyReadOps'
              label: 'Monthly Read Ops'
            }
            {
              columnId: 'MonthlyWriteOps'
              label: 'Monthly Write Ops'
            }
            {
              columnId: 'ReadOps'
              label: 'Read Ops'
            }
            {
              columnId: 'WriteOps'
              label: 'Write Ops'
            }
            {
              columnId: 'ListOps'
              label: 'List Ops'
            }
            {
              columnId: 'CurrentMonthlyCost'
              label: 'Current ($/mo)'
            }
            {
              columnId: 'CurrentEstimatedCost'
              label: 'Current ($/mo)'
            }
            {
              columnId: 'OptimizedMonthlyCost'
              label: 'Optimized ($/mo)'
            }
            {
              columnId: 'RecommendedMonthlyCost'
              label: 'Recommended ($/mo)'
            }
            {
              columnId: 'RecommendedEstimatedCost'
              label: 'Recommended ($/mo)'
            }
            {
              columnId: 'MonthlySavings'
              label: 'Savings ($/mo)'
            }
            {
              columnId: 'RecurringMonthlySavings'
              label: 'Savings ($/mo)'
            }
            {
              columnId: 'MonthlyDelta'
              label: 'Monthly Savings ($/mo)'
            }
            {
              columnId: 'SavingsPercentage'
              label: 'Savings (%)'
            }
            {
              columnId: 'TransitionCost'
              label: 'Transition ($)'
            }
            {
              columnId: 'OneTimeTransitionCost'
              label: 'Transition ($)'
            }
            {
              columnId: 'CurrentMonthlyRetrievalCharges'
              label: 'Retrieval Bleed ($/mo)'
            }
            {
              columnId: 'ProjectedNetSavings'
              label: 'Net Savings ($)'
            }
            {
              columnId: 'ProjectedAnnualNetSavings'
              label: 'Net Savings ($)'
            }
            {
              columnId: 'PaybackMonths'
              label: 'Payback (Mo)'
            }
            {
              columnId: 'Confidence'
              label: 'Confidence'
            }
            {
              columnId: 'RecommendationConfidence'
              label: 'Confidence'
            }
            {
              columnId: 'CoverageConfidence'
              label: 'Coverage Confidence'
            }
            {
              columnId: 'RecommendedTierMix'
              label: 'Recommended Tier Mix'
            }
            {
              columnId: 'EstimatedHotCost'
              label: 'Hot ($/mo)'
            }
            {
              columnId: 'EstimatedCoolCost'
              label: 'Cool ($/mo)'
            }
            {
              columnId: 'EstimatedColdCost'
              label: 'Cold ($/mo)'
            }
            {
              columnId: 'LastObservedRead'
              label: 'Last Read (UTC)'
            }
            {
              columnId: 'LastObservedWrite'
              label: 'Last Write (UTC)'
            }
            {
              columnId: 'DaysSinceLastRead'
              label: 'Days Since Read'
            }
            {
              columnId: 'DownTier'
              label: 'Down-Tier Blobs'
            }
            {
              columnId: 'UpTier'
              label: 'Up-Tier Blobs'
            }
            {
              columnId: 'HighConf'
              label: 'High Confidence'
            }
            {
              columnId: 'ExcludedOrUnknown'
              label: 'Excluded / Unknown'
            }
            {
              columnId: 'ResourceGroup'
              label: 'Resource Group'
            }
            {
              columnId: 'Subscription'
              label: 'Subscription'
            }
            {
              columnId: 'RecommendationReason'
              label: 'Recommendation Rationale'
            }
            {
              columnId: 'RemediationCli'
              label: 'CLI Remediation Preview (Read-Only)'
            }
            {
              columnId: 'LifecyclePolicySnippet'
              label: 'Lifecycle Rule JSON (Read-Only Preview)'
            }
            {
              columnId: 'Component'
              label: 'Cost Component'
            }
            {
              columnId: 'MatchingBlobs'
              label: 'Matching Blobs'
            }
            {
              columnId: 'RowLimit'
              label: 'Row Limit'
            }
            {
              columnId: 'CompletenessStatus'
              label: 'Completeness Status'
            }
            {
              columnId: 'InactivityBucket'
              label: 'Read Inactivity Bucket'
            }
            {
              columnId: 'Comparison'
              label: 'Tier Comparison'
            }
            {
              columnId: 'BreakEvenRetrievalGiB'
              label: 'Break-Even Retrieval (GiB/mo)'
            }
            {
              columnId: 'SimulatedRetrievalGiB'
              label: 'Simulated Retrieval (GiB/mo)'
            }
            {
              columnId: 'WarmerMonthlyCost'
              label: 'Warmer Tier ($/mo)'
            }
            {
              columnId: 'ColderMonthlyCost'
              label: 'Colder Tier ($/mo)'
            }
            {
              columnId: 'EconomicalWinner'
              label: 'Recommended Tier'
            }
            {
              columnId: 'Tier'
              label: 'Access Tier'
            }
            {
              columnId: 'Supported'
              label: 'Availability'
            }
            {
              columnId: 'CapacityPerGiBMonth'
              label: 'Capacity ($/GiB-mo)'
            }
            {
              columnId: 'RetrievalPerGiB'
              label: 'Retrieval ($/GiB)'
            }
            {
              columnId: 'ReadPer10k'
              label: 'Read ($/10k)'
            }
            {
              columnId: 'WritePer10k'
              label: 'Write ($/10k)'
            }
            {
              columnId: 'ListPer10k'
              label: 'List ($/10k)'
            }
            {
              columnId: 'OtherPer10k'
              label: 'Other ($/10k)'
            }
            {
              columnId: 'MinRetentionDays'
              label: 'Min Retention (Days)'
            }
            {
              columnId: 'Region'
              label: 'Region'
            }
            {
              columnId: 'Redundancy'
              label: 'Redundancy'
            }
            {
              columnId: 'Currency'
              label: 'Currency'
            }
            {
              columnId: 'Unit'
              label: 'Billing Unit'
            }
            {
              columnId: 'EffectiveDate'
              label: 'Effective Date'
            }
            {
              columnId: 'PricingSource'
              label: 'Pricing Source'
            }
            {
              columnId: 'CoveragePct'
              label: 'Coverage (%)'
            }
            {
              columnId: 'ObservedSpanDays'
              label: 'Observed Span (Days)'
            }
            {
              columnId: 'RequestedDays'
              label: 'Window (Days)'
            }
            {
              columnId: 'UnknownSizeBlobs'
              label: 'Unknown Size'
            }
            {
              columnId: 'UnknownTierBlobs'
              label: 'Unknown Tier'
            }
            {
              columnId: 'UnclassifiedTransactions'
              label: 'Unclassified Ops'
            }
            {
              columnId: 'UnsupportedBlobs'
              label: 'Unsupported Blobs'
            }
            {
              columnId: 'SasTokensScrubbed'
              label: 'SAS URIs Scrubbed'
            }
            {
              columnId: 'EarliestLogUtc'
              label: 'Earliest Log (UTC)'
            }
            {
              columnId: 'LatestLogUtc'
              label: 'Latest Log (UTC)'
            }
            {
              columnId: 'OperationName'
              label: 'Operation Name'
            }
            {
              columnId: 'Category'
              label: 'Log Category'
            }
            {
              columnId: 'BillingCategory'
              label: 'Billing Category'
            }
            {
              columnId: 'Transactions'
              label: 'Total Ops'
            }
            {
              columnId: 'Successful'
              label: 'Successful Ops'
            }
            {
              columnId: 'Billable'
              label: 'Billable Ops'
            }
            {
              columnId: 'RetrievedGiB'
              label: 'Retrieved (GiB)'
            }
            {
              columnId: 'ColumnName'
              label: 'Column Name'
            }
            {
              columnId: 'ColumnType'
              label: 'Column Type'
            }
            {
              columnId: 'DataType'
              label: 'Data Type'
            }
          ]
          filter: true
        }
        exportFieldName: 'Container'
        exportParameterName: 'DrillContainer'
        exportDefaultValue: '*'
        exportedParameters: [
          {
            fieldName: 'Container'
            parameterName: 'DrillContainer'
            parameterType: 1
            defaultValue: '*'
          }
        ]
        exportToExcelOptions: 'visible'
      }
      name: 'sec7-container-grid'
      conditionalVisibility: {
        parameterName: 'ActiveTab'
        comparison: 'isEqualTo'
        value: 'DrillDown'
      }
    }
    {
      'type': 3
      content: {
        version: 'KqlItem/1.0'
        query: 'let WindowStart = {ObservationPeriod:start};\nlet WindowEnd = {ObservationPeriod:end};\nlet RequestedDays = max_of(0.0417, todouble(datetime_diff(\'second\', WindowEnd, WindowStart)) / 86400.0);\nlet NormalizationFloorDays = coalesce(todouble(\'{NormalizationFloorDays:escape}\'), 1.0);\nlet RawSub = \'{Subscription:escape}\';\nlet SubFilter = split(RawSub, \',\');\nlet FilterAllSubs = isempty(RawSub) or RawSub == \'*\' or RawSub == \'value::all\' or set_has_element(SubFilter, \'*\') or set_has_element(SubFilter, \'value::all\');\nlet RawAcct = tolower(\'{StorageAccount:escape}\');\nlet AcctFilter = split(RawAcct, \',\');\nlet FilterAllAccts = isempty(RawAcct) or RawAcct == \'*\' or RawAcct == \'value::all\' or set_has_element(AcctFilter, \'*\') or set_has_element(AcctFilter, \'value::all\');\nlet RawCont = \'{Container:escape}\';\nlet ContFilter = split(RawCont, \',\');\nlet FilterAllConts = isempty(RawCont) or RawCont == \'*\' or RawCont == \'value::all\' or set_has_element(ContFilter, \'*\') or set_has_element(ContFilter, \'value::all\');\nlet RawBlobSearch = trim(@\'["\\s]+\', \'{BlobFilter:escape}\');\nlet BlobSearch = iff(RawBlobSearch == \'<unset>\', \'\', RawBlobSearch);\nlet CurrentTierParam = iff(isempty(\'{CurrentTier:escape}\'), \'All\', \'{CurrentTier:escape}\');\nlet RecTierParam = iff(isempty(\'{RecommendedTier:escape}\'), \'All\', \'{RecommendedTier:escape}\');\nlet DefaultRedundancy = iff(isempty(\'{Redundancy:escape}\'), \'LRS\', \'{Redundancy:escape}\');\nlet ProjectionMonths = max_of(1.0, coalesce(todouble(\'{ProjectionMonths:escape}\'), 12.0));\nlet MinimumMonthlySavings = max_of(0.0, coalesce(todouble(\'{MinimumMonthlySavings:escape}\'), 1.0));\nlet MinimumSavingsPercent = max_of(0.0, coalesce(todouble(\'{MinimumSavingsPercent:escape}\'), 10.0));\nlet MinimumConfidence = iff(isempty(\'{MinimumConfidence:escape}\'), \'Medium\', \'{MinimumConfidence:escape}\');\nlet MaximumResults = max_of(1, coalesce(toint(\'{MaximumResults:escape}\'), 1000));\nlet IncludeArchive = (\'{IncludeArchive:escape}\' == \'true\');\nlet IncludeUnknownTier = (\'{IncludeUnknownTier:escape}\' != \'false\');\nlet IncludeFailedOperations = (\'{IncludeFailedOperations:escape}\' != \'false\');\nlet IncludeAssumedEstimates = (\'{IncludeAssumedEstimates:escape}\' == \'true\');\nlet AssumedBlobSizeGB = max_of(0.001, coalesce(todouble(\'{AssumedBlobSizeGB:escape}\'), 1.0));\nlet CapParts = split(\'{CustomCapRates:escape}\', \',\');\nlet RetParts = split(\'{CustomRetrRates:escape}\', \',\');\nlet OvHotCap  = todouble(tostring(CapParts[0]));\nlet OvCoolCap = todouble(tostring(CapParts[1]));\nlet OvColdCap = todouble(tostring(CapParts[2]));\nlet OvCoolRet = todouble(tostring(RetParts[0]));\nlet OvColdRet = todouble(tostring(RetParts[1]));\nlet ConfidenceRank = (c: string) { case(c == "High", 3, c == "Medium", 2, c == "Low", 1, 0) };\nlet MinConfRank = ConfidenceRank(MinimumConfidence);\nlet AccountMeta = print s = \'{AccountMetadataCompact:escape}\'\n    | mv-expand Entry = split(s, \';\') to typeof(string)\n    | where isnotempty(Entry) and Entry contains \'~\'\n    | extend p = split(Entry, \'~\')\n    | project _ResourceId = tolower(tostring(p[0])), ArgDefaultTier = tostring(p[1]), ArgSku = tostring(p[2]), ArgKind = tostring(p[3]), ArgIsHns = tobool(p[4]), ArgTenantId = tostring(p[5]);\nlet MakePortalResUrl = (tid: string, resPath: string, suffix: string) { strcat(iff(isnotempty(tid), strcat("https://portal.azure.com/#@", tid, "/resource"), "https://portal.azure.com/#resource"), resPath, suffix) };\nlet MakeContainerUrl = (tid: string, acctId: string, contName: string) { strcat(iff(isnotempty(tid), strcat("https://portal.azure.com/#@", tid, "/view"), "https://portal.azure.com/#view"), "/Microsoft_Azure_Storage/ContainerMenuBlade/~/overview/storageAccountId/", replace_string(acctId, "/", "%2F"), "/path/", contName) };\nlet PricingByRed = datatable(EffectiveRedundancy:string, HotCap:real, HotW:real, HotR:real, HotO:real, HotRet:real, ListPer10k:real, CoolCap:real, CoolW:real, CoolR:real, CoolO:real, CoolRet:real, CoolMinDays:real, ColdCap:real, ColdW:real, ColdR:real, ColdO:real, ColdRet:real, ColdMinDays:real, ArchCap:real, ArchW:real, ArchR:real, ArchO:real, ArchRet:real, ArchMinDays:real, ArchSupported:bool)\n[\n    "LRS", 0.0208,0.055, 0.0044,0.0044,0.0,0.055,  0.0152,0.10, 0.01,  0.0044,0.01,30.0, 0.0036,0.18, 0.10, 0.0044,0.03,90.0, 0.00099,0.11,5.50,0.0044,0.02,180.0,true,\n    "ZRS", 0.0260,0.0688,0.0055,0.0055,0.0,0.0688, 0.0190,0.125,0.0125,0.0055,0.01,30.0, 0.0045,0.225,0.125,0.0055,0.03,90.0, 0.0,    0.0, 0.0, 0.0,   0.0, 180.0,false,\n    "GRS", 0.0458,0.11,  0.0044,0.0044,0.0,0.11,   0.0254,0.20, 0.01,  0.0044,0.01,30.0, 0.0081,0.36, 0.10, 0.0044,0.03,90.0, 0.00299,0.21,5.50,0.0044,0.02,180.0,true\n]\n| extend HotCap = coalesce(OvHotCap, HotCap), CoolCap = coalesce(OvCoolCap, CoolCap), ColdCap = coalesce(OvColdCap, ColdCap), CoolRet = coalesce(OvCoolRet, CoolRet), ColdRet = coalesce(OvColdRet, ColdRet);\nlet EmptyLogs = datatable(TimeGenerated:datetime, _ResourceId:string, _SubscriptionId:string, AccountName:string, Category:string, OperationName:string, ObjectKey:string, Uri:string, StatusCode:string, StatusText:string, AccessTier:string, ContentLengthHeader:long, RequestBodySize:long, ResponseBodySize:long, _BilledSize:real)[];\nlet LiveEvents = union isfuzzy=true EmptyLogs, (\n    StorageBlobLogs\n    | where TimeGenerated between (WindowStart .. WindowEnd)\n    | project TimeGenerated, _ResourceId = tostring(split(tolower(tostring(_ResourceId)), "/blobservices/")[0]), _SubscriptionId = tolower(tostring(column_ifexists("_SubscriptionId", ""))), AccountName = tostring(AccountName), Category = tostring(Category), OperationName = tostring(OperationName), ObjectKey = tostring(ObjectKey), Uri = tostring(Uri), StatusCode = tostring(StatusCode), StatusText = tostring(StatusText), AccessTier = tostring(column_ifexists("AccessTier", "")), DestinationAccessTier = tostring(column_ifexists("DestinationAccessTier", "")), ContentLengthHeader = tolong(column_ifexists("ContentLengthHeader", long(0))), RequestBodySize = tolong(RequestBodySize), ResponseBodySize = tolong(ResponseBodySize), _BilledSize = todouble(column_ifexists("_BilledSize", real(1200.0)))\n);\nlet RawEvents = LiveEvents\n| extend SubscriptionId = iff(isnotempty(_SubscriptionId), _SubscriptionId, tostring(split(_ResourceId, "/")[2])), ResourceGroup = tostring(split(_ResourceId, "/")[4]), AccountName = iff(isnotempty(AccountName), AccountName, tostring(split(_ResourceId, "/")[8])), DestinationAccessTier = tostring(column_ifexists("DestinationAccessTier", ""))\n| where (FilterAllSubs or SubscriptionId in (SubFilter) or strcat("/subscriptions/", SubscriptionId) in (SubFilter)) and (FilterAllAccts or _ResourceId in (AcctFilter) or tolower(AccountName) in (AcctFilter));\nlet AccountSpan = RawEvents | summarize E = min(TimeGenerated), L = max(TimeGenerated) by _ResourceId | extend RawSpanDays = todouble(datetime_diff(\'second\', L, E)) / 86400.0 | extend ObservationDays = max_of(NormalizationFloorDays, RawSpanDays);\nlet ParsedAll = RawEvents\n| extend HasSasToken = (Uri has "sig="), CleanKey = trim(@\'["\\s]+\', ObjectKey), ParsedUri = parse_url(Uri)\n| extend ResTypeParam = tolower(tostring(ParsedUri.["Query Parameters"].restype)), FlushPositionBytes = tolong(ParsedUri.["Query Parameters"].position), RawNoSlash = trim_start("/", CleanKey)\n| extend RelPath = iff(isnotempty(RawNoSlash) and isnotempty(AccountName) and tolower(RawNoSlash) startswith strcat(tolower(AccountName), "/"), substring(RawNoSlash, strlen(AccountName) + 1), iff(tolower(RawNoSlash) == tolower(AccountName), "", iff(isnotempty(RawNoSlash), RawNoSlash, trim_start("/", tostring(ParsedUri.Path)))))\n| extend SlashIdx = indexof(RelPath, "/")\n| extend RawContainer = iff(SlashIdx < 0, RelPath, substring(RelPath, 0, SlashIdx)), RawBlob = iff(SlashIdx < 0, "", substring(RelPath, SlashIdx + 1))\n| extend IsAccountOp = isempty(RawContainer) or OperationName in ("ListContainers","ListFilesystems","GetAccountInformation","GetBlobServiceProperties","SetBlobServiceProperties","GetBlobServiceStats","GetUserDelegationKey")\n| extend ContainerName = iff(IsAccountOp, "", url_decode(RawContainer))\n| where FilterAllConts or IsAccountOp or ContainerName in (ContFilter)\n| extend IsContainerOp = IsAccountOp or isempty(RawBlob) or ResTypeParam in ("container", "filesystem") or OperationName in ("ListBlobs","CreateContainer","DeleteContainer","RestoreContainer","FindBlobsByTags","ListFilesystemDir","ListFilesystemFile","GetContainerProperties","GetContainerMetadata","GetContainerACL","SetContainerMetadata","SetContainerACL","GetContainerServiceMetadata","SetContainerServiceMetadata","CreateFilesystem","DeleteFilesystem","GetFilesystemProperties","SetFilesystemProperties")\n| extend BlobPath = iff(IsContainerOp, "", url_decode(RawBlob))\n| where isempty(BlobSearch) or IsContainerOp or BlobPath contains BlobSearch\n| extend BillingCategory = case(\n    OperationName in ("GetBlob","QueryBlobContents","ReadFile","GetFileProperties","GetPathStatus","GetPathAccessControl"), "Read",\n    OperationName in ("PutBlob","PutBlobFromURL","PutBlock","PutBlockFromURL","PutBlockList","AppendBlock","AppendBlockThroughCopy","SealBlob","PutPage","CopyBlob","CopyBlobFromURL","UndeleteBlob","CreateFilesystem","SetFilesystemProperties","CreatePathFile","CreatePathDir","AppendFile","FlushFile","SetFileProperties","SetPathAccessControl","SetPathAccessControlRecursive","RenamePathFile","RenamePathDir"), "Write",\n    OperationName in ("ListBlobs","ListContainers","CreateContainer","RestoreContainer","FindBlobsByTags","ListFilesystems","ListFilesystemDir","ListFilesystemFile"), "List",\n    OperationName in ("GetBlobProperties","GetBlobMetadata","GetBlobTags","GetBlockList","SetBlobProperties","SetBlobMetadata","SetBlobTags","SetBlobExpiry","SnapshotBlob","AcquireBlobLease","RenewBlobLease","ReleaseBlobLease","BreakBlobLease","ChangeBlobLease","LeaseFile","AbortCopyBlob","IncrementalCopyBlob","GetAccountInformation","GetBlobServiceProperties","SetBlobServiceProperties","GetBlobServiceStats","GetUserDelegationKey","BlobPreflightRequest","GetContainerProperties","GetContainerMetadata","GetContainerACL","SetContainerMetadata","SetContainerACL","GetFilesystemProperties","AcquireContainerLease","RenewContainerLease","ReleaseContainerLease","BreakContainerLease","ChangeContainerLease","GetContainerServiceMetadata","SetContainerServiceMetadata"), "Other",\n    OperationName == "SetBlobTier", "TierChange",\n    OperationName in ("DeleteBlob","DeleteContainer","DeleteFile","DeleteDirectory","DeleteFilesystem"), "Free",\n    "Unclassified")\n| extend CountsRetrievalBytes = OperationName in ("GetBlob","QueryBlobContents","ReadFile")\n| extend IsSuccess = StatusCode in ("200", "201", "202", "204", "206", "304") or StatusText in~ ("Success", "PartialContent")\n| extend IsBillableOp = BillingCategory != "Free" and (IsSuccess or (IncludeFailedOperations and StatusCode startswith "4" and not(StatusCode in ("401", "403"))));\nlet BlobScoped = ParsedAll\n| where isnotempty(BlobPath) and not(ContainerName in ("$logs", "$blobchangefeed"))\n| extend BlobId = strcat(_ResourceId, "|", ContainerName, "|", BlobPath), UploadBytes = iff(ContentLengthHeader > 0, ContentLengthHeader, coalesce(RequestBodySize, long(0))), ExplicitBlobTier = iff(IsSuccess and OperationName in ("SetBlobTier","PutBlob","PutBlockList","CopyBlob","CopyBlobFromURL","FlushFile") and isnotempty(AccessTier), AccessTier, DestinationAccessTier)\n| extend PutBlobTs = iff(StatusCode == "201" and OperationName == "PutBlob" and UploadBytes > 0, TimeGenerated, datetime(1970-01-01)), PutBlobVal = iff(StatusCode == "201" and OperationName == "PutBlob" and UploadBytes > 0, UploadBytes, long(null)), FullReadTs = iff(StatusCode == "200" and StatusText !~ "PartialContent" and OperationName in ("GetBlob", "ReadFile") and ResponseBodySize > 0, TimeGenerated, datetime(1970-01-01)), FullReadVal = iff(StatusCode == "200" and StatusText !~ "PartialContent" and OperationName in ("GetBlob", "ReadFile") and ResponseBodySize > 0, ResponseBodySize, long(null)), FlushPosTs = iff(StatusCode in ("200", "201") and OperationName == "FlushFile" and FlushPositionBytes > 0, TimeGenerated, datetime(1970-01-01)), FlushPosVal = iff(StatusCode in ("200", "201") and OperationName == "FlushFile" and FlushPositionBytes > 0, FlushPositionBytes, long(null)), LogTierTs = iff(IsSuccess and isnotempty(AccessTier), TimeGenerated, datetime(1970-01-01)), LogTierVal = iff(IsSuccess and isnotempty(AccessTier), AccessTier, ""), DestTierTs = iff(IsSuccess and isnotempty(ExplicitBlobTier), TimeGenerated, datetime(1970-01-01)), DestTierVal = iff(IsSuccess and isnotempty(ExplicitBlobTier), ExplicitBlobTier, "");\nlet BlobAgg = BlobScoped\n| summarize SuccessfulOpCount = countif(IsSuccess), LastObservedRead = maxif(TimeGenerated, IsSuccess and BillingCategory == "Read"), LastObservedWrite = maxif(TimeGenerated, IsSuccess and BillingCategory == "Write"), ReadOps = countif(IsBillableOp and BillingCategory == "Read"), WriteOps = countif(IsBillableOp and BillingCategory == "Write"), OtherOps = countif(IsBillableOp and BillingCategory in ("Other", "TierChange", "Unclassified")), UnclassifiedOps = countif(BillingCategory == "Unclassified"), ReadBytes = sumif(coalesce(ResponseBodySize, long(0)), IsSuccess and CountsRetrievalBytes), LastDeleteTime = maxif(TimeGenerated, IsSuccess and OperationName in ("DeleteBlob", "DeleteFile")), LastMutatingWriteTime = maxif(TimeGenerated, IsSuccess and OperationName in ("PutBlob","PutBlobFromURL","PutBlockList","AppendBlock","AppendBlockThroughCopy","PutPage","CopyBlob","CopyBlobFromURL","FlushFile","RenamePathFile")), LastTierEntryOrWriteTime = maxif(TimeGenerated, IsSuccess and OperationName in ("PutBlob","PutBlobFromURL","PutBlockList","CopyBlob","CopyBlobFromURL","FlushFile","SetBlobTier")), LastPutBlobTime = maxif(TimeGenerated, StatusCode == "201" and OperationName == "PutBlob" and UploadBytes > 0), arg_max(PutBlobTs, PutBlobVal), LastFullReadTime = maxif(TimeGenerated, StatusCode == "200" and StatusText !~ "PartialContent" and OperationName in ("GetBlob", "ReadFile") and ResponseBodySize > 0), arg_max(FullReadTs, FullReadVal), LastFlushPosTime = maxif(TimeGenerated, StatusCode in ("200", "201") and OperationName == "FlushFile" and FlushPositionBytes > 0), arg_max(FlushPosTs, FlushPosVal), LastBlockCommitTime = maxif(TimeGenerated, StatusCode in ("200", "201") and OperationName in ("PutBlockList", "FlushFile")), BlockCommitCount = countif(StatusCode in ("200", "201") and OperationName in ("PutBlockList", "FlushFile")), HasPutBlockFromUrl = countif(IsSuccess and OperationName == "PutBlockFromURL") > 0, HasAppendOrPage = countif(IsSuccess and OperationName in ("AppendBlock","AppendBlockThroughCopy","SealBlob","PutPage")) > 0, LastSetBlobTierTime = maxif(TimeGenerated, IsSuccess and OperationName == "SetBlobTier"), arg_max(LogTierTs, LogTierVal), arg_max(DestTierTs, DestTierVal) by BlobId, _ResourceId, SubscriptionId, ResourceGroup, AccountName, ContainerName, BlobPath;\nlet BlockSums = BlobScoped | where StatusCode in ("200", "201", "202") and OperationName in ("PutBlock", "AppendFile") | join kind=inner (BlobAgg | where isnotnull(LastBlockCommitTime) | project BlobId, LastBlockCommitTime) on BlobId | where TimeGenerated <= LastBlockCommitTime | summarize BlockSessionBytes = sum(UploadBytes) by BlobId;\nlet ScoredBlobs = BlobAgg\n| where SuccessfulOpCount > 0\n| join kind=leftouter BlockSums on BlobId | join kind=leftouter AccountSpan on _ResourceId | join kind=leftouter AccountMeta on _ResourceId\n| where not(isnotnull(LastDeleteTime) and (isnull(LastMutatingWriteTime) or LastDeleteTime > LastMutatingWriteTime))\n| extend EffectiveRedundancy = case(ArgSku has "ZRS", "ZRS", ArgSku has "GRS", "GRS", ArgSku has "LRS", "LRS", DefaultRedundancy), IsUnsupportedConfig = (ArgSku startswith "Premium" or LogTierVal =~ "Premium" or ArgKind =~ "Storage" or HasAppendOrPage)\n| extend ValidPutBlob = isnotnull(LastPutBlobTime) and (isnull(LastMutatingWriteTime) or LastPutBlobTime >= LastMutatingWriteTime), ValidFullRead = isnotnull(LastFullReadTime) and (isnull(LastMutatingWriteTime) or LastFullReadTime >= LastMutatingWriteTime), ValidFlushPos = isnotnull(LastFlushPosTime) and (isnull(LastMutatingWriteTime) or LastFlushPosTime >= LastMutatingWriteTime), ValidBlockSession = isnotnull(LastBlockCommitTime) and coalesce(BlockSessionBytes, long(0)) > 0 and BlockCommitCount == 1 and not(HasPutBlockFromUrl) and (isnull(LastMutatingWriteTime) or LastBlockCommitTime >= LastMutatingWriteTime)\n| extend SizeBytes = case(ValidFullRead and ValidPutBlob and LastFullReadTime >= LastPutBlobTime, todouble(FullReadVal), ValidPutBlob, todouble(PutBlobVal), ValidFullRead, todouble(FullReadVal), ValidFlushPos, todouble(FlushPosVal), ValidBlockSession, todouble(BlockSessionBytes), IncludeAssumedEstimates, round(AssumedBlobSizeGB * exp2(30), 0), real(null))\n| extend SizeEstimationMethod = case(ValidFullRead and ValidPutBlob and LastFullReadTime >= LastPutBlobTime, "FullGetBlob200", ValidPutBlob, "FullPutBlob201", ValidFullRead, "FullGetBlob200", ValidFlushPos, "ADLSFlushPosition", ValidBlockSession, "BlockUploadSessionSum", IncludeAssumedEstimates, "UserAssumedSize", "Unknown")\n| extend SizeConf = case(SizeEstimationMethod in ("FullGetBlob200","FullPutBlob201","ADLSFlushPosition"), "High", SizeEstimationMethod == "BlockUploadSessionSum", "Medium", SizeEstimationMethod == "UserAssumedSize", "Low", "Insufficient Data")\n| extend HasUnresolvedSetBlobTier = isnotnull(LastSetBlobTierTime) and isempty(DestTierVal) and (isnull(LastMutatingWriteTime) or LastSetBlobTierTime > LastMutatingWriteTime)\n| extend ObservedTier = case(IsUnsupportedConfig, "Premium", DestTierVal in~ ("Hot","Cool","Cold","Archive"), strcat(toupper(substring(DestTierVal,0,1)), tolower(substring(DestTierVal,1))), HasUnresolvedSetBlobTier, "Unknown", LogTierVal in~ ("Hot","Cool","Cold","Archive"), strcat(toupper(substring(LogTierVal,0,1)), tolower(substring(LogTierVal,1))), ArgDefaultTier in~ ("Hot","Cool","Cold"), strcat(toupper(substring(ArgDefaultTier,0,1)), tolower(substring(ArgDefaultTier,1))), "Unknown")\n| extend TierConf = case(isnotempty(DestTierVal) or (not(HasUnresolvedSetBlobTier) and isnotempty(ArgDefaultTier) and LogTierVal =~ ArgDefaultTier), "High", not(HasUnresolvedSetBlobTier) and ObservedTier in ("Hot","Cool","Cold"), "Medium", "Insufficient Data")\n| where IncludeUnknownTier or ObservedTier != "Unknown"\n| join kind=leftouter PricingByRed on EffectiveRedundancy\n| extend SizeGB = SizeBytes / exp2(30), Factor = 30.4375 / coalesce(ObservationDays, RequestedDays)\n| extend pR = todouble(ReadOps)*Factor, pW = todouble(WriteOps)*Factor, pO = todouble(OtherOps)*Factor, pRetGB = (todouble(ReadBytes)/exp2(30))*Factor\n| extend HotCost = iff(isnull(SizeGB), real(null), (SizeGB*HotCap)+((pR/10000.0)*HotR)+((pW/10000.0)*HotW)+((pO/10000.0)*HotO)+(pRetGB*HotRet)), CoolCost = iff(isnull(SizeGB), real(null), (SizeGB*CoolCap)+((pR/10000.0)*CoolR)+((pW/10000.0)*CoolW)+((pO/10000.0)*CoolO)+(pRetGB*CoolRet)), ColdCost = iff(isnull(SizeGB), real(null), (SizeGB*ColdCap)+((pR/10000.0)*ColdR)+((pW/10000.0)*ColdW)+((pO/10000.0)*ColdO)+(pRetGB*ColdRet)), ArchElig = IncludeArchive and coalesce(ArchSupported, false) and not(IsUnsupportedConfig)\n| extend ArchCost = iff(not(ArchElig) or isnull(SizeGB), real(null), (SizeGB*ArchCap)+((pR/10000.0)*ArchR)+((pW/10000.0)*ArchW)+((pO/10000.0)*ArchO)+(pRetGB*ArchRet))\n| extend CurrentCost = case(ObservedTier=="Hot", HotCost, ObservedTier=="Cool", CoolCost, ObservedTier=="Cold", ColdCost, ObservedTier=="Archive", ArchCost, real(null)), SrcRank = case(ObservedTier=="Hot", 1, ObservedTier=="Cool", 2, ObservedTier=="Cold", 3, ObservedTier=="Archive", 4, 0)\n| extend SrcMinRet = case(ObservedTier=="Cool" and ArgKind !~ "BlobStorage", CoolMinDays, ObservedTier=="Cold" and ArgKind !~ "BlobStorage", ColdMinDays, ObservedTier=="Archive", ArchMinDays, 0.0), SrcCap = case(ObservedTier=="Cool", CoolCap, ObservedTier=="Cold", ColdCap, ObservedTier=="Archive", ArchCap, 0.0), SrcRead10k = case(ObservedTier=="Hot", HotR, ObservedTier=="Cool", CoolR, ObservedTier=="Cold", ColdR, ObservedTier=="Archive", ArchR, 0.0), SrcRetrGB = case(ObservedTier=="Cool", CoolRet, ObservedTier=="Cold", ColdRet, ObservedTier=="Archive", ArchRet, 0.0)\n| extend DaysInTier = iff(isnotnull(LastTierEntryOrWriteTime), todouble(datetime_diff(\'second\', WindowEnd, LastTierEntryOrWriteTime))/86400.0, real(null))\n| extend EarlyDelDays = case(SrcMinRet <= 0.0, 0.0, isnotnull(DaysInTier), max_of(0.0, SrcMinRet - DaysInTier), 0.0), HasUnprovenEarlyDel = SrcMinRet > 0.0 and isnull(DaysInTier) and coalesce(RawSpanDays, 0.0) < SrcMinRet\n| extend EarlyPenalty = iff(isnull(SizeGB), 0.0, (EarlyDelDays / 30.4375) * SrcCap * SizeGB)\n| extend tHot = iff(ObservedTier=="Hot" or SrcRank==0 or isnull(SizeGB), 0.0, (SrcRead10k/10000.0)+(SizeGB*SrcRetrGB)+EarlyPenalty), tCool = iff(ObservedTier=="Cool" or SrcRank==0 or isnull(SizeGB), 0.0, iff(2 > SrcRank, (CoolW/10000.0)+EarlyPenalty, (SrcRead10k/10000.0)+(SizeGB*SrcRetrGB)+EarlyPenalty)), tCold = iff(ObservedTier=="Cold" or SrcRank==0 or isnull(SizeGB), 0.0, iff(3 > SrcRank, (ColdW/10000.0)+EarlyPenalty, (SrcRead10k/10000.0)+(SizeGB*SrcRetrGB)+EarlyPenalty)), tArch = iff(not(ArchElig) or ObservedTier=="Archive" or SrcRank==0 or isnull(SizeGB), 0.0, (ArchW/10000.0)+EarlyPenalty)\n| extend nHot = iff(ObservedTier=="Hot" or isnull(CurrentCost), real(-1e9), ((CurrentCost-HotCost)*ProjectionMonths)-tHot), nCool = iff(ObservedTier=="Cool" or isnull(CurrentCost), real(-1e9), ((CurrentCost-CoolCost)*ProjectionMonths)-tCool), nCold = iff(ObservedTier=="Cold" or isnull(CurrentCost), real(-1e9), ((CurrentCost-ColdCost)*ProjectionMonths)-tCold), nArch = iff(not(ArchElig) or ObservedTier=="Archive" or isnull(CurrentCost), real(-1e9), ((CurrentCost-ArchCost)*ProjectionMonths)-tArch)\n| extend BestNet = max_of(nHot, nCool, nCold, nArch)\n| extend BestTier = case(BestNet <= 0.0, ObservedTier, BestNet == nHot, "Hot", BestNet == nCool, "Cool", BestNet == nCold, "Cold", BestNet == nArch, "Archive", ObservedTier), LowestScenarioTier = case(isnull(SizeGB), "Unknown", HotCost <= CoolCost and HotCost <= ColdCost, "Hot", CoolCost <= HotCost and CoolCost <= ColdCost, "Cool", "Cold")\n| extend RecommendationConfidence = case(IsUnsupportedConfig, "Low", isnull(SizeGB), "Insufficient Data", ObservedTier == "Unknown" or SizeEstimationMethod == "UserAssumedSize", "Low", SizeConf == "High" and TierConf == "High" and coalesce(RawSpanDays, 0.0) >= 14.0 and not(HasUnprovenEarlyDel) and UnclassifiedOps == 0, "High", SizeConf in ("High","Medium") and TierConf in ("High","Medium"), "Medium", "Low")\n| extend CandCost = case(BestTier=="Hot", HotCost, BestTier=="Cool", CoolCost, BestTier=="Cold", ColdCost, BestTier=="Archive", ArchCost, CurrentCost), CandTrans = case(BestTier=="Hot", tHot, BestTier=="Cool", tCool, BestTier=="Cold", tCold, BestTier=="Archive", tArch, 0.0)\n| extend mSav = iff(isnull(CurrentCost), 0.0, CurrentCost - CandCost), mPct = iff(isnull(CurrentCost) or CurrentCost <= 0.0, 0.0, ((CurrentCost - CandCost) / CurrentCost) * 100.0)\n| extend Eligible = not(IsUnsupportedConfig) and isnotnull(SizeGB) and ObservedTier in ("Hot","Cool","Cold","Archive") and SizeEstimationMethod != "UserAssumedSize" and BestTier != ObservedTier and mSav >= MinimumMonthlySavings and mPct >= MinimumSavingsPercent and BestNet > 0.0 and ConfidenceRank(RecommendationConfidence) >= MinConfRank\n| extend RecommendedTier = case(IsUnsupportedConfig, ObservedTier, isnull(SizeGB), "Insufficient Data", ObservedTier == "Unknown" or SizeEstimationMethod == "UserAssumedSize", strcat(LowestScenarioTier, " (Scenario)"), Eligible, BestTier, ObservedTier)\n| extend DstRank = case(RecommendedTier=="Hot", 1, RecommendedTier=="Cool", 2, RecommendedTier=="Cold", 3, RecommendedTier=="Archive", 4, SrcRank)\n| extend RecommendationCategory = case(IsUnsupportedConfig, "Unsupported", isnull(SizeGB), "Insufficient Data", ObservedTier == "Unknown" or SizeEstimationMethod == "UserAssumedSize", "Scenario Only", Eligible and DstRank > SrcRank, "Down-Tiering", Eligible and DstRank < SrcRank, "Up-Tiering", "Retain Current Tier")\n| extend RecommendedEstimatedCost = iff(Eligible, CandCost, CurrentCost), RecurringMonthlySavings = iff(Eligible, mSav, 0.0), OneTimeTransitionCost = iff(Eligible, CandTrans, 0.0), ProjectedNetSavings = iff(Eligible, BestNet, 0.0)\n| extend SavingsPercentage = iff(Eligible and CurrentCost > 0.0, (RecurringMonthlySavings / CurrentCost) * 100.0, 0.0), PaybackMonths = iff(Eligible and RecurringMonthlySavings > 0.0, round(OneTimeTransitionCost / RecurringMonthlySavings, 2), real(null))\n| extend RemediationCli = iff(Eligible, strcat("az storage blob set-tier --account-name ", AccountName, " --container-name \\"", ContainerName, "\\" --name \\"", BlobPath, "\\" --tier ", RecommendedTier, " --auth-mode login"), "No tier change recommended")\n| extend RecommendationReason = case(IsUnsupportedConfig, "Unsupported configuration: Premium block blob, GPv1, or Append/Page blob does not support online SetBlobTier.", isnull(SizeGB), "Insufficient data because complete blob size could not be established from observed transactions.", ObservedTier == "Unknown", strcat("Scenario only: current tier unconfirmed; ", LowestScenarioTier, " has lowest hypothetical operating cost."), SizeEstimationMethod == "UserAssumedSize", strcat("Scenario only using assumed size; ", LowestScenarioTier, " is lowest cost."), RecommendationCategory == "Down-Tiering", strcat("Move from ", ObservedTier, " to ", RecommendedTier, " because observed retrieval activity (", tostring(round(pRetGB, 3)), " GiB/mo) is low and capacity savings exceed additional transaction and retrieval costs."), RecommendationCategory == "Up-Tiering", strcat("Move from ", ObservedTier, " to ", RecommendedTier, " because historical retrieval volume (", tostring(round(pRetGB, 2)), " GiB/mo) produces higher operating costs in ", ObservedTier, " than in ", RecommendedTier, "."), BestTier != ObservedTier and BestNet <= 0.0 and mSav > 0.0, strcat("Retain ", ObservedTier, " because one-time transition/early-deletion charges ($", tostring(round(CandTrans, 2)), ") exceed ", tostring(ProjectionMonths), "-month gross savings."), strcat("Retain ", ObservedTier, " because alternative tiers do not provide sufficient projected net savings."))\n| where (CurrentTierParam == "All" or ObservedTier == CurrentTierParam) and (RecTierParam == "All" or RecommendedTier startswith RecTierParam);\nlet RawSelAcct = tolower(\'{DrillAccount:escape}\');\nlet SelAcctAll = isempty(RawSelAcct) or RawSelAcct == \'*\' or RawSelAcct == \'<unset>\';\nlet RawSelCont = \'{DrillContainer:escape}\';\nlet SelContAll = isempty(RawSelCont) or RawSelCont == \'*\' or RawSelCont == \'<unset>\';\nScoredBlobs\n| where (SelAcctAll or _ResourceId == RawSelAcct) and (SelContAll or ContainerName == RawSelCont)\n| sort by ProjectedNetSavings desc\n| take MaximumResults\n| project\n    StorageAccountResourceId = _ResourceId,\n    AccountPortalUrl = MakePortalResUrl(ArgTenantId, _ResourceId, "/overview"),\n    Container = ContainerName,\n    ContainerPortalUrl = MakeContainerUrl(ArgTenantId, _ResourceId, ContainerName),\n    BlobPath,\n    EstimatedSizeGiB = round(SizeGB, 4),\n    CurrentTier = ObservedTier,\n    RecommendedTier,\n    RecommendationCategory,\n    CurrentMonthlyCost = round(CurrentCost, 4),\n    RecommendedMonthlyCost = round(RecommendedEstimatedCost, 4),\n    MonthlySavings = round(RecurringMonthlySavings, 4),\n    ProjectedNetSavings = round(ProjectedNetSavings, 4),\n    Confidence = RecommendationConfidence,\n    RecommendationReason,\n    RemediationCli'
        size: 0
        title: 'Contextual Blob Drill-Down'
        timeContextFromParameter: 'ObservationPeriod'
        queryType: 0
        resourceType: 'microsoft.operationalinsights/workspaces'
        crossComponentResources: [
          '{Workspace}'
        ]
        visualization: 'table'
        showExportToExcel: true
        gridSettings: {
          formatters: [
            {
              columnMatch: '^(RecurringMonthlySavings|MonthlySavings|ProjectedNetSavings|ProjectedAnnualNetSavings|MonthlyDelta)$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'colors'
                thresholdsGrid: [
                  {
                    operator: '>'
                    thresholdValue: '0'
                    representation: 'green'
                  }
                  {
                    operator: '<'
                    thresholdValue: '0'
                    representation: 'redBright'
                  }
                  {
                    operator: 'Default'
                    representation: 'gray'
                  }
                ]
              }
              numberFormat: {
                unit: 0
                options: {
                  style: 'currency'
                  currency: 'USD'
                  minimumFractionDigits: 2
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^(CurrentMonthlyRetrievalCharges|OneTimeTransitionCost|TransitionCost)$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'colors'
                thresholdsGrid: [
                  {
                    operator: '>'
                    thresholdValue: '5'
                    representation: 'redBright'
                  }
                  {
                    operator: '>'
                    thresholdValue: '0.01'
                    representation: 'orange'
                  }
                  {
                    operator: 'Default'
                    representation: 'blue'
                  }
                ]
              }
              numberFormat: {
                unit: 0
                options: {
                  style: 'currency'
                  currency: 'USD'
                  minimumFractionDigits: 2
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^(CurrentMonthlyCost|OptimizedMonthlyCost|RecommendedMonthlyCost|CurrentEstimatedCost|RecommendedEstimatedCost|EstimatedHotCost|EstimatedCoolCost|EstimatedColdCost|WarmerMonthlyCost|ColderMonthlyCost)$'
              formatter: 0
              numberFormat: {
                unit: 0
                options: {
                  style: 'currency'
                  currency: 'USD'
                  minimumFractionDigits: 2
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^(CapacityPerGiBMonth|RetrievalPerGiB|ReadPer10k|WritePer10k|ListPer10k|OtherPer10k)$'
              formatter: 0
              numberFormat: {
                unit: 0
                options: {
                  style: 'currency'
                  currency: 'USD'
                  minimumFractionDigits: 4
                  maximumFractionDigits: 5
                }
              }
            }
            {
              columnMatch: '^(ObservedCapacityGiB|EstimatedCapacityGiB|EstimatedSizeGiB|MonthlyReadGiB|MonthlyRetrievedGiB|BreakEvenRetrievalGiB|SimulatedRetrievalGiB|RetrievedGiB)$'
              formatter: 0
              numberFormat: {
                unit: 0
                options: {
                  style: 'decimal'
                  useGrouping: true
                  minimumFractionDigits: 2
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^(SavingsPercentage|CoveragePct)$'
              formatter: 0
              numberFormat: {
                unit: 1
                options: {
                  style: 'decimal'
                  minimumFractionDigits: 1
                  maximumFractionDigits: 1
                }
              }
            }
            {
              columnMatch: '^(PaybackMonths|DaysSinceLastRead|ObservedSpanDays|RequestedDays)$'
              formatter: 0
              numberFormat: {
                unit: 0
                options: {
                  style: 'decimal'
                  useGrouping: true
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^(Blobs|ObservedBlobs|DownTier|UpTier|HighConf|ExcludedOrUnknown|ReadOps|WriteOps|ListOps|MonthlyReadOps|MonthlyWriteOps|MatchingBlobs|RowLimit|MinRetentionDays|TotalTransactions|UnknownSizeBlobs|UnknownTierBlobs|UnclassifiedTransactions|UnsupportedBlobs|SasTokensScrubbed|Transactions|Successful|Billable)$'
              formatter: 0
              numberFormat: {
                unit: 0
                options: {
                  style: 'decimal'
                  useGrouping: true
                  maximumFractionDigits: 0
                }
              }
            }
            {
              columnMatch: '^(CurrentTier|ObservedCurrentTier|RecommendedTier|Tier|EconomicalWinner|DefaultTier)$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'colors'
                thresholdsGrid: [
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Hot'
                    representation: 'orange'
                  }
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Cool'
                    representation: 'lightBlue'
                  }
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Cold'
                    representation: 'blue'
                  }
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Archive'
                    representation: 'purple'
                  }
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Premium'
                    representation: 'magenta'
                  }
                  {
                    operator: 'Default'
                    representation: 'gray'
                  }
                ]
              }
            }
            {
              columnMatch: '^(RecommendationConfidence|Confidence|CoverageConfidence)$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'icons'
                thresholdsGrid: [
                  {
                    operator: '=='
                    thresholdValue: 'High'
                    representation: 'success'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Medium'
                    representation: 'warning'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Low'
                    representation: 'orange'
                  }
                  {
                    operator: 'Default'
                    representation: 'unknown'
                  }
                ]
              }
            }
            {
              columnMatch: '^RecommendationCategory$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'colors'
                thresholdsGrid: [
                  {
                    operator: '=='
                    thresholdValue: 'Down-Tiering'
                    representation: 'green'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Up-Tiering'
                    representation: 'green'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Retain Current Tier'
                    representation: 'blue'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Scenario Only'
                    representation: 'orange'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Unsupported'
                    representation: 'redBright'
                  }
                  {
                    operator: 'Default'
                    representation: 'gray'
                  }
                ]
              }
            }
            {
              columnMatch: '^Supported$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'icons'
                thresholdsGrid: [
                  {
                    operator: '=='
                    thresholdValue: 'Supported'
                    representation: 'success'
                  }
                  {
                    operator: 'Default'
                    representation: 'disabled'
                  }
                ]
              }
            }
            {
              columnMatch: '^CompletenessStatus$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'icons'
                thresholdsGrid: [
                  {
                    operator: 'startsWith'
                    thresholdValue: 'COMPLETE'
                    representation: 'success'
                  }
                  {
                    operator: 'Default'
                    representation: 'warning'
                  }
                ]
              }
            }
            {
              columnMatch: '^(LastObservedRead|LastObservedWrite|EarliestLogUtc|LatestLogUtc)$'
              formatter: 6
              dateFormat: {
                showUtcTime: true
                formatName: 'shortDateTimePattern'
              }
            }
            {
              columnMatch: '^StorageAccountResourceId$'
              formatter: 13
              formatOptions: {
                linkColumn: 'AccountPortalUrl'
                linkTarget: 'Url'
                showIcon: true
              }
            }
            {
              columnMatch: '^Container$'
              formatter: 1
              formatOptions: {
                linkColumn: 'ContainerPortalUrl'
                linkTarget: 'Url'
              }
            }
            {
              columnMatch: '^(AccountPortalUrl|ContainerPortalUrl|RgPortalUrl|SubPortalUrl)$'
              formatter: 5
            }
          ]
          labelSettings: [
            {
              columnId: 'StorageAccountResourceId'
              label: 'Storage Account'
            }
            {
              columnId: 'Container'
              label: 'Container'
            }
            {
              columnId: 'BlobPath'
              label: 'Blob Path'
            }
            {
              columnId: 'AccountSku'
              label: 'Account SKU'
            }
            {
              columnId: 'DefaultTier'
              label: 'Default Tier'
            }
            {
              columnId: 'UsedCapacityBytes'
              label: 'Used Capacity (Avg)'
            }
            {
              columnId: 'TotalTransactions'
              label: 'Total Transactions'
            }
            {
              columnId: 'CurrentTier'
              label: 'Current Tier'
            }
            {
              columnId: 'ObservedCurrentTier'
              label: 'Current Tier'
            }
            {
              columnId: 'RecommendedTier'
              label: 'Recommended Tier'
            }
            {
              columnId: 'RecommendationCategory'
              label: 'Action Category'
            }
            {
              columnId: 'Blobs'
              label: 'Active Blobs'
            }
            {
              columnId: 'ObservedBlobs'
              label: 'Active Blobs'
            }
            {
              columnId: 'ObservedCapacityGiB'
              label: 'Capacity (GiB)'
            }
            {
              columnId: 'EstimatedCapacityGiB'
              label: 'Capacity (GiB)'
            }
            {
              columnId: 'EstimatedSizeGiB'
              label: 'Size (GiB)'
            }
            {
              columnId: 'SizeEstimationMethod'
              label: 'Size Method'
            }
            {
              columnId: 'MonthlyReadGiB'
              label: 'Monthly Read (GiB)'
            }
            {
              columnId: 'MonthlyRetrievedGiB'
              label: 'Monthly Read (GiB)'
            }
            {
              columnId: 'MonthlyReadOps'
              label: 'Monthly Read Ops'
            }
            {
              columnId: 'MonthlyWriteOps'
              label: 'Monthly Write Ops'
            }
            {
              columnId: 'ReadOps'
              label: 'Read Ops'
            }
            {
              columnId: 'WriteOps'
              label: 'Write Ops'
            }
            {
              columnId: 'ListOps'
              label: 'List Ops'
            }
            {
              columnId: 'CurrentMonthlyCost'
              label: 'Current ($/mo)'
            }
            {
              columnId: 'CurrentEstimatedCost'
              label: 'Current ($/mo)'
            }
            {
              columnId: 'OptimizedMonthlyCost'
              label: 'Optimized ($/mo)'
            }
            {
              columnId: 'RecommendedMonthlyCost'
              label: 'Recommended ($/mo)'
            }
            {
              columnId: 'RecommendedEstimatedCost'
              label: 'Recommended ($/mo)'
            }
            {
              columnId: 'MonthlySavings'
              label: 'Savings ($/mo)'
            }
            {
              columnId: 'RecurringMonthlySavings'
              label: 'Savings ($/mo)'
            }
            {
              columnId: 'MonthlyDelta'
              label: 'Monthly Savings ($/mo)'
            }
            {
              columnId: 'SavingsPercentage'
              label: 'Savings (%)'
            }
            {
              columnId: 'TransitionCost'
              label: 'Transition ($)'
            }
            {
              columnId: 'OneTimeTransitionCost'
              label: 'Transition ($)'
            }
            {
              columnId: 'CurrentMonthlyRetrievalCharges'
              label: 'Retrieval Bleed ($/mo)'
            }
            {
              columnId: 'ProjectedNetSavings'
              label: 'Net Savings ($)'
            }
            {
              columnId: 'ProjectedAnnualNetSavings'
              label: 'Net Savings ($)'
            }
            {
              columnId: 'PaybackMonths'
              label: 'Payback (Mo)'
            }
            {
              columnId: 'Confidence'
              label: 'Confidence'
            }
            {
              columnId: 'RecommendationConfidence'
              label: 'Confidence'
            }
            {
              columnId: 'CoverageConfidence'
              label: 'Coverage Confidence'
            }
            {
              columnId: 'RecommendedTierMix'
              label: 'Recommended Tier Mix'
            }
            {
              columnId: 'EstimatedHotCost'
              label: 'Hot ($/mo)'
            }
            {
              columnId: 'EstimatedCoolCost'
              label: 'Cool ($/mo)'
            }
            {
              columnId: 'EstimatedColdCost'
              label: 'Cold ($/mo)'
            }
            {
              columnId: 'LastObservedRead'
              label: 'Last Read (UTC)'
            }
            {
              columnId: 'LastObservedWrite'
              label: 'Last Write (UTC)'
            }
            {
              columnId: 'DaysSinceLastRead'
              label: 'Days Since Read'
            }
            {
              columnId: 'DownTier'
              label: 'Down-Tier Blobs'
            }
            {
              columnId: 'UpTier'
              label: 'Up-Tier Blobs'
            }
            {
              columnId: 'HighConf'
              label: 'High Confidence'
            }
            {
              columnId: 'ExcludedOrUnknown'
              label: 'Excluded / Unknown'
            }
            {
              columnId: 'ResourceGroup'
              label: 'Resource Group'
            }
            {
              columnId: 'Subscription'
              label: 'Subscription'
            }
            {
              columnId: 'RecommendationReason'
              label: 'Recommendation Rationale'
            }
            {
              columnId: 'RemediationCli'
              label: 'CLI Remediation Preview (Read-Only)'
            }
            {
              columnId: 'LifecyclePolicySnippet'
              label: 'Lifecycle Rule JSON (Read-Only Preview)'
            }
            {
              columnId: 'Component'
              label: 'Cost Component'
            }
            {
              columnId: 'MatchingBlobs'
              label: 'Matching Blobs'
            }
            {
              columnId: 'RowLimit'
              label: 'Row Limit'
            }
            {
              columnId: 'CompletenessStatus'
              label: 'Completeness Status'
            }
            {
              columnId: 'InactivityBucket'
              label: 'Read Inactivity Bucket'
            }
            {
              columnId: 'Comparison'
              label: 'Tier Comparison'
            }
            {
              columnId: 'BreakEvenRetrievalGiB'
              label: 'Break-Even Retrieval (GiB/mo)'
            }
            {
              columnId: 'SimulatedRetrievalGiB'
              label: 'Simulated Retrieval (GiB/mo)'
            }
            {
              columnId: 'WarmerMonthlyCost'
              label: 'Warmer Tier ($/mo)'
            }
            {
              columnId: 'ColderMonthlyCost'
              label: 'Colder Tier ($/mo)'
            }
            {
              columnId: 'EconomicalWinner'
              label: 'Recommended Tier'
            }
            {
              columnId: 'Tier'
              label: 'Access Tier'
            }
            {
              columnId: 'Supported'
              label: 'Availability'
            }
            {
              columnId: 'CapacityPerGiBMonth'
              label: 'Capacity ($/GiB-mo)'
            }
            {
              columnId: 'RetrievalPerGiB'
              label: 'Retrieval ($/GiB)'
            }
            {
              columnId: 'ReadPer10k'
              label: 'Read ($/10k)'
            }
            {
              columnId: 'WritePer10k'
              label: 'Write ($/10k)'
            }
            {
              columnId: 'ListPer10k'
              label: 'List ($/10k)'
            }
            {
              columnId: 'OtherPer10k'
              label: 'Other ($/10k)'
            }
            {
              columnId: 'MinRetentionDays'
              label: 'Min Retention (Days)'
            }
            {
              columnId: 'Region'
              label: 'Region'
            }
            {
              columnId: 'Redundancy'
              label: 'Redundancy'
            }
            {
              columnId: 'Currency'
              label: 'Currency'
            }
            {
              columnId: 'Unit'
              label: 'Billing Unit'
            }
            {
              columnId: 'EffectiveDate'
              label: 'Effective Date'
            }
            {
              columnId: 'PricingSource'
              label: 'Pricing Source'
            }
            {
              columnId: 'CoveragePct'
              label: 'Coverage (%)'
            }
            {
              columnId: 'ObservedSpanDays'
              label: 'Observed Span (Days)'
            }
            {
              columnId: 'RequestedDays'
              label: 'Window (Days)'
            }
            {
              columnId: 'UnknownSizeBlobs'
              label: 'Unknown Size'
            }
            {
              columnId: 'UnknownTierBlobs'
              label: 'Unknown Tier'
            }
            {
              columnId: 'UnclassifiedTransactions'
              label: 'Unclassified Ops'
            }
            {
              columnId: 'UnsupportedBlobs'
              label: 'Unsupported Blobs'
            }
            {
              columnId: 'SasTokensScrubbed'
              label: 'SAS URIs Scrubbed'
            }
            {
              columnId: 'EarliestLogUtc'
              label: 'Earliest Log (UTC)'
            }
            {
              columnId: 'LatestLogUtc'
              label: 'Latest Log (UTC)'
            }
            {
              columnId: 'OperationName'
              label: 'Operation Name'
            }
            {
              columnId: 'Category'
              label: 'Log Category'
            }
            {
              columnId: 'BillingCategory'
              label: 'Billing Category'
            }
            {
              columnId: 'Transactions'
              label: 'Total Ops'
            }
            {
              columnId: 'Successful'
              label: 'Successful Ops'
            }
            {
              columnId: 'Billable'
              label: 'Billable Ops'
            }
            {
              columnId: 'RetrievedGiB'
              label: 'Retrieved (GiB)'
            }
            {
              columnId: 'ColumnName'
              label: 'Column Name'
            }
            {
              columnId: 'ColumnType'
              label: 'Column Type'
            }
            {
              columnId: 'DataType'
              label: 'Data Type'
            }
          ]
          filter: true
        }
        exportToExcelOptions: 'visible'
      }
      name: 'sec7-drill-blobs'
      conditionalVisibility: {
        parameterName: 'ActiveTab'
        comparison: 'isEqualTo'
        value: 'DrillDown'
      }
    }
    {
      'type': 1
      content: {
        json: '## Section 8: Blob-Level Recommendations\n*Sorted by highest Projected Net Savings over `{ProjectionMonths}` months. Summary KPIs in Overview always reflect the complete dataset prior to detail row truncation.*'
      }
      name: 'sec8-header'
      conditionalVisibility: {
        parameterName: 'ActiveTab'
        comparison: 'isEqualTo'
        value: 'BlobRecommendations'
      }
    }
    {
      'type': 3
      content: {
        version: 'KqlItem/1.0'
        query: 'let WindowStart = {ObservationPeriod:start};\nlet WindowEnd = {ObservationPeriod:end};\nlet RequestedDays = max_of(0.0417, todouble(datetime_diff(\'second\', WindowEnd, WindowStart)) / 86400.0);\nlet NormalizationFloorDays = coalesce(todouble(\'{NormalizationFloorDays:escape}\'), 1.0);\nlet RawSub = \'{Subscription:escape}\';\nlet SubFilter = split(RawSub, \',\');\nlet FilterAllSubs = isempty(RawSub) or RawSub == \'*\' or RawSub == \'value::all\' or set_has_element(SubFilter, \'*\') or set_has_element(SubFilter, \'value::all\');\nlet RawAcct = tolower(\'{StorageAccount:escape}\');\nlet AcctFilter = split(RawAcct, \',\');\nlet FilterAllAccts = isempty(RawAcct) or RawAcct == \'*\' or RawAcct == \'value::all\' or set_has_element(AcctFilter, \'*\') or set_has_element(AcctFilter, \'value::all\');\nlet RawCont = \'{Container:escape}\';\nlet ContFilter = split(RawCont, \',\');\nlet FilterAllConts = isempty(RawCont) or RawCont == \'*\' or RawCont == \'value::all\' or set_has_element(ContFilter, \'*\') or set_has_element(ContFilter, \'value::all\');\nlet RawBlobSearch = trim(@\'["\\s]+\', \'{BlobFilter:escape}\');\nlet BlobSearch = iff(RawBlobSearch == \'<unset>\', \'\', RawBlobSearch);\nlet CurrentTierParam = iff(isempty(\'{CurrentTier:escape}\'), \'All\', \'{CurrentTier:escape}\');\nlet RecTierParam = iff(isempty(\'{RecommendedTier:escape}\'), \'All\', \'{RecommendedTier:escape}\');\nlet DefaultRedundancy = iff(isempty(\'{Redundancy:escape}\'), \'LRS\', \'{Redundancy:escape}\');\nlet ProjectionMonths = max_of(1.0, coalesce(todouble(\'{ProjectionMonths:escape}\'), 12.0));\nlet MinimumMonthlySavings = max_of(0.0, coalesce(todouble(\'{MinimumMonthlySavings:escape}\'), 1.0));\nlet MinimumSavingsPercent = max_of(0.0, coalesce(todouble(\'{MinimumSavingsPercent:escape}\'), 10.0));\nlet MinimumConfidence = iff(isempty(\'{MinimumConfidence:escape}\'), \'Medium\', \'{MinimumConfidence:escape}\');\nlet MaximumResults = max_of(1, coalesce(toint(\'{MaximumResults:escape}\'), 1000));\nlet IncludeArchive = (\'{IncludeArchive:escape}\' == \'true\');\nlet IncludeUnknownTier = (\'{IncludeUnknownTier:escape}\' != \'false\');\nlet IncludeFailedOperations = (\'{IncludeFailedOperations:escape}\' != \'false\');\nlet IncludeAssumedEstimates = (\'{IncludeAssumedEstimates:escape}\' == \'true\');\nlet AssumedBlobSizeGB = max_of(0.001, coalesce(todouble(\'{AssumedBlobSizeGB:escape}\'), 1.0));\nlet CapParts = split(\'{CustomCapRates:escape}\', \',\');\nlet RetParts = split(\'{CustomRetrRates:escape}\', \',\');\nlet OvHotCap  = todouble(tostring(CapParts[0]));\nlet OvCoolCap = todouble(tostring(CapParts[1]));\nlet OvColdCap = todouble(tostring(CapParts[2]));\nlet OvCoolRet = todouble(tostring(RetParts[0]));\nlet OvColdRet = todouble(tostring(RetParts[1]));\nlet ConfidenceRank = (c: string) { case(c == "High", 3, c == "Medium", 2, c == "Low", 1, 0) };\nlet MinConfRank = ConfidenceRank(MinimumConfidence);\nlet AccountMeta = print s = \'{AccountMetadataCompact:escape}\'\n    | mv-expand Entry = split(s, \';\') to typeof(string)\n    | where isnotempty(Entry) and Entry contains \'~\'\n    | extend p = split(Entry, \'~\')\n    | project _ResourceId = tolower(tostring(p[0])), ArgDefaultTier = tostring(p[1]), ArgSku = tostring(p[2]), ArgKind = tostring(p[3]), ArgIsHns = tobool(p[4]), ArgTenantId = tostring(p[5]);\nlet MakePortalResUrl = (tid: string, resPath: string, suffix: string) { strcat(iff(isnotempty(tid), strcat("https://portal.azure.com/#@", tid, "/resource"), "https://portal.azure.com/#resource"), resPath, suffix) };\nlet MakeContainerUrl = (tid: string, acctId: string, contName: string) { strcat(iff(isnotempty(tid), strcat("https://portal.azure.com/#@", tid, "/view"), "https://portal.azure.com/#view"), "/Microsoft_Azure_Storage/ContainerMenuBlade/~/overview/storageAccountId/", replace_string(acctId, "/", "%2F"), "/path/", contName) };\nlet PricingByRed = datatable(EffectiveRedundancy:string, HotCap:real, HotW:real, HotR:real, HotO:real, HotRet:real, ListPer10k:real, CoolCap:real, CoolW:real, CoolR:real, CoolO:real, CoolRet:real, CoolMinDays:real, ColdCap:real, ColdW:real, ColdR:real, ColdO:real, ColdRet:real, ColdMinDays:real, ArchCap:real, ArchW:real, ArchR:real, ArchO:real, ArchRet:real, ArchMinDays:real, ArchSupported:bool)\n[\n    "LRS", 0.0208,0.055, 0.0044,0.0044,0.0,0.055,  0.0152,0.10, 0.01,  0.0044,0.01,30.0, 0.0036,0.18, 0.10, 0.0044,0.03,90.0, 0.00099,0.11,5.50,0.0044,0.02,180.0,true,\n    "ZRS", 0.0260,0.0688,0.0055,0.0055,0.0,0.0688, 0.0190,0.125,0.0125,0.0055,0.01,30.0, 0.0045,0.225,0.125,0.0055,0.03,90.0, 0.0,    0.0, 0.0, 0.0,   0.0, 180.0,false,\n    "GRS", 0.0458,0.11,  0.0044,0.0044,0.0,0.11,   0.0254,0.20, 0.01,  0.0044,0.01,30.0, 0.0081,0.36, 0.10, 0.0044,0.03,90.0, 0.00299,0.21,5.50,0.0044,0.02,180.0,true\n]\n| extend HotCap = coalesce(OvHotCap, HotCap), CoolCap = coalesce(OvCoolCap, CoolCap), ColdCap = coalesce(OvColdCap, ColdCap), CoolRet = coalesce(OvCoolRet, CoolRet), ColdRet = coalesce(OvColdRet, ColdRet);\nlet EmptyLogs = datatable(TimeGenerated:datetime, _ResourceId:string, _SubscriptionId:string, AccountName:string, Category:string, OperationName:string, ObjectKey:string, Uri:string, StatusCode:string, StatusText:string, AccessTier:string, ContentLengthHeader:long, RequestBodySize:long, ResponseBodySize:long, _BilledSize:real)[];\nlet LiveEvents = union isfuzzy=true EmptyLogs, (\n    StorageBlobLogs\n    | where TimeGenerated between (WindowStart .. WindowEnd)\n    | project TimeGenerated, _ResourceId = tostring(split(tolower(tostring(_ResourceId)), "/blobservices/")[0]), _SubscriptionId = tolower(tostring(column_ifexists("_SubscriptionId", ""))), AccountName = tostring(AccountName), Category = tostring(Category), OperationName = tostring(OperationName), ObjectKey = tostring(ObjectKey), Uri = tostring(Uri), StatusCode = tostring(StatusCode), StatusText = tostring(StatusText), AccessTier = tostring(column_ifexists("AccessTier", "")), DestinationAccessTier = tostring(column_ifexists("DestinationAccessTier", "")), ContentLengthHeader = tolong(column_ifexists("ContentLengthHeader", long(0))), RequestBodySize = tolong(RequestBodySize), ResponseBodySize = tolong(ResponseBodySize), _BilledSize = todouble(column_ifexists("_BilledSize", real(1200.0)))\n);\nlet RawEvents = LiveEvents\n| extend SubscriptionId = iff(isnotempty(_SubscriptionId), _SubscriptionId, tostring(split(_ResourceId, "/")[2])), ResourceGroup = tostring(split(_ResourceId, "/")[4]), AccountName = iff(isnotempty(AccountName), AccountName, tostring(split(_ResourceId, "/")[8])), DestinationAccessTier = tostring(column_ifexists("DestinationAccessTier", ""))\n| where (FilterAllSubs or SubscriptionId in (SubFilter) or strcat("/subscriptions/", SubscriptionId) in (SubFilter)) and (FilterAllAccts or _ResourceId in (AcctFilter) or tolower(AccountName) in (AcctFilter));\nlet AccountSpan = RawEvents | summarize E = min(TimeGenerated), L = max(TimeGenerated) by _ResourceId | extend RawSpanDays = todouble(datetime_diff(\'second\', L, E)) / 86400.0 | extend ObservationDays = max_of(NormalizationFloorDays, RawSpanDays);\nlet ParsedAll = RawEvents\n| extend HasSasToken = (Uri has "sig="), CleanKey = trim(@\'["\\s]+\', ObjectKey), ParsedUri = parse_url(Uri)\n| extend ResTypeParam = tolower(tostring(ParsedUri.["Query Parameters"].restype)), FlushPositionBytes = tolong(ParsedUri.["Query Parameters"].position), RawNoSlash = trim_start("/", CleanKey)\n| extend RelPath = iff(isnotempty(RawNoSlash) and isnotempty(AccountName) and tolower(RawNoSlash) startswith strcat(tolower(AccountName), "/"), substring(RawNoSlash, strlen(AccountName) + 1), iff(tolower(RawNoSlash) == tolower(AccountName), "", iff(isnotempty(RawNoSlash), RawNoSlash, trim_start("/", tostring(ParsedUri.Path)))))\n| extend SlashIdx = indexof(RelPath, "/")\n| extend RawContainer = iff(SlashIdx < 0, RelPath, substring(RelPath, 0, SlashIdx)), RawBlob = iff(SlashIdx < 0, "", substring(RelPath, SlashIdx + 1))\n| extend IsAccountOp = isempty(RawContainer) or OperationName in ("ListContainers","ListFilesystems","GetAccountInformation","GetBlobServiceProperties","SetBlobServiceProperties","GetBlobServiceStats","GetUserDelegationKey")\n| extend ContainerName = iff(IsAccountOp, "", url_decode(RawContainer))\n| where FilterAllConts or IsAccountOp or ContainerName in (ContFilter)\n| extend IsContainerOp = IsAccountOp or isempty(RawBlob) or ResTypeParam in ("container", "filesystem") or OperationName in ("ListBlobs","CreateContainer","DeleteContainer","RestoreContainer","FindBlobsByTags","ListFilesystemDir","ListFilesystemFile","GetContainerProperties","GetContainerMetadata","GetContainerACL","SetContainerMetadata","SetContainerACL","GetContainerServiceMetadata","SetContainerServiceMetadata","CreateFilesystem","DeleteFilesystem","GetFilesystemProperties","SetFilesystemProperties")\n| extend BlobPath = iff(IsContainerOp, "", url_decode(RawBlob))\n| where isempty(BlobSearch) or IsContainerOp or BlobPath contains BlobSearch\n| extend BillingCategory = case(\n    OperationName in ("GetBlob","QueryBlobContents","ReadFile","GetFileProperties","GetPathStatus","GetPathAccessControl"), "Read",\n    OperationName in ("PutBlob","PutBlobFromURL","PutBlock","PutBlockFromURL","PutBlockList","AppendBlock","AppendBlockThroughCopy","SealBlob","PutPage","CopyBlob","CopyBlobFromURL","UndeleteBlob","CreateFilesystem","SetFilesystemProperties","CreatePathFile","CreatePathDir","AppendFile","FlushFile","SetFileProperties","SetPathAccessControl","SetPathAccessControlRecursive","RenamePathFile","RenamePathDir"), "Write",\n    OperationName in ("ListBlobs","ListContainers","CreateContainer","RestoreContainer","FindBlobsByTags","ListFilesystems","ListFilesystemDir","ListFilesystemFile"), "List",\n    OperationName in ("GetBlobProperties","GetBlobMetadata","GetBlobTags","GetBlockList","SetBlobProperties","SetBlobMetadata","SetBlobTags","SetBlobExpiry","SnapshotBlob","AcquireBlobLease","RenewBlobLease","ReleaseBlobLease","BreakBlobLease","ChangeBlobLease","LeaseFile","AbortCopyBlob","IncrementalCopyBlob","GetAccountInformation","GetBlobServiceProperties","SetBlobServiceProperties","GetBlobServiceStats","GetUserDelegationKey","BlobPreflightRequest","GetContainerProperties","GetContainerMetadata","GetContainerACL","SetContainerMetadata","SetContainerACL","GetFilesystemProperties","AcquireContainerLease","RenewContainerLease","ReleaseContainerLease","BreakContainerLease","ChangeContainerLease","GetContainerServiceMetadata","SetContainerServiceMetadata"), "Other",\n    OperationName == "SetBlobTier", "TierChange",\n    OperationName in ("DeleteBlob","DeleteContainer","DeleteFile","DeleteDirectory","DeleteFilesystem"), "Free",\n    "Unclassified")\n| extend CountsRetrievalBytes = OperationName in ("GetBlob","QueryBlobContents","ReadFile")\n| extend IsSuccess = StatusCode in ("200", "201", "202", "204", "206", "304") or StatusText in~ ("Success", "PartialContent")\n| extend IsBillableOp = BillingCategory != "Free" and (IsSuccess or (IncludeFailedOperations and StatusCode startswith "4" and not(StatusCode in ("401", "403"))));\nlet BlobScoped = ParsedAll\n| where isnotempty(BlobPath) and not(ContainerName in ("$logs", "$blobchangefeed"))\n| extend BlobId = strcat(_ResourceId, "|", ContainerName, "|", BlobPath), UploadBytes = iff(ContentLengthHeader > 0, ContentLengthHeader, coalesce(RequestBodySize, long(0))), ExplicitBlobTier = iff(IsSuccess and OperationName in ("SetBlobTier","PutBlob","PutBlockList","CopyBlob","CopyBlobFromURL","FlushFile") and isnotempty(AccessTier), AccessTier, DestinationAccessTier)\n| extend PutBlobTs = iff(StatusCode == "201" and OperationName == "PutBlob" and UploadBytes > 0, TimeGenerated, datetime(1970-01-01)), PutBlobVal = iff(StatusCode == "201" and OperationName == "PutBlob" and UploadBytes > 0, UploadBytes, long(null)), FullReadTs = iff(StatusCode == "200" and StatusText !~ "PartialContent" and OperationName in ("GetBlob", "ReadFile") and ResponseBodySize > 0, TimeGenerated, datetime(1970-01-01)), FullReadVal = iff(StatusCode == "200" and StatusText !~ "PartialContent" and OperationName in ("GetBlob", "ReadFile") and ResponseBodySize > 0, ResponseBodySize, long(null)), FlushPosTs = iff(StatusCode in ("200", "201") and OperationName == "FlushFile" and FlushPositionBytes > 0, TimeGenerated, datetime(1970-01-01)), FlushPosVal = iff(StatusCode in ("200", "201") and OperationName == "FlushFile" and FlushPositionBytes > 0, FlushPositionBytes, long(null)), LogTierTs = iff(IsSuccess and isnotempty(AccessTier), TimeGenerated, datetime(1970-01-01)), LogTierVal = iff(IsSuccess and isnotempty(AccessTier), AccessTier, ""), DestTierTs = iff(IsSuccess and isnotempty(ExplicitBlobTier), TimeGenerated, datetime(1970-01-01)), DestTierVal = iff(IsSuccess and isnotempty(ExplicitBlobTier), ExplicitBlobTier, "");\nlet BlobAgg = BlobScoped\n| summarize SuccessfulOpCount = countif(IsSuccess), LastObservedRead = maxif(TimeGenerated, IsSuccess and BillingCategory == "Read"), LastObservedWrite = maxif(TimeGenerated, IsSuccess and BillingCategory == "Write"), ReadOps = countif(IsBillableOp and BillingCategory == "Read"), WriteOps = countif(IsBillableOp and BillingCategory == "Write"), OtherOps = countif(IsBillableOp and BillingCategory in ("Other", "TierChange", "Unclassified")), UnclassifiedOps = countif(BillingCategory == "Unclassified"), ReadBytes = sumif(coalesce(ResponseBodySize, long(0)), IsSuccess and CountsRetrievalBytes), LastDeleteTime = maxif(TimeGenerated, IsSuccess and OperationName in ("DeleteBlob", "DeleteFile")), LastMutatingWriteTime = maxif(TimeGenerated, IsSuccess and OperationName in ("PutBlob","PutBlobFromURL","PutBlockList","AppendBlock","AppendBlockThroughCopy","PutPage","CopyBlob","CopyBlobFromURL","FlushFile","RenamePathFile")), LastTierEntryOrWriteTime = maxif(TimeGenerated, IsSuccess and OperationName in ("PutBlob","PutBlobFromURL","PutBlockList","CopyBlob","CopyBlobFromURL","FlushFile","SetBlobTier")), LastPutBlobTime = maxif(TimeGenerated, StatusCode == "201" and OperationName == "PutBlob" and UploadBytes > 0), arg_max(PutBlobTs, PutBlobVal), LastFullReadTime = maxif(TimeGenerated, StatusCode == "200" and StatusText !~ "PartialContent" and OperationName in ("GetBlob", "ReadFile") and ResponseBodySize > 0), arg_max(FullReadTs, FullReadVal), LastFlushPosTime = maxif(TimeGenerated, StatusCode in ("200", "201") and OperationName == "FlushFile" and FlushPositionBytes > 0), arg_max(FlushPosTs, FlushPosVal), LastBlockCommitTime = maxif(TimeGenerated, StatusCode in ("200", "201") and OperationName in ("PutBlockList", "FlushFile")), BlockCommitCount = countif(StatusCode in ("200", "201") and OperationName in ("PutBlockList", "FlushFile")), HasPutBlockFromUrl = countif(IsSuccess and OperationName == "PutBlockFromURL") > 0, HasAppendOrPage = countif(IsSuccess and OperationName in ("AppendBlock","AppendBlockThroughCopy","SealBlob","PutPage")) > 0, LastSetBlobTierTime = maxif(TimeGenerated, IsSuccess and OperationName == "SetBlobTier"), arg_max(LogTierTs, LogTierVal), arg_max(DestTierTs, DestTierVal) by BlobId, _ResourceId, SubscriptionId, ResourceGroup, AccountName, ContainerName, BlobPath;\nlet BlockSums = BlobScoped | where StatusCode in ("200", "201", "202") and OperationName in ("PutBlock", "AppendFile") | join kind=inner (BlobAgg | where isnotnull(LastBlockCommitTime) | project BlobId, LastBlockCommitTime) on BlobId | where TimeGenerated <= LastBlockCommitTime | summarize BlockSessionBytes = sum(UploadBytes) by BlobId;\nlet ScoredBlobs = BlobAgg\n| where SuccessfulOpCount > 0\n| join kind=leftouter BlockSums on BlobId | join kind=leftouter AccountSpan on _ResourceId | join kind=leftouter AccountMeta on _ResourceId\n| where not(isnotnull(LastDeleteTime) and (isnull(LastMutatingWriteTime) or LastDeleteTime > LastMutatingWriteTime))\n| extend EffectiveRedundancy = case(ArgSku has "ZRS", "ZRS", ArgSku has "GRS", "GRS", ArgSku has "LRS", "LRS", DefaultRedundancy), IsUnsupportedConfig = (ArgSku startswith "Premium" or LogTierVal =~ "Premium" or ArgKind =~ "Storage" or HasAppendOrPage)\n| extend ValidPutBlob = isnotnull(LastPutBlobTime) and (isnull(LastMutatingWriteTime) or LastPutBlobTime >= LastMutatingWriteTime), ValidFullRead = isnotnull(LastFullReadTime) and (isnull(LastMutatingWriteTime) or LastFullReadTime >= LastMutatingWriteTime), ValidFlushPos = isnotnull(LastFlushPosTime) and (isnull(LastMutatingWriteTime) or LastFlushPosTime >= LastMutatingWriteTime), ValidBlockSession = isnotnull(LastBlockCommitTime) and coalesce(BlockSessionBytes, long(0)) > 0 and BlockCommitCount == 1 and not(HasPutBlockFromUrl) and (isnull(LastMutatingWriteTime) or LastBlockCommitTime >= LastMutatingWriteTime)\n| extend SizeBytes = case(ValidFullRead and ValidPutBlob and LastFullReadTime >= LastPutBlobTime, todouble(FullReadVal), ValidPutBlob, todouble(PutBlobVal), ValidFullRead, todouble(FullReadVal), ValidFlushPos, todouble(FlushPosVal), ValidBlockSession, todouble(BlockSessionBytes), IncludeAssumedEstimates, round(AssumedBlobSizeGB * exp2(30), 0), real(null))\n| extend SizeEstimationMethod = case(ValidFullRead and ValidPutBlob and LastFullReadTime >= LastPutBlobTime, "FullGetBlob200", ValidPutBlob, "FullPutBlob201", ValidFullRead, "FullGetBlob200", ValidFlushPos, "ADLSFlushPosition", ValidBlockSession, "BlockUploadSessionSum", IncludeAssumedEstimates, "UserAssumedSize", "Unknown")\n| extend SizeConf = case(SizeEstimationMethod in ("FullGetBlob200","FullPutBlob201","ADLSFlushPosition"), "High", SizeEstimationMethod == "BlockUploadSessionSum", "Medium", SizeEstimationMethod == "UserAssumedSize", "Low", "Insufficient Data")\n| extend HasUnresolvedSetBlobTier = isnotnull(LastSetBlobTierTime) and isempty(DestTierVal) and (isnull(LastMutatingWriteTime) or LastSetBlobTierTime > LastMutatingWriteTime)\n| extend ObservedTier = case(IsUnsupportedConfig, "Premium", DestTierVal in~ ("Hot","Cool","Cold","Archive"), strcat(toupper(substring(DestTierVal,0,1)), tolower(substring(DestTierVal,1))), HasUnresolvedSetBlobTier, "Unknown", LogTierVal in~ ("Hot","Cool","Cold","Archive"), strcat(toupper(substring(LogTierVal,0,1)), tolower(substring(LogTierVal,1))), ArgDefaultTier in~ ("Hot","Cool","Cold"), strcat(toupper(substring(ArgDefaultTier,0,1)), tolower(substring(ArgDefaultTier,1))), "Unknown")\n| extend TierConf = case(isnotempty(DestTierVal) or (not(HasUnresolvedSetBlobTier) and isnotempty(ArgDefaultTier) and LogTierVal =~ ArgDefaultTier), "High", not(HasUnresolvedSetBlobTier) and ObservedTier in ("Hot","Cool","Cold"), "Medium", "Insufficient Data")\n| where IncludeUnknownTier or ObservedTier != "Unknown"\n| join kind=leftouter PricingByRed on EffectiveRedundancy\n| extend SizeGB = SizeBytes / exp2(30), Factor = 30.4375 / coalesce(ObservationDays, RequestedDays)\n| extend pR = todouble(ReadOps)*Factor, pW = todouble(WriteOps)*Factor, pO = todouble(OtherOps)*Factor, pRetGB = (todouble(ReadBytes)/exp2(30))*Factor\n| extend HotCost = iff(isnull(SizeGB), real(null), (SizeGB*HotCap)+((pR/10000.0)*HotR)+((pW/10000.0)*HotW)+((pO/10000.0)*HotO)+(pRetGB*HotRet)), CoolCost = iff(isnull(SizeGB), real(null), (SizeGB*CoolCap)+((pR/10000.0)*CoolR)+((pW/10000.0)*CoolW)+((pO/10000.0)*CoolO)+(pRetGB*CoolRet)), ColdCost = iff(isnull(SizeGB), real(null), (SizeGB*ColdCap)+((pR/10000.0)*ColdR)+((pW/10000.0)*ColdW)+((pO/10000.0)*ColdO)+(pRetGB*ColdRet)), ArchElig = IncludeArchive and coalesce(ArchSupported, false) and not(IsUnsupportedConfig)\n| extend ArchCost = iff(not(ArchElig) or isnull(SizeGB), real(null), (SizeGB*ArchCap)+((pR/10000.0)*ArchR)+((pW/10000.0)*ArchW)+((pO/10000.0)*ArchO)+(pRetGB*ArchRet))\n| extend CurrentCost = case(ObservedTier=="Hot", HotCost, ObservedTier=="Cool", CoolCost, ObservedTier=="Cold", ColdCost, ObservedTier=="Archive", ArchCost, real(null)), SrcRank = case(ObservedTier=="Hot", 1, ObservedTier=="Cool", 2, ObservedTier=="Cold", 3, ObservedTier=="Archive", 4, 0)\n| extend SrcMinRet = case(ObservedTier=="Cool" and ArgKind !~ "BlobStorage", CoolMinDays, ObservedTier=="Cold" and ArgKind !~ "BlobStorage", ColdMinDays, ObservedTier=="Archive", ArchMinDays, 0.0), SrcCap = case(ObservedTier=="Cool", CoolCap, ObservedTier=="Cold", ColdCap, ObservedTier=="Archive", ArchCap, 0.0), SrcRead10k = case(ObservedTier=="Hot", HotR, ObservedTier=="Cool", CoolR, ObservedTier=="Cold", ColdR, ObservedTier=="Archive", ArchR, 0.0), SrcRetrGB = case(ObservedTier=="Cool", CoolRet, ObservedTier=="Cold", ColdRet, ObservedTier=="Archive", ArchRet, 0.0)\n| extend DaysInTier = iff(isnotnull(LastTierEntryOrWriteTime), todouble(datetime_diff(\'second\', WindowEnd, LastTierEntryOrWriteTime))/86400.0, real(null))\n| extend EarlyDelDays = case(SrcMinRet <= 0.0, 0.0, isnotnull(DaysInTier), max_of(0.0, SrcMinRet - DaysInTier), 0.0), HasUnprovenEarlyDel = SrcMinRet > 0.0 and isnull(DaysInTier) and coalesce(RawSpanDays, 0.0) < SrcMinRet\n| extend EarlyPenalty = iff(isnull(SizeGB), 0.0, (EarlyDelDays / 30.4375) * SrcCap * SizeGB)\n| extend tHot = iff(ObservedTier=="Hot" or SrcRank==0 or isnull(SizeGB), 0.0, (SrcRead10k/10000.0)+(SizeGB*SrcRetrGB)+EarlyPenalty), tCool = iff(ObservedTier=="Cool" or SrcRank==0 or isnull(SizeGB), 0.0, iff(2 > SrcRank, (CoolW/10000.0)+EarlyPenalty, (SrcRead10k/10000.0)+(SizeGB*SrcRetrGB)+EarlyPenalty)), tCold = iff(ObservedTier=="Cold" or SrcRank==0 or isnull(SizeGB), 0.0, iff(3 > SrcRank, (ColdW/10000.0)+EarlyPenalty, (SrcRead10k/10000.0)+(SizeGB*SrcRetrGB)+EarlyPenalty)), tArch = iff(not(ArchElig) or ObservedTier=="Archive" or SrcRank==0 or isnull(SizeGB), 0.0, (ArchW/10000.0)+EarlyPenalty)\n| extend nHot = iff(ObservedTier=="Hot" or isnull(CurrentCost), real(-1e9), ((CurrentCost-HotCost)*ProjectionMonths)-tHot), nCool = iff(ObservedTier=="Cool" or isnull(CurrentCost), real(-1e9), ((CurrentCost-CoolCost)*ProjectionMonths)-tCool), nCold = iff(ObservedTier=="Cold" or isnull(CurrentCost), real(-1e9), ((CurrentCost-ColdCost)*ProjectionMonths)-tCold), nArch = iff(not(ArchElig) or ObservedTier=="Archive" or isnull(CurrentCost), real(-1e9), ((CurrentCost-ArchCost)*ProjectionMonths)-tArch)\n| extend BestNet = max_of(nHot, nCool, nCold, nArch)\n| extend BestTier = case(BestNet <= 0.0, ObservedTier, BestNet == nHot, "Hot", BestNet == nCool, "Cool", BestNet == nCold, "Cold", BestNet == nArch, "Archive", ObservedTier), LowestScenarioTier = case(isnull(SizeGB), "Unknown", HotCost <= CoolCost and HotCost <= ColdCost, "Hot", CoolCost <= HotCost and CoolCost <= ColdCost, "Cool", "Cold")\n| extend RecommendationConfidence = case(IsUnsupportedConfig, "Low", isnull(SizeGB), "Insufficient Data", ObservedTier == "Unknown" or SizeEstimationMethod == "UserAssumedSize", "Low", SizeConf == "High" and TierConf == "High" and coalesce(RawSpanDays, 0.0) >= 14.0 and not(HasUnprovenEarlyDel) and UnclassifiedOps == 0, "High", SizeConf in ("High","Medium") and TierConf in ("High","Medium"), "Medium", "Low")\n| extend CandCost = case(BestTier=="Hot", HotCost, BestTier=="Cool", CoolCost, BestTier=="Cold", ColdCost, BestTier=="Archive", ArchCost, CurrentCost), CandTrans = case(BestTier=="Hot", tHot, BestTier=="Cool", tCool, BestTier=="Cold", tCold, BestTier=="Archive", tArch, 0.0)\n| extend mSav = iff(isnull(CurrentCost), 0.0, CurrentCost - CandCost), mPct = iff(isnull(CurrentCost) or CurrentCost <= 0.0, 0.0, ((CurrentCost - CandCost) / CurrentCost) * 100.0)\n| extend Eligible = not(IsUnsupportedConfig) and isnotnull(SizeGB) and ObservedTier in ("Hot","Cool","Cold","Archive") and SizeEstimationMethod != "UserAssumedSize" and BestTier != ObservedTier and mSav >= MinimumMonthlySavings and mPct >= MinimumSavingsPercent and BestNet > 0.0 and ConfidenceRank(RecommendationConfidence) >= MinConfRank\n| extend RecommendedTier = case(IsUnsupportedConfig, ObservedTier, isnull(SizeGB), "Insufficient Data", ObservedTier == "Unknown" or SizeEstimationMethod == "UserAssumedSize", strcat(LowestScenarioTier, " (Scenario)"), Eligible, BestTier, ObservedTier)\n| extend DstRank = case(RecommendedTier=="Hot", 1, RecommendedTier=="Cool", 2, RecommendedTier=="Cold", 3, RecommendedTier=="Archive", 4, SrcRank)\n| extend RecommendationCategory = case(IsUnsupportedConfig, "Unsupported", isnull(SizeGB), "Insufficient Data", ObservedTier == "Unknown" or SizeEstimationMethod == "UserAssumedSize", "Scenario Only", Eligible and DstRank > SrcRank, "Down-Tiering", Eligible and DstRank < SrcRank, "Up-Tiering", "Retain Current Tier")\n| extend RecommendedEstimatedCost = iff(Eligible, CandCost, CurrentCost), RecurringMonthlySavings = iff(Eligible, mSav, 0.0), OneTimeTransitionCost = iff(Eligible, CandTrans, 0.0), ProjectedNetSavings = iff(Eligible, BestNet, 0.0)\n| extend SavingsPercentage = iff(Eligible and CurrentCost > 0.0, (RecurringMonthlySavings / CurrentCost) * 100.0, 0.0), PaybackMonths = iff(Eligible and RecurringMonthlySavings > 0.0, round(OneTimeTransitionCost / RecurringMonthlySavings, 2), real(null))\n| extend RemediationCli = iff(Eligible, strcat("az storage blob set-tier --account-name ", AccountName, " --container-name \\"", ContainerName, "\\" --name \\"", BlobPath, "\\" --tier ", RecommendedTier, " --auth-mode login"), "No tier change recommended")\n| extend RecommendationReason = case(IsUnsupportedConfig, "Unsupported configuration: Premium block blob, GPv1, or Append/Page blob does not support online SetBlobTier.", isnull(SizeGB), "Insufficient data because complete blob size could not be established from observed transactions.", ObservedTier == "Unknown", strcat("Scenario only: current tier unconfirmed; ", LowestScenarioTier, " has lowest hypothetical operating cost."), SizeEstimationMethod == "UserAssumedSize", strcat("Scenario only using assumed size; ", LowestScenarioTier, " is lowest cost."), RecommendationCategory == "Down-Tiering", strcat("Move from ", ObservedTier, " to ", RecommendedTier, " because observed retrieval activity (", tostring(round(pRetGB, 3)), " GiB/mo) is low and capacity savings exceed additional transaction and retrieval costs."), RecommendationCategory == "Up-Tiering", strcat("Move from ", ObservedTier, " to ", RecommendedTier, " because historical retrieval volume (", tostring(round(pRetGB, 2)), " GiB/mo) produces higher operating costs in ", ObservedTier, " than in ", RecommendedTier, "."), BestTier != ObservedTier and BestNet <= 0.0 and mSav > 0.0, strcat("Retain ", ObservedTier, " because one-time transition/early-deletion charges ($", tostring(round(CandTrans, 2)), ") exceed ", tostring(ProjectionMonths), "-month gross savings."), strcat("Retain ", ObservedTier, " because alternative tiers do not provide sufficient projected net savings."))\n| where (CurrentTierParam == "All" or ObservedTier == CurrentTierParam) and (RecTierParam == "All" or RecommendedTier startswith RecTierParam);\nlet TotalRows = toscalar(ScoredBlobs | count);\nprint MatchingBlobs = TotalRows, RowLimit = MaximumResults, CompletenessStatus = iff(TotalRows > MaximumResults, strcat("TRUNCATED: Showing top ", tostring(MaximumResults), " of ", tostring(TotalRows), " blobs sorted by ProjectedNetSavings."), strcat("COMPLETE: Showing all ", tostring(TotalRows), " matching blobs."))'
        size: 4
        title: 'Result Set Completeness Status'
        timeContextFromParameter: 'ObservationPeriod'
        queryType: 0
        resourceType: 'microsoft.operationalinsights/workspaces'
        crossComponentResources: [
          '{Workspace}'
        ]
        visualization: 'table'
        showExportToExcel: true
        gridSettings: {
          labelSettings: [
            {
              columnId: 'StorageAccountResourceId'
              label: 'Storage Account'
            }
            {
              columnId: 'Container'
              label: 'Container'
            }
            {
              columnId: 'BlobPath'
              label: 'Blob Path'
            }
            {
              columnId: 'AccountSku'
              label: 'Account SKU'
            }
            {
              columnId: 'DefaultTier'
              label: 'Default Tier'
            }
            {
              columnId: 'UsedCapacityBytes'
              label: 'Used Capacity (Avg)'
            }
            {
              columnId: 'TotalTransactions'
              label: 'Total Transactions'
            }
            {
              columnId: 'CurrentTier'
              label: 'Current Tier'
            }
            {
              columnId: 'ObservedCurrentTier'
              label: 'Current Tier'
            }
            {
              columnId: 'RecommendedTier'
              label: 'Recommended Tier'
            }
            {
              columnId: 'RecommendationCategory'
              label: 'Action Category'
            }
            {
              columnId: 'Blobs'
              label: 'Active Blobs'
            }
            {
              columnId: 'ObservedBlobs'
              label: 'Active Blobs'
            }
            {
              columnId: 'ObservedCapacityGiB'
              label: 'Capacity (GiB)'
            }
            {
              columnId: 'EstimatedCapacityGiB'
              label: 'Capacity (GiB)'
            }
            {
              columnId: 'EstimatedSizeGiB'
              label: 'Size (GiB)'
            }
            {
              columnId: 'SizeEstimationMethod'
              label: 'Size Method'
            }
            {
              columnId: 'MonthlyReadGiB'
              label: 'Monthly Read (GiB)'
            }
            {
              columnId: 'MonthlyRetrievedGiB'
              label: 'Monthly Read (GiB)'
            }
            {
              columnId: 'MonthlyReadOps'
              label: 'Monthly Read Ops'
            }
            {
              columnId: 'MonthlyWriteOps'
              label: 'Monthly Write Ops'
            }
            {
              columnId: 'ReadOps'
              label: 'Read Ops'
            }
            {
              columnId: 'WriteOps'
              label: 'Write Ops'
            }
            {
              columnId: 'ListOps'
              label: 'List Ops'
            }
            {
              columnId: 'CurrentMonthlyCost'
              label: 'Current ($/mo)'
            }
            {
              columnId: 'CurrentEstimatedCost'
              label: 'Current ($/mo)'
            }
            {
              columnId: 'OptimizedMonthlyCost'
              label: 'Optimized ($/mo)'
            }
            {
              columnId: 'RecommendedMonthlyCost'
              label: 'Recommended ($/mo)'
            }
            {
              columnId: 'RecommendedEstimatedCost'
              label: 'Recommended ($/mo)'
            }
            {
              columnId: 'MonthlySavings'
              label: 'Savings ($/mo)'
            }
            {
              columnId: 'RecurringMonthlySavings'
              label: 'Savings ($/mo)'
            }
            {
              columnId: 'MonthlyDelta'
              label: 'Monthly Savings ($/mo)'
            }
            {
              columnId: 'SavingsPercentage'
              label: 'Savings (%)'
            }
            {
              columnId: 'TransitionCost'
              label: 'Transition ($)'
            }
            {
              columnId: 'OneTimeTransitionCost'
              label: 'Transition ($)'
            }
            {
              columnId: 'CurrentMonthlyRetrievalCharges'
              label: 'Retrieval Bleed ($/mo)'
            }
            {
              columnId: 'ProjectedNetSavings'
              label: 'Net Savings ($)'
            }
            {
              columnId: 'ProjectedAnnualNetSavings'
              label: 'Net Savings ($)'
            }
            {
              columnId: 'PaybackMonths'
              label: 'Payback (Mo)'
            }
            {
              columnId: 'Confidence'
              label: 'Confidence'
            }
            {
              columnId: 'RecommendationConfidence'
              label: 'Confidence'
            }
            {
              columnId: 'CoverageConfidence'
              label: 'Coverage Confidence'
            }
            {
              columnId: 'RecommendedTierMix'
              label: 'Recommended Tier Mix'
            }
            {
              columnId: 'EstimatedHotCost'
              label: 'Hot ($/mo)'
            }
            {
              columnId: 'EstimatedCoolCost'
              label: 'Cool ($/mo)'
            }
            {
              columnId: 'EstimatedColdCost'
              label: 'Cold ($/mo)'
            }
            {
              columnId: 'LastObservedRead'
              label: 'Last Read (UTC)'
            }
            {
              columnId: 'LastObservedWrite'
              label: 'Last Write (UTC)'
            }
            {
              columnId: 'DaysSinceLastRead'
              label: 'Days Since Read'
            }
            {
              columnId: 'DownTier'
              label: 'Down-Tier Blobs'
            }
            {
              columnId: 'UpTier'
              label: 'Up-Tier Blobs'
            }
            {
              columnId: 'HighConf'
              label: 'High Confidence'
            }
            {
              columnId: 'ExcludedOrUnknown'
              label: 'Excluded / Unknown'
            }
            {
              columnId: 'ResourceGroup'
              label: 'Resource Group'
            }
            {
              columnId: 'Subscription'
              label: 'Subscription'
            }
            {
              columnId: 'RecommendationReason'
              label: 'Recommendation Rationale'
            }
            {
              columnId: 'RemediationCli'
              label: 'CLI Remediation Preview (Read-Only)'
            }
            {
              columnId: 'LifecyclePolicySnippet'
              label: 'Lifecycle Rule JSON (Read-Only Preview)'
            }
            {
              columnId: 'Component'
              label: 'Cost Component'
            }
            {
              columnId: 'MatchingBlobs'
              label: 'Matching Blobs'
            }
            {
              columnId: 'RowLimit'
              label: 'Row Limit'
            }
            {
              columnId: 'CompletenessStatus'
              label: 'Completeness Status'
            }
            {
              columnId: 'InactivityBucket'
              label: 'Read Inactivity Bucket'
            }
            {
              columnId: 'Comparison'
              label: 'Tier Comparison'
            }
            {
              columnId: 'BreakEvenRetrievalGiB'
              label: 'Break-Even Retrieval (GiB/mo)'
            }
            {
              columnId: 'SimulatedRetrievalGiB'
              label: 'Simulated Retrieval (GiB/mo)'
            }
            {
              columnId: 'WarmerMonthlyCost'
              label: 'Warmer Tier ($/mo)'
            }
            {
              columnId: 'ColderMonthlyCost'
              label: 'Colder Tier ($/mo)'
            }
            {
              columnId: 'EconomicalWinner'
              label: 'Recommended Tier'
            }
            {
              columnId: 'Tier'
              label: 'Access Tier'
            }
            {
              columnId: 'Supported'
              label: 'Availability'
            }
            {
              columnId: 'CapacityPerGiBMonth'
              label: 'Capacity ($/GiB-mo)'
            }
            {
              columnId: 'RetrievalPerGiB'
              label: 'Retrieval ($/GiB)'
            }
            {
              columnId: 'ReadPer10k'
              label: 'Read ($/10k)'
            }
            {
              columnId: 'WritePer10k'
              label: 'Write ($/10k)'
            }
            {
              columnId: 'ListPer10k'
              label: 'List ($/10k)'
            }
            {
              columnId: 'OtherPer10k'
              label: 'Other ($/10k)'
            }
            {
              columnId: 'MinRetentionDays'
              label: 'Min Retention (Days)'
            }
            {
              columnId: 'Region'
              label: 'Region'
            }
            {
              columnId: 'Redundancy'
              label: 'Redundancy'
            }
            {
              columnId: 'Currency'
              label: 'Currency'
            }
            {
              columnId: 'Unit'
              label: 'Billing Unit'
            }
            {
              columnId: 'EffectiveDate'
              label: 'Effective Date'
            }
            {
              columnId: 'PricingSource'
              label: 'Pricing Source'
            }
            {
              columnId: 'CoveragePct'
              label: 'Coverage (%)'
            }
            {
              columnId: 'ObservedSpanDays'
              label: 'Observed Span (Days)'
            }
            {
              columnId: 'RequestedDays'
              label: 'Window (Days)'
            }
            {
              columnId: 'UnknownSizeBlobs'
              label: 'Unknown Size'
            }
            {
              columnId: 'UnknownTierBlobs'
              label: 'Unknown Tier'
            }
            {
              columnId: 'UnclassifiedTransactions'
              label: 'Unclassified Ops'
            }
            {
              columnId: 'UnsupportedBlobs'
              label: 'Unsupported Blobs'
            }
            {
              columnId: 'SasTokensScrubbed'
              label: 'SAS URIs Scrubbed'
            }
            {
              columnId: 'EarliestLogUtc'
              label: 'Earliest Log (UTC)'
            }
            {
              columnId: 'LatestLogUtc'
              label: 'Latest Log (UTC)'
            }
            {
              columnId: 'OperationName'
              label: 'Operation Name'
            }
            {
              columnId: 'Category'
              label: 'Log Category'
            }
            {
              columnId: 'BillingCategory'
              label: 'Billing Category'
            }
            {
              columnId: 'Transactions'
              label: 'Total Ops'
            }
            {
              columnId: 'Successful'
              label: 'Successful Ops'
            }
            {
              columnId: 'Billable'
              label: 'Billable Ops'
            }
            {
              columnId: 'RetrievedGiB'
              label: 'Retrieved (GiB)'
            }
            {
              columnId: 'ColumnName'
              label: 'Column Name'
            }
            {
              columnId: 'ColumnType'
              label: 'Column Type'
            }
            {
              columnId: 'DataType'
              label: 'Data Type'
            }
          ]
          formatters: [
            {
              columnMatch: '^(RecurringMonthlySavings|MonthlySavings|ProjectedNetSavings|ProjectedAnnualNetSavings|MonthlyDelta)$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'colors'
                thresholdsGrid: [
                  {
                    operator: '>'
                    thresholdValue: '0'
                    representation: 'green'
                  }
                  {
                    operator: '<'
                    thresholdValue: '0'
                    representation: 'redBright'
                  }
                  {
                    operator: 'Default'
                    representation: 'gray'
                  }
                ]
              }
              numberFormat: {
                unit: 0
                options: {
                  style: 'currency'
                  currency: 'USD'
                  minimumFractionDigits: 2
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^(CurrentMonthlyRetrievalCharges|OneTimeTransitionCost|TransitionCost)$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'colors'
                thresholdsGrid: [
                  {
                    operator: '>'
                    thresholdValue: '5'
                    representation: 'redBright'
                  }
                  {
                    operator: '>'
                    thresholdValue: '0.01'
                    representation: 'orange'
                  }
                  {
                    operator: 'Default'
                    representation: 'blue'
                  }
                ]
              }
              numberFormat: {
                unit: 0
                options: {
                  style: 'currency'
                  currency: 'USD'
                  minimumFractionDigits: 2
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^(CurrentMonthlyCost|OptimizedMonthlyCost|RecommendedMonthlyCost|CurrentEstimatedCost|RecommendedEstimatedCost|EstimatedHotCost|EstimatedCoolCost|EstimatedColdCost|WarmerMonthlyCost|ColderMonthlyCost)$'
              formatter: 0
              numberFormat: {
                unit: 0
                options: {
                  style: 'currency'
                  currency: 'USD'
                  minimumFractionDigits: 2
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^(CapacityPerGiBMonth|RetrievalPerGiB|ReadPer10k|WritePer10k|ListPer10k|OtherPer10k)$'
              formatter: 0
              numberFormat: {
                unit: 0
                options: {
                  style: 'currency'
                  currency: 'USD'
                  minimumFractionDigits: 4
                  maximumFractionDigits: 5
                }
              }
            }
            {
              columnMatch: '^(ObservedCapacityGiB|EstimatedCapacityGiB|EstimatedSizeGiB|MonthlyReadGiB|MonthlyRetrievedGiB|BreakEvenRetrievalGiB|SimulatedRetrievalGiB|RetrievedGiB)$'
              formatter: 0
              numberFormat: {
                unit: 0
                options: {
                  style: 'decimal'
                  useGrouping: true
                  minimumFractionDigits: 2
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^(SavingsPercentage|CoveragePct)$'
              formatter: 0
              numberFormat: {
                unit: 1
                options: {
                  style: 'decimal'
                  minimumFractionDigits: 1
                  maximumFractionDigits: 1
                }
              }
            }
            {
              columnMatch: '^(PaybackMonths|DaysSinceLastRead|ObservedSpanDays|RequestedDays)$'
              formatter: 0
              numberFormat: {
                unit: 0
                options: {
                  style: 'decimal'
                  useGrouping: true
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^(Blobs|ObservedBlobs|DownTier|UpTier|HighConf|ExcludedOrUnknown|ReadOps|WriteOps|ListOps|MonthlyReadOps|MonthlyWriteOps|MatchingBlobs|RowLimit|MinRetentionDays|TotalTransactions|UnknownSizeBlobs|UnknownTierBlobs|UnclassifiedTransactions|UnsupportedBlobs|SasTokensScrubbed|Transactions|Successful|Billable)$'
              formatter: 0
              numberFormat: {
                unit: 0
                options: {
                  style: 'decimal'
                  useGrouping: true
                  maximumFractionDigits: 0
                }
              }
            }
            {
              columnMatch: '^(CurrentTier|ObservedCurrentTier|RecommendedTier|Tier|EconomicalWinner|DefaultTier)$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'colors'
                thresholdsGrid: [
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Hot'
                    representation: 'orange'
                  }
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Cool'
                    representation: 'lightBlue'
                  }
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Cold'
                    representation: 'blue'
                  }
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Archive'
                    representation: 'purple'
                  }
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Premium'
                    representation: 'magenta'
                  }
                  {
                    operator: 'Default'
                    representation: 'gray'
                  }
                ]
              }
            }
            {
              columnMatch: '^(RecommendationConfidence|Confidence|CoverageConfidence)$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'icons'
                thresholdsGrid: [
                  {
                    operator: '=='
                    thresholdValue: 'High'
                    representation: 'success'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Medium'
                    representation: 'warning'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Low'
                    representation: 'orange'
                  }
                  {
                    operator: 'Default'
                    representation: 'unknown'
                  }
                ]
              }
            }
            {
              columnMatch: '^RecommendationCategory$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'colors'
                thresholdsGrid: [
                  {
                    operator: '=='
                    thresholdValue: 'Down-Tiering'
                    representation: 'green'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Up-Tiering'
                    representation: 'green'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Retain Current Tier'
                    representation: 'blue'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Scenario Only'
                    representation: 'orange'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Unsupported'
                    representation: 'redBright'
                  }
                  {
                    operator: 'Default'
                    representation: 'gray'
                  }
                ]
              }
            }
            {
              columnMatch: '^Supported$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'icons'
                thresholdsGrid: [
                  {
                    operator: '=='
                    thresholdValue: 'Supported'
                    representation: 'success'
                  }
                  {
                    operator: 'Default'
                    representation: 'disabled'
                  }
                ]
              }
            }
            {
              columnMatch: '^CompletenessStatus$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'icons'
                thresholdsGrid: [
                  {
                    operator: 'startsWith'
                    thresholdValue: 'COMPLETE'
                    representation: 'success'
                  }
                  {
                    operator: 'Default'
                    representation: 'warning'
                  }
                ]
              }
            }
            {
              columnMatch: '^(LastObservedRead|LastObservedWrite|EarliestLogUtc|LatestLogUtc)$'
              formatter: 6
              dateFormat: {
                showUtcTime: true
                formatName: 'shortDateTimePattern'
              }
            }
            {
              columnMatch: '^StorageAccountResourceId$'
              formatter: 13
              formatOptions: {
                linkColumn: 'AccountPortalUrl'
                linkTarget: 'Url'
                showIcon: true
              }
            }
            {
              columnMatch: '^(AccountPortalUrl|ContainerPortalUrl|RgPortalUrl|SubPortalUrl)$'
              formatter: 5
            }
          ]
        }
      }
      name: 'sec8-truncation-banner'
      conditionalVisibility: {
        parameterName: 'ActiveTab'
        comparison: 'isEqualTo'
        value: 'BlobRecommendations'
      }
    }
    {
      'type': 3
      content: {
        version: 'KqlItem/1.0'
        query: 'let WindowStart = {ObservationPeriod:start};\nlet WindowEnd = {ObservationPeriod:end};\nlet RequestedDays = max_of(0.0417, todouble(datetime_diff(\'second\', WindowEnd, WindowStart)) / 86400.0);\nlet NormalizationFloorDays = coalesce(todouble(\'{NormalizationFloorDays:escape}\'), 1.0);\nlet RawSub = \'{Subscription:escape}\';\nlet SubFilter = split(RawSub, \',\');\nlet FilterAllSubs = isempty(RawSub) or RawSub == \'*\' or RawSub == \'value::all\' or set_has_element(SubFilter, \'*\') or set_has_element(SubFilter, \'value::all\');\nlet RawAcct = tolower(\'{StorageAccount:escape}\');\nlet AcctFilter = split(RawAcct, \',\');\nlet FilterAllAccts = isempty(RawAcct) or RawAcct == \'*\' or RawAcct == \'value::all\' or set_has_element(AcctFilter, \'*\') or set_has_element(AcctFilter, \'value::all\');\nlet RawCont = \'{Container:escape}\';\nlet ContFilter = split(RawCont, \',\');\nlet FilterAllConts = isempty(RawCont) or RawCont == \'*\' or RawCont == \'value::all\' or set_has_element(ContFilter, \'*\') or set_has_element(ContFilter, \'value::all\');\nlet RawBlobSearch = trim(@\'["\\s]+\', \'{BlobFilter:escape}\');\nlet BlobSearch = iff(RawBlobSearch == \'<unset>\', \'\', RawBlobSearch);\nlet CurrentTierParam = iff(isempty(\'{CurrentTier:escape}\'), \'All\', \'{CurrentTier:escape}\');\nlet RecTierParam = iff(isempty(\'{RecommendedTier:escape}\'), \'All\', \'{RecommendedTier:escape}\');\nlet DefaultRedundancy = iff(isempty(\'{Redundancy:escape}\'), \'LRS\', \'{Redundancy:escape}\');\nlet ProjectionMonths = max_of(1.0, coalesce(todouble(\'{ProjectionMonths:escape}\'), 12.0));\nlet MinimumMonthlySavings = max_of(0.0, coalesce(todouble(\'{MinimumMonthlySavings:escape}\'), 1.0));\nlet MinimumSavingsPercent = max_of(0.0, coalesce(todouble(\'{MinimumSavingsPercent:escape}\'), 10.0));\nlet MinimumConfidence = iff(isempty(\'{MinimumConfidence:escape}\'), \'Medium\', \'{MinimumConfidence:escape}\');\nlet MaximumResults = max_of(1, coalesce(toint(\'{MaximumResults:escape}\'), 1000));\nlet IncludeArchive = (\'{IncludeArchive:escape}\' == \'true\');\nlet IncludeUnknownTier = (\'{IncludeUnknownTier:escape}\' != \'false\');\nlet IncludeFailedOperations = (\'{IncludeFailedOperations:escape}\' != \'false\');\nlet IncludeAssumedEstimates = (\'{IncludeAssumedEstimates:escape}\' == \'true\');\nlet AssumedBlobSizeGB = max_of(0.001, coalesce(todouble(\'{AssumedBlobSizeGB:escape}\'), 1.0));\nlet CapParts = split(\'{CustomCapRates:escape}\', \',\');\nlet RetParts = split(\'{CustomRetrRates:escape}\', \',\');\nlet OvHotCap  = todouble(tostring(CapParts[0]));\nlet OvCoolCap = todouble(tostring(CapParts[1]));\nlet OvColdCap = todouble(tostring(CapParts[2]));\nlet OvCoolRet = todouble(tostring(RetParts[0]));\nlet OvColdRet = todouble(tostring(RetParts[1]));\nlet ConfidenceRank = (c: string) { case(c == "High", 3, c == "Medium", 2, c == "Low", 1, 0) };\nlet MinConfRank = ConfidenceRank(MinimumConfidence);\nlet AccountMeta = print s = \'{AccountMetadataCompact:escape}\'\n    | mv-expand Entry = split(s, \';\') to typeof(string)\n    | where isnotempty(Entry) and Entry contains \'~\'\n    | extend p = split(Entry, \'~\')\n    | project _ResourceId = tolower(tostring(p[0])), ArgDefaultTier = tostring(p[1]), ArgSku = tostring(p[2]), ArgKind = tostring(p[3]), ArgIsHns = tobool(p[4]), ArgTenantId = tostring(p[5]);\nlet MakePortalResUrl = (tid: string, resPath: string, suffix: string) { strcat(iff(isnotempty(tid), strcat("https://portal.azure.com/#@", tid, "/resource"), "https://portal.azure.com/#resource"), resPath, suffix) };\nlet MakeContainerUrl = (tid: string, acctId: string, contName: string) { strcat(iff(isnotempty(tid), strcat("https://portal.azure.com/#@", tid, "/view"), "https://portal.azure.com/#view"), "/Microsoft_Azure_Storage/ContainerMenuBlade/~/overview/storageAccountId/", replace_string(acctId, "/", "%2F"), "/path/", contName) };\nlet PricingByRed = datatable(EffectiveRedundancy:string, HotCap:real, HotW:real, HotR:real, HotO:real, HotRet:real, ListPer10k:real, CoolCap:real, CoolW:real, CoolR:real, CoolO:real, CoolRet:real, CoolMinDays:real, ColdCap:real, ColdW:real, ColdR:real, ColdO:real, ColdRet:real, ColdMinDays:real, ArchCap:real, ArchW:real, ArchR:real, ArchO:real, ArchRet:real, ArchMinDays:real, ArchSupported:bool)\n[\n    "LRS", 0.0208,0.055, 0.0044,0.0044,0.0,0.055,  0.0152,0.10, 0.01,  0.0044,0.01,30.0, 0.0036,0.18, 0.10, 0.0044,0.03,90.0, 0.00099,0.11,5.50,0.0044,0.02,180.0,true,\n    "ZRS", 0.0260,0.0688,0.0055,0.0055,0.0,0.0688, 0.0190,0.125,0.0125,0.0055,0.01,30.0, 0.0045,0.225,0.125,0.0055,0.03,90.0, 0.0,    0.0, 0.0, 0.0,   0.0, 180.0,false,\n    "GRS", 0.0458,0.11,  0.0044,0.0044,0.0,0.11,   0.0254,0.20, 0.01,  0.0044,0.01,30.0, 0.0081,0.36, 0.10, 0.0044,0.03,90.0, 0.00299,0.21,5.50,0.0044,0.02,180.0,true\n]\n| extend HotCap = coalesce(OvHotCap, HotCap), CoolCap = coalesce(OvCoolCap, CoolCap), ColdCap = coalesce(OvColdCap, ColdCap), CoolRet = coalesce(OvCoolRet, CoolRet), ColdRet = coalesce(OvColdRet, ColdRet);\nlet EmptyLogs = datatable(TimeGenerated:datetime, _ResourceId:string, _SubscriptionId:string, AccountName:string, Category:string, OperationName:string, ObjectKey:string, Uri:string, StatusCode:string, StatusText:string, AccessTier:string, ContentLengthHeader:long, RequestBodySize:long, ResponseBodySize:long, _BilledSize:real)[];\nlet LiveEvents = union isfuzzy=true EmptyLogs, (\n    StorageBlobLogs\n    | where TimeGenerated between (WindowStart .. WindowEnd)\n    | project TimeGenerated, _ResourceId = tostring(split(tolower(tostring(_ResourceId)), "/blobservices/")[0]), _SubscriptionId = tolower(tostring(column_ifexists("_SubscriptionId", ""))), AccountName = tostring(AccountName), Category = tostring(Category), OperationName = tostring(OperationName), ObjectKey = tostring(ObjectKey), Uri = tostring(Uri), StatusCode = tostring(StatusCode), StatusText = tostring(StatusText), AccessTier = tostring(column_ifexists("AccessTier", "")), DestinationAccessTier = tostring(column_ifexists("DestinationAccessTier", "")), ContentLengthHeader = tolong(column_ifexists("ContentLengthHeader", long(0))), RequestBodySize = tolong(RequestBodySize), ResponseBodySize = tolong(ResponseBodySize), _BilledSize = todouble(column_ifexists("_BilledSize", real(1200.0)))\n);\nlet RawEvents = LiveEvents\n| extend SubscriptionId = iff(isnotempty(_SubscriptionId), _SubscriptionId, tostring(split(_ResourceId, "/")[2])), ResourceGroup = tostring(split(_ResourceId, "/")[4]), AccountName = iff(isnotempty(AccountName), AccountName, tostring(split(_ResourceId, "/")[8])), DestinationAccessTier = tostring(column_ifexists("DestinationAccessTier", ""))\n| where (FilterAllSubs or SubscriptionId in (SubFilter) or strcat("/subscriptions/", SubscriptionId) in (SubFilter)) and (FilterAllAccts or _ResourceId in (AcctFilter) or tolower(AccountName) in (AcctFilter));\nlet AccountSpan = RawEvents | summarize E = min(TimeGenerated), L = max(TimeGenerated) by _ResourceId | extend RawSpanDays = todouble(datetime_diff(\'second\', L, E)) / 86400.0 | extend ObservationDays = max_of(NormalizationFloorDays, RawSpanDays);\nlet ParsedAll = RawEvents\n| extend HasSasToken = (Uri has "sig="), CleanKey = trim(@\'["\\s]+\', ObjectKey), ParsedUri = parse_url(Uri)\n| extend ResTypeParam = tolower(tostring(ParsedUri.["Query Parameters"].restype)), FlushPositionBytes = tolong(ParsedUri.["Query Parameters"].position), RawNoSlash = trim_start("/", CleanKey)\n| extend RelPath = iff(isnotempty(RawNoSlash) and isnotempty(AccountName) and tolower(RawNoSlash) startswith strcat(tolower(AccountName), "/"), substring(RawNoSlash, strlen(AccountName) + 1), iff(tolower(RawNoSlash) == tolower(AccountName), "", iff(isnotempty(RawNoSlash), RawNoSlash, trim_start("/", tostring(ParsedUri.Path)))))\n| extend SlashIdx = indexof(RelPath, "/")\n| extend RawContainer = iff(SlashIdx < 0, RelPath, substring(RelPath, 0, SlashIdx)), RawBlob = iff(SlashIdx < 0, "", substring(RelPath, SlashIdx + 1))\n| extend IsAccountOp = isempty(RawContainer) or OperationName in ("ListContainers","ListFilesystems","GetAccountInformation","GetBlobServiceProperties","SetBlobServiceProperties","GetBlobServiceStats","GetUserDelegationKey")\n| extend ContainerName = iff(IsAccountOp, "", url_decode(RawContainer))\n| where FilterAllConts or IsAccountOp or ContainerName in (ContFilter)\n| extend IsContainerOp = IsAccountOp or isempty(RawBlob) or ResTypeParam in ("container", "filesystem") or OperationName in ("ListBlobs","CreateContainer","DeleteContainer","RestoreContainer","FindBlobsByTags","ListFilesystemDir","ListFilesystemFile","GetContainerProperties","GetContainerMetadata","GetContainerACL","SetContainerMetadata","SetContainerACL","GetContainerServiceMetadata","SetContainerServiceMetadata","CreateFilesystem","DeleteFilesystem","GetFilesystemProperties","SetFilesystemProperties")\n| extend BlobPath = iff(IsContainerOp, "", url_decode(RawBlob))\n| where isempty(BlobSearch) or IsContainerOp or BlobPath contains BlobSearch\n| extend BillingCategory = case(\n    OperationName in ("GetBlob","QueryBlobContents","ReadFile","GetFileProperties","GetPathStatus","GetPathAccessControl"), "Read",\n    OperationName in ("PutBlob","PutBlobFromURL","PutBlock","PutBlockFromURL","PutBlockList","AppendBlock","AppendBlockThroughCopy","SealBlob","PutPage","CopyBlob","CopyBlobFromURL","UndeleteBlob","CreateFilesystem","SetFilesystemProperties","CreatePathFile","CreatePathDir","AppendFile","FlushFile","SetFileProperties","SetPathAccessControl","SetPathAccessControlRecursive","RenamePathFile","RenamePathDir"), "Write",\n    OperationName in ("ListBlobs","ListContainers","CreateContainer","RestoreContainer","FindBlobsByTags","ListFilesystems","ListFilesystemDir","ListFilesystemFile"), "List",\n    OperationName in ("GetBlobProperties","GetBlobMetadata","GetBlobTags","GetBlockList","SetBlobProperties","SetBlobMetadata","SetBlobTags","SetBlobExpiry","SnapshotBlob","AcquireBlobLease","RenewBlobLease","ReleaseBlobLease","BreakBlobLease","ChangeBlobLease","LeaseFile","AbortCopyBlob","IncrementalCopyBlob","GetAccountInformation","GetBlobServiceProperties","SetBlobServiceProperties","GetBlobServiceStats","GetUserDelegationKey","BlobPreflightRequest","GetContainerProperties","GetContainerMetadata","GetContainerACL","SetContainerMetadata","SetContainerACL","GetFilesystemProperties","AcquireContainerLease","RenewContainerLease","ReleaseContainerLease","BreakContainerLease","ChangeContainerLease","GetContainerServiceMetadata","SetContainerServiceMetadata"), "Other",\n    OperationName == "SetBlobTier", "TierChange",\n    OperationName in ("DeleteBlob","DeleteContainer","DeleteFile","DeleteDirectory","DeleteFilesystem"), "Free",\n    "Unclassified")\n| extend CountsRetrievalBytes = OperationName in ("GetBlob","QueryBlobContents","ReadFile")\n| extend IsSuccess = StatusCode in ("200", "201", "202", "204", "206", "304") or StatusText in~ ("Success", "PartialContent")\n| extend IsBillableOp = BillingCategory != "Free" and (IsSuccess or (IncludeFailedOperations and StatusCode startswith "4" and not(StatusCode in ("401", "403"))));\nlet BlobScoped = ParsedAll\n| where isnotempty(BlobPath) and not(ContainerName in ("$logs", "$blobchangefeed"))\n| extend BlobId = strcat(_ResourceId, "|", ContainerName, "|", BlobPath), UploadBytes = iff(ContentLengthHeader > 0, ContentLengthHeader, coalesce(RequestBodySize, long(0))), ExplicitBlobTier = iff(IsSuccess and OperationName in ("SetBlobTier","PutBlob","PutBlockList","CopyBlob","CopyBlobFromURL","FlushFile") and isnotempty(AccessTier), AccessTier, DestinationAccessTier)\n| extend PutBlobTs = iff(StatusCode == "201" and OperationName == "PutBlob" and UploadBytes > 0, TimeGenerated, datetime(1970-01-01)), PutBlobVal = iff(StatusCode == "201" and OperationName == "PutBlob" and UploadBytes > 0, UploadBytes, long(null)), FullReadTs = iff(StatusCode == "200" and StatusText !~ "PartialContent" and OperationName in ("GetBlob", "ReadFile") and ResponseBodySize > 0, TimeGenerated, datetime(1970-01-01)), FullReadVal = iff(StatusCode == "200" and StatusText !~ "PartialContent" and OperationName in ("GetBlob", "ReadFile") and ResponseBodySize > 0, ResponseBodySize, long(null)), FlushPosTs = iff(StatusCode in ("200", "201") and OperationName == "FlushFile" and FlushPositionBytes > 0, TimeGenerated, datetime(1970-01-01)), FlushPosVal = iff(StatusCode in ("200", "201") and OperationName == "FlushFile" and FlushPositionBytes > 0, FlushPositionBytes, long(null)), LogTierTs = iff(IsSuccess and isnotempty(AccessTier), TimeGenerated, datetime(1970-01-01)), LogTierVal = iff(IsSuccess and isnotempty(AccessTier), AccessTier, ""), DestTierTs = iff(IsSuccess and isnotempty(ExplicitBlobTier), TimeGenerated, datetime(1970-01-01)), DestTierVal = iff(IsSuccess and isnotempty(ExplicitBlobTier), ExplicitBlobTier, "");\nlet BlobAgg = BlobScoped\n| summarize SuccessfulOpCount = countif(IsSuccess), LastObservedRead = maxif(TimeGenerated, IsSuccess and BillingCategory == "Read"), LastObservedWrite = maxif(TimeGenerated, IsSuccess and BillingCategory == "Write"), ReadOps = countif(IsBillableOp and BillingCategory == "Read"), WriteOps = countif(IsBillableOp and BillingCategory == "Write"), OtherOps = countif(IsBillableOp and BillingCategory in ("Other", "TierChange", "Unclassified")), UnclassifiedOps = countif(BillingCategory == "Unclassified"), ReadBytes = sumif(coalesce(ResponseBodySize, long(0)), IsSuccess and CountsRetrievalBytes), LastDeleteTime = maxif(TimeGenerated, IsSuccess and OperationName in ("DeleteBlob", "DeleteFile")), LastMutatingWriteTime = maxif(TimeGenerated, IsSuccess and OperationName in ("PutBlob","PutBlobFromURL","PutBlockList","AppendBlock","AppendBlockThroughCopy","PutPage","CopyBlob","CopyBlobFromURL","FlushFile","RenamePathFile")), LastTierEntryOrWriteTime = maxif(TimeGenerated, IsSuccess and OperationName in ("PutBlob","PutBlobFromURL","PutBlockList","CopyBlob","CopyBlobFromURL","FlushFile","SetBlobTier")), LastPutBlobTime = maxif(TimeGenerated, StatusCode == "201" and OperationName == "PutBlob" and UploadBytes > 0), arg_max(PutBlobTs, PutBlobVal), LastFullReadTime = maxif(TimeGenerated, StatusCode == "200" and StatusText !~ "PartialContent" and OperationName in ("GetBlob", "ReadFile") and ResponseBodySize > 0), arg_max(FullReadTs, FullReadVal), LastFlushPosTime = maxif(TimeGenerated, StatusCode in ("200", "201") and OperationName == "FlushFile" and FlushPositionBytes > 0), arg_max(FlushPosTs, FlushPosVal), LastBlockCommitTime = maxif(TimeGenerated, StatusCode in ("200", "201") and OperationName in ("PutBlockList", "FlushFile")), BlockCommitCount = countif(StatusCode in ("200", "201") and OperationName in ("PutBlockList", "FlushFile")), HasPutBlockFromUrl = countif(IsSuccess and OperationName == "PutBlockFromURL") > 0, HasAppendOrPage = countif(IsSuccess and OperationName in ("AppendBlock","AppendBlockThroughCopy","SealBlob","PutPage")) > 0, LastSetBlobTierTime = maxif(TimeGenerated, IsSuccess and OperationName == "SetBlobTier"), arg_max(LogTierTs, LogTierVal), arg_max(DestTierTs, DestTierVal) by BlobId, _ResourceId, SubscriptionId, ResourceGroup, AccountName, ContainerName, BlobPath;\nlet BlockSums = BlobScoped | where StatusCode in ("200", "201", "202") and OperationName in ("PutBlock", "AppendFile") | join kind=inner (BlobAgg | where isnotnull(LastBlockCommitTime) | project BlobId, LastBlockCommitTime) on BlobId | where TimeGenerated <= LastBlockCommitTime | summarize BlockSessionBytes = sum(UploadBytes) by BlobId;\nlet ScoredBlobs = BlobAgg\n| where SuccessfulOpCount > 0\n| join kind=leftouter BlockSums on BlobId | join kind=leftouter AccountSpan on _ResourceId | join kind=leftouter AccountMeta on _ResourceId\n| where not(isnotnull(LastDeleteTime) and (isnull(LastMutatingWriteTime) or LastDeleteTime > LastMutatingWriteTime))\n| extend EffectiveRedundancy = case(ArgSku has "ZRS", "ZRS", ArgSku has "GRS", "GRS", ArgSku has "LRS", "LRS", DefaultRedundancy), IsUnsupportedConfig = (ArgSku startswith "Premium" or LogTierVal =~ "Premium" or ArgKind =~ "Storage" or HasAppendOrPage)\n| extend ValidPutBlob = isnotnull(LastPutBlobTime) and (isnull(LastMutatingWriteTime) or LastPutBlobTime >= LastMutatingWriteTime), ValidFullRead = isnotnull(LastFullReadTime) and (isnull(LastMutatingWriteTime) or LastFullReadTime >= LastMutatingWriteTime), ValidFlushPos = isnotnull(LastFlushPosTime) and (isnull(LastMutatingWriteTime) or LastFlushPosTime >= LastMutatingWriteTime), ValidBlockSession = isnotnull(LastBlockCommitTime) and coalesce(BlockSessionBytes, long(0)) > 0 and BlockCommitCount == 1 and not(HasPutBlockFromUrl) and (isnull(LastMutatingWriteTime) or LastBlockCommitTime >= LastMutatingWriteTime)\n| extend SizeBytes = case(ValidFullRead and ValidPutBlob and LastFullReadTime >= LastPutBlobTime, todouble(FullReadVal), ValidPutBlob, todouble(PutBlobVal), ValidFullRead, todouble(FullReadVal), ValidFlushPos, todouble(FlushPosVal), ValidBlockSession, todouble(BlockSessionBytes), IncludeAssumedEstimates, round(AssumedBlobSizeGB * exp2(30), 0), real(null))\n| extend SizeEstimationMethod = case(ValidFullRead and ValidPutBlob and LastFullReadTime >= LastPutBlobTime, "FullGetBlob200", ValidPutBlob, "FullPutBlob201", ValidFullRead, "FullGetBlob200", ValidFlushPos, "ADLSFlushPosition", ValidBlockSession, "BlockUploadSessionSum", IncludeAssumedEstimates, "UserAssumedSize", "Unknown")\n| extend SizeConf = case(SizeEstimationMethod in ("FullGetBlob200","FullPutBlob201","ADLSFlushPosition"), "High", SizeEstimationMethod == "BlockUploadSessionSum", "Medium", SizeEstimationMethod == "UserAssumedSize", "Low", "Insufficient Data")\n| extend HasUnresolvedSetBlobTier = isnotnull(LastSetBlobTierTime) and isempty(DestTierVal) and (isnull(LastMutatingWriteTime) or LastSetBlobTierTime > LastMutatingWriteTime)\n| extend ObservedTier = case(IsUnsupportedConfig, "Premium", DestTierVal in~ ("Hot","Cool","Cold","Archive"), strcat(toupper(substring(DestTierVal,0,1)), tolower(substring(DestTierVal,1))), HasUnresolvedSetBlobTier, "Unknown", LogTierVal in~ ("Hot","Cool","Cold","Archive"), strcat(toupper(substring(LogTierVal,0,1)), tolower(substring(LogTierVal,1))), ArgDefaultTier in~ ("Hot","Cool","Cold"), strcat(toupper(substring(ArgDefaultTier,0,1)), tolower(substring(ArgDefaultTier,1))), "Unknown")\n| extend TierConf = case(isnotempty(DestTierVal) or (not(HasUnresolvedSetBlobTier) and isnotempty(ArgDefaultTier) and LogTierVal =~ ArgDefaultTier), "High", not(HasUnresolvedSetBlobTier) and ObservedTier in ("Hot","Cool","Cold"), "Medium", "Insufficient Data")\n| where IncludeUnknownTier or ObservedTier != "Unknown"\n| join kind=leftouter PricingByRed on EffectiveRedundancy\n| extend SizeGB = SizeBytes / exp2(30), Factor = 30.4375 / coalesce(ObservationDays, RequestedDays)\n| extend pR = todouble(ReadOps)*Factor, pW = todouble(WriteOps)*Factor, pO = todouble(OtherOps)*Factor, pRetGB = (todouble(ReadBytes)/exp2(30))*Factor\n| extend HotCost = iff(isnull(SizeGB), real(null), (SizeGB*HotCap)+((pR/10000.0)*HotR)+((pW/10000.0)*HotW)+((pO/10000.0)*HotO)+(pRetGB*HotRet)), CoolCost = iff(isnull(SizeGB), real(null), (SizeGB*CoolCap)+((pR/10000.0)*CoolR)+((pW/10000.0)*CoolW)+((pO/10000.0)*CoolO)+(pRetGB*CoolRet)), ColdCost = iff(isnull(SizeGB), real(null), (SizeGB*ColdCap)+((pR/10000.0)*ColdR)+((pW/10000.0)*ColdW)+((pO/10000.0)*ColdO)+(pRetGB*ColdRet)), ArchElig = IncludeArchive and coalesce(ArchSupported, false) and not(IsUnsupportedConfig)\n| extend ArchCost = iff(not(ArchElig) or isnull(SizeGB), real(null), (SizeGB*ArchCap)+((pR/10000.0)*ArchR)+((pW/10000.0)*ArchW)+((pO/10000.0)*ArchO)+(pRetGB*ArchRet))\n| extend CurrentCost = case(ObservedTier=="Hot", HotCost, ObservedTier=="Cool", CoolCost, ObservedTier=="Cold", ColdCost, ObservedTier=="Archive", ArchCost, real(null)), SrcRank = case(ObservedTier=="Hot", 1, ObservedTier=="Cool", 2, ObservedTier=="Cold", 3, ObservedTier=="Archive", 4, 0)\n| extend SrcMinRet = case(ObservedTier=="Cool" and ArgKind !~ "BlobStorage", CoolMinDays, ObservedTier=="Cold" and ArgKind !~ "BlobStorage", ColdMinDays, ObservedTier=="Archive", ArchMinDays, 0.0), SrcCap = case(ObservedTier=="Cool", CoolCap, ObservedTier=="Cold", ColdCap, ObservedTier=="Archive", ArchCap, 0.0), SrcRead10k = case(ObservedTier=="Hot", HotR, ObservedTier=="Cool", CoolR, ObservedTier=="Cold", ColdR, ObservedTier=="Archive", ArchR, 0.0), SrcRetrGB = case(ObservedTier=="Cool", CoolRet, ObservedTier=="Cold", ColdRet, ObservedTier=="Archive", ArchRet, 0.0)\n| extend DaysInTier = iff(isnotnull(LastTierEntryOrWriteTime), todouble(datetime_diff(\'second\', WindowEnd, LastTierEntryOrWriteTime))/86400.0, real(null))\n| extend EarlyDelDays = case(SrcMinRet <= 0.0, 0.0, isnotnull(DaysInTier), max_of(0.0, SrcMinRet - DaysInTier), 0.0), HasUnprovenEarlyDel = SrcMinRet > 0.0 and isnull(DaysInTier) and coalesce(RawSpanDays, 0.0) < SrcMinRet\n| extend EarlyPenalty = iff(isnull(SizeGB), 0.0, (EarlyDelDays / 30.4375) * SrcCap * SizeGB)\n| extend tHot = iff(ObservedTier=="Hot" or SrcRank==0 or isnull(SizeGB), 0.0, (SrcRead10k/10000.0)+(SizeGB*SrcRetrGB)+EarlyPenalty), tCool = iff(ObservedTier=="Cool" or SrcRank==0 or isnull(SizeGB), 0.0, iff(2 > SrcRank, (CoolW/10000.0)+EarlyPenalty, (SrcRead10k/10000.0)+(SizeGB*SrcRetrGB)+EarlyPenalty)), tCold = iff(ObservedTier=="Cold" or SrcRank==0 or isnull(SizeGB), 0.0, iff(3 > SrcRank, (ColdW/10000.0)+EarlyPenalty, (SrcRead10k/10000.0)+(SizeGB*SrcRetrGB)+EarlyPenalty)), tArch = iff(not(ArchElig) or ObservedTier=="Archive" or SrcRank==0 or isnull(SizeGB), 0.0, (ArchW/10000.0)+EarlyPenalty)\n| extend nHot = iff(ObservedTier=="Hot" or isnull(CurrentCost), real(-1e9), ((CurrentCost-HotCost)*ProjectionMonths)-tHot), nCool = iff(ObservedTier=="Cool" or isnull(CurrentCost), real(-1e9), ((CurrentCost-CoolCost)*ProjectionMonths)-tCool), nCold = iff(ObservedTier=="Cold" or isnull(CurrentCost), real(-1e9), ((CurrentCost-ColdCost)*ProjectionMonths)-tCold), nArch = iff(not(ArchElig) or ObservedTier=="Archive" or isnull(CurrentCost), real(-1e9), ((CurrentCost-ArchCost)*ProjectionMonths)-tArch)\n| extend BestNet = max_of(nHot, nCool, nCold, nArch)\n| extend BestTier = case(BestNet <= 0.0, ObservedTier, BestNet == nHot, "Hot", BestNet == nCool, "Cool", BestNet == nCold, "Cold", BestNet == nArch, "Archive", ObservedTier), LowestScenarioTier = case(isnull(SizeGB), "Unknown", HotCost <= CoolCost and HotCost <= ColdCost, "Hot", CoolCost <= HotCost and CoolCost <= ColdCost, "Cool", "Cold")\n| extend RecommendationConfidence = case(IsUnsupportedConfig, "Low", isnull(SizeGB), "Insufficient Data", ObservedTier == "Unknown" or SizeEstimationMethod == "UserAssumedSize", "Low", SizeConf == "High" and TierConf == "High" and coalesce(RawSpanDays, 0.0) >= 14.0 and not(HasUnprovenEarlyDel) and UnclassifiedOps == 0, "High", SizeConf in ("High","Medium") and TierConf in ("High","Medium"), "Medium", "Low")\n| extend CandCost = case(BestTier=="Hot", HotCost, BestTier=="Cool", CoolCost, BestTier=="Cold", ColdCost, BestTier=="Archive", ArchCost, CurrentCost), CandTrans = case(BestTier=="Hot", tHot, BestTier=="Cool", tCool, BestTier=="Cold", tCold, BestTier=="Archive", tArch, 0.0)\n| extend mSav = iff(isnull(CurrentCost), 0.0, CurrentCost - CandCost), mPct = iff(isnull(CurrentCost) or CurrentCost <= 0.0, 0.0, ((CurrentCost - CandCost) / CurrentCost) * 100.0)\n| extend Eligible = not(IsUnsupportedConfig) and isnotnull(SizeGB) and ObservedTier in ("Hot","Cool","Cold","Archive") and SizeEstimationMethod != "UserAssumedSize" and BestTier != ObservedTier and mSav >= MinimumMonthlySavings and mPct >= MinimumSavingsPercent and BestNet > 0.0 and ConfidenceRank(RecommendationConfidence) >= MinConfRank\n| extend RecommendedTier = case(IsUnsupportedConfig, ObservedTier, isnull(SizeGB), "Insufficient Data", ObservedTier == "Unknown" or SizeEstimationMethod == "UserAssumedSize", strcat(LowestScenarioTier, " (Scenario)"), Eligible, BestTier, ObservedTier)\n| extend DstRank = case(RecommendedTier=="Hot", 1, RecommendedTier=="Cool", 2, RecommendedTier=="Cold", 3, RecommendedTier=="Archive", 4, SrcRank)\n| extend RecommendationCategory = case(IsUnsupportedConfig, "Unsupported", isnull(SizeGB), "Insufficient Data", ObservedTier == "Unknown" or SizeEstimationMethod == "UserAssumedSize", "Scenario Only", Eligible and DstRank > SrcRank, "Down-Tiering", Eligible and DstRank < SrcRank, "Up-Tiering", "Retain Current Tier")\n| extend RecommendedEstimatedCost = iff(Eligible, CandCost, CurrentCost), RecurringMonthlySavings = iff(Eligible, mSav, 0.0), OneTimeTransitionCost = iff(Eligible, CandTrans, 0.0), ProjectedNetSavings = iff(Eligible, BestNet, 0.0)\n| extend SavingsPercentage = iff(Eligible and CurrentCost > 0.0, (RecurringMonthlySavings / CurrentCost) * 100.0, 0.0), PaybackMonths = iff(Eligible and RecurringMonthlySavings > 0.0, round(OneTimeTransitionCost / RecurringMonthlySavings, 2), real(null))\n| extend RemediationCli = iff(Eligible, strcat("az storage blob set-tier --account-name ", AccountName, " --container-name \\"", ContainerName, "\\" --name \\"", BlobPath, "\\" --tier ", RecommendedTier, " --auth-mode login"), "No tier change recommended")\n| extend RecommendationReason = case(IsUnsupportedConfig, "Unsupported configuration: Premium block blob, GPv1, or Append/Page blob does not support online SetBlobTier.", isnull(SizeGB), "Insufficient data because complete blob size could not be established from observed transactions.", ObservedTier == "Unknown", strcat("Scenario only: current tier unconfirmed; ", LowestScenarioTier, " has lowest hypothetical operating cost."), SizeEstimationMethod == "UserAssumedSize", strcat("Scenario only using assumed size; ", LowestScenarioTier, " is lowest cost."), RecommendationCategory == "Down-Tiering", strcat("Move from ", ObservedTier, " to ", RecommendedTier, " because observed retrieval activity (", tostring(round(pRetGB, 3)), " GiB/mo) is low and capacity savings exceed additional transaction and retrieval costs."), RecommendationCategory == "Up-Tiering", strcat("Move from ", ObservedTier, " to ", RecommendedTier, " because historical retrieval volume (", tostring(round(pRetGB, 2)), " GiB/mo) produces higher operating costs in ", ObservedTier, " than in ", RecommendedTier, "."), BestTier != ObservedTier and BestNet <= 0.0 and mSav > 0.0, strcat("Retain ", ObservedTier, " because one-time transition/early-deletion charges ($", tostring(round(CandTrans, 2)), ") exceed ", tostring(ProjectionMonths), "-month gross savings."), strcat("Retain ", ObservedTier, " because alternative tiers do not provide sufficient projected net savings."))\n| where (CurrentTierParam == "All" or ObservedTier == CurrentTierParam) and (RecTierParam == "All" or RecommendedTier startswith RecTierParam);\nScoredBlobs\n| sort by ProjectedNetSavings desc, RecurringMonthlySavings desc\n| take MaximumResults\n| project\n    StorageAccountResourceId = _ResourceId,\n    AccountPortalUrl = MakePortalResUrl(ArgTenantId, _ResourceId, "/overview"),\n    Container = ContainerName,\n    ContainerPortalUrl = MakeContainerUrl(ArgTenantId, _ResourceId, ContainerName),\n    BlobPath,\n    EstimatedSizeGiB = round(SizeGB, 4),\n    SizeEstimationMethod = case(SizeEstimationMethod == "FullGetBlob200", "Full GetBlob (200)", SizeEstimationMethod == "FullPutBlob201", "Full PutBlob (201)", SizeEstimationMethod == "ADLSFlushPosition", "ADLS Flush Position", SizeEstimationMethod == "BlockUploadSessionSum", "Block Upload Session", SizeEstimationMethod == "UserAssumedSize", "Assumed Size", SizeEstimationMethod),\n    ObservedCurrentTier = ObservedTier,\n    RecommendedTier,\n    RecommendationCategory,\n    CurrentEstimatedCost = round(CurrentCost, 4),\n    RecommendedEstimatedCost = round(RecommendedEstimatedCost, 4),\n    RecurringMonthlySavings = round(RecurringMonthlySavings, 4),\n    OneTimeTransitionCost = round(OneTimeTransitionCost, 4),\n    ProjectedNetSavings = round(ProjectedNetSavings, 4),\n    SavingsPercentage = round(SavingsPercentage, 2),\n    PaybackMonths,\n    RecommendationConfidence,\n    MonthlyReadOps = round(pR, 1),\n    MonthlyWriteOps = round(pW, 1),\n    MonthlyRetrievedGiB = round(pRetGB, 4),\n    EstimatedHotCost = round(HotCost, 4),\n    EstimatedCoolCost = round(CoolCost, 4),\n    EstimatedColdCost = round(ColdCost, 4),\n    LastObservedRead,\n    LastObservedWrite,\n    DaysSinceLastRead = iff(isnull(LastObservedRead), real(null), round(todouble(datetime_diff(\'second\', WindowEnd, LastObservedRead)) / 86400.0, 2)),\n    RecommendationReason,\n    RemediationCli,\n    ResourceGroup,\n    RgPortalUrl = MakePortalResUrl(ArgTenantId, strcat("/subscriptions/", SubscriptionId, "/resourcegroups/", ResourceGroup), "/overview"),\n    Subscription = SubscriptionId,\n    SubPortalUrl = MakePortalResUrl(ArgTenantId, strcat("/subscriptions/", SubscriptionId), "/overview")'
        size: 0
        title: 'Individual Observed Blob Recommendations'
        timeContextFromParameter: 'ObservationPeriod'
        queryType: 0
        resourceType: 'microsoft.operationalinsights/workspaces'
        crossComponentResources: [
          '{Workspace}'
        ]
        visualization: 'table'
        showExportToExcel: true
        gridSettings: {
          formatters: [
            {
              columnMatch: '^(RecurringMonthlySavings|MonthlySavings|ProjectedNetSavings|ProjectedAnnualNetSavings|MonthlyDelta)$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'colors'
                thresholdsGrid: [
                  {
                    operator: '>'
                    thresholdValue: '0'
                    representation: 'green'
                  }
                  {
                    operator: '<'
                    thresholdValue: '0'
                    representation: 'redBright'
                  }
                  {
                    operator: 'Default'
                    representation: 'gray'
                  }
                ]
              }
              numberFormat: {
                unit: 0
                options: {
                  style: 'currency'
                  currency: 'USD'
                  minimumFractionDigits: 2
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^(CurrentMonthlyRetrievalCharges|OneTimeTransitionCost|TransitionCost)$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'colors'
                thresholdsGrid: [
                  {
                    operator: '>'
                    thresholdValue: '5'
                    representation: 'redBright'
                  }
                  {
                    operator: '>'
                    thresholdValue: '0.01'
                    representation: 'orange'
                  }
                  {
                    operator: 'Default'
                    representation: 'blue'
                  }
                ]
              }
              numberFormat: {
                unit: 0
                options: {
                  style: 'currency'
                  currency: 'USD'
                  minimumFractionDigits: 2
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^(CurrentMonthlyCost|OptimizedMonthlyCost|RecommendedMonthlyCost|CurrentEstimatedCost|RecommendedEstimatedCost|EstimatedHotCost|EstimatedCoolCost|EstimatedColdCost|WarmerMonthlyCost|ColderMonthlyCost)$'
              formatter: 0
              numberFormat: {
                unit: 0
                options: {
                  style: 'currency'
                  currency: 'USD'
                  minimumFractionDigits: 2
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^(CapacityPerGiBMonth|RetrievalPerGiB|ReadPer10k|WritePer10k|ListPer10k|OtherPer10k)$'
              formatter: 0
              numberFormat: {
                unit: 0
                options: {
                  style: 'currency'
                  currency: 'USD'
                  minimumFractionDigits: 4
                  maximumFractionDigits: 5
                }
              }
            }
            {
              columnMatch: '^(ObservedCapacityGiB|EstimatedCapacityGiB|EstimatedSizeGiB|MonthlyReadGiB|MonthlyRetrievedGiB|BreakEvenRetrievalGiB|SimulatedRetrievalGiB|RetrievedGiB)$'
              formatter: 0
              numberFormat: {
                unit: 0
                options: {
                  style: 'decimal'
                  useGrouping: true
                  minimumFractionDigits: 2
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^(SavingsPercentage|CoveragePct)$'
              formatter: 0
              numberFormat: {
                unit: 1
                options: {
                  style: 'decimal'
                  minimumFractionDigits: 1
                  maximumFractionDigits: 1
                }
              }
            }
            {
              columnMatch: '^(PaybackMonths|DaysSinceLastRead|ObservedSpanDays|RequestedDays)$'
              formatter: 0
              numberFormat: {
                unit: 0
                options: {
                  style: 'decimal'
                  useGrouping: true
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^(Blobs|ObservedBlobs|DownTier|UpTier|HighConf|ExcludedOrUnknown|ReadOps|WriteOps|ListOps|MonthlyReadOps|MonthlyWriteOps|MatchingBlobs|RowLimit|MinRetentionDays|TotalTransactions|UnknownSizeBlobs|UnknownTierBlobs|UnclassifiedTransactions|UnsupportedBlobs|SasTokensScrubbed|Transactions|Successful|Billable)$'
              formatter: 0
              numberFormat: {
                unit: 0
                options: {
                  style: 'decimal'
                  useGrouping: true
                  maximumFractionDigits: 0
                }
              }
            }
            {
              columnMatch: '^(CurrentTier|ObservedCurrentTier|RecommendedTier|Tier|EconomicalWinner|DefaultTier)$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'colors'
                thresholdsGrid: [
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Hot'
                    representation: 'orange'
                  }
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Cool'
                    representation: 'lightBlue'
                  }
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Cold'
                    representation: 'blue'
                  }
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Archive'
                    representation: 'purple'
                  }
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Premium'
                    representation: 'magenta'
                  }
                  {
                    operator: 'Default'
                    representation: 'gray'
                  }
                ]
              }
            }
            {
              columnMatch: '^(RecommendationConfidence|Confidence|CoverageConfidence)$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'icons'
                thresholdsGrid: [
                  {
                    operator: '=='
                    thresholdValue: 'High'
                    representation: 'success'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Medium'
                    representation: 'warning'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Low'
                    representation: 'orange'
                  }
                  {
                    operator: 'Default'
                    representation: 'unknown'
                  }
                ]
              }
            }
            {
              columnMatch: '^RecommendationCategory$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'colors'
                thresholdsGrid: [
                  {
                    operator: '=='
                    thresholdValue: 'Down-Tiering'
                    representation: 'green'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Up-Tiering'
                    representation: 'green'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Retain Current Tier'
                    representation: 'blue'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Scenario Only'
                    representation: 'orange'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Unsupported'
                    representation: 'redBright'
                  }
                  {
                    operator: 'Default'
                    representation: 'gray'
                  }
                ]
              }
            }
            {
              columnMatch: '^Supported$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'icons'
                thresholdsGrid: [
                  {
                    operator: '=='
                    thresholdValue: 'Supported'
                    representation: 'success'
                  }
                  {
                    operator: 'Default'
                    representation: 'disabled'
                  }
                ]
              }
            }
            {
              columnMatch: '^CompletenessStatus$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'icons'
                thresholdsGrid: [
                  {
                    operator: 'startsWith'
                    thresholdValue: 'COMPLETE'
                    representation: 'success'
                  }
                  {
                    operator: 'Default'
                    representation: 'warning'
                  }
                ]
              }
            }
            {
              columnMatch: '^(LastObservedRead|LastObservedWrite|EarliestLogUtc|LatestLogUtc)$'
              formatter: 6
              dateFormat: {
                showUtcTime: true
                formatName: 'shortDateTimePattern'
              }
            }
            {
              columnMatch: '^StorageAccountResourceId$'
              formatter: 13
              formatOptions: {
                linkColumn: 'AccountPortalUrl'
                linkTarget: 'Url'
                showIcon: true
              }
            }
            {
              columnMatch: '^Container$'
              formatter: 1
              formatOptions: {
                linkColumn: 'ContainerPortalUrl'
                linkTarget: 'Url'
              }
            }
            {
              columnMatch: '^ResourceGroup$'
              formatter: 1
              formatOptions: {
                linkColumn: 'RgPortalUrl'
                linkTarget: 'Url'
              }
            }
            {
              columnMatch: '^Subscription$'
              formatter: 15
              formatOptions: {
                linkColumn: 'SubPortalUrl'
                linkTarget: 'Url'
                showIcon: true
              }
            }
            {
              columnMatch: '^(AccountPortalUrl|ContainerPortalUrl|RgPortalUrl|SubPortalUrl)$'
              formatter: 5
            }
          ]
          labelSettings: [
            {
              columnId: 'StorageAccountResourceId'
              label: 'Storage Account'
            }
            {
              columnId: 'Container'
              label: 'Container'
            }
            {
              columnId: 'BlobPath'
              label: 'Blob Path'
            }
            {
              columnId: 'AccountSku'
              label: 'Account SKU'
            }
            {
              columnId: 'DefaultTier'
              label: 'Default Tier'
            }
            {
              columnId: 'UsedCapacityBytes'
              label: 'Used Capacity (Avg)'
            }
            {
              columnId: 'TotalTransactions'
              label: 'Total Transactions'
            }
            {
              columnId: 'CurrentTier'
              label: 'Current Tier'
            }
            {
              columnId: 'ObservedCurrentTier'
              label: 'Current Tier'
            }
            {
              columnId: 'RecommendedTier'
              label: 'Recommended Tier'
            }
            {
              columnId: 'RecommendationCategory'
              label: 'Action Category'
            }
            {
              columnId: 'Blobs'
              label: 'Active Blobs'
            }
            {
              columnId: 'ObservedBlobs'
              label: 'Active Blobs'
            }
            {
              columnId: 'ObservedCapacityGiB'
              label: 'Capacity (GiB)'
            }
            {
              columnId: 'EstimatedCapacityGiB'
              label: 'Capacity (GiB)'
            }
            {
              columnId: 'EstimatedSizeGiB'
              label: 'Size (GiB)'
            }
            {
              columnId: 'SizeEstimationMethod'
              label: 'Size Method'
            }
            {
              columnId: 'MonthlyReadGiB'
              label: 'Monthly Read (GiB)'
            }
            {
              columnId: 'MonthlyRetrievedGiB'
              label: 'Monthly Read (GiB)'
            }
            {
              columnId: 'MonthlyReadOps'
              label: 'Monthly Read Ops'
            }
            {
              columnId: 'MonthlyWriteOps'
              label: 'Monthly Write Ops'
            }
            {
              columnId: 'ReadOps'
              label: 'Read Ops'
            }
            {
              columnId: 'WriteOps'
              label: 'Write Ops'
            }
            {
              columnId: 'ListOps'
              label: 'List Ops'
            }
            {
              columnId: 'CurrentMonthlyCost'
              label: 'Current ($/mo)'
            }
            {
              columnId: 'CurrentEstimatedCost'
              label: 'Current ($/mo)'
            }
            {
              columnId: 'OptimizedMonthlyCost'
              label: 'Optimized ($/mo)'
            }
            {
              columnId: 'RecommendedMonthlyCost'
              label: 'Recommended ($/mo)'
            }
            {
              columnId: 'RecommendedEstimatedCost'
              label: 'Recommended ($/mo)'
            }
            {
              columnId: 'MonthlySavings'
              label: 'Savings ($/mo)'
            }
            {
              columnId: 'RecurringMonthlySavings'
              label: 'Savings ($/mo)'
            }
            {
              columnId: 'MonthlyDelta'
              label: 'Monthly Savings ($/mo)'
            }
            {
              columnId: 'SavingsPercentage'
              label: 'Savings (%)'
            }
            {
              columnId: 'TransitionCost'
              label: 'Transition ($)'
            }
            {
              columnId: 'OneTimeTransitionCost'
              label: 'Transition ($)'
            }
            {
              columnId: 'CurrentMonthlyRetrievalCharges'
              label: 'Retrieval Bleed ($/mo)'
            }
            {
              columnId: 'ProjectedNetSavings'
              label: 'Net Savings ($)'
            }
            {
              columnId: 'ProjectedAnnualNetSavings'
              label: 'Net Savings ($)'
            }
            {
              columnId: 'PaybackMonths'
              label: 'Payback (Mo)'
            }
            {
              columnId: 'Confidence'
              label: 'Confidence'
            }
            {
              columnId: 'RecommendationConfidence'
              label: 'Confidence'
            }
            {
              columnId: 'CoverageConfidence'
              label: 'Coverage Confidence'
            }
            {
              columnId: 'RecommendedTierMix'
              label: 'Recommended Tier Mix'
            }
            {
              columnId: 'EstimatedHotCost'
              label: 'Hot ($/mo)'
            }
            {
              columnId: 'EstimatedCoolCost'
              label: 'Cool ($/mo)'
            }
            {
              columnId: 'EstimatedColdCost'
              label: 'Cold ($/mo)'
            }
            {
              columnId: 'LastObservedRead'
              label: 'Last Read (UTC)'
            }
            {
              columnId: 'LastObservedWrite'
              label: 'Last Write (UTC)'
            }
            {
              columnId: 'DaysSinceLastRead'
              label: 'Days Since Read'
            }
            {
              columnId: 'DownTier'
              label: 'Down-Tier Blobs'
            }
            {
              columnId: 'UpTier'
              label: 'Up-Tier Blobs'
            }
            {
              columnId: 'HighConf'
              label: 'High Confidence'
            }
            {
              columnId: 'ExcludedOrUnknown'
              label: 'Excluded / Unknown'
            }
            {
              columnId: 'ResourceGroup'
              label: 'Resource Group'
            }
            {
              columnId: 'Subscription'
              label: 'Subscription'
            }
            {
              columnId: 'RecommendationReason'
              label: 'Recommendation Rationale'
            }
            {
              columnId: 'RemediationCli'
              label: 'CLI Remediation Preview (Read-Only)'
            }
            {
              columnId: 'LifecyclePolicySnippet'
              label: 'Lifecycle Rule JSON (Read-Only Preview)'
            }
            {
              columnId: 'Component'
              label: 'Cost Component'
            }
            {
              columnId: 'MatchingBlobs'
              label: 'Matching Blobs'
            }
            {
              columnId: 'RowLimit'
              label: 'Row Limit'
            }
            {
              columnId: 'CompletenessStatus'
              label: 'Completeness Status'
            }
            {
              columnId: 'InactivityBucket'
              label: 'Read Inactivity Bucket'
            }
            {
              columnId: 'Comparison'
              label: 'Tier Comparison'
            }
            {
              columnId: 'BreakEvenRetrievalGiB'
              label: 'Break-Even Retrieval (GiB/mo)'
            }
            {
              columnId: 'SimulatedRetrievalGiB'
              label: 'Simulated Retrieval (GiB/mo)'
            }
            {
              columnId: 'WarmerMonthlyCost'
              label: 'Warmer Tier ($/mo)'
            }
            {
              columnId: 'ColderMonthlyCost'
              label: 'Colder Tier ($/mo)'
            }
            {
              columnId: 'EconomicalWinner'
              label: 'Recommended Tier'
            }
            {
              columnId: 'Tier'
              label: 'Access Tier'
            }
            {
              columnId: 'Supported'
              label: 'Availability'
            }
            {
              columnId: 'CapacityPerGiBMonth'
              label: 'Capacity ($/GiB-mo)'
            }
            {
              columnId: 'RetrievalPerGiB'
              label: 'Retrieval ($/GiB)'
            }
            {
              columnId: 'ReadPer10k'
              label: 'Read ($/10k)'
            }
            {
              columnId: 'WritePer10k'
              label: 'Write ($/10k)'
            }
            {
              columnId: 'ListPer10k'
              label: 'List ($/10k)'
            }
            {
              columnId: 'OtherPer10k'
              label: 'Other ($/10k)'
            }
            {
              columnId: 'MinRetentionDays'
              label: 'Min Retention (Days)'
            }
            {
              columnId: 'Region'
              label: 'Region'
            }
            {
              columnId: 'Redundancy'
              label: 'Redundancy'
            }
            {
              columnId: 'Currency'
              label: 'Currency'
            }
            {
              columnId: 'Unit'
              label: 'Billing Unit'
            }
            {
              columnId: 'EffectiveDate'
              label: 'Effective Date'
            }
            {
              columnId: 'PricingSource'
              label: 'Pricing Source'
            }
            {
              columnId: 'CoveragePct'
              label: 'Coverage (%)'
            }
            {
              columnId: 'ObservedSpanDays'
              label: 'Observed Span (Days)'
            }
            {
              columnId: 'RequestedDays'
              label: 'Window (Days)'
            }
            {
              columnId: 'UnknownSizeBlobs'
              label: 'Unknown Size'
            }
            {
              columnId: 'UnknownTierBlobs'
              label: 'Unknown Tier'
            }
            {
              columnId: 'UnclassifiedTransactions'
              label: 'Unclassified Ops'
            }
            {
              columnId: 'UnsupportedBlobs'
              label: 'Unsupported Blobs'
            }
            {
              columnId: 'SasTokensScrubbed'
              label: 'SAS URIs Scrubbed'
            }
            {
              columnId: 'EarliestLogUtc'
              label: 'Earliest Log (UTC)'
            }
            {
              columnId: 'LatestLogUtc'
              label: 'Latest Log (UTC)'
            }
            {
              columnId: 'OperationName'
              label: 'Operation Name'
            }
            {
              columnId: 'Category'
              label: 'Log Category'
            }
            {
              columnId: 'BillingCategory'
              label: 'Billing Category'
            }
            {
              columnId: 'Transactions'
              label: 'Total Ops'
            }
            {
              columnId: 'Successful'
              label: 'Successful Ops'
            }
            {
              columnId: 'Billable'
              label: 'Billable Ops'
            }
            {
              columnId: 'RetrievedGiB'
              label: 'Retrieved (GiB)'
            }
            {
              columnId: 'ColumnName'
              label: 'Column Name'
            }
            {
              columnId: 'ColumnType'
              label: 'Column Type'
            }
            {
              columnId: 'DataType'
              label: 'Data Type'
            }
          ]
          filter: true
        }
        exportToExcelOptions: 'visible'
      }
      name: 'sec8-blob-grid'
      conditionalVisibility: {
        parameterName: 'ActiveTab'
        comparison: 'isEqualTo'
        value: 'BlobRecommendations'
      }
    }
    {
      'type': 1
      content: {
        json: '## Section 9: Access Pattern Analysis\n*Historical operation trends (auto-binned hourly for <=2d spans or daily for >2d spans) and observed read-inactivity buckets.*'
      }
      name: 'sec9-header'
      conditionalVisibility: {
        parameterName: 'ActiveTab'
        comparison: 'isEqualTo'
        value: 'AccessAndBreakEven'
      }
    }
    {
      'type': 3
      content: {
        version: 'KqlItem/1.0'
        query: 'let WindowStart = {ObservationPeriod:start};\nlet WindowEnd = {ObservationPeriod:end};\nlet RequestedDays = max_of(0.0417, todouble(datetime_diff(\'second\', WindowEnd, WindowStart)) / 86400.0);\nlet NormalizationFloorDays = coalesce(todouble(\'{NormalizationFloorDays:escape}\'), 1.0);\nlet RawSub = \'{Subscription:escape}\';\nlet SubFilter = split(RawSub, \',\');\nlet FilterAllSubs = isempty(RawSub) or RawSub == \'*\' or RawSub == \'value::all\' or set_has_element(SubFilter, \'*\') or set_has_element(SubFilter, \'value::all\');\nlet RawAcct = tolower(\'{StorageAccount:escape}\');\nlet AcctFilter = split(RawAcct, \',\');\nlet FilterAllAccts = isempty(RawAcct) or RawAcct == \'*\' or RawAcct == \'value::all\' or set_has_element(AcctFilter, \'*\') or set_has_element(AcctFilter, \'value::all\');\nlet RawCont = \'{Container:escape}\';\nlet ContFilter = split(RawCont, \',\');\nlet FilterAllConts = isempty(RawCont) or RawCont == \'*\' or RawCont == \'value::all\' or set_has_element(ContFilter, \'*\') or set_has_element(ContFilter, \'value::all\');\nlet RawBlobSearch = trim(@\'["\\s]+\', \'{BlobFilter:escape}\');\nlet BlobSearch = iff(RawBlobSearch == \'<unset>\', \'\', RawBlobSearch);\nlet CurrentTierParam = iff(isempty(\'{CurrentTier:escape}\'), \'All\', \'{CurrentTier:escape}\');\nlet RecTierParam = iff(isempty(\'{RecommendedTier:escape}\'), \'All\', \'{RecommendedTier:escape}\');\nlet DefaultRedundancy = iff(isempty(\'{Redundancy:escape}\'), \'LRS\', \'{Redundancy:escape}\');\nlet ProjectionMonths = max_of(1.0, coalesce(todouble(\'{ProjectionMonths:escape}\'), 12.0));\nlet MinimumMonthlySavings = max_of(0.0, coalesce(todouble(\'{MinimumMonthlySavings:escape}\'), 1.0));\nlet MinimumSavingsPercent = max_of(0.0, coalesce(todouble(\'{MinimumSavingsPercent:escape}\'), 10.0));\nlet MinimumConfidence = iff(isempty(\'{MinimumConfidence:escape}\'), \'Medium\', \'{MinimumConfidence:escape}\');\nlet MaximumResults = max_of(1, coalesce(toint(\'{MaximumResults:escape}\'), 1000));\nlet IncludeArchive = (\'{IncludeArchive:escape}\' == \'true\');\nlet IncludeUnknownTier = (\'{IncludeUnknownTier:escape}\' != \'false\');\nlet IncludeFailedOperations = (\'{IncludeFailedOperations:escape}\' != \'false\');\nlet IncludeAssumedEstimates = (\'{IncludeAssumedEstimates:escape}\' == \'true\');\nlet AssumedBlobSizeGB = max_of(0.001, coalesce(todouble(\'{AssumedBlobSizeGB:escape}\'), 1.0));\nlet CapParts = split(\'{CustomCapRates:escape}\', \',\');\nlet RetParts = split(\'{CustomRetrRates:escape}\', \',\');\nlet OvHotCap  = todouble(tostring(CapParts[0]));\nlet OvCoolCap = todouble(tostring(CapParts[1]));\nlet OvColdCap = todouble(tostring(CapParts[2]));\nlet OvCoolRet = todouble(tostring(RetParts[0]));\nlet OvColdRet = todouble(tostring(RetParts[1]));\nlet ConfidenceRank = (c: string) { case(c == "High", 3, c == "Medium", 2, c == "Low", 1, 0) };\nlet MinConfRank = ConfidenceRank(MinimumConfidence);\nlet AccountMeta = print s = \'{AccountMetadataCompact:escape}\'\n    | mv-expand Entry = split(s, \';\') to typeof(string)\n    | where isnotempty(Entry) and Entry contains \'~\'\n    | extend p = split(Entry, \'~\')\n    | project _ResourceId = tolower(tostring(p[0])), ArgDefaultTier = tostring(p[1]), ArgSku = tostring(p[2]), ArgKind = tostring(p[3]), ArgIsHns = tobool(p[4]), ArgTenantId = tostring(p[5]);\nlet MakePortalResUrl = (tid: string, resPath: string, suffix: string) { strcat(iff(isnotempty(tid), strcat("https://portal.azure.com/#@", tid, "/resource"), "https://portal.azure.com/#resource"), resPath, suffix) };\nlet MakeContainerUrl = (tid: string, acctId: string, contName: string) { strcat(iff(isnotempty(tid), strcat("https://portal.azure.com/#@", tid, "/view"), "https://portal.azure.com/#view"), "/Microsoft_Azure_Storage/ContainerMenuBlade/~/overview/storageAccountId/", replace_string(acctId, "/", "%2F"), "/path/", contName) };\nlet PricingByRed = datatable(EffectiveRedundancy:string, HotCap:real, HotW:real, HotR:real, HotO:real, HotRet:real, ListPer10k:real, CoolCap:real, CoolW:real, CoolR:real, CoolO:real, CoolRet:real, CoolMinDays:real, ColdCap:real, ColdW:real, ColdR:real, ColdO:real, ColdRet:real, ColdMinDays:real, ArchCap:real, ArchW:real, ArchR:real, ArchO:real, ArchRet:real, ArchMinDays:real, ArchSupported:bool)\n[\n    "LRS", 0.0208,0.055, 0.0044,0.0044,0.0,0.055,  0.0152,0.10, 0.01,  0.0044,0.01,30.0, 0.0036,0.18, 0.10, 0.0044,0.03,90.0, 0.00099,0.11,5.50,0.0044,0.02,180.0,true,\n    "ZRS", 0.0260,0.0688,0.0055,0.0055,0.0,0.0688, 0.0190,0.125,0.0125,0.0055,0.01,30.0, 0.0045,0.225,0.125,0.0055,0.03,90.0, 0.0,    0.0, 0.0, 0.0,   0.0, 180.0,false,\n    "GRS", 0.0458,0.11,  0.0044,0.0044,0.0,0.11,   0.0254,0.20, 0.01,  0.0044,0.01,30.0, 0.0081,0.36, 0.10, 0.0044,0.03,90.0, 0.00299,0.21,5.50,0.0044,0.02,180.0,true\n]\n| extend HotCap = coalesce(OvHotCap, HotCap), CoolCap = coalesce(OvCoolCap, CoolCap), ColdCap = coalesce(OvColdCap, ColdCap), CoolRet = coalesce(OvCoolRet, CoolRet), ColdRet = coalesce(OvColdRet, ColdRet);\nlet EmptyLogs = datatable(TimeGenerated:datetime, _ResourceId:string, _SubscriptionId:string, AccountName:string, Category:string, OperationName:string, ObjectKey:string, Uri:string, StatusCode:string, StatusText:string, AccessTier:string, ContentLengthHeader:long, RequestBodySize:long, ResponseBodySize:long, _BilledSize:real)[];\nlet LiveEvents = union isfuzzy=true EmptyLogs, (\n    StorageBlobLogs\n    | where TimeGenerated between (WindowStart .. WindowEnd)\n    | project TimeGenerated, _ResourceId = tostring(split(tolower(tostring(_ResourceId)), "/blobservices/")[0]), _SubscriptionId = tolower(tostring(column_ifexists("_SubscriptionId", ""))), AccountName = tostring(AccountName), Category = tostring(Category), OperationName = tostring(OperationName), ObjectKey = tostring(ObjectKey), Uri = tostring(Uri), StatusCode = tostring(StatusCode), StatusText = tostring(StatusText), AccessTier = tostring(column_ifexists("AccessTier", "")), DestinationAccessTier = tostring(column_ifexists("DestinationAccessTier", "")), ContentLengthHeader = tolong(column_ifexists("ContentLengthHeader", long(0))), RequestBodySize = tolong(RequestBodySize), ResponseBodySize = tolong(ResponseBodySize), _BilledSize = todouble(column_ifexists("_BilledSize", real(1200.0)))\n);\nlet RawEvents = LiveEvents\n| extend SubscriptionId = iff(isnotempty(_SubscriptionId), _SubscriptionId, tostring(split(_ResourceId, "/")[2])), ResourceGroup = tostring(split(_ResourceId, "/")[4]), AccountName = iff(isnotempty(AccountName), AccountName, tostring(split(_ResourceId, "/")[8])), DestinationAccessTier = tostring(column_ifexists("DestinationAccessTier", ""))\n| where (FilterAllSubs or SubscriptionId in (SubFilter) or strcat("/subscriptions/", SubscriptionId) in (SubFilter)) and (FilterAllAccts or _ResourceId in (AcctFilter) or tolower(AccountName) in (AcctFilter));\nlet AccountSpan = RawEvents | summarize E = min(TimeGenerated), L = max(TimeGenerated) by _ResourceId | extend RawSpanDays = todouble(datetime_diff(\'second\', L, E)) / 86400.0 | extend ObservationDays = max_of(NormalizationFloorDays, RawSpanDays);\nlet ParsedAll = RawEvents\n| extend HasSasToken = (Uri has "sig="), CleanKey = trim(@\'["\\s]+\', ObjectKey), ParsedUri = parse_url(Uri)\n| extend ResTypeParam = tolower(tostring(ParsedUri.["Query Parameters"].restype)), FlushPositionBytes = tolong(ParsedUri.["Query Parameters"].position), RawNoSlash = trim_start("/", CleanKey)\n| extend RelPath = iff(isnotempty(RawNoSlash) and isnotempty(AccountName) and tolower(RawNoSlash) startswith strcat(tolower(AccountName), "/"), substring(RawNoSlash, strlen(AccountName) + 1), iff(tolower(RawNoSlash) == tolower(AccountName), "", iff(isnotempty(RawNoSlash), RawNoSlash, trim_start("/", tostring(ParsedUri.Path)))))\n| extend SlashIdx = indexof(RelPath, "/")\n| extend RawContainer = iff(SlashIdx < 0, RelPath, substring(RelPath, 0, SlashIdx)), RawBlob = iff(SlashIdx < 0, "", substring(RelPath, SlashIdx + 1))\n| extend IsAccountOp = isempty(RawContainer) or OperationName in ("ListContainers","ListFilesystems","GetAccountInformation","GetBlobServiceProperties","SetBlobServiceProperties","GetBlobServiceStats","GetUserDelegationKey")\n| extend ContainerName = iff(IsAccountOp, "", url_decode(RawContainer))\n| where FilterAllConts or IsAccountOp or ContainerName in (ContFilter)\n| extend IsContainerOp = IsAccountOp or isempty(RawBlob) or ResTypeParam in ("container", "filesystem") or OperationName in ("ListBlobs","CreateContainer","DeleteContainer","RestoreContainer","FindBlobsByTags","ListFilesystemDir","ListFilesystemFile","GetContainerProperties","GetContainerMetadata","GetContainerACL","SetContainerMetadata","SetContainerACL","GetContainerServiceMetadata","SetContainerServiceMetadata","CreateFilesystem","DeleteFilesystem","GetFilesystemProperties","SetFilesystemProperties")\n| extend BlobPath = iff(IsContainerOp, "", url_decode(RawBlob))\n| where isempty(BlobSearch) or IsContainerOp or BlobPath contains BlobSearch\n| extend BillingCategory = case(\n    OperationName in ("GetBlob","QueryBlobContents","ReadFile","GetFileProperties","GetPathStatus","GetPathAccessControl"), "Read",\n    OperationName in ("PutBlob","PutBlobFromURL","PutBlock","PutBlockFromURL","PutBlockList","AppendBlock","AppendBlockThroughCopy","SealBlob","PutPage","CopyBlob","CopyBlobFromURL","UndeleteBlob","CreateFilesystem","SetFilesystemProperties","CreatePathFile","CreatePathDir","AppendFile","FlushFile","SetFileProperties","SetPathAccessControl","SetPathAccessControlRecursive","RenamePathFile","RenamePathDir"), "Write",\n    OperationName in ("ListBlobs","ListContainers","CreateContainer","RestoreContainer","FindBlobsByTags","ListFilesystems","ListFilesystemDir","ListFilesystemFile"), "List",\n    OperationName in ("GetBlobProperties","GetBlobMetadata","GetBlobTags","GetBlockList","SetBlobProperties","SetBlobMetadata","SetBlobTags","SetBlobExpiry","SnapshotBlob","AcquireBlobLease","RenewBlobLease","ReleaseBlobLease","BreakBlobLease","ChangeBlobLease","LeaseFile","AbortCopyBlob","IncrementalCopyBlob","GetAccountInformation","GetBlobServiceProperties","SetBlobServiceProperties","GetBlobServiceStats","GetUserDelegationKey","BlobPreflightRequest","GetContainerProperties","GetContainerMetadata","GetContainerACL","SetContainerMetadata","SetContainerACL","GetFilesystemProperties","AcquireContainerLease","RenewContainerLease","ReleaseContainerLease","BreakContainerLease","ChangeContainerLease","GetContainerServiceMetadata","SetContainerServiceMetadata"), "Other",\n    OperationName == "SetBlobTier", "TierChange",\n    OperationName in ("DeleteBlob","DeleteContainer","DeleteFile","DeleteDirectory","DeleteFilesystem"), "Free",\n    "Unclassified")\n| extend CountsRetrievalBytes = OperationName in ("GetBlob","QueryBlobContents","ReadFile")\n| extend IsSuccess = StatusCode in ("200", "201", "202", "204", "206", "304") or StatusText in~ ("Success", "PartialContent")\n| extend IsBillableOp = BillingCategory != "Free" and (IsSuccess or (IncludeFailedOperations and StatusCode startswith "4" and not(StatusCode in ("401", "403"))));\nlet BlobScoped = ParsedAll\n| where isnotempty(BlobPath) and not(ContainerName in ("$logs", "$blobchangefeed"))\n| extend BlobId = strcat(_ResourceId, "|", ContainerName, "|", BlobPath), UploadBytes = iff(ContentLengthHeader > 0, ContentLengthHeader, coalesce(RequestBodySize, long(0))), ExplicitBlobTier = iff(IsSuccess and OperationName in ("SetBlobTier","PutBlob","PutBlockList","CopyBlob","CopyBlobFromURL","FlushFile") and isnotempty(AccessTier), AccessTier, DestinationAccessTier)\n| extend PutBlobTs = iff(StatusCode == "201" and OperationName == "PutBlob" and UploadBytes > 0, TimeGenerated, datetime(1970-01-01)), PutBlobVal = iff(StatusCode == "201" and OperationName == "PutBlob" and UploadBytes > 0, UploadBytes, long(null)), FullReadTs = iff(StatusCode == "200" and StatusText !~ "PartialContent" and OperationName in ("GetBlob", "ReadFile") and ResponseBodySize > 0, TimeGenerated, datetime(1970-01-01)), FullReadVal = iff(StatusCode == "200" and StatusText !~ "PartialContent" and OperationName in ("GetBlob", "ReadFile") and ResponseBodySize > 0, ResponseBodySize, long(null)), FlushPosTs = iff(StatusCode in ("200", "201") and OperationName == "FlushFile" and FlushPositionBytes > 0, TimeGenerated, datetime(1970-01-01)), FlushPosVal = iff(StatusCode in ("200", "201") and OperationName == "FlushFile" and FlushPositionBytes > 0, FlushPositionBytes, long(null)), LogTierTs = iff(IsSuccess and isnotempty(AccessTier), TimeGenerated, datetime(1970-01-01)), LogTierVal = iff(IsSuccess and isnotempty(AccessTier), AccessTier, ""), DestTierTs = iff(IsSuccess and isnotempty(ExplicitBlobTier), TimeGenerated, datetime(1970-01-01)), DestTierVal = iff(IsSuccess and isnotempty(ExplicitBlobTier), ExplicitBlobTier, "");\nlet BlobAgg = BlobScoped\n| summarize SuccessfulOpCount = countif(IsSuccess), LastObservedRead = maxif(TimeGenerated, IsSuccess and BillingCategory == "Read"), LastObservedWrite = maxif(TimeGenerated, IsSuccess and BillingCategory == "Write"), ReadOps = countif(IsBillableOp and BillingCategory == "Read"), WriteOps = countif(IsBillableOp and BillingCategory == "Write"), OtherOps = countif(IsBillableOp and BillingCategory in ("Other", "TierChange", "Unclassified")), UnclassifiedOps = countif(BillingCategory == "Unclassified"), ReadBytes = sumif(coalesce(ResponseBodySize, long(0)), IsSuccess and CountsRetrievalBytes), LastDeleteTime = maxif(TimeGenerated, IsSuccess and OperationName in ("DeleteBlob", "DeleteFile")), LastMutatingWriteTime = maxif(TimeGenerated, IsSuccess and OperationName in ("PutBlob","PutBlobFromURL","PutBlockList","AppendBlock","AppendBlockThroughCopy","PutPage","CopyBlob","CopyBlobFromURL","FlushFile","RenamePathFile")), LastTierEntryOrWriteTime = maxif(TimeGenerated, IsSuccess and OperationName in ("PutBlob","PutBlobFromURL","PutBlockList","CopyBlob","CopyBlobFromURL","FlushFile","SetBlobTier")), LastPutBlobTime = maxif(TimeGenerated, StatusCode == "201" and OperationName == "PutBlob" and UploadBytes > 0), arg_max(PutBlobTs, PutBlobVal), LastFullReadTime = maxif(TimeGenerated, StatusCode == "200" and StatusText !~ "PartialContent" and OperationName in ("GetBlob", "ReadFile") and ResponseBodySize > 0), arg_max(FullReadTs, FullReadVal), LastFlushPosTime = maxif(TimeGenerated, StatusCode in ("200", "201") and OperationName == "FlushFile" and FlushPositionBytes > 0), arg_max(FlushPosTs, FlushPosVal), LastBlockCommitTime = maxif(TimeGenerated, StatusCode in ("200", "201") and OperationName in ("PutBlockList", "FlushFile")), BlockCommitCount = countif(StatusCode in ("200", "201") and OperationName in ("PutBlockList", "FlushFile")), HasPutBlockFromUrl = countif(IsSuccess and OperationName == "PutBlockFromURL") > 0, HasAppendOrPage = countif(IsSuccess and OperationName in ("AppendBlock","AppendBlockThroughCopy","SealBlob","PutPage")) > 0, LastSetBlobTierTime = maxif(TimeGenerated, IsSuccess and OperationName == "SetBlobTier"), arg_max(LogTierTs, LogTierVal), arg_max(DestTierTs, DestTierVal) by BlobId, _ResourceId, SubscriptionId, ResourceGroup, AccountName, ContainerName, BlobPath;\nlet BlockSums = BlobScoped | where StatusCode in ("200", "201", "202") and OperationName in ("PutBlock", "AppendFile") | join kind=inner (BlobAgg | where isnotnull(LastBlockCommitTime) | project BlobId, LastBlockCommitTime) on BlobId | where TimeGenerated <= LastBlockCommitTime | summarize BlockSessionBytes = sum(UploadBytes) by BlobId;\nlet ScoredBlobs = BlobAgg\n| where SuccessfulOpCount > 0\n| join kind=leftouter BlockSums on BlobId | join kind=leftouter AccountSpan on _ResourceId | join kind=leftouter AccountMeta on _ResourceId\n| where not(isnotnull(LastDeleteTime) and (isnull(LastMutatingWriteTime) or LastDeleteTime > LastMutatingWriteTime))\n| extend EffectiveRedundancy = case(ArgSku has "ZRS", "ZRS", ArgSku has "GRS", "GRS", ArgSku has "LRS", "LRS", DefaultRedundancy), IsUnsupportedConfig = (ArgSku startswith "Premium" or LogTierVal =~ "Premium" or ArgKind =~ "Storage" or HasAppendOrPage)\n| extend ValidPutBlob = isnotnull(LastPutBlobTime) and (isnull(LastMutatingWriteTime) or LastPutBlobTime >= LastMutatingWriteTime), ValidFullRead = isnotnull(LastFullReadTime) and (isnull(LastMutatingWriteTime) or LastFullReadTime >= LastMutatingWriteTime), ValidFlushPos = isnotnull(LastFlushPosTime) and (isnull(LastMutatingWriteTime) or LastFlushPosTime >= LastMutatingWriteTime), ValidBlockSession = isnotnull(LastBlockCommitTime) and coalesce(BlockSessionBytes, long(0)) > 0 and BlockCommitCount == 1 and not(HasPutBlockFromUrl) and (isnull(LastMutatingWriteTime) or LastBlockCommitTime >= LastMutatingWriteTime)\n| extend SizeBytes = case(ValidFullRead and ValidPutBlob and LastFullReadTime >= LastPutBlobTime, todouble(FullReadVal), ValidPutBlob, todouble(PutBlobVal), ValidFullRead, todouble(FullReadVal), ValidFlushPos, todouble(FlushPosVal), ValidBlockSession, todouble(BlockSessionBytes), IncludeAssumedEstimates, round(AssumedBlobSizeGB * exp2(30), 0), real(null))\n| extend SizeEstimationMethod = case(ValidFullRead and ValidPutBlob and LastFullReadTime >= LastPutBlobTime, "FullGetBlob200", ValidPutBlob, "FullPutBlob201", ValidFullRead, "FullGetBlob200", ValidFlushPos, "ADLSFlushPosition", ValidBlockSession, "BlockUploadSessionSum", IncludeAssumedEstimates, "UserAssumedSize", "Unknown")\n| extend SizeConf = case(SizeEstimationMethod in ("FullGetBlob200","FullPutBlob201","ADLSFlushPosition"), "High", SizeEstimationMethod == "BlockUploadSessionSum", "Medium", SizeEstimationMethod == "UserAssumedSize", "Low", "Insufficient Data")\n| extend HasUnresolvedSetBlobTier = isnotnull(LastSetBlobTierTime) and isempty(DestTierVal) and (isnull(LastMutatingWriteTime) or LastSetBlobTierTime > LastMutatingWriteTime)\n| extend ObservedTier = case(IsUnsupportedConfig, "Premium", DestTierVal in~ ("Hot","Cool","Cold","Archive"), strcat(toupper(substring(DestTierVal,0,1)), tolower(substring(DestTierVal,1))), HasUnresolvedSetBlobTier, "Unknown", LogTierVal in~ ("Hot","Cool","Cold","Archive"), strcat(toupper(substring(LogTierVal,0,1)), tolower(substring(LogTierVal,1))), ArgDefaultTier in~ ("Hot","Cool","Cold"), strcat(toupper(substring(ArgDefaultTier,0,1)), tolower(substring(ArgDefaultTier,1))), "Unknown")\n| extend TierConf = case(isnotempty(DestTierVal) or (not(HasUnresolvedSetBlobTier) and isnotempty(ArgDefaultTier) and LogTierVal =~ ArgDefaultTier), "High", not(HasUnresolvedSetBlobTier) and ObservedTier in ("Hot","Cool","Cold"), "Medium", "Insufficient Data")\n| where IncludeUnknownTier or ObservedTier != "Unknown"\n| join kind=leftouter PricingByRed on EffectiveRedundancy\n| extend SizeGB = SizeBytes / exp2(30), Factor = 30.4375 / coalesce(ObservationDays, RequestedDays)\n| extend pR = todouble(ReadOps)*Factor, pW = todouble(WriteOps)*Factor, pO = todouble(OtherOps)*Factor, pRetGB = (todouble(ReadBytes)/exp2(30))*Factor\n| extend HotCost = iff(isnull(SizeGB), real(null), (SizeGB*HotCap)+((pR/10000.0)*HotR)+((pW/10000.0)*HotW)+((pO/10000.0)*HotO)+(pRetGB*HotRet)), CoolCost = iff(isnull(SizeGB), real(null), (SizeGB*CoolCap)+((pR/10000.0)*CoolR)+((pW/10000.0)*CoolW)+((pO/10000.0)*CoolO)+(pRetGB*CoolRet)), ColdCost = iff(isnull(SizeGB), real(null), (SizeGB*ColdCap)+((pR/10000.0)*ColdR)+((pW/10000.0)*ColdW)+((pO/10000.0)*ColdO)+(pRetGB*ColdRet)), ArchElig = IncludeArchive and coalesce(ArchSupported, false) and not(IsUnsupportedConfig)\n| extend ArchCost = iff(not(ArchElig) or isnull(SizeGB), real(null), (SizeGB*ArchCap)+((pR/10000.0)*ArchR)+((pW/10000.0)*ArchW)+((pO/10000.0)*ArchO)+(pRetGB*ArchRet))\n| extend CurrentCost = case(ObservedTier=="Hot", HotCost, ObservedTier=="Cool", CoolCost, ObservedTier=="Cold", ColdCost, ObservedTier=="Archive", ArchCost, real(null)), SrcRank = case(ObservedTier=="Hot", 1, ObservedTier=="Cool", 2, ObservedTier=="Cold", 3, ObservedTier=="Archive", 4, 0)\n| extend SrcMinRet = case(ObservedTier=="Cool" and ArgKind !~ "BlobStorage", CoolMinDays, ObservedTier=="Cold" and ArgKind !~ "BlobStorage", ColdMinDays, ObservedTier=="Archive", ArchMinDays, 0.0), SrcCap = case(ObservedTier=="Cool", CoolCap, ObservedTier=="Cold", ColdCap, ObservedTier=="Archive", ArchCap, 0.0), SrcRead10k = case(ObservedTier=="Hot", HotR, ObservedTier=="Cool", CoolR, ObservedTier=="Cold", ColdR, ObservedTier=="Archive", ArchR, 0.0), SrcRetrGB = case(ObservedTier=="Cool", CoolRet, ObservedTier=="Cold", ColdRet, ObservedTier=="Archive", ArchRet, 0.0)\n| extend DaysInTier = iff(isnotnull(LastTierEntryOrWriteTime), todouble(datetime_diff(\'second\', WindowEnd, LastTierEntryOrWriteTime))/86400.0, real(null))\n| extend EarlyDelDays = case(SrcMinRet <= 0.0, 0.0, isnotnull(DaysInTier), max_of(0.0, SrcMinRet - DaysInTier), 0.0), HasUnprovenEarlyDel = SrcMinRet > 0.0 and isnull(DaysInTier) and coalesce(RawSpanDays, 0.0) < SrcMinRet\n| extend EarlyPenalty = iff(isnull(SizeGB), 0.0, (EarlyDelDays / 30.4375) * SrcCap * SizeGB)\n| extend tHot = iff(ObservedTier=="Hot" or SrcRank==0 or isnull(SizeGB), 0.0, (SrcRead10k/10000.0)+(SizeGB*SrcRetrGB)+EarlyPenalty), tCool = iff(ObservedTier=="Cool" or SrcRank==0 or isnull(SizeGB), 0.0, iff(2 > SrcRank, (CoolW/10000.0)+EarlyPenalty, (SrcRead10k/10000.0)+(SizeGB*SrcRetrGB)+EarlyPenalty)), tCold = iff(ObservedTier=="Cold" or SrcRank==0 or isnull(SizeGB), 0.0, iff(3 > SrcRank, (ColdW/10000.0)+EarlyPenalty, (SrcRead10k/10000.0)+(SizeGB*SrcRetrGB)+EarlyPenalty)), tArch = iff(not(ArchElig) or ObservedTier=="Archive" or SrcRank==0 or isnull(SizeGB), 0.0, (ArchW/10000.0)+EarlyPenalty)\n| extend nHot = iff(ObservedTier=="Hot" or isnull(CurrentCost), real(-1e9), ((CurrentCost-HotCost)*ProjectionMonths)-tHot), nCool = iff(ObservedTier=="Cool" or isnull(CurrentCost), real(-1e9), ((CurrentCost-CoolCost)*ProjectionMonths)-tCool), nCold = iff(ObservedTier=="Cold" or isnull(CurrentCost), real(-1e9), ((CurrentCost-ColdCost)*ProjectionMonths)-tCold), nArch = iff(not(ArchElig) or ObservedTier=="Archive" or isnull(CurrentCost), real(-1e9), ((CurrentCost-ArchCost)*ProjectionMonths)-tArch)\n| extend BestNet = max_of(nHot, nCool, nCold, nArch)\n| extend BestTier = case(BestNet <= 0.0, ObservedTier, BestNet == nHot, "Hot", BestNet == nCool, "Cool", BestNet == nCold, "Cold", BestNet == nArch, "Archive", ObservedTier), LowestScenarioTier = case(isnull(SizeGB), "Unknown", HotCost <= CoolCost and HotCost <= ColdCost, "Hot", CoolCost <= HotCost and CoolCost <= ColdCost, "Cool", "Cold")\n| extend RecommendationConfidence = case(IsUnsupportedConfig, "Low", isnull(SizeGB), "Insufficient Data", ObservedTier == "Unknown" or SizeEstimationMethod == "UserAssumedSize", "Low", SizeConf == "High" and TierConf == "High" and coalesce(RawSpanDays, 0.0) >= 14.0 and not(HasUnprovenEarlyDel) and UnclassifiedOps == 0, "High", SizeConf in ("High","Medium") and TierConf in ("High","Medium"), "Medium", "Low")\n| extend CandCost = case(BestTier=="Hot", HotCost, BestTier=="Cool", CoolCost, BestTier=="Cold", ColdCost, BestTier=="Archive", ArchCost, CurrentCost), CandTrans = case(BestTier=="Hot", tHot, BestTier=="Cool", tCool, BestTier=="Cold", tCold, BestTier=="Archive", tArch, 0.0)\n| extend mSav = iff(isnull(CurrentCost), 0.0, CurrentCost - CandCost), mPct = iff(isnull(CurrentCost) or CurrentCost <= 0.0, 0.0, ((CurrentCost - CandCost) / CurrentCost) * 100.0)\n| extend Eligible = not(IsUnsupportedConfig) and isnotnull(SizeGB) and ObservedTier in ("Hot","Cool","Cold","Archive") and SizeEstimationMethod != "UserAssumedSize" and BestTier != ObservedTier and mSav >= MinimumMonthlySavings and mPct >= MinimumSavingsPercent and BestNet > 0.0 and ConfidenceRank(RecommendationConfidence) >= MinConfRank\n| extend RecommendedTier = case(IsUnsupportedConfig, ObservedTier, isnull(SizeGB), "Insufficient Data", ObservedTier == "Unknown" or SizeEstimationMethod == "UserAssumedSize", strcat(LowestScenarioTier, " (Scenario)"), Eligible, BestTier, ObservedTier)\n| extend DstRank = case(RecommendedTier=="Hot", 1, RecommendedTier=="Cool", 2, RecommendedTier=="Cold", 3, RecommendedTier=="Archive", 4, SrcRank)\n| extend RecommendationCategory = case(IsUnsupportedConfig, "Unsupported", isnull(SizeGB), "Insufficient Data", ObservedTier == "Unknown" or SizeEstimationMethod == "UserAssumedSize", "Scenario Only", Eligible and DstRank > SrcRank, "Down-Tiering", Eligible and DstRank < SrcRank, "Up-Tiering", "Retain Current Tier")\n| extend RecommendedEstimatedCost = iff(Eligible, CandCost, CurrentCost), RecurringMonthlySavings = iff(Eligible, mSav, 0.0), OneTimeTransitionCost = iff(Eligible, CandTrans, 0.0), ProjectedNetSavings = iff(Eligible, BestNet, 0.0)\n| extend SavingsPercentage = iff(Eligible and CurrentCost > 0.0, (RecurringMonthlySavings / CurrentCost) * 100.0, 0.0), PaybackMonths = iff(Eligible and RecurringMonthlySavings > 0.0, round(OneTimeTransitionCost / RecurringMonthlySavings, 2), real(null))\n| extend RemediationCli = iff(Eligible, strcat("az storage blob set-tier --account-name ", AccountName, " --container-name \\"", ContainerName, "\\" --name \\"", BlobPath, "\\" --tier ", RecommendedTier, " --auth-mode login"), "No tier change recommended")\n| extend RecommendationReason = case(IsUnsupportedConfig, "Unsupported configuration: Premium block blob, GPv1, or Append/Page blob does not support online SetBlobTier.", isnull(SizeGB), "Insufficient data because complete blob size could not be established from observed transactions.", ObservedTier == "Unknown", strcat("Scenario only: current tier unconfirmed; ", LowestScenarioTier, " has lowest hypothetical operating cost."), SizeEstimationMethod == "UserAssumedSize", strcat("Scenario only using assumed size; ", LowestScenarioTier, " is lowest cost."), RecommendationCategory == "Down-Tiering", strcat("Move from ", ObservedTier, " to ", RecommendedTier, " because observed retrieval activity (", tostring(round(pRetGB, 3)), " GiB/mo) is low and capacity savings exceed additional transaction and retrieval costs."), RecommendationCategory == "Up-Tiering", strcat("Move from ", ObservedTier, " to ", RecommendedTier, " because historical retrieval volume (", tostring(round(pRetGB, 2)), " GiB/mo) produces higher operating costs in ", ObservedTier, " than in ", RecommendedTier, "."), BestTier != ObservedTier and BestNet <= 0.0 and mSav > 0.0, strcat("Retain ", ObservedTier, " because one-time transition/early-deletion charges ($", tostring(round(CandTrans, 2)), ") exceed ", tostring(ProjectionMonths), "-month gross savings."), strcat("Retain ", ObservedTier, " because alternative tiers do not provide sufficient projected net savings."))\n| where (CurrentTierParam == "All" or ObservedTier == CurrentTierParam) and (RecTierParam == "All" or RecommendedTier startswith RecTierParam);\nlet SpanHours = max_of(1.0, todouble(datetime_diff(\'minute\', toscalar(ParsedAll | summarize max(TimeGenerated)), toscalar(ParsedAll | summarize min(TimeGenerated)))) / 60.0);\nlet BinGrain = iff(SpanHours <= 48.0, 1h, 1d);\nParsedAll\n| where IsSuccess\n| summarize\n    ReadOps = countif(BillingCategory == "Read"),\n    WriteOps = countif(BillingCategory == "Write"),\n    ListOps = countif(BillingCategory == "List")\n    by TimeBucketUtc = bin(TimeGenerated, BinGrain)\n| order by TimeBucketUtc asc'
        size: 1
        title: 'Observed Read, Write & List Operations Over Time'
        timeContextFromParameter: 'ObservationPeriod'
        queryType: 0
        resourceType: 'microsoft.operationalinsights/workspaces'
        crossComponentResources: [
          '{Workspace}'
        ]
        visualization: 'barchart'
        showExportToExcel: false
        chartSettings: {
          xAxis: 'TimeBucketUtc'
          yAxis: [
            'ReadOps'
            'WriteOps'
            'ListOps'
          ]
          seriesLabelSettings: [
            {
              seriesName: 'ReadOps'
              label: 'Read Ops'
              color: 'blue'
            }
            {
              seriesName: 'WriteOps'
              label: 'Write Ops'
              color: 'orange'
            }
            {
              seriesName: 'ListOps'
              label: 'List Ops'
              color: 'green'
            }
          ]
        }
      }
      name: 'sec9-daily-trend'
      customWidth: '55'
      conditionalVisibility: {
        parameterName: 'ActiveTab'
        comparison: 'isEqualTo'
        value: 'AccessAndBreakEven'
      }
    }
    {
      'type': 3
      content: {
        version: 'KqlItem/1.0'
        query: 'let WindowStart = {ObservationPeriod:start};\nlet WindowEnd = {ObservationPeriod:end};\nlet RequestedDays = max_of(0.0417, todouble(datetime_diff(\'second\', WindowEnd, WindowStart)) / 86400.0);\nlet NormalizationFloorDays = coalesce(todouble(\'{NormalizationFloorDays:escape}\'), 1.0);\nlet RawSub = \'{Subscription:escape}\';\nlet SubFilter = split(RawSub, \',\');\nlet FilterAllSubs = isempty(RawSub) or RawSub == \'*\' or RawSub == \'value::all\' or set_has_element(SubFilter, \'*\') or set_has_element(SubFilter, \'value::all\');\nlet RawAcct = tolower(\'{StorageAccount:escape}\');\nlet AcctFilter = split(RawAcct, \',\');\nlet FilterAllAccts = isempty(RawAcct) or RawAcct == \'*\' or RawAcct == \'value::all\' or set_has_element(AcctFilter, \'*\') or set_has_element(AcctFilter, \'value::all\');\nlet RawCont = \'{Container:escape}\';\nlet ContFilter = split(RawCont, \',\');\nlet FilterAllConts = isempty(RawCont) or RawCont == \'*\' or RawCont == \'value::all\' or set_has_element(ContFilter, \'*\') or set_has_element(ContFilter, \'value::all\');\nlet RawBlobSearch = trim(@\'["\\s]+\', \'{BlobFilter:escape}\');\nlet BlobSearch = iff(RawBlobSearch == \'<unset>\', \'\', RawBlobSearch);\nlet CurrentTierParam = iff(isempty(\'{CurrentTier:escape}\'), \'All\', \'{CurrentTier:escape}\');\nlet RecTierParam = iff(isempty(\'{RecommendedTier:escape}\'), \'All\', \'{RecommendedTier:escape}\');\nlet DefaultRedundancy = iff(isempty(\'{Redundancy:escape}\'), \'LRS\', \'{Redundancy:escape}\');\nlet ProjectionMonths = max_of(1.0, coalesce(todouble(\'{ProjectionMonths:escape}\'), 12.0));\nlet MinimumMonthlySavings = max_of(0.0, coalesce(todouble(\'{MinimumMonthlySavings:escape}\'), 1.0));\nlet MinimumSavingsPercent = max_of(0.0, coalesce(todouble(\'{MinimumSavingsPercent:escape}\'), 10.0));\nlet MinimumConfidence = iff(isempty(\'{MinimumConfidence:escape}\'), \'Medium\', \'{MinimumConfidence:escape}\');\nlet MaximumResults = max_of(1, coalesce(toint(\'{MaximumResults:escape}\'), 1000));\nlet IncludeArchive = (\'{IncludeArchive:escape}\' == \'true\');\nlet IncludeUnknownTier = (\'{IncludeUnknownTier:escape}\' != \'false\');\nlet IncludeFailedOperations = (\'{IncludeFailedOperations:escape}\' != \'false\');\nlet IncludeAssumedEstimates = (\'{IncludeAssumedEstimates:escape}\' == \'true\');\nlet AssumedBlobSizeGB = max_of(0.001, coalesce(todouble(\'{AssumedBlobSizeGB:escape}\'), 1.0));\nlet CapParts = split(\'{CustomCapRates:escape}\', \',\');\nlet RetParts = split(\'{CustomRetrRates:escape}\', \',\');\nlet OvHotCap  = todouble(tostring(CapParts[0]));\nlet OvCoolCap = todouble(tostring(CapParts[1]));\nlet OvColdCap = todouble(tostring(CapParts[2]));\nlet OvCoolRet = todouble(tostring(RetParts[0]));\nlet OvColdRet = todouble(tostring(RetParts[1]));\nlet ConfidenceRank = (c: string) { case(c == "High", 3, c == "Medium", 2, c == "Low", 1, 0) };\nlet MinConfRank = ConfidenceRank(MinimumConfidence);\nlet AccountMeta = print s = \'{AccountMetadataCompact:escape}\'\n    | mv-expand Entry = split(s, \';\') to typeof(string)\n    | where isnotempty(Entry) and Entry contains \'~\'\n    | extend p = split(Entry, \'~\')\n    | project _ResourceId = tolower(tostring(p[0])), ArgDefaultTier = tostring(p[1]), ArgSku = tostring(p[2]), ArgKind = tostring(p[3]), ArgIsHns = tobool(p[4]), ArgTenantId = tostring(p[5]);\nlet MakePortalResUrl = (tid: string, resPath: string, suffix: string) { strcat(iff(isnotempty(tid), strcat("https://portal.azure.com/#@", tid, "/resource"), "https://portal.azure.com/#resource"), resPath, suffix) };\nlet MakeContainerUrl = (tid: string, acctId: string, contName: string) { strcat(iff(isnotempty(tid), strcat("https://portal.azure.com/#@", tid, "/view"), "https://portal.azure.com/#view"), "/Microsoft_Azure_Storage/ContainerMenuBlade/~/overview/storageAccountId/", replace_string(acctId, "/", "%2F"), "/path/", contName) };\nlet PricingByRed = datatable(EffectiveRedundancy:string, HotCap:real, HotW:real, HotR:real, HotO:real, HotRet:real, ListPer10k:real, CoolCap:real, CoolW:real, CoolR:real, CoolO:real, CoolRet:real, CoolMinDays:real, ColdCap:real, ColdW:real, ColdR:real, ColdO:real, ColdRet:real, ColdMinDays:real, ArchCap:real, ArchW:real, ArchR:real, ArchO:real, ArchRet:real, ArchMinDays:real, ArchSupported:bool)\n[\n    "LRS", 0.0208,0.055, 0.0044,0.0044,0.0,0.055,  0.0152,0.10, 0.01,  0.0044,0.01,30.0, 0.0036,0.18, 0.10, 0.0044,0.03,90.0, 0.00099,0.11,5.50,0.0044,0.02,180.0,true,\n    "ZRS", 0.0260,0.0688,0.0055,0.0055,0.0,0.0688, 0.0190,0.125,0.0125,0.0055,0.01,30.0, 0.0045,0.225,0.125,0.0055,0.03,90.0, 0.0,    0.0, 0.0, 0.0,   0.0, 180.0,false,\n    "GRS", 0.0458,0.11,  0.0044,0.0044,0.0,0.11,   0.0254,0.20, 0.01,  0.0044,0.01,30.0, 0.0081,0.36, 0.10, 0.0044,0.03,90.0, 0.00299,0.21,5.50,0.0044,0.02,180.0,true\n]\n| extend HotCap = coalesce(OvHotCap, HotCap), CoolCap = coalesce(OvCoolCap, CoolCap), ColdCap = coalesce(OvColdCap, ColdCap), CoolRet = coalesce(OvCoolRet, CoolRet), ColdRet = coalesce(OvColdRet, ColdRet);\nlet EmptyLogs = datatable(TimeGenerated:datetime, _ResourceId:string, _SubscriptionId:string, AccountName:string, Category:string, OperationName:string, ObjectKey:string, Uri:string, StatusCode:string, StatusText:string, AccessTier:string, ContentLengthHeader:long, RequestBodySize:long, ResponseBodySize:long, _BilledSize:real)[];\nlet LiveEvents = union isfuzzy=true EmptyLogs, (\n    StorageBlobLogs\n    | where TimeGenerated between (WindowStart .. WindowEnd)\n    | project TimeGenerated, _ResourceId = tostring(split(tolower(tostring(_ResourceId)), "/blobservices/")[0]), _SubscriptionId = tolower(tostring(column_ifexists("_SubscriptionId", ""))), AccountName = tostring(AccountName), Category = tostring(Category), OperationName = tostring(OperationName), ObjectKey = tostring(ObjectKey), Uri = tostring(Uri), StatusCode = tostring(StatusCode), StatusText = tostring(StatusText), AccessTier = tostring(column_ifexists("AccessTier", "")), DestinationAccessTier = tostring(column_ifexists("DestinationAccessTier", "")), ContentLengthHeader = tolong(column_ifexists("ContentLengthHeader", long(0))), RequestBodySize = tolong(RequestBodySize), ResponseBodySize = tolong(ResponseBodySize), _BilledSize = todouble(column_ifexists("_BilledSize", real(1200.0)))\n);\nlet RawEvents = LiveEvents\n| extend SubscriptionId = iff(isnotempty(_SubscriptionId), _SubscriptionId, tostring(split(_ResourceId, "/")[2])), ResourceGroup = tostring(split(_ResourceId, "/")[4]), AccountName = iff(isnotempty(AccountName), AccountName, tostring(split(_ResourceId, "/")[8])), DestinationAccessTier = tostring(column_ifexists("DestinationAccessTier", ""))\n| where (FilterAllSubs or SubscriptionId in (SubFilter) or strcat("/subscriptions/", SubscriptionId) in (SubFilter)) and (FilterAllAccts or _ResourceId in (AcctFilter) or tolower(AccountName) in (AcctFilter));\nlet AccountSpan = RawEvents | summarize E = min(TimeGenerated), L = max(TimeGenerated) by _ResourceId | extend RawSpanDays = todouble(datetime_diff(\'second\', L, E)) / 86400.0 | extend ObservationDays = max_of(NormalizationFloorDays, RawSpanDays);\nlet ParsedAll = RawEvents\n| extend HasSasToken = (Uri has "sig="), CleanKey = trim(@\'["\\s]+\', ObjectKey), ParsedUri = parse_url(Uri)\n| extend ResTypeParam = tolower(tostring(ParsedUri.["Query Parameters"].restype)), FlushPositionBytes = tolong(ParsedUri.["Query Parameters"].position), RawNoSlash = trim_start("/", CleanKey)\n| extend RelPath = iff(isnotempty(RawNoSlash) and isnotempty(AccountName) and tolower(RawNoSlash) startswith strcat(tolower(AccountName), "/"), substring(RawNoSlash, strlen(AccountName) + 1), iff(tolower(RawNoSlash) == tolower(AccountName), "", iff(isnotempty(RawNoSlash), RawNoSlash, trim_start("/", tostring(ParsedUri.Path)))))\n| extend SlashIdx = indexof(RelPath, "/")\n| extend RawContainer = iff(SlashIdx < 0, RelPath, substring(RelPath, 0, SlashIdx)), RawBlob = iff(SlashIdx < 0, "", substring(RelPath, SlashIdx + 1))\n| extend IsAccountOp = isempty(RawContainer) or OperationName in ("ListContainers","ListFilesystems","GetAccountInformation","GetBlobServiceProperties","SetBlobServiceProperties","GetBlobServiceStats","GetUserDelegationKey")\n| extend ContainerName = iff(IsAccountOp, "", url_decode(RawContainer))\n| where FilterAllConts or IsAccountOp or ContainerName in (ContFilter)\n| extend IsContainerOp = IsAccountOp or isempty(RawBlob) or ResTypeParam in ("container", "filesystem") or OperationName in ("ListBlobs","CreateContainer","DeleteContainer","RestoreContainer","FindBlobsByTags","ListFilesystemDir","ListFilesystemFile","GetContainerProperties","GetContainerMetadata","GetContainerACL","SetContainerMetadata","SetContainerACL","GetContainerServiceMetadata","SetContainerServiceMetadata","CreateFilesystem","DeleteFilesystem","GetFilesystemProperties","SetFilesystemProperties")\n| extend BlobPath = iff(IsContainerOp, "", url_decode(RawBlob))\n| where isempty(BlobSearch) or IsContainerOp or BlobPath contains BlobSearch\n| extend BillingCategory = case(\n    OperationName in ("GetBlob","QueryBlobContents","ReadFile","GetFileProperties","GetPathStatus","GetPathAccessControl"), "Read",\n    OperationName in ("PutBlob","PutBlobFromURL","PutBlock","PutBlockFromURL","PutBlockList","AppendBlock","AppendBlockThroughCopy","SealBlob","PutPage","CopyBlob","CopyBlobFromURL","UndeleteBlob","CreateFilesystem","SetFilesystemProperties","CreatePathFile","CreatePathDir","AppendFile","FlushFile","SetFileProperties","SetPathAccessControl","SetPathAccessControlRecursive","RenamePathFile","RenamePathDir"), "Write",\n    OperationName in ("ListBlobs","ListContainers","CreateContainer","RestoreContainer","FindBlobsByTags","ListFilesystems","ListFilesystemDir","ListFilesystemFile"), "List",\n    OperationName in ("GetBlobProperties","GetBlobMetadata","GetBlobTags","GetBlockList","SetBlobProperties","SetBlobMetadata","SetBlobTags","SetBlobExpiry","SnapshotBlob","AcquireBlobLease","RenewBlobLease","ReleaseBlobLease","BreakBlobLease","ChangeBlobLease","LeaseFile","AbortCopyBlob","IncrementalCopyBlob","GetAccountInformation","GetBlobServiceProperties","SetBlobServiceProperties","GetBlobServiceStats","GetUserDelegationKey","BlobPreflightRequest","GetContainerProperties","GetContainerMetadata","GetContainerACL","SetContainerMetadata","SetContainerACL","GetFilesystemProperties","AcquireContainerLease","RenewContainerLease","ReleaseContainerLease","BreakContainerLease","ChangeContainerLease","GetContainerServiceMetadata","SetContainerServiceMetadata"), "Other",\n    OperationName == "SetBlobTier", "TierChange",\n    OperationName in ("DeleteBlob","DeleteContainer","DeleteFile","DeleteDirectory","DeleteFilesystem"), "Free",\n    "Unclassified")\n| extend CountsRetrievalBytes = OperationName in ("GetBlob","QueryBlobContents","ReadFile")\n| extend IsSuccess = StatusCode in ("200", "201", "202", "204", "206", "304") or StatusText in~ ("Success", "PartialContent")\n| extend IsBillableOp = BillingCategory != "Free" and (IsSuccess or (IncludeFailedOperations and StatusCode startswith "4" and not(StatusCode in ("401", "403"))));\nlet BlobScoped = ParsedAll\n| where isnotempty(BlobPath) and not(ContainerName in ("$logs", "$blobchangefeed"))\n| extend BlobId = strcat(_ResourceId, "|", ContainerName, "|", BlobPath), UploadBytes = iff(ContentLengthHeader > 0, ContentLengthHeader, coalesce(RequestBodySize, long(0))), ExplicitBlobTier = iff(IsSuccess and OperationName in ("SetBlobTier","PutBlob","PutBlockList","CopyBlob","CopyBlobFromURL","FlushFile") and isnotempty(AccessTier), AccessTier, DestinationAccessTier)\n| extend PutBlobTs = iff(StatusCode == "201" and OperationName == "PutBlob" and UploadBytes > 0, TimeGenerated, datetime(1970-01-01)), PutBlobVal = iff(StatusCode == "201" and OperationName == "PutBlob" and UploadBytes > 0, UploadBytes, long(null)), FullReadTs = iff(StatusCode == "200" and StatusText !~ "PartialContent" and OperationName in ("GetBlob", "ReadFile") and ResponseBodySize > 0, TimeGenerated, datetime(1970-01-01)), FullReadVal = iff(StatusCode == "200" and StatusText !~ "PartialContent" and OperationName in ("GetBlob", "ReadFile") and ResponseBodySize > 0, ResponseBodySize, long(null)), FlushPosTs = iff(StatusCode in ("200", "201") and OperationName == "FlushFile" and FlushPositionBytes > 0, TimeGenerated, datetime(1970-01-01)), FlushPosVal = iff(StatusCode in ("200", "201") and OperationName == "FlushFile" and FlushPositionBytes > 0, FlushPositionBytes, long(null)), LogTierTs = iff(IsSuccess and isnotempty(AccessTier), TimeGenerated, datetime(1970-01-01)), LogTierVal = iff(IsSuccess and isnotempty(AccessTier), AccessTier, ""), DestTierTs = iff(IsSuccess and isnotempty(ExplicitBlobTier), TimeGenerated, datetime(1970-01-01)), DestTierVal = iff(IsSuccess and isnotempty(ExplicitBlobTier), ExplicitBlobTier, "");\nlet BlobAgg = BlobScoped\n| summarize SuccessfulOpCount = countif(IsSuccess), LastObservedRead = maxif(TimeGenerated, IsSuccess and BillingCategory == "Read"), LastObservedWrite = maxif(TimeGenerated, IsSuccess and BillingCategory == "Write"), ReadOps = countif(IsBillableOp and BillingCategory == "Read"), WriteOps = countif(IsBillableOp and BillingCategory == "Write"), OtherOps = countif(IsBillableOp and BillingCategory in ("Other", "TierChange", "Unclassified")), UnclassifiedOps = countif(BillingCategory == "Unclassified"), ReadBytes = sumif(coalesce(ResponseBodySize, long(0)), IsSuccess and CountsRetrievalBytes), LastDeleteTime = maxif(TimeGenerated, IsSuccess and OperationName in ("DeleteBlob", "DeleteFile")), LastMutatingWriteTime = maxif(TimeGenerated, IsSuccess and OperationName in ("PutBlob","PutBlobFromURL","PutBlockList","AppendBlock","AppendBlockThroughCopy","PutPage","CopyBlob","CopyBlobFromURL","FlushFile","RenamePathFile")), LastTierEntryOrWriteTime = maxif(TimeGenerated, IsSuccess and OperationName in ("PutBlob","PutBlobFromURL","PutBlockList","CopyBlob","CopyBlobFromURL","FlushFile","SetBlobTier")), LastPutBlobTime = maxif(TimeGenerated, StatusCode == "201" and OperationName == "PutBlob" and UploadBytes > 0), arg_max(PutBlobTs, PutBlobVal), LastFullReadTime = maxif(TimeGenerated, StatusCode == "200" and StatusText !~ "PartialContent" and OperationName in ("GetBlob", "ReadFile") and ResponseBodySize > 0), arg_max(FullReadTs, FullReadVal), LastFlushPosTime = maxif(TimeGenerated, StatusCode in ("200", "201") and OperationName == "FlushFile" and FlushPositionBytes > 0), arg_max(FlushPosTs, FlushPosVal), LastBlockCommitTime = maxif(TimeGenerated, StatusCode in ("200", "201") and OperationName in ("PutBlockList", "FlushFile")), BlockCommitCount = countif(StatusCode in ("200", "201") and OperationName in ("PutBlockList", "FlushFile")), HasPutBlockFromUrl = countif(IsSuccess and OperationName == "PutBlockFromURL") > 0, HasAppendOrPage = countif(IsSuccess and OperationName in ("AppendBlock","AppendBlockThroughCopy","SealBlob","PutPage")) > 0, LastSetBlobTierTime = maxif(TimeGenerated, IsSuccess and OperationName == "SetBlobTier"), arg_max(LogTierTs, LogTierVal), arg_max(DestTierTs, DestTierVal) by BlobId, _ResourceId, SubscriptionId, ResourceGroup, AccountName, ContainerName, BlobPath;\nlet BlockSums = BlobScoped | where StatusCode in ("200", "201", "202") and OperationName in ("PutBlock", "AppendFile") | join kind=inner (BlobAgg | where isnotnull(LastBlockCommitTime) | project BlobId, LastBlockCommitTime) on BlobId | where TimeGenerated <= LastBlockCommitTime | summarize BlockSessionBytes = sum(UploadBytes) by BlobId;\nlet ScoredBlobs = BlobAgg\n| where SuccessfulOpCount > 0\n| join kind=leftouter BlockSums on BlobId | join kind=leftouter AccountSpan on _ResourceId | join kind=leftouter AccountMeta on _ResourceId\n| where not(isnotnull(LastDeleteTime) and (isnull(LastMutatingWriteTime) or LastDeleteTime > LastMutatingWriteTime))\n| extend EffectiveRedundancy = case(ArgSku has "ZRS", "ZRS", ArgSku has "GRS", "GRS", ArgSku has "LRS", "LRS", DefaultRedundancy), IsUnsupportedConfig = (ArgSku startswith "Premium" or LogTierVal =~ "Premium" or ArgKind =~ "Storage" or HasAppendOrPage)\n| extend ValidPutBlob = isnotnull(LastPutBlobTime) and (isnull(LastMutatingWriteTime) or LastPutBlobTime >= LastMutatingWriteTime), ValidFullRead = isnotnull(LastFullReadTime) and (isnull(LastMutatingWriteTime) or LastFullReadTime >= LastMutatingWriteTime), ValidFlushPos = isnotnull(LastFlushPosTime) and (isnull(LastMutatingWriteTime) or LastFlushPosTime >= LastMutatingWriteTime), ValidBlockSession = isnotnull(LastBlockCommitTime) and coalesce(BlockSessionBytes, long(0)) > 0 and BlockCommitCount == 1 and not(HasPutBlockFromUrl) and (isnull(LastMutatingWriteTime) or LastBlockCommitTime >= LastMutatingWriteTime)\n| extend SizeBytes = case(ValidFullRead and ValidPutBlob and LastFullReadTime >= LastPutBlobTime, todouble(FullReadVal), ValidPutBlob, todouble(PutBlobVal), ValidFullRead, todouble(FullReadVal), ValidFlushPos, todouble(FlushPosVal), ValidBlockSession, todouble(BlockSessionBytes), IncludeAssumedEstimates, round(AssumedBlobSizeGB * exp2(30), 0), real(null))\n| extend SizeEstimationMethod = case(ValidFullRead and ValidPutBlob and LastFullReadTime >= LastPutBlobTime, "FullGetBlob200", ValidPutBlob, "FullPutBlob201", ValidFullRead, "FullGetBlob200", ValidFlushPos, "ADLSFlushPosition", ValidBlockSession, "BlockUploadSessionSum", IncludeAssumedEstimates, "UserAssumedSize", "Unknown")\n| extend SizeConf = case(SizeEstimationMethod in ("FullGetBlob200","FullPutBlob201","ADLSFlushPosition"), "High", SizeEstimationMethod == "BlockUploadSessionSum", "Medium", SizeEstimationMethod == "UserAssumedSize", "Low", "Insufficient Data")\n| extend HasUnresolvedSetBlobTier = isnotnull(LastSetBlobTierTime) and isempty(DestTierVal) and (isnull(LastMutatingWriteTime) or LastSetBlobTierTime > LastMutatingWriteTime)\n| extend ObservedTier = case(IsUnsupportedConfig, "Premium", DestTierVal in~ ("Hot","Cool","Cold","Archive"), strcat(toupper(substring(DestTierVal,0,1)), tolower(substring(DestTierVal,1))), HasUnresolvedSetBlobTier, "Unknown", LogTierVal in~ ("Hot","Cool","Cold","Archive"), strcat(toupper(substring(LogTierVal,0,1)), tolower(substring(LogTierVal,1))), ArgDefaultTier in~ ("Hot","Cool","Cold"), strcat(toupper(substring(ArgDefaultTier,0,1)), tolower(substring(ArgDefaultTier,1))), "Unknown")\n| extend TierConf = case(isnotempty(DestTierVal) or (not(HasUnresolvedSetBlobTier) and isnotempty(ArgDefaultTier) and LogTierVal =~ ArgDefaultTier), "High", not(HasUnresolvedSetBlobTier) and ObservedTier in ("Hot","Cool","Cold"), "Medium", "Insufficient Data")\n| where IncludeUnknownTier or ObservedTier != "Unknown"\n| join kind=leftouter PricingByRed on EffectiveRedundancy\n| extend SizeGB = SizeBytes / exp2(30), Factor = 30.4375 / coalesce(ObservationDays, RequestedDays)\n| extend pR = todouble(ReadOps)*Factor, pW = todouble(WriteOps)*Factor, pO = todouble(OtherOps)*Factor, pRetGB = (todouble(ReadBytes)/exp2(30))*Factor\n| extend HotCost = iff(isnull(SizeGB), real(null), (SizeGB*HotCap)+((pR/10000.0)*HotR)+((pW/10000.0)*HotW)+((pO/10000.0)*HotO)+(pRetGB*HotRet)), CoolCost = iff(isnull(SizeGB), real(null), (SizeGB*CoolCap)+((pR/10000.0)*CoolR)+((pW/10000.0)*CoolW)+((pO/10000.0)*CoolO)+(pRetGB*CoolRet)), ColdCost = iff(isnull(SizeGB), real(null), (SizeGB*ColdCap)+((pR/10000.0)*ColdR)+((pW/10000.0)*ColdW)+((pO/10000.0)*ColdO)+(pRetGB*ColdRet)), ArchElig = IncludeArchive and coalesce(ArchSupported, false) and not(IsUnsupportedConfig)\n| extend ArchCost = iff(not(ArchElig) or isnull(SizeGB), real(null), (SizeGB*ArchCap)+((pR/10000.0)*ArchR)+((pW/10000.0)*ArchW)+((pO/10000.0)*ArchO)+(pRetGB*ArchRet))\n| extend CurrentCost = case(ObservedTier=="Hot", HotCost, ObservedTier=="Cool", CoolCost, ObservedTier=="Cold", ColdCost, ObservedTier=="Archive", ArchCost, real(null)), SrcRank = case(ObservedTier=="Hot", 1, ObservedTier=="Cool", 2, ObservedTier=="Cold", 3, ObservedTier=="Archive", 4, 0)\n| extend SrcMinRet = case(ObservedTier=="Cool" and ArgKind !~ "BlobStorage", CoolMinDays, ObservedTier=="Cold" and ArgKind !~ "BlobStorage", ColdMinDays, ObservedTier=="Archive", ArchMinDays, 0.0), SrcCap = case(ObservedTier=="Cool", CoolCap, ObservedTier=="Cold", ColdCap, ObservedTier=="Archive", ArchCap, 0.0), SrcRead10k = case(ObservedTier=="Hot", HotR, ObservedTier=="Cool", CoolR, ObservedTier=="Cold", ColdR, ObservedTier=="Archive", ArchR, 0.0), SrcRetrGB = case(ObservedTier=="Cool", CoolRet, ObservedTier=="Cold", ColdRet, ObservedTier=="Archive", ArchRet, 0.0)\n| extend DaysInTier = iff(isnotnull(LastTierEntryOrWriteTime), todouble(datetime_diff(\'second\', WindowEnd, LastTierEntryOrWriteTime))/86400.0, real(null))\n| extend EarlyDelDays = case(SrcMinRet <= 0.0, 0.0, isnotnull(DaysInTier), max_of(0.0, SrcMinRet - DaysInTier), 0.0), HasUnprovenEarlyDel = SrcMinRet > 0.0 and isnull(DaysInTier) and coalesce(RawSpanDays, 0.0) < SrcMinRet\n| extend EarlyPenalty = iff(isnull(SizeGB), 0.0, (EarlyDelDays / 30.4375) * SrcCap * SizeGB)\n| extend tHot = iff(ObservedTier=="Hot" or SrcRank==0 or isnull(SizeGB), 0.0, (SrcRead10k/10000.0)+(SizeGB*SrcRetrGB)+EarlyPenalty), tCool = iff(ObservedTier=="Cool" or SrcRank==0 or isnull(SizeGB), 0.0, iff(2 > SrcRank, (CoolW/10000.0)+EarlyPenalty, (SrcRead10k/10000.0)+(SizeGB*SrcRetrGB)+EarlyPenalty)), tCold = iff(ObservedTier=="Cold" or SrcRank==0 or isnull(SizeGB), 0.0, iff(3 > SrcRank, (ColdW/10000.0)+EarlyPenalty, (SrcRead10k/10000.0)+(SizeGB*SrcRetrGB)+EarlyPenalty)), tArch = iff(not(ArchElig) or ObservedTier=="Archive" or SrcRank==0 or isnull(SizeGB), 0.0, (ArchW/10000.0)+EarlyPenalty)\n| extend nHot = iff(ObservedTier=="Hot" or isnull(CurrentCost), real(-1e9), ((CurrentCost-HotCost)*ProjectionMonths)-tHot), nCool = iff(ObservedTier=="Cool" or isnull(CurrentCost), real(-1e9), ((CurrentCost-CoolCost)*ProjectionMonths)-tCool), nCold = iff(ObservedTier=="Cold" or isnull(CurrentCost), real(-1e9), ((CurrentCost-ColdCost)*ProjectionMonths)-tCold), nArch = iff(not(ArchElig) or ObservedTier=="Archive" or isnull(CurrentCost), real(-1e9), ((CurrentCost-ArchCost)*ProjectionMonths)-tArch)\n| extend BestNet = max_of(nHot, nCool, nCold, nArch)\n| extend BestTier = case(BestNet <= 0.0, ObservedTier, BestNet == nHot, "Hot", BestNet == nCool, "Cool", BestNet == nCold, "Cold", BestNet == nArch, "Archive", ObservedTier), LowestScenarioTier = case(isnull(SizeGB), "Unknown", HotCost <= CoolCost and HotCost <= ColdCost, "Hot", CoolCost <= HotCost and CoolCost <= ColdCost, "Cool", "Cold")\n| extend RecommendationConfidence = case(IsUnsupportedConfig, "Low", isnull(SizeGB), "Insufficient Data", ObservedTier == "Unknown" or SizeEstimationMethod == "UserAssumedSize", "Low", SizeConf == "High" and TierConf == "High" and coalesce(RawSpanDays, 0.0) >= 14.0 and not(HasUnprovenEarlyDel) and UnclassifiedOps == 0, "High", SizeConf in ("High","Medium") and TierConf in ("High","Medium"), "Medium", "Low")\n| extend CandCost = case(BestTier=="Hot", HotCost, BestTier=="Cool", CoolCost, BestTier=="Cold", ColdCost, BestTier=="Archive", ArchCost, CurrentCost), CandTrans = case(BestTier=="Hot", tHot, BestTier=="Cool", tCool, BestTier=="Cold", tCold, BestTier=="Archive", tArch, 0.0)\n| extend mSav = iff(isnull(CurrentCost), 0.0, CurrentCost - CandCost), mPct = iff(isnull(CurrentCost) or CurrentCost <= 0.0, 0.0, ((CurrentCost - CandCost) / CurrentCost) * 100.0)\n| extend Eligible = not(IsUnsupportedConfig) and isnotnull(SizeGB) and ObservedTier in ("Hot","Cool","Cold","Archive") and SizeEstimationMethod != "UserAssumedSize" and BestTier != ObservedTier and mSav >= MinimumMonthlySavings and mPct >= MinimumSavingsPercent and BestNet > 0.0 and ConfidenceRank(RecommendationConfidence) >= MinConfRank\n| extend RecommendedTier = case(IsUnsupportedConfig, ObservedTier, isnull(SizeGB), "Insufficient Data", ObservedTier == "Unknown" or SizeEstimationMethod == "UserAssumedSize", strcat(LowestScenarioTier, " (Scenario)"), Eligible, BestTier, ObservedTier)\n| extend DstRank = case(RecommendedTier=="Hot", 1, RecommendedTier=="Cool", 2, RecommendedTier=="Cold", 3, RecommendedTier=="Archive", 4, SrcRank)\n| extend RecommendationCategory = case(IsUnsupportedConfig, "Unsupported", isnull(SizeGB), "Insufficient Data", ObservedTier == "Unknown" or SizeEstimationMethod == "UserAssumedSize", "Scenario Only", Eligible and DstRank > SrcRank, "Down-Tiering", Eligible and DstRank < SrcRank, "Up-Tiering", "Retain Current Tier")\n| extend RecommendedEstimatedCost = iff(Eligible, CandCost, CurrentCost), RecurringMonthlySavings = iff(Eligible, mSav, 0.0), OneTimeTransitionCost = iff(Eligible, CandTrans, 0.0), ProjectedNetSavings = iff(Eligible, BestNet, 0.0)\n| extend SavingsPercentage = iff(Eligible and CurrentCost > 0.0, (RecurringMonthlySavings / CurrentCost) * 100.0, 0.0), PaybackMonths = iff(Eligible and RecurringMonthlySavings > 0.0, round(OneTimeTransitionCost / RecurringMonthlySavings, 2), real(null))\n| extend RemediationCli = iff(Eligible, strcat("az storage blob set-tier --account-name ", AccountName, " --container-name \\"", ContainerName, "\\" --name \\"", BlobPath, "\\" --tier ", RecommendedTier, " --auth-mode login"), "No tier change recommended")\n| extend RecommendationReason = case(IsUnsupportedConfig, "Unsupported configuration: Premium block blob, GPv1, or Append/Page blob does not support online SetBlobTier.", isnull(SizeGB), "Insufficient data because complete blob size could not be established from observed transactions.", ObservedTier == "Unknown", strcat("Scenario only: current tier unconfirmed; ", LowestScenarioTier, " has lowest hypothetical operating cost."), SizeEstimationMethod == "UserAssumedSize", strcat("Scenario only using assumed size; ", LowestScenarioTier, " is lowest cost."), RecommendationCategory == "Down-Tiering", strcat("Move from ", ObservedTier, " to ", RecommendedTier, " because observed retrieval activity (", tostring(round(pRetGB, 3)), " GiB/mo) is low and capacity savings exceed additional transaction and retrieval costs."), RecommendationCategory == "Up-Tiering", strcat("Move from ", ObservedTier, " to ", RecommendedTier, " because historical retrieval volume (", tostring(round(pRetGB, 2)), " GiB/mo) produces higher operating costs in ", ObservedTier, " than in ", RecommendedTier, "."), BestTier != ObservedTier and BestNet <= 0.0 and mSav > 0.0, strcat("Retain ", ObservedTier, " because one-time transition/early-deletion charges ($", tostring(round(CandTrans, 2)), ") exceed ", tostring(ProjectionMonths), "-month gross savings."), strcat("Retain ", ObservedTier, " because alternative tiers do not provide sufficient projected net savings."))\n| where (CurrentTierParam == "All" or ObservedTier == CurrentTierParam) and (RecTierParam == "All" or RecommendedTier startswith RecTierParam);\nScoredBlobs\n| extend DaysSinceRead = iff(isnull(LastObservedRead), real(null), todouble(datetime_diff(\'second\', WindowEnd, LastObservedRead)) / 86400.0)\n| extend InactivityBucket = case(\n    isnull(DaysSinceRead), "7. No Read Observed in Window",\n    DaysSinceRead <= 7.0,  "1. 0 to 7 days",\n    DaysSinceRead <= 30.0, "2. 8 to 30 days",\n    DaysSinceRead <= 60.0, "3. 31 to 60 days",\n    DaysSinceRead <= 90.0, "4. 61 to 90 days",\n    DaysSinceRead <= 180.0,"5. 91 to 180 days",\n    "6. More than 180 days"\n)\n| summarize ObservedBlobs = count(), EstimatedCapacityGiB = round(sum(coalesce(SizeGB, 0.0)), 4) by InactivityBucket\n| order by InactivityBucket asc'
        size: 0
        title: 'Observed Blob Read-Inactivity Distribution'
        timeContextFromParameter: 'ObservationPeriod'
        queryType: 0
        resourceType: 'microsoft.operationalinsights/workspaces'
        crossComponentResources: [
          '{Workspace}'
        ]
        visualization: 'table'
        showExportToExcel: true
        gridSettings: {
          formatters: [
            {
              columnMatch: '^(RecurringMonthlySavings|MonthlySavings|ProjectedNetSavings|ProjectedAnnualNetSavings|MonthlyDelta)$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'colors'
                thresholdsGrid: [
                  {
                    operator: '>'
                    thresholdValue: '0'
                    representation: 'green'
                  }
                  {
                    operator: '<'
                    thresholdValue: '0'
                    representation: 'redBright'
                  }
                  {
                    operator: 'Default'
                    representation: 'gray'
                  }
                ]
              }
              numberFormat: {
                unit: 0
                options: {
                  style: 'currency'
                  currency: 'USD'
                  minimumFractionDigits: 2
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^(CurrentMonthlyRetrievalCharges|OneTimeTransitionCost|TransitionCost)$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'colors'
                thresholdsGrid: [
                  {
                    operator: '>'
                    thresholdValue: '5'
                    representation: 'redBright'
                  }
                  {
                    operator: '>'
                    thresholdValue: '0.01'
                    representation: 'orange'
                  }
                  {
                    operator: 'Default'
                    representation: 'blue'
                  }
                ]
              }
              numberFormat: {
                unit: 0
                options: {
                  style: 'currency'
                  currency: 'USD'
                  minimumFractionDigits: 2
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^(CurrentMonthlyCost|OptimizedMonthlyCost|RecommendedMonthlyCost|CurrentEstimatedCost|RecommendedEstimatedCost|EstimatedHotCost|EstimatedCoolCost|EstimatedColdCost|WarmerMonthlyCost|ColderMonthlyCost)$'
              formatter: 0
              numberFormat: {
                unit: 0
                options: {
                  style: 'currency'
                  currency: 'USD'
                  minimumFractionDigits: 2
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^(CapacityPerGiBMonth|RetrievalPerGiB|ReadPer10k|WritePer10k|ListPer10k|OtherPer10k)$'
              formatter: 0
              numberFormat: {
                unit: 0
                options: {
                  style: 'currency'
                  currency: 'USD'
                  minimumFractionDigits: 4
                  maximumFractionDigits: 5
                }
              }
            }
            {
              columnMatch: '^(ObservedCapacityGiB|EstimatedCapacityGiB|EstimatedSizeGiB|MonthlyReadGiB|MonthlyRetrievedGiB|BreakEvenRetrievalGiB|SimulatedRetrievalGiB|RetrievedGiB)$'
              formatter: 0
              numberFormat: {
                unit: 0
                options: {
                  style: 'decimal'
                  useGrouping: true
                  minimumFractionDigits: 2
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^(SavingsPercentage|CoveragePct)$'
              formatter: 0
              numberFormat: {
                unit: 1
                options: {
                  style: 'decimal'
                  minimumFractionDigits: 1
                  maximumFractionDigits: 1
                }
              }
            }
            {
              columnMatch: '^(PaybackMonths|DaysSinceLastRead|ObservedSpanDays|RequestedDays)$'
              formatter: 0
              numberFormat: {
                unit: 0
                options: {
                  style: 'decimal'
                  useGrouping: true
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^(Blobs|ObservedBlobs|DownTier|UpTier|HighConf|ExcludedOrUnknown|ReadOps|WriteOps|ListOps|MonthlyReadOps|MonthlyWriteOps|MatchingBlobs|RowLimit|MinRetentionDays|TotalTransactions|UnknownSizeBlobs|UnknownTierBlobs|UnclassifiedTransactions|UnsupportedBlobs|SasTokensScrubbed|Transactions|Successful|Billable)$'
              formatter: 0
              numberFormat: {
                unit: 0
                options: {
                  style: 'decimal'
                  useGrouping: true
                  maximumFractionDigits: 0
                }
              }
            }
            {
              columnMatch: '^(CurrentTier|ObservedCurrentTier|RecommendedTier|Tier|EconomicalWinner|DefaultTier)$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'colors'
                thresholdsGrid: [
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Hot'
                    representation: 'orange'
                  }
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Cool'
                    representation: 'lightBlue'
                  }
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Cold'
                    representation: 'blue'
                  }
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Archive'
                    representation: 'purple'
                  }
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Premium'
                    representation: 'magenta'
                  }
                  {
                    operator: 'Default'
                    representation: 'gray'
                  }
                ]
              }
            }
            {
              columnMatch: '^(RecommendationConfidence|Confidence|CoverageConfidence)$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'icons'
                thresholdsGrid: [
                  {
                    operator: '=='
                    thresholdValue: 'High'
                    representation: 'success'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Medium'
                    representation: 'warning'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Low'
                    representation: 'orange'
                  }
                  {
                    operator: 'Default'
                    representation: 'unknown'
                  }
                ]
              }
            }
            {
              columnMatch: '^RecommendationCategory$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'colors'
                thresholdsGrid: [
                  {
                    operator: '=='
                    thresholdValue: 'Down-Tiering'
                    representation: 'green'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Up-Tiering'
                    representation: 'green'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Retain Current Tier'
                    representation: 'blue'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Scenario Only'
                    representation: 'orange'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Unsupported'
                    representation: 'redBright'
                  }
                  {
                    operator: 'Default'
                    representation: 'gray'
                  }
                ]
              }
            }
            {
              columnMatch: '^Supported$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'icons'
                thresholdsGrid: [
                  {
                    operator: '=='
                    thresholdValue: 'Supported'
                    representation: 'success'
                  }
                  {
                    operator: 'Default'
                    representation: 'disabled'
                  }
                ]
              }
            }
            {
              columnMatch: '^CompletenessStatus$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'icons'
                thresholdsGrid: [
                  {
                    operator: 'startsWith'
                    thresholdValue: 'COMPLETE'
                    representation: 'success'
                  }
                  {
                    operator: 'Default'
                    representation: 'warning'
                  }
                ]
              }
            }
            {
              columnMatch: '^(LastObservedRead|LastObservedWrite|EarliestLogUtc|LatestLogUtc)$'
              formatter: 6
              dateFormat: {
                showUtcTime: true
                formatName: 'shortDateTimePattern'
              }
            }
            {
              columnMatch: '^StorageAccountResourceId$'
              formatter: 13
              formatOptions: {
                linkColumn: 'AccountPortalUrl'
                linkTarget: 'Url'
                showIcon: true
              }
            }
            {
              columnMatch: '^(AccountPortalUrl|ContainerPortalUrl|RgPortalUrl|SubPortalUrl)$'
              formatter: 5
            }
          ]
          labelSettings: [
            {
              columnId: 'StorageAccountResourceId'
              label: 'Storage Account'
            }
            {
              columnId: 'Container'
              label: 'Container'
            }
            {
              columnId: 'BlobPath'
              label: 'Blob Path'
            }
            {
              columnId: 'AccountSku'
              label: 'Account SKU'
            }
            {
              columnId: 'DefaultTier'
              label: 'Default Tier'
            }
            {
              columnId: 'UsedCapacityBytes'
              label: 'Used Capacity (Avg)'
            }
            {
              columnId: 'TotalTransactions'
              label: 'Total Transactions'
            }
            {
              columnId: 'CurrentTier'
              label: 'Current Tier'
            }
            {
              columnId: 'ObservedCurrentTier'
              label: 'Current Tier'
            }
            {
              columnId: 'RecommendedTier'
              label: 'Recommended Tier'
            }
            {
              columnId: 'RecommendationCategory'
              label: 'Action Category'
            }
            {
              columnId: 'Blobs'
              label: 'Active Blobs'
            }
            {
              columnId: 'ObservedBlobs'
              label: 'Active Blobs'
            }
            {
              columnId: 'ObservedCapacityGiB'
              label: 'Capacity (GiB)'
            }
            {
              columnId: 'EstimatedCapacityGiB'
              label: 'Capacity (GiB)'
            }
            {
              columnId: 'EstimatedSizeGiB'
              label: 'Size (GiB)'
            }
            {
              columnId: 'SizeEstimationMethod'
              label: 'Size Method'
            }
            {
              columnId: 'MonthlyReadGiB'
              label: 'Monthly Read (GiB)'
            }
            {
              columnId: 'MonthlyRetrievedGiB'
              label: 'Monthly Read (GiB)'
            }
            {
              columnId: 'MonthlyReadOps'
              label: 'Monthly Read Ops'
            }
            {
              columnId: 'MonthlyWriteOps'
              label: 'Monthly Write Ops'
            }
            {
              columnId: 'ReadOps'
              label: 'Read Ops'
            }
            {
              columnId: 'WriteOps'
              label: 'Write Ops'
            }
            {
              columnId: 'ListOps'
              label: 'List Ops'
            }
            {
              columnId: 'CurrentMonthlyCost'
              label: 'Current ($/mo)'
            }
            {
              columnId: 'CurrentEstimatedCost'
              label: 'Current ($/mo)'
            }
            {
              columnId: 'OptimizedMonthlyCost'
              label: 'Optimized ($/mo)'
            }
            {
              columnId: 'RecommendedMonthlyCost'
              label: 'Recommended ($/mo)'
            }
            {
              columnId: 'RecommendedEstimatedCost'
              label: 'Recommended ($/mo)'
            }
            {
              columnId: 'MonthlySavings'
              label: 'Savings ($/mo)'
            }
            {
              columnId: 'RecurringMonthlySavings'
              label: 'Savings ($/mo)'
            }
            {
              columnId: 'MonthlyDelta'
              label: 'Monthly Savings ($/mo)'
            }
            {
              columnId: 'SavingsPercentage'
              label: 'Savings (%)'
            }
            {
              columnId: 'TransitionCost'
              label: 'Transition ($)'
            }
            {
              columnId: 'OneTimeTransitionCost'
              label: 'Transition ($)'
            }
            {
              columnId: 'CurrentMonthlyRetrievalCharges'
              label: 'Retrieval Bleed ($/mo)'
            }
            {
              columnId: 'ProjectedNetSavings'
              label: 'Net Savings ($)'
            }
            {
              columnId: 'ProjectedAnnualNetSavings'
              label: 'Net Savings ($)'
            }
            {
              columnId: 'PaybackMonths'
              label: 'Payback (Mo)'
            }
            {
              columnId: 'Confidence'
              label: 'Confidence'
            }
            {
              columnId: 'RecommendationConfidence'
              label: 'Confidence'
            }
            {
              columnId: 'CoverageConfidence'
              label: 'Coverage Confidence'
            }
            {
              columnId: 'RecommendedTierMix'
              label: 'Recommended Tier Mix'
            }
            {
              columnId: 'EstimatedHotCost'
              label: 'Hot ($/mo)'
            }
            {
              columnId: 'EstimatedCoolCost'
              label: 'Cool ($/mo)'
            }
            {
              columnId: 'EstimatedColdCost'
              label: 'Cold ($/mo)'
            }
            {
              columnId: 'LastObservedRead'
              label: 'Last Read (UTC)'
            }
            {
              columnId: 'LastObservedWrite'
              label: 'Last Write (UTC)'
            }
            {
              columnId: 'DaysSinceLastRead'
              label: 'Days Since Read'
            }
            {
              columnId: 'DownTier'
              label: 'Down-Tier Blobs'
            }
            {
              columnId: 'UpTier'
              label: 'Up-Tier Blobs'
            }
            {
              columnId: 'HighConf'
              label: 'High Confidence'
            }
            {
              columnId: 'ExcludedOrUnknown'
              label: 'Excluded / Unknown'
            }
            {
              columnId: 'ResourceGroup'
              label: 'Resource Group'
            }
            {
              columnId: 'Subscription'
              label: 'Subscription'
            }
            {
              columnId: 'RecommendationReason'
              label: 'Recommendation Rationale'
            }
            {
              columnId: 'RemediationCli'
              label: 'CLI Remediation Preview (Read-Only)'
            }
            {
              columnId: 'LifecyclePolicySnippet'
              label: 'Lifecycle Rule JSON (Read-Only Preview)'
            }
            {
              columnId: 'Component'
              label: 'Cost Component'
            }
            {
              columnId: 'MatchingBlobs'
              label: 'Matching Blobs'
            }
            {
              columnId: 'RowLimit'
              label: 'Row Limit'
            }
            {
              columnId: 'CompletenessStatus'
              label: 'Completeness Status'
            }
            {
              columnId: 'InactivityBucket'
              label: 'Read Inactivity Bucket'
            }
            {
              columnId: 'Comparison'
              label: 'Tier Comparison'
            }
            {
              columnId: 'BreakEvenRetrievalGiB'
              label: 'Break-Even Retrieval (GiB/mo)'
            }
            {
              columnId: 'SimulatedRetrievalGiB'
              label: 'Simulated Retrieval (GiB/mo)'
            }
            {
              columnId: 'WarmerMonthlyCost'
              label: 'Warmer Tier ($/mo)'
            }
            {
              columnId: 'ColderMonthlyCost'
              label: 'Colder Tier ($/mo)'
            }
            {
              columnId: 'EconomicalWinner'
              label: 'Recommended Tier'
            }
            {
              columnId: 'Tier'
              label: 'Access Tier'
            }
            {
              columnId: 'Supported'
              label: 'Availability'
            }
            {
              columnId: 'CapacityPerGiBMonth'
              label: 'Capacity ($/GiB-mo)'
            }
            {
              columnId: 'RetrievalPerGiB'
              label: 'Retrieval ($/GiB)'
            }
            {
              columnId: 'ReadPer10k'
              label: 'Read ($/10k)'
            }
            {
              columnId: 'WritePer10k'
              label: 'Write ($/10k)'
            }
            {
              columnId: 'ListPer10k'
              label: 'List ($/10k)'
            }
            {
              columnId: 'OtherPer10k'
              label: 'Other ($/10k)'
            }
            {
              columnId: 'MinRetentionDays'
              label: 'Min Retention (Days)'
            }
            {
              columnId: 'Region'
              label: 'Region'
            }
            {
              columnId: 'Redundancy'
              label: 'Redundancy'
            }
            {
              columnId: 'Currency'
              label: 'Currency'
            }
            {
              columnId: 'Unit'
              label: 'Billing Unit'
            }
            {
              columnId: 'EffectiveDate'
              label: 'Effective Date'
            }
            {
              columnId: 'PricingSource'
              label: 'Pricing Source'
            }
            {
              columnId: 'CoveragePct'
              label: 'Coverage (%)'
            }
            {
              columnId: 'ObservedSpanDays'
              label: 'Observed Span (Days)'
            }
            {
              columnId: 'RequestedDays'
              label: 'Window (Days)'
            }
            {
              columnId: 'UnknownSizeBlobs'
              label: 'Unknown Size'
            }
            {
              columnId: 'UnknownTierBlobs'
              label: 'Unknown Tier'
            }
            {
              columnId: 'UnclassifiedTransactions'
              label: 'Unclassified Ops'
            }
            {
              columnId: 'UnsupportedBlobs'
              label: 'Unsupported Blobs'
            }
            {
              columnId: 'SasTokensScrubbed'
              label: 'SAS URIs Scrubbed'
            }
            {
              columnId: 'EarliestLogUtc'
              label: 'Earliest Log (UTC)'
            }
            {
              columnId: 'LatestLogUtc'
              label: 'Latest Log (UTC)'
            }
            {
              columnId: 'OperationName'
              label: 'Operation Name'
            }
            {
              columnId: 'Category'
              label: 'Log Category'
            }
            {
              columnId: 'BillingCategory'
              label: 'Billing Category'
            }
            {
              columnId: 'Transactions'
              label: 'Total Ops'
            }
            {
              columnId: 'Successful'
              label: 'Successful Ops'
            }
            {
              columnId: 'Billable'
              label: 'Billable Ops'
            }
            {
              columnId: 'RetrievedGiB'
              label: 'Retrieved (GiB)'
            }
            {
              columnId: 'ColumnName'
              label: 'Column Name'
            }
            {
              columnId: 'ColumnType'
              label: 'Column Type'
            }
            {
              columnId: 'DataType'
              label: 'Data Type'
            }
          ]
          filter: true
        }
        exportToExcelOptions: 'visible'
      }
      name: 'sec9-inactivity-buckets'
      customWidth: '45'
      conditionalVisibility: {
        parameterName: 'ActiveTab'
        comparison: 'isEqualTo'
        value: 'AccessAndBreakEven'
      }
    }
    {
      'type': 1
      content: {
        json: '## Section 10: Break-Even Analysis & What-If Simulator\n*Determines exact monthly retrieval GiB thresholds where a warmer tier becomes cheaper than a colder tier (holding blob size and operation counts constant).*'
      }
      name: 'sec10-header'
      conditionalVisibility: {
        parameterName: 'ActiveTab'
        comparison: 'isEqualTo'
        value: 'AccessAndBreakEven'
      }
    }
    {
      'type': 9
      content: {
        version: 'KqlParameterItem/1.0'
        style: 'pills'
        parameters: [
          {
            id: '7ff0012f-acc7-581b-8a86-59ecedb3c171'
            version: 'KqlParameterItem/1.0'
            name: 'SimBlobSizeGB'
            label: 'Blob Size (GiB)'
            'type': 1
            isRequired: true
            value: '100'
          }
          {
            id: '41c19898-61fa-5b06-be2d-e4e5339fb266'
            version: 'KqlParameterItem/1.0'
            name: 'SimReadOps'
            label: 'Read Ops / Mo'
            'type': 1
            isRequired: true
            value: '5000'
          }
          {
            id: 'a332a4f2-ac97-55b1-9b9d-11c679afd690'
            version: 'KqlParameterItem/1.0'
            name: 'SimWriteOps'
            label: 'Write Ops / Mo'
            'type': 1
            isRequired: true
            value: '100'
          }
          {
            id: 'd40b2975-5ca9-5eef-a7b8-e09c96c07c32'
            version: 'KqlParameterItem/1.0'
            name: 'SimRetrievedGB'
            label: 'Retrieval (GiB / Mo)'
            'type': 1
            isRequired: true
            value: '25'
          }
        ]
      }
      conditionalVisibility: {
        parameterName: 'ActiveTab'
        comparison: 'isEqualTo'
        value: 'AccessAndBreakEven'
      }
      name: 'sim-parameters'
    }
    {
      'type': 3
      content: {
        version: 'KqlItem/1.0'
        query: 'let SimSize = max_of(0.001, coalesce(todouble(\'{SimBlobSizeGB:escape}\'), 100.0));\nlet SimR = max_of(0.0, coalesce(todouble(\'{SimReadOps:escape}\'), 5000.0));\nlet SimW = max_of(0.0, coalesce(todouble(\'{SimWriteOps:escape}\'), 100.0));\nlet SimRetGB = max_of(0.0, coalesce(todouble(\'{SimRetrievedGB:escape}\'), 25.0));\nlet Red = iff(isempty(\'{Redundancy:escape}\'), \'LRS\', \'{Redundancy:escape}\');\nlet CapParts = split(\'{CustomCapRates:escape}\', \',\');\nlet RetParts = split(\'{CustomRetrRates:escape}\', \',\');\nlet P = datatable(Redundancy:string, Tier:string, Cap:real, W:real, R:real, Ret:real)\n[\n    "LRS","Hot",0.0208,0.055,0.0044,0.0, "LRS","Cool",0.0152,0.10,0.01,0.01, "LRS","Cold",0.0036,0.18,0.10,0.03,\n    "ZRS","Hot",0.0260,0.0688,0.0055,0.0,"ZRS","Cool",0.0190,0.125,0.0125,0.01,"ZRS","Cold",0.0045,0.225,0.125,0.03,\n    "GRS","Hot",0.0458,0.11,0.0044,0.0,  "GRS","Cool",0.0254,0.20,0.01,0.01,  "GRS","Cold",0.0081,0.36,0.10,0.03\n] | where Redundancy == Red\n| extend Cap = case(Tier=="Hot", coalesce(todouble(tostring(CapParts[0])), Cap), Tier=="Cool", coalesce(todouble(tostring(CapParts[1])), Cap), Tier=="Cold", coalesce(todouble(tostring(CapParts[2])), Cap), Cap),\n         Ret = case(Tier=="Cool", coalesce(todouble(tostring(RetParts[0])), Ret), Tier=="Cold", coalesce(todouble(tostring(RetParts[1])), Ret), Ret);\nlet H = toscalar(P | where Tier=="Hot"  | project pack_all());\nlet C = toscalar(P | where Tier=="Cool" | project pack_all());\nlet D = toscalar(P | where Tier=="Cold" | project pack_all());\ndatatable(Comparison:string, Warmer:string, Colder:string)["Hot vs Cool","Hot","Cool", "Hot vs Cold","Hot","Cold", "Cool vs Cold","Cool","Cold"]\n| extend\n    wCap = SimSize * iff(Warmer=="Hot", todouble(H.Cap), todouble(C.Cap)),\n    cCap = SimSize * iff(Colder=="Cool", todouble(C.Cap), todouble(D.Cap)),\n    wTx  = iff(Warmer=="Hot", (SimR/10000.0)*todouble(H.R)+(SimW/10000.0)*todouble(H.W), (SimR/10000.0)*todouble(C.R)+(SimW/10000.0)*todouble(C.W)),\n    cTx  = iff(Colder=="Cool",(SimR/10000.0)*todouble(C.R)+(SimW/10000.0)*todouble(C.W), (SimR/10000.0)*todouble(D.R)+(SimW/10000.0)*todouble(D.W)),\n    wRet = iff(Warmer=="Hot", todouble(H.Ret), todouble(C.Ret)),\n    cRet = iff(Colder=="Cool",todouble(C.Ret), todouble(D.Ret))\n| extend Denom = cRet - wRet\n| extend BreakEvenRetrievalGiB = iff(Denom <= 0, real(null), max_of(0.0, round((wCap - cCap + wTx - cTx) / Denom, 3)))\n| extend WarmerMonthlyCost = round(wCap + wTx + (SimRetGB * wRet), 4), ColderMonthlyCost = round(cCap + cTx + (SimRetGB * cRet), 4)\n| project Comparison, BreakEvenRetrievalGiB, SimulatedRetrievalGiB = SimRetGB, WarmerMonthlyCost, ColderMonthlyCost, EconomicalWinner = iff(WarmerMonthlyCost <= ColderMonthlyCost, Warmer, Colder)'
        size: 0
        title: 'Pairwise Break-Even Thresholds ({Redundancy})'
        timeContextFromParameter: 'ObservationPeriod'
        queryType: 0
        resourceType: 'microsoft.operationalinsights/workspaces'
        crossComponentResources: [
          '{Workspace}'
        ]
        visualization: 'table'
        showExportToExcel: true
        gridSettings: {
          labelSettings: [
            {
              columnId: 'StorageAccountResourceId'
              label: 'Storage Account'
            }
            {
              columnId: 'Container'
              label: 'Container'
            }
            {
              columnId: 'BlobPath'
              label: 'Blob Path'
            }
            {
              columnId: 'AccountSku'
              label: 'Account SKU'
            }
            {
              columnId: 'DefaultTier'
              label: 'Default Tier'
            }
            {
              columnId: 'UsedCapacityBytes'
              label: 'Used Capacity (Avg)'
            }
            {
              columnId: 'TotalTransactions'
              label: 'Total Transactions'
            }
            {
              columnId: 'CurrentTier'
              label: 'Current Tier'
            }
            {
              columnId: 'ObservedCurrentTier'
              label: 'Current Tier'
            }
            {
              columnId: 'RecommendedTier'
              label: 'Recommended Tier'
            }
            {
              columnId: 'RecommendationCategory'
              label: 'Action Category'
            }
            {
              columnId: 'Blobs'
              label: 'Active Blobs'
            }
            {
              columnId: 'ObservedBlobs'
              label: 'Active Blobs'
            }
            {
              columnId: 'ObservedCapacityGiB'
              label: 'Capacity (GiB)'
            }
            {
              columnId: 'EstimatedCapacityGiB'
              label: 'Capacity (GiB)'
            }
            {
              columnId: 'EstimatedSizeGiB'
              label: 'Size (GiB)'
            }
            {
              columnId: 'SizeEstimationMethod'
              label: 'Size Method'
            }
            {
              columnId: 'MonthlyReadGiB'
              label: 'Monthly Read (GiB)'
            }
            {
              columnId: 'MonthlyRetrievedGiB'
              label: 'Monthly Read (GiB)'
            }
            {
              columnId: 'MonthlyReadOps'
              label: 'Monthly Read Ops'
            }
            {
              columnId: 'MonthlyWriteOps'
              label: 'Monthly Write Ops'
            }
            {
              columnId: 'ReadOps'
              label: 'Read Ops'
            }
            {
              columnId: 'WriteOps'
              label: 'Write Ops'
            }
            {
              columnId: 'ListOps'
              label: 'List Ops'
            }
            {
              columnId: 'CurrentMonthlyCost'
              label: 'Current ($/mo)'
            }
            {
              columnId: 'CurrentEstimatedCost'
              label: 'Current ($/mo)'
            }
            {
              columnId: 'OptimizedMonthlyCost'
              label: 'Optimized ($/mo)'
            }
            {
              columnId: 'RecommendedMonthlyCost'
              label: 'Recommended ($/mo)'
            }
            {
              columnId: 'RecommendedEstimatedCost'
              label: 'Recommended ($/mo)'
            }
            {
              columnId: 'MonthlySavings'
              label: 'Savings ($/mo)'
            }
            {
              columnId: 'RecurringMonthlySavings'
              label: 'Savings ($/mo)'
            }
            {
              columnId: 'MonthlyDelta'
              label: 'Monthly Savings ($/mo)'
            }
            {
              columnId: 'SavingsPercentage'
              label: 'Savings (%)'
            }
            {
              columnId: 'TransitionCost'
              label: 'Transition ($)'
            }
            {
              columnId: 'OneTimeTransitionCost'
              label: 'Transition ($)'
            }
            {
              columnId: 'CurrentMonthlyRetrievalCharges'
              label: 'Retrieval Bleed ($/mo)'
            }
            {
              columnId: 'ProjectedNetSavings'
              label: 'Net Savings ($)'
            }
            {
              columnId: 'ProjectedAnnualNetSavings'
              label: 'Net Savings ($)'
            }
            {
              columnId: 'PaybackMonths'
              label: 'Payback (Mo)'
            }
            {
              columnId: 'Confidence'
              label: 'Confidence'
            }
            {
              columnId: 'RecommendationConfidence'
              label: 'Confidence'
            }
            {
              columnId: 'CoverageConfidence'
              label: 'Coverage Confidence'
            }
            {
              columnId: 'RecommendedTierMix'
              label: 'Recommended Tier Mix'
            }
            {
              columnId: 'EstimatedHotCost'
              label: 'Hot ($/mo)'
            }
            {
              columnId: 'EstimatedCoolCost'
              label: 'Cool ($/mo)'
            }
            {
              columnId: 'EstimatedColdCost'
              label: 'Cold ($/mo)'
            }
            {
              columnId: 'LastObservedRead'
              label: 'Last Read (UTC)'
            }
            {
              columnId: 'LastObservedWrite'
              label: 'Last Write (UTC)'
            }
            {
              columnId: 'DaysSinceLastRead'
              label: 'Days Since Read'
            }
            {
              columnId: 'DownTier'
              label: 'Down-Tier Blobs'
            }
            {
              columnId: 'UpTier'
              label: 'Up-Tier Blobs'
            }
            {
              columnId: 'HighConf'
              label: 'High Confidence'
            }
            {
              columnId: 'ExcludedOrUnknown'
              label: 'Excluded / Unknown'
            }
            {
              columnId: 'ResourceGroup'
              label: 'Resource Group'
            }
            {
              columnId: 'Subscription'
              label: 'Subscription'
            }
            {
              columnId: 'RecommendationReason'
              label: 'Recommendation Rationale'
            }
            {
              columnId: 'RemediationCli'
              label: 'CLI Remediation Preview (Read-Only)'
            }
            {
              columnId: 'LifecyclePolicySnippet'
              label: 'Lifecycle Rule JSON (Read-Only Preview)'
            }
            {
              columnId: 'Component'
              label: 'Cost Component'
            }
            {
              columnId: 'MatchingBlobs'
              label: 'Matching Blobs'
            }
            {
              columnId: 'RowLimit'
              label: 'Row Limit'
            }
            {
              columnId: 'CompletenessStatus'
              label: 'Completeness Status'
            }
            {
              columnId: 'InactivityBucket'
              label: 'Read Inactivity Bucket'
            }
            {
              columnId: 'Comparison'
              label: 'Tier Comparison'
            }
            {
              columnId: 'BreakEvenRetrievalGiB'
              label: 'Break-Even Retrieval (GiB/mo)'
            }
            {
              columnId: 'SimulatedRetrievalGiB'
              label: 'Simulated Retrieval (GiB/mo)'
            }
            {
              columnId: 'WarmerMonthlyCost'
              label: 'Warmer Tier ($/mo)'
            }
            {
              columnId: 'ColderMonthlyCost'
              label: 'Colder Tier ($/mo)'
            }
            {
              columnId: 'EconomicalWinner'
              label: 'Recommended Tier'
            }
            {
              columnId: 'Tier'
              label: 'Access Tier'
            }
            {
              columnId: 'Supported'
              label: 'Availability'
            }
            {
              columnId: 'CapacityPerGiBMonth'
              label: 'Capacity ($/GiB-mo)'
            }
            {
              columnId: 'RetrievalPerGiB'
              label: 'Retrieval ($/GiB)'
            }
            {
              columnId: 'ReadPer10k'
              label: 'Read ($/10k)'
            }
            {
              columnId: 'WritePer10k'
              label: 'Write ($/10k)'
            }
            {
              columnId: 'ListPer10k'
              label: 'List ($/10k)'
            }
            {
              columnId: 'OtherPer10k'
              label: 'Other ($/10k)'
            }
            {
              columnId: 'MinRetentionDays'
              label: 'Min Retention (Days)'
            }
            {
              columnId: 'Region'
              label: 'Region'
            }
            {
              columnId: 'Redundancy'
              label: 'Redundancy'
            }
            {
              columnId: 'Currency'
              label: 'Currency'
            }
            {
              columnId: 'Unit'
              label: 'Billing Unit'
            }
            {
              columnId: 'EffectiveDate'
              label: 'Effective Date'
            }
            {
              columnId: 'PricingSource'
              label: 'Pricing Source'
            }
            {
              columnId: 'CoveragePct'
              label: 'Coverage (%)'
            }
            {
              columnId: 'ObservedSpanDays'
              label: 'Observed Span (Days)'
            }
            {
              columnId: 'RequestedDays'
              label: 'Window (Days)'
            }
            {
              columnId: 'UnknownSizeBlobs'
              label: 'Unknown Size'
            }
            {
              columnId: 'UnknownTierBlobs'
              label: 'Unknown Tier'
            }
            {
              columnId: 'UnclassifiedTransactions'
              label: 'Unclassified Ops'
            }
            {
              columnId: 'UnsupportedBlobs'
              label: 'Unsupported Blobs'
            }
            {
              columnId: 'SasTokensScrubbed'
              label: 'SAS URIs Scrubbed'
            }
            {
              columnId: 'EarliestLogUtc'
              label: 'Earliest Log (UTC)'
            }
            {
              columnId: 'LatestLogUtc'
              label: 'Latest Log (UTC)'
            }
            {
              columnId: 'OperationName'
              label: 'Operation Name'
            }
            {
              columnId: 'Category'
              label: 'Log Category'
            }
            {
              columnId: 'BillingCategory'
              label: 'Billing Category'
            }
            {
              columnId: 'Transactions'
              label: 'Total Ops'
            }
            {
              columnId: 'Successful'
              label: 'Successful Ops'
            }
            {
              columnId: 'Billable'
              label: 'Billable Ops'
            }
            {
              columnId: 'RetrievedGiB'
              label: 'Retrieved (GiB)'
            }
            {
              columnId: 'ColumnName'
              label: 'Column Name'
            }
            {
              columnId: 'ColumnType'
              label: 'Column Type'
            }
            {
              columnId: 'DataType'
              label: 'Data Type'
            }
          ]
          formatters: [
            {
              columnMatch: '^(RecurringMonthlySavings|MonthlySavings|ProjectedNetSavings|ProjectedAnnualNetSavings|MonthlyDelta)$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'colors'
                thresholdsGrid: [
                  {
                    operator: '>'
                    thresholdValue: '0'
                    representation: 'green'
                  }
                  {
                    operator: '<'
                    thresholdValue: '0'
                    representation: 'redBright'
                  }
                  {
                    operator: 'Default'
                    representation: 'gray'
                  }
                ]
              }
              numberFormat: {
                unit: 0
                options: {
                  style: 'currency'
                  currency: 'USD'
                  minimumFractionDigits: 2
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^(CurrentMonthlyRetrievalCharges|OneTimeTransitionCost|TransitionCost)$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'colors'
                thresholdsGrid: [
                  {
                    operator: '>'
                    thresholdValue: '5'
                    representation: 'redBright'
                  }
                  {
                    operator: '>'
                    thresholdValue: '0.01'
                    representation: 'orange'
                  }
                  {
                    operator: 'Default'
                    representation: 'blue'
                  }
                ]
              }
              numberFormat: {
                unit: 0
                options: {
                  style: 'currency'
                  currency: 'USD'
                  minimumFractionDigits: 2
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^(CurrentMonthlyCost|OptimizedMonthlyCost|RecommendedMonthlyCost|CurrentEstimatedCost|RecommendedEstimatedCost|EstimatedHotCost|EstimatedCoolCost|EstimatedColdCost|WarmerMonthlyCost|ColderMonthlyCost)$'
              formatter: 0
              numberFormat: {
                unit: 0
                options: {
                  style: 'currency'
                  currency: 'USD'
                  minimumFractionDigits: 2
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^(CapacityPerGiBMonth|RetrievalPerGiB|ReadPer10k|WritePer10k|ListPer10k|OtherPer10k)$'
              formatter: 0
              numberFormat: {
                unit: 0
                options: {
                  style: 'currency'
                  currency: 'USD'
                  minimumFractionDigits: 4
                  maximumFractionDigits: 5
                }
              }
            }
            {
              columnMatch: '^(ObservedCapacityGiB|EstimatedCapacityGiB|EstimatedSizeGiB|MonthlyReadGiB|MonthlyRetrievedGiB|BreakEvenRetrievalGiB|SimulatedRetrievalGiB|RetrievedGiB)$'
              formatter: 0
              numberFormat: {
                unit: 0
                options: {
                  style: 'decimal'
                  useGrouping: true
                  minimumFractionDigits: 2
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^(SavingsPercentage|CoveragePct)$'
              formatter: 0
              numberFormat: {
                unit: 1
                options: {
                  style: 'decimal'
                  minimumFractionDigits: 1
                  maximumFractionDigits: 1
                }
              }
            }
            {
              columnMatch: '^(PaybackMonths|DaysSinceLastRead|ObservedSpanDays|RequestedDays)$'
              formatter: 0
              numberFormat: {
                unit: 0
                options: {
                  style: 'decimal'
                  useGrouping: true
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^(Blobs|ObservedBlobs|DownTier|UpTier|HighConf|ExcludedOrUnknown|ReadOps|WriteOps|ListOps|MonthlyReadOps|MonthlyWriteOps|MatchingBlobs|RowLimit|MinRetentionDays|TotalTransactions|UnknownSizeBlobs|UnknownTierBlobs|UnclassifiedTransactions|UnsupportedBlobs|SasTokensScrubbed|Transactions|Successful|Billable)$'
              formatter: 0
              numberFormat: {
                unit: 0
                options: {
                  style: 'decimal'
                  useGrouping: true
                  maximumFractionDigits: 0
                }
              }
            }
            {
              columnMatch: '^(CurrentTier|ObservedCurrentTier|RecommendedTier|Tier|EconomicalWinner|DefaultTier)$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'colors'
                thresholdsGrid: [
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Hot'
                    representation: 'orange'
                  }
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Cool'
                    representation: 'lightBlue'
                  }
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Cold'
                    representation: 'blue'
                  }
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Archive'
                    representation: 'purple'
                  }
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Premium'
                    representation: 'magenta'
                  }
                  {
                    operator: 'Default'
                    representation: 'gray'
                  }
                ]
              }
            }
            {
              columnMatch: '^(RecommendationConfidence|Confidence|CoverageConfidence)$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'icons'
                thresholdsGrid: [
                  {
                    operator: '=='
                    thresholdValue: 'High'
                    representation: 'success'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Medium'
                    representation: 'warning'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Low'
                    representation: 'orange'
                  }
                  {
                    operator: 'Default'
                    representation: 'unknown'
                  }
                ]
              }
            }
            {
              columnMatch: '^RecommendationCategory$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'colors'
                thresholdsGrid: [
                  {
                    operator: '=='
                    thresholdValue: 'Down-Tiering'
                    representation: 'green'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Up-Tiering'
                    representation: 'green'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Retain Current Tier'
                    representation: 'blue'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Scenario Only'
                    representation: 'orange'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Unsupported'
                    representation: 'redBright'
                  }
                  {
                    operator: 'Default'
                    representation: 'gray'
                  }
                ]
              }
            }
            {
              columnMatch: '^Supported$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'icons'
                thresholdsGrid: [
                  {
                    operator: '=='
                    thresholdValue: 'Supported'
                    representation: 'success'
                  }
                  {
                    operator: 'Default'
                    representation: 'disabled'
                  }
                ]
              }
            }
            {
              columnMatch: '^CompletenessStatus$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'icons'
                thresholdsGrid: [
                  {
                    operator: 'startsWith'
                    thresholdValue: 'COMPLETE'
                    representation: 'success'
                  }
                  {
                    operator: 'Default'
                    representation: 'warning'
                  }
                ]
              }
            }
            {
              columnMatch: '^(LastObservedRead|LastObservedWrite|EarliestLogUtc|LatestLogUtc)$'
              formatter: 6
              dateFormat: {
                showUtcTime: true
                formatName: 'shortDateTimePattern'
              }
            }
            {
              columnMatch: '^StorageAccountResourceId$'
              formatter: 13
              formatOptions: {
                linkColumn: 'AccountPortalUrl'
                linkTarget: 'Url'
                showIcon: true
              }
            }
            {
              columnMatch: '^(AccountPortalUrl|ContainerPortalUrl|RgPortalUrl|SubPortalUrl)$'
              formatter: 5
            }
          ]
        }
      }
      name: 'sec10-breakeven-table'
      customWidth: '50'
      conditionalVisibility: {
        parameterName: 'ActiveTab'
        comparison: 'isEqualTo'
        value: 'AccessAndBreakEven'
      }
    }
    {
      'type': 3
      content: {
        version: 'KqlItem/1.0'
        query: 'let SimSize = max_of(0.001, coalesce(todouble(\'{SimBlobSizeGB:escape}\'), 100.0));\nlet SimR = max_of(0.0, coalesce(todouble(\'{SimReadOps:escape}\'), 5000.0));\nlet SimW = max_of(0.0, coalesce(todouble(\'{SimWriteOps:escape}\'), 100.0));\nlet Red = iff(isempty(\'{Redundancy:escape}\'), \'LRS\', \'{Redundancy:escape}\');\nlet CapParts = split(\'{CustomCapRates:escape}\', \',\');\nlet RetParts = split(\'{CustomRetrRates:escape}\', \',\');\nlet P = datatable(Redundancy:string, Tier:string, Cap:real, W:real, R:real, Ret:real)\n[\n    "LRS","Hot",0.0208,0.055,0.0044,0.0, "LRS","Cool",0.0152,0.10,0.01,0.01, "LRS","Cold",0.0036,0.18,0.10,0.03,\n    "ZRS","Hot",0.0260,0.0688,0.0055,0.0,"ZRS","Cool",0.0190,0.125,0.0125,0.01,"ZRS","Cold",0.0045,0.225,0.125,0.03,\n    "GRS","Hot",0.0458,0.11,0.0044,0.0,  "GRS","Cool",0.0254,0.20,0.01,0.01,  "GRS","Cold",0.0081,0.36,0.10,0.03\n] | where Redundancy == Red\n| extend Cap = case(Tier=="Hot", coalesce(todouble(tostring(CapParts[0])), Cap), Tier=="Cool", coalesce(todouble(tostring(CapParts[1])), Cap), Tier=="Cold", coalesce(todouble(tostring(CapParts[2])), Cap), Cap),\n         Ret = case(Tier=="Cool", coalesce(todouble(tostring(RetParts[0])), Ret), Tier=="Cold", coalesce(todouble(tostring(RetParts[1])), Ret), Ret);\nlet H = toscalar(P | where Tier=="Hot"  | project pack_all());\nlet C = toscalar(P | where Tier=="Cool" | project pack_all());\nlet D = toscalar(P | where Tier=="Cold" | project pack_all());\nlet MaxX = max_of(10.0, SimSize * 1.2);\nlet StepX = MaxX / 10.0;\nrange rGiB from 0.0 to MaxX step StepX\n| extend\n    RetrievalVolume = strcat(tostring(round(rGiB, 1)), " GiB"),\n    HotCost  = round((SimSize * todouble(H.Cap)) + ((SimR/10000.0)*todouble(H.R)) + ((SimW/10000.0)*todouble(H.W)) + (rGiB * todouble(H.Ret)), 4),\n    CoolCost = round((SimSize * todouble(C.Cap)) + ((SimR/10000.0)*todouble(C.R)) + ((SimW/10000.0)*todouble(C.W)) + (rGiB * todouble(C.Ret)), 4),\n    ColdCost = round((SimSize * todouble(D.Cap)) + ((SimR/10000.0)*todouble(D.R)) + ((SimW/10000.0)*todouble(D.W)) + (rGiB * todouble(D.Ret)), 4)\n| project RetrievalVolume, HotCost, CoolCost, ColdCost'
        size: 1
        title: 'Monthly Tier Cost Curve Across Retrieval Volume'
        timeContextFromParameter: 'ObservationPeriod'
        queryType: 0
        resourceType: 'microsoft.operationalinsights/workspaces'
        crossComponentResources: [
          '{Workspace}'
        ]
        visualization: 'barchart'
        showExportToExcel: false
        chartSettings: {
          xAxis: 'RetrievalVolume'
          yAxis: [
            'HotCost'
            'CoolCost'
            'ColdCost'
          ]
          seriesLabelSettings: [
            {
              seriesName: 'HotCost'
              label: 'Hot Tier ($/mo)'
              color: 'orange'
            }
            {
              seriesName: 'CoolCost'
              label: 'Cool Tier ($/mo)'
              color: 'lightBlue'
            }
            {
              seriesName: 'ColdCost'
              label: 'Cold Tier ($/mo)'
              color: 'blue'
            }
          ]
        }
      }
      name: 'sec10-breakeven-curve'
      customWidth: '50'
      conditionalVisibility: {
        parameterName: 'ActiveTab'
        comparison: 'isEqualTo'
        value: 'AccessAndBreakEven'
      }
    }
    {
      'type': 1
      content: {
        json: '## Section 11: Active Pricing Configuration Matrix\n*No external pricing APIs are queried at runtime. Set **Advanced & Rates = Show** in the top bar to override capacity (`Cap $/GiB (H,C,Cd)`) or retrieval (`Retr $/GiB (C,Cd)`) rates with negotiated EA/MCA discounts.*'
      }
      name: 'sec11-header'
      conditionalVisibility: {
        parameterName: 'ActiveTab'
        comparison: 'isEqualTo'
        value: 'PricingConfig'
      }
    }
    {
      'type': 3
      content: {
        version: 'KqlItem/1.0'
        query: 'let IncludeArch = (\'{IncludeArchive:escape}\' == \'true\');\nlet Red = iff(isempty(\'{Redundancy:escape}\'), \'LRS\', \'{Redundancy:escape}\');\nlet CapParts = split(\'{CustomCapRates:escape}\', \',\');\nlet RetParts = split(\'{CustomRetrRates:escape}\', \',\');\nlet OvHotCap  = todouble(tostring(CapParts[0]));\nlet OvCoolCap = todouble(tostring(CapParts[1]));\nlet OvColdCap = todouble(tostring(CapParts[2]));\nlet OvCoolRet = todouble(tostring(RetParts[0]));\nlet OvColdRet = todouble(tostring(RetParts[1]));\nlet HasOv = isnotnull(OvHotCap) or isnotnull(OvCoolCap) or isnotnull(OvColdCap) or isnotnull(OvCoolRet) or isnotnull(OvColdRet);\ndatatable(Redundancy:string, Tier:string, Rank:int, Supported:bool, CapPerGB:real, Write10k:real, Read10k:real, List10k:real, Other10k:real, RetrGB:real, MinRetDays:int, MinObjKB:int, EffectiveDate:string, Source:string)\n[\n    "LRS","Hot",    1,true, 0.0208,0.055, 0.0044,0.055, 0.0044,0.00,0,  0,"2026-01-01","Microsoft Azure Retail Prices (Pay-As-You-Go First 50 TB/mo)",\n    "LRS","Cool",   2,true, 0.0152,0.10,  0.01,  0.055, 0.0044,0.01,30, 0,"2026-01-01","Microsoft Azure Retail Prices (Pay-As-You-Go First 50 TB/mo)",\n    "LRS","Cold",   3,true, 0.0036,0.18,  0.10,  0.055, 0.0044,0.03,90, 0,"2026-01-01","Microsoft Azure Retail Prices (Pay-As-You-Go First 50 TB/mo)",\n    "LRS","Archive",4,true, 0.00099,0.11, 5.50,  0.055, 0.0044,0.02,180,0,"2026-01-01","Microsoft Azure Retail Prices (Standard Rehydration)",\n    "ZRS","Hot",    1,true, 0.0260,0.0688,0.0055,0.0688,0.0055,0.00,0,  0,"2026-01-01","Microsoft Azure Retail Prices (ZRS)",\n    "ZRS","Cool",   2,true, 0.0190,0.125, 0.0125,0.0688,0.0055,0.01,30, 0,"2026-01-01","Microsoft Azure Retail Prices (ZRS)",\n    "ZRS","Cold",   3,true, 0.0045,0.225, 0.125, 0.0688,0.0055,0.03,90, 0,"2026-01-01","Microsoft Azure Retail Prices (ZRS)",\n    "ZRS","Archive",4,false,real(null),real(null),real(null),real(null),real(null),real(null),180,0,"2026-01-01","Unsupported on ZRS/GZRS/RA-GZRS",\n    "GRS","Hot",    1,true, 0.0458,0.11,  0.0044,0.11,  0.0044,0.00,0,  0,"2026-01-01","Microsoft Azure Retail Prices (GRS)",\n    "GRS","Cool",   2,true, 0.0254,0.20,  0.01,  0.11,  0.0044,0.01,30, 0,"2026-01-01","Microsoft Azure Retail Prices (GRS)",\n    "GRS","Cold",   3,true, 0.0081,0.36,  0.10,  0.11,  0.0044,0.03,90, 0,"2026-01-01","Microsoft Azure Retail Prices (GRS)",\n    "GRS","Archive",4,true, 0.00299,0.21, 5.50,  0.11,  0.0044,0.02,180,0,"2026-01-01","Microsoft Azure Retail Prices (GRS)"\n]\n| where Redundancy == Red and (IncludeArch or Tier != "Archive")\n| extend CapPerGB = case(Tier=="Hot", coalesce(OvHotCap, CapPerGB), Tier=="Cool", coalesce(OvCoolCap, CapPerGB), Tier=="Cold", coalesce(OvColdCap, CapPerGB), CapPerGB),\n         RetrGB   = case(Tier=="Cool", coalesce(OvCoolRet, RetrGB), Tier=="Cold", coalesce(OvColdRet, RetrGB), RetrGB)\n| order by Rank asc\n| project Tier, Supported = iff(Supported, "Supported", "Unsupported"), CapacityPerGiBMonth=CapPerGB, RetrievalPerGiB=RetrGB, ReadPer10k=Read10k, WritePer10k=Write10k, ListPer10k=List10k, OtherPer10k=Other10k, MinRetentionDays=MinRetDays, Region=\'{Region}\', Redundancy, Currency=\'{Currency}\', Unit=\'GiB (1024^3 B)\', EffectiveDate, PricingSource=iff(HasOv, strcat(Source, " [Custom Override]"), Source)'
        size: 0
        title: 'Active Tier Pricing Profile ({Region} / {Redundancy} / {Currency})'
        timeContextFromParameter: 'ObservationPeriod'
        queryType: 0
        resourceType: 'microsoft.operationalinsights/workspaces'
        crossComponentResources: [
          '{Workspace}'
        ]
        visualization: 'table'
        showExportToExcel: true
        gridSettings: {
          labelSettings: [
            {
              columnId: 'StorageAccountResourceId'
              label: 'Storage Account'
            }
            {
              columnId: 'Container'
              label: 'Container'
            }
            {
              columnId: 'BlobPath'
              label: 'Blob Path'
            }
            {
              columnId: 'AccountSku'
              label: 'Account SKU'
            }
            {
              columnId: 'DefaultTier'
              label: 'Default Tier'
            }
            {
              columnId: 'UsedCapacityBytes'
              label: 'Used Capacity (Avg)'
            }
            {
              columnId: 'TotalTransactions'
              label: 'Total Transactions'
            }
            {
              columnId: 'CurrentTier'
              label: 'Current Tier'
            }
            {
              columnId: 'ObservedCurrentTier'
              label: 'Current Tier'
            }
            {
              columnId: 'RecommendedTier'
              label: 'Recommended Tier'
            }
            {
              columnId: 'RecommendationCategory'
              label: 'Action Category'
            }
            {
              columnId: 'Blobs'
              label: 'Active Blobs'
            }
            {
              columnId: 'ObservedBlobs'
              label: 'Active Blobs'
            }
            {
              columnId: 'ObservedCapacityGiB'
              label: 'Capacity (GiB)'
            }
            {
              columnId: 'EstimatedCapacityGiB'
              label: 'Capacity (GiB)'
            }
            {
              columnId: 'EstimatedSizeGiB'
              label: 'Size (GiB)'
            }
            {
              columnId: 'SizeEstimationMethod'
              label: 'Size Method'
            }
            {
              columnId: 'MonthlyReadGiB'
              label: 'Monthly Read (GiB)'
            }
            {
              columnId: 'MonthlyRetrievedGiB'
              label: 'Monthly Read (GiB)'
            }
            {
              columnId: 'MonthlyReadOps'
              label: 'Monthly Read Ops'
            }
            {
              columnId: 'MonthlyWriteOps'
              label: 'Monthly Write Ops'
            }
            {
              columnId: 'ReadOps'
              label: 'Read Ops'
            }
            {
              columnId: 'WriteOps'
              label: 'Write Ops'
            }
            {
              columnId: 'ListOps'
              label: 'List Ops'
            }
            {
              columnId: 'CurrentMonthlyCost'
              label: 'Current ($/mo)'
            }
            {
              columnId: 'CurrentEstimatedCost'
              label: 'Current ($/mo)'
            }
            {
              columnId: 'OptimizedMonthlyCost'
              label: 'Optimized ($/mo)'
            }
            {
              columnId: 'RecommendedMonthlyCost'
              label: 'Recommended ($/mo)'
            }
            {
              columnId: 'RecommendedEstimatedCost'
              label: 'Recommended ($/mo)'
            }
            {
              columnId: 'MonthlySavings'
              label: 'Savings ($/mo)'
            }
            {
              columnId: 'RecurringMonthlySavings'
              label: 'Savings ($/mo)'
            }
            {
              columnId: 'MonthlyDelta'
              label: 'Monthly Savings ($/mo)'
            }
            {
              columnId: 'SavingsPercentage'
              label: 'Savings (%)'
            }
            {
              columnId: 'TransitionCost'
              label: 'Transition ($)'
            }
            {
              columnId: 'OneTimeTransitionCost'
              label: 'Transition ($)'
            }
            {
              columnId: 'CurrentMonthlyRetrievalCharges'
              label: 'Retrieval Bleed ($/mo)'
            }
            {
              columnId: 'ProjectedNetSavings'
              label: 'Net Savings ($)'
            }
            {
              columnId: 'ProjectedAnnualNetSavings'
              label: 'Net Savings ($)'
            }
            {
              columnId: 'PaybackMonths'
              label: 'Payback (Mo)'
            }
            {
              columnId: 'Confidence'
              label: 'Confidence'
            }
            {
              columnId: 'RecommendationConfidence'
              label: 'Confidence'
            }
            {
              columnId: 'CoverageConfidence'
              label: 'Coverage Confidence'
            }
            {
              columnId: 'RecommendedTierMix'
              label: 'Recommended Tier Mix'
            }
            {
              columnId: 'EstimatedHotCost'
              label: 'Hot ($/mo)'
            }
            {
              columnId: 'EstimatedCoolCost'
              label: 'Cool ($/mo)'
            }
            {
              columnId: 'EstimatedColdCost'
              label: 'Cold ($/mo)'
            }
            {
              columnId: 'LastObservedRead'
              label: 'Last Read (UTC)'
            }
            {
              columnId: 'LastObservedWrite'
              label: 'Last Write (UTC)'
            }
            {
              columnId: 'DaysSinceLastRead'
              label: 'Days Since Read'
            }
            {
              columnId: 'DownTier'
              label: 'Down-Tier Blobs'
            }
            {
              columnId: 'UpTier'
              label: 'Up-Tier Blobs'
            }
            {
              columnId: 'HighConf'
              label: 'High Confidence'
            }
            {
              columnId: 'ExcludedOrUnknown'
              label: 'Excluded / Unknown'
            }
            {
              columnId: 'ResourceGroup'
              label: 'Resource Group'
            }
            {
              columnId: 'Subscription'
              label: 'Subscription'
            }
            {
              columnId: 'RecommendationReason'
              label: 'Recommendation Rationale'
            }
            {
              columnId: 'RemediationCli'
              label: 'CLI Remediation Preview (Read-Only)'
            }
            {
              columnId: 'LifecyclePolicySnippet'
              label: 'Lifecycle Rule JSON (Read-Only Preview)'
            }
            {
              columnId: 'Component'
              label: 'Cost Component'
            }
            {
              columnId: 'MatchingBlobs'
              label: 'Matching Blobs'
            }
            {
              columnId: 'RowLimit'
              label: 'Row Limit'
            }
            {
              columnId: 'CompletenessStatus'
              label: 'Completeness Status'
            }
            {
              columnId: 'InactivityBucket'
              label: 'Read Inactivity Bucket'
            }
            {
              columnId: 'Comparison'
              label: 'Tier Comparison'
            }
            {
              columnId: 'BreakEvenRetrievalGiB'
              label: 'Break-Even Retrieval (GiB/mo)'
            }
            {
              columnId: 'SimulatedRetrievalGiB'
              label: 'Simulated Retrieval (GiB/mo)'
            }
            {
              columnId: 'WarmerMonthlyCost'
              label: 'Warmer Tier ($/mo)'
            }
            {
              columnId: 'ColderMonthlyCost'
              label: 'Colder Tier ($/mo)'
            }
            {
              columnId: 'EconomicalWinner'
              label: 'Recommended Tier'
            }
            {
              columnId: 'Tier'
              label: 'Access Tier'
            }
            {
              columnId: 'Supported'
              label: 'Availability'
            }
            {
              columnId: 'CapacityPerGiBMonth'
              label: 'Capacity ($/GiB-mo)'
            }
            {
              columnId: 'RetrievalPerGiB'
              label: 'Retrieval ($/GiB)'
            }
            {
              columnId: 'ReadPer10k'
              label: 'Read ($/10k)'
            }
            {
              columnId: 'WritePer10k'
              label: 'Write ($/10k)'
            }
            {
              columnId: 'ListPer10k'
              label: 'List ($/10k)'
            }
            {
              columnId: 'OtherPer10k'
              label: 'Other ($/10k)'
            }
            {
              columnId: 'MinRetentionDays'
              label: 'Min Retention (Days)'
            }
            {
              columnId: 'Region'
              label: 'Region'
            }
            {
              columnId: 'Redundancy'
              label: 'Redundancy'
            }
            {
              columnId: 'Currency'
              label: 'Currency'
            }
            {
              columnId: 'Unit'
              label: 'Billing Unit'
            }
            {
              columnId: 'EffectiveDate'
              label: 'Effective Date'
            }
            {
              columnId: 'PricingSource'
              label: 'Pricing Source'
            }
            {
              columnId: 'CoveragePct'
              label: 'Coverage (%)'
            }
            {
              columnId: 'ObservedSpanDays'
              label: 'Observed Span (Days)'
            }
            {
              columnId: 'RequestedDays'
              label: 'Window (Days)'
            }
            {
              columnId: 'UnknownSizeBlobs'
              label: 'Unknown Size'
            }
            {
              columnId: 'UnknownTierBlobs'
              label: 'Unknown Tier'
            }
            {
              columnId: 'UnclassifiedTransactions'
              label: 'Unclassified Ops'
            }
            {
              columnId: 'UnsupportedBlobs'
              label: 'Unsupported Blobs'
            }
            {
              columnId: 'SasTokensScrubbed'
              label: 'SAS URIs Scrubbed'
            }
            {
              columnId: 'EarliestLogUtc'
              label: 'Earliest Log (UTC)'
            }
            {
              columnId: 'LatestLogUtc'
              label: 'Latest Log (UTC)'
            }
            {
              columnId: 'OperationName'
              label: 'Operation Name'
            }
            {
              columnId: 'Category'
              label: 'Log Category'
            }
            {
              columnId: 'BillingCategory'
              label: 'Billing Category'
            }
            {
              columnId: 'Transactions'
              label: 'Total Ops'
            }
            {
              columnId: 'Successful'
              label: 'Successful Ops'
            }
            {
              columnId: 'Billable'
              label: 'Billable Ops'
            }
            {
              columnId: 'RetrievedGiB'
              label: 'Retrieved (GiB)'
            }
            {
              columnId: 'ColumnName'
              label: 'Column Name'
            }
            {
              columnId: 'ColumnType'
              label: 'Column Type'
            }
            {
              columnId: 'DataType'
              label: 'Data Type'
            }
          ]
          formatters: [
            {
              columnMatch: '^(RecurringMonthlySavings|MonthlySavings|ProjectedNetSavings|ProjectedAnnualNetSavings|MonthlyDelta)$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'colors'
                thresholdsGrid: [
                  {
                    operator: '>'
                    thresholdValue: '0'
                    representation: 'green'
                  }
                  {
                    operator: '<'
                    thresholdValue: '0'
                    representation: 'redBright'
                  }
                  {
                    operator: 'Default'
                    representation: 'gray'
                  }
                ]
              }
              numberFormat: {
                unit: 0
                options: {
                  style: 'currency'
                  currency: 'USD'
                  minimumFractionDigits: 2
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^(CurrentMonthlyRetrievalCharges|OneTimeTransitionCost|TransitionCost)$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'colors'
                thresholdsGrid: [
                  {
                    operator: '>'
                    thresholdValue: '5'
                    representation: 'redBright'
                  }
                  {
                    operator: '>'
                    thresholdValue: '0.01'
                    representation: 'orange'
                  }
                  {
                    operator: 'Default'
                    representation: 'blue'
                  }
                ]
              }
              numberFormat: {
                unit: 0
                options: {
                  style: 'currency'
                  currency: 'USD'
                  minimumFractionDigits: 2
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^(CurrentMonthlyCost|OptimizedMonthlyCost|RecommendedMonthlyCost|CurrentEstimatedCost|RecommendedEstimatedCost|EstimatedHotCost|EstimatedCoolCost|EstimatedColdCost|WarmerMonthlyCost|ColderMonthlyCost)$'
              formatter: 0
              numberFormat: {
                unit: 0
                options: {
                  style: 'currency'
                  currency: 'USD'
                  minimumFractionDigits: 2
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^(CapacityPerGiBMonth|RetrievalPerGiB|ReadPer10k|WritePer10k|ListPer10k|OtherPer10k)$'
              formatter: 0
              numberFormat: {
                unit: 0
                options: {
                  style: 'currency'
                  currency: 'USD'
                  minimumFractionDigits: 4
                  maximumFractionDigits: 5
                }
              }
            }
            {
              columnMatch: '^(ObservedCapacityGiB|EstimatedCapacityGiB|EstimatedSizeGiB|MonthlyReadGiB|MonthlyRetrievedGiB|BreakEvenRetrievalGiB|SimulatedRetrievalGiB|RetrievedGiB)$'
              formatter: 0
              numberFormat: {
                unit: 0
                options: {
                  style: 'decimal'
                  useGrouping: true
                  minimumFractionDigits: 2
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^(SavingsPercentage|CoveragePct)$'
              formatter: 0
              numberFormat: {
                unit: 1
                options: {
                  style: 'decimal'
                  minimumFractionDigits: 1
                  maximumFractionDigits: 1
                }
              }
            }
            {
              columnMatch: '^(PaybackMonths|DaysSinceLastRead|ObservedSpanDays|RequestedDays)$'
              formatter: 0
              numberFormat: {
                unit: 0
                options: {
                  style: 'decimal'
                  useGrouping: true
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^(Blobs|ObservedBlobs|DownTier|UpTier|HighConf|ExcludedOrUnknown|ReadOps|WriteOps|ListOps|MonthlyReadOps|MonthlyWriteOps|MatchingBlobs|RowLimit|MinRetentionDays|TotalTransactions|UnknownSizeBlobs|UnknownTierBlobs|UnclassifiedTransactions|UnsupportedBlobs|SasTokensScrubbed|Transactions|Successful|Billable)$'
              formatter: 0
              numberFormat: {
                unit: 0
                options: {
                  style: 'decimal'
                  useGrouping: true
                  maximumFractionDigits: 0
                }
              }
            }
            {
              columnMatch: '^(CurrentTier|ObservedCurrentTier|RecommendedTier|Tier|EconomicalWinner|DefaultTier)$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'colors'
                thresholdsGrid: [
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Hot'
                    representation: 'orange'
                  }
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Cool'
                    representation: 'lightBlue'
                  }
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Cold'
                    representation: 'blue'
                  }
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Archive'
                    representation: 'purple'
                  }
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Premium'
                    representation: 'magenta'
                  }
                  {
                    operator: 'Default'
                    representation: 'gray'
                  }
                ]
              }
            }
            {
              columnMatch: '^(RecommendationConfidence|Confidence|CoverageConfidence)$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'icons'
                thresholdsGrid: [
                  {
                    operator: '=='
                    thresholdValue: 'High'
                    representation: 'success'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Medium'
                    representation: 'warning'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Low'
                    representation: 'orange'
                  }
                  {
                    operator: 'Default'
                    representation: 'unknown'
                  }
                ]
              }
            }
            {
              columnMatch: '^RecommendationCategory$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'colors'
                thresholdsGrid: [
                  {
                    operator: '=='
                    thresholdValue: 'Down-Tiering'
                    representation: 'green'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Up-Tiering'
                    representation: 'green'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Retain Current Tier'
                    representation: 'blue'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Scenario Only'
                    representation: 'orange'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Unsupported'
                    representation: 'redBright'
                  }
                  {
                    operator: 'Default'
                    representation: 'gray'
                  }
                ]
              }
            }
            {
              columnMatch: '^Supported$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'icons'
                thresholdsGrid: [
                  {
                    operator: '=='
                    thresholdValue: 'Supported'
                    representation: 'success'
                  }
                  {
                    operator: 'Default'
                    representation: 'disabled'
                  }
                ]
              }
            }
            {
              columnMatch: '^CompletenessStatus$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'icons'
                thresholdsGrid: [
                  {
                    operator: 'startsWith'
                    thresholdValue: 'COMPLETE'
                    representation: 'success'
                  }
                  {
                    operator: 'Default'
                    representation: 'warning'
                  }
                ]
              }
            }
            {
              columnMatch: '^(LastObservedRead|LastObservedWrite|EarliestLogUtc|LatestLogUtc)$'
              formatter: 6
              dateFormat: {
                showUtcTime: true
                formatName: 'shortDateTimePattern'
              }
            }
            {
              columnMatch: '^StorageAccountResourceId$'
              formatter: 13
              formatOptions: {
                linkColumn: 'AccountPortalUrl'
                linkTarget: 'Url'
                showIcon: true
              }
            }
            {
              columnMatch: '^(AccountPortalUrl|ContainerPortalUrl|RgPortalUrl|SubPortalUrl)$'
              formatter: 5
            }
          ]
        }
      }
      name: 'sec11-pricing-table'
      conditionalVisibility: {
        parameterName: 'ActiveTab'
        comparison: 'isEqualTo'
        value: 'PricingConfig'
      }
    }
    {
      'type': 1
      content: {
        json: '## Section 12: Data Quality, SAS Scrubbing & Schema Diagnostics'
      }
      name: 'sec12-header'
      conditionalVisibility: {
        parameterName: 'ActiveTab'
        comparison: 'isEqualTo'
        value: 'DataQualityAndDocs'
      }
    }
    {
      'type': 3
      content: {
        version: 'KqlItem/1.0'
        query: 'let WindowStart = {ObservationPeriod:start};\nlet WindowEnd = {ObservationPeriod:end};\nlet RequestedDays = max_of(0.0417, todouble(datetime_diff(\'second\', WindowEnd, WindowStart)) / 86400.0);\nlet NormalizationFloorDays = coalesce(todouble(\'{NormalizationFloorDays:escape}\'), 1.0);\nlet RawSub = \'{Subscription:escape}\';\nlet SubFilter = split(RawSub, \',\');\nlet FilterAllSubs = isempty(RawSub) or RawSub == \'*\' or RawSub == \'value::all\' or set_has_element(SubFilter, \'*\') or set_has_element(SubFilter, \'value::all\');\nlet RawAcct = tolower(\'{StorageAccount:escape}\');\nlet AcctFilter = split(RawAcct, \',\');\nlet FilterAllAccts = isempty(RawAcct) or RawAcct == \'*\' or RawAcct == \'value::all\' or set_has_element(AcctFilter, \'*\') or set_has_element(AcctFilter, \'value::all\');\nlet RawCont = \'{Container:escape}\';\nlet ContFilter = split(RawCont, \',\');\nlet FilterAllConts = isempty(RawCont) or RawCont == \'*\' or RawCont == \'value::all\' or set_has_element(ContFilter, \'*\') or set_has_element(ContFilter, \'value::all\');\nlet RawBlobSearch = trim(@\'["\\s]+\', \'{BlobFilter:escape}\');\nlet BlobSearch = iff(RawBlobSearch == \'<unset>\', \'\', RawBlobSearch);\nlet CurrentTierParam = iff(isempty(\'{CurrentTier:escape}\'), \'All\', \'{CurrentTier:escape}\');\nlet RecTierParam = iff(isempty(\'{RecommendedTier:escape}\'), \'All\', \'{RecommendedTier:escape}\');\nlet DefaultRedundancy = iff(isempty(\'{Redundancy:escape}\'), \'LRS\', \'{Redundancy:escape}\');\nlet ProjectionMonths = max_of(1.0, coalesce(todouble(\'{ProjectionMonths:escape}\'), 12.0));\nlet MinimumMonthlySavings = max_of(0.0, coalesce(todouble(\'{MinimumMonthlySavings:escape}\'), 1.0));\nlet MinimumSavingsPercent = max_of(0.0, coalesce(todouble(\'{MinimumSavingsPercent:escape}\'), 10.0));\nlet MinimumConfidence = iff(isempty(\'{MinimumConfidence:escape}\'), \'Medium\', \'{MinimumConfidence:escape}\');\nlet MaximumResults = max_of(1, coalesce(toint(\'{MaximumResults:escape}\'), 1000));\nlet IncludeArchive = (\'{IncludeArchive:escape}\' == \'true\');\nlet IncludeUnknownTier = (\'{IncludeUnknownTier:escape}\' != \'false\');\nlet IncludeFailedOperations = (\'{IncludeFailedOperations:escape}\' != \'false\');\nlet IncludeAssumedEstimates = (\'{IncludeAssumedEstimates:escape}\' == \'true\');\nlet AssumedBlobSizeGB = max_of(0.001, coalesce(todouble(\'{AssumedBlobSizeGB:escape}\'), 1.0));\nlet CapParts = split(\'{CustomCapRates:escape}\', \',\');\nlet RetParts = split(\'{CustomRetrRates:escape}\', \',\');\nlet OvHotCap  = todouble(tostring(CapParts[0]));\nlet OvCoolCap = todouble(tostring(CapParts[1]));\nlet OvColdCap = todouble(tostring(CapParts[2]));\nlet OvCoolRet = todouble(tostring(RetParts[0]));\nlet OvColdRet = todouble(tostring(RetParts[1]));\nlet ConfidenceRank = (c: string) { case(c == "High", 3, c == "Medium", 2, c == "Low", 1, 0) };\nlet MinConfRank = ConfidenceRank(MinimumConfidence);\nlet AccountMeta = print s = \'{AccountMetadataCompact:escape}\'\n    | mv-expand Entry = split(s, \';\') to typeof(string)\n    | where isnotempty(Entry) and Entry contains \'~\'\n    | extend p = split(Entry, \'~\')\n    | project _ResourceId = tolower(tostring(p[0])), ArgDefaultTier = tostring(p[1]), ArgSku = tostring(p[2]), ArgKind = tostring(p[3]), ArgIsHns = tobool(p[4]), ArgTenantId = tostring(p[5]);\nlet MakePortalResUrl = (tid: string, resPath: string, suffix: string) { strcat(iff(isnotempty(tid), strcat("https://portal.azure.com/#@", tid, "/resource"), "https://portal.azure.com/#resource"), resPath, suffix) };\nlet MakeContainerUrl = (tid: string, acctId: string, contName: string) { strcat(iff(isnotempty(tid), strcat("https://portal.azure.com/#@", tid, "/view"), "https://portal.azure.com/#view"), "/Microsoft_Azure_Storage/ContainerMenuBlade/~/overview/storageAccountId/", replace_string(acctId, "/", "%2F"), "/path/", contName) };\nlet PricingByRed = datatable(EffectiveRedundancy:string, HotCap:real, HotW:real, HotR:real, HotO:real, HotRet:real, ListPer10k:real, CoolCap:real, CoolW:real, CoolR:real, CoolO:real, CoolRet:real, CoolMinDays:real, ColdCap:real, ColdW:real, ColdR:real, ColdO:real, ColdRet:real, ColdMinDays:real, ArchCap:real, ArchW:real, ArchR:real, ArchO:real, ArchRet:real, ArchMinDays:real, ArchSupported:bool)\n[\n    "LRS", 0.0208,0.055, 0.0044,0.0044,0.0,0.055,  0.0152,0.10, 0.01,  0.0044,0.01,30.0, 0.0036,0.18, 0.10, 0.0044,0.03,90.0, 0.00099,0.11,5.50,0.0044,0.02,180.0,true,\n    "ZRS", 0.0260,0.0688,0.0055,0.0055,0.0,0.0688, 0.0190,0.125,0.0125,0.0055,0.01,30.0, 0.0045,0.225,0.125,0.0055,0.03,90.0, 0.0,    0.0, 0.0, 0.0,   0.0, 180.0,false,\n    "GRS", 0.0458,0.11,  0.0044,0.0044,0.0,0.11,   0.0254,0.20, 0.01,  0.0044,0.01,30.0, 0.0081,0.36, 0.10, 0.0044,0.03,90.0, 0.00299,0.21,5.50,0.0044,0.02,180.0,true\n]\n| extend HotCap = coalesce(OvHotCap, HotCap), CoolCap = coalesce(OvCoolCap, CoolCap), ColdCap = coalesce(OvColdCap, ColdCap), CoolRet = coalesce(OvCoolRet, CoolRet), ColdRet = coalesce(OvColdRet, ColdRet);\nlet EmptyLogs = datatable(TimeGenerated:datetime, _ResourceId:string, _SubscriptionId:string, AccountName:string, Category:string, OperationName:string, ObjectKey:string, Uri:string, StatusCode:string, StatusText:string, AccessTier:string, ContentLengthHeader:long, RequestBodySize:long, ResponseBodySize:long, _BilledSize:real)[];\nlet LiveEvents = union isfuzzy=true EmptyLogs, (\n    StorageBlobLogs\n    | where TimeGenerated between (WindowStart .. WindowEnd)\n    | project TimeGenerated, _ResourceId = tostring(split(tolower(tostring(_ResourceId)), "/blobservices/")[0]), _SubscriptionId = tolower(tostring(column_ifexists("_SubscriptionId", ""))), AccountName = tostring(AccountName), Category = tostring(Category), OperationName = tostring(OperationName), ObjectKey = tostring(ObjectKey), Uri = tostring(Uri), StatusCode = tostring(StatusCode), StatusText = tostring(StatusText), AccessTier = tostring(column_ifexists("AccessTier", "")), DestinationAccessTier = tostring(column_ifexists("DestinationAccessTier", "")), ContentLengthHeader = tolong(column_ifexists("ContentLengthHeader", long(0))), RequestBodySize = tolong(RequestBodySize), ResponseBodySize = tolong(ResponseBodySize), _BilledSize = todouble(column_ifexists("_BilledSize", real(1200.0)))\n);\nlet RawEvents = LiveEvents\n| extend SubscriptionId = iff(isnotempty(_SubscriptionId), _SubscriptionId, tostring(split(_ResourceId, "/")[2])), ResourceGroup = tostring(split(_ResourceId, "/")[4]), AccountName = iff(isnotempty(AccountName), AccountName, tostring(split(_ResourceId, "/")[8])), DestinationAccessTier = tostring(column_ifexists("DestinationAccessTier", ""))\n| where (FilterAllSubs or SubscriptionId in (SubFilter) or strcat("/subscriptions/", SubscriptionId) in (SubFilter)) and (FilterAllAccts or _ResourceId in (AcctFilter) or tolower(AccountName) in (AcctFilter));\nlet AccountSpan = RawEvents | summarize E = min(TimeGenerated), L = max(TimeGenerated) by _ResourceId | extend RawSpanDays = todouble(datetime_diff(\'second\', L, E)) / 86400.0 | extend ObservationDays = max_of(NormalizationFloorDays, RawSpanDays);\nlet ParsedAll = RawEvents\n| extend HasSasToken = (Uri has "sig="), CleanKey = trim(@\'["\\s]+\', ObjectKey), ParsedUri = parse_url(Uri)\n| extend ResTypeParam = tolower(tostring(ParsedUri.["Query Parameters"].restype)), FlushPositionBytes = tolong(ParsedUri.["Query Parameters"].position), RawNoSlash = trim_start("/", CleanKey)\n| extend RelPath = iff(isnotempty(RawNoSlash) and isnotempty(AccountName) and tolower(RawNoSlash) startswith strcat(tolower(AccountName), "/"), substring(RawNoSlash, strlen(AccountName) + 1), iff(tolower(RawNoSlash) == tolower(AccountName), "", iff(isnotempty(RawNoSlash), RawNoSlash, trim_start("/", tostring(ParsedUri.Path)))))\n| extend SlashIdx = indexof(RelPath, "/")\n| extend RawContainer = iff(SlashIdx < 0, RelPath, substring(RelPath, 0, SlashIdx)), RawBlob = iff(SlashIdx < 0, "", substring(RelPath, SlashIdx + 1))\n| extend IsAccountOp = isempty(RawContainer) or OperationName in ("ListContainers","ListFilesystems","GetAccountInformation","GetBlobServiceProperties","SetBlobServiceProperties","GetBlobServiceStats","GetUserDelegationKey")\n| extend ContainerName = iff(IsAccountOp, "", url_decode(RawContainer))\n| where FilterAllConts or IsAccountOp or ContainerName in (ContFilter)\n| extend IsContainerOp = IsAccountOp or isempty(RawBlob) or ResTypeParam in ("container", "filesystem") or OperationName in ("ListBlobs","CreateContainer","DeleteContainer","RestoreContainer","FindBlobsByTags","ListFilesystemDir","ListFilesystemFile","GetContainerProperties","GetContainerMetadata","GetContainerACL","SetContainerMetadata","SetContainerACL","GetContainerServiceMetadata","SetContainerServiceMetadata","CreateFilesystem","DeleteFilesystem","GetFilesystemProperties","SetFilesystemProperties")\n| extend BlobPath = iff(IsContainerOp, "", url_decode(RawBlob))\n| where isempty(BlobSearch) or IsContainerOp or BlobPath contains BlobSearch\n| extend BillingCategory = case(\n    OperationName in ("GetBlob","QueryBlobContents","ReadFile","GetFileProperties","GetPathStatus","GetPathAccessControl"), "Read",\n    OperationName in ("PutBlob","PutBlobFromURL","PutBlock","PutBlockFromURL","PutBlockList","AppendBlock","AppendBlockThroughCopy","SealBlob","PutPage","CopyBlob","CopyBlobFromURL","UndeleteBlob","CreateFilesystem","SetFilesystemProperties","CreatePathFile","CreatePathDir","AppendFile","FlushFile","SetFileProperties","SetPathAccessControl","SetPathAccessControlRecursive","RenamePathFile","RenamePathDir"), "Write",\n    OperationName in ("ListBlobs","ListContainers","CreateContainer","RestoreContainer","FindBlobsByTags","ListFilesystems","ListFilesystemDir","ListFilesystemFile"), "List",\n    OperationName in ("GetBlobProperties","GetBlobMetadata","GetBlobTags","GetBlockList","SetBlobProperties","SetBlobMetadata","SetBlobTags","SetBlobExpiry","SnapshotBlob","AcquireBlobLease","RenewBlobLease","ReleaseBlobLease","BreakBlobLease","ChangeBlobLease","LeaseFile","AbortCopyBlob","IncrementalCopyBlob","GetAccountInformation","GetBlobServiceProperties","SetBlobServiceProperties","GetBlobServiceStats","GetUserDelegationKey","BlobPreflightRequest","GetContainerProperties","GetContainerMetadata","GetContainerACL","SetContainerMetadata","SetContainerACL","GetFilesystemProperties","AcquireContainerLease","RenewContainerLease","ReleaseContainerLease","BreakContainerLease","ChangeContainerLease","GetContainerServiceMetadata","SetContainerServiceMetadata"), "Other",\n    OperationName == "SetBlobTier", "TierChange",\n    OperationName in ("DeleteBlob","DeleteContainer","DeleteFile","DeleteDirectory","DeleteFilesystem"), "Free",\n    "Unclassified")\n| extend CountsRetrievalBytes = OperationName in ("GetBlob","QueryBlobContents","ReadFile")\n| extend IsSuccess = StatusCode in ("200", "201", "202", "204", "206", "304") or StatusText in~ ("Success", "PartialContent")\n| extend IsBillableOp = BillingCategory != "Free" and (IsSuccess or (IncludeFailedOperations and StatusCode startswith "4" and not(StatusCode in ("401", "403"))));\nlet BlobScoped = ParsedAll\n| where isnotempty(BlobPath) and not(ContainerName in ("$logs", "$blobchangefeed"))\n| extend BlobId = strcat(_ResourceId, "|", ContainerName, "|", BlobPath), UploadBytes = iff(ContentLengthHeader > 0, ContentLengthHeader, coalesce(RequestBodySize, long(0))), ExplicitBlobTier = iff(IsSuccess and OperationName in ("SetBlobTier","PutBlob","PutBlockList","CopyBlob","CopyBlobFromURL","FlushFile") and isnotempty(AccessTier), AccessTier, DestinationAccessTier)\n| extend PutBlobTs = iff(StatusCode == "201" and OperationName == "PutBlob" and UploadBytes > 0, TimeGenerated, datetime(1970-01-01)), PutBlobVal = iff(StatusCode == "201" and OperationName == "PutBlob" and UploadBytes > 0, UploadBytes, long(null)), FullReadTs = iff(StatusCode == "200" and StatusText !~ "PartialContent" and OperationName in ("GetBlob", "ReadFile") and ResponseBodySize > 0, TimeGenerated, datetime(1970-01-01)), FullReadVal = iff(StatusCode == "200" and StatusText !~ "PartialContent" and OperationName in ("GetBlob", "ReadFile") and ResponseBodySize > 0, ResponseBodySize, long(null)), FlushPosTs = iff(StatusCode in ("200", "201") and OperationName == "FlushFile" and FlushPositionBytes > 0, TimeGenerated, datetime(1970-01-01)), FlushPosVal = iff(StatusCode in ("200", "201") and OperationName == "FlushFile" and FlushPositionBytes > 0, FlushPositionBytes, long(null)), LogTierTs = iff(IsSuccess and isnotempty(AccessTier), TimeGenerated, datetime(1970-01-01)), LogTierVal = iff(IsSuccess and isnotempty(AccessTier), AccessTier, ""), DestTierTs = iff(IsSuccess and isnotempty(ExplicitBlobTier), TimeGenerated, datetime(1970-01-01)), DestTierVal = iff(IsSuccess and isnotempty(ExplicitBlobTier), ExplicitBlobTier, "");\nlet BlobAgg = BlobScoped\n| summarize SuccessfulOpCount = countif(IsSuccess), LastObservedRead = maxif(TimeGenerated, IsSuccess and BillingCategory == "Read"), LastObservedWrite = maxif(TimeGenerated, IsSuccess and BillingCategory == "Write"), ReadOps = countif(IsBillableOp and BillingCategory == "Read"), WriteOps = countif(IsBillableOp and BillingCategory == "Write"), OtherOps = countif(IsBillableOp and BillingCategory in ("Other", "TierChange", "Unclassified")), UnclassifiedOps = countif(BillingCategory == "Unclassified"), ReadBytes = sumif(coalesce(ResponseBodySize, long(0)), IsSuccess and CountsRetrievalBytes), LastDeleteTime = maxif(TimeGenerated, IsSuccess and OperationName in ("DeleteBlob", "DeleteFile")), LastMutatingWriteTime = maxif(TimeGenerated, IsSuccess and OperationName in ("PutBlob","PutBlobFromURL","PutBlockList","AppendBlock","AppendBlockThroughCopy","PutPage","CopyBlob","CopyBlobFromURL","FlushFile","RenamePathFile")), LastTierEntryOrWriteTime = maxif(TimeGenerated, IsSuccess and OperationName in ("PutBlob","PutBlobFromURL","PutBlockList","CopyBlob","CopyBlobFromURL","FlushFile","SetBlobTier")), LastPutBlobTime = maxif(TimeGenerated, StatusCode == "201" and OperationName == "PutBlob" and UploadBytes > 0), arg_max(PutBlobTs, PutBlobVal), LastFullReadTime = maxif(TimeGenerated, StatusCode == "200" and StatusText !~ "PartialContent" and OperationName in ("GetBlob", "ReadFile") and ResponseBodySize > 0), arg_max(FullReadTs, FullReadVal), LastFlushPosTime = maxif(TimeGenerated, StatusCode in ("200", "201") and OperationName == "FlushFile" and FlushPositionBytes > 0), arg_max(FlushPosTs, FlushPosVal), LastBlockCommitTime = maxif(TimeGenerated, StatusCode in ("200", "201") and OperationName in ("PutBlockList", "FlushFile")), BlockCommitCount = countif(StatusCode in ("200", "201") and OperationName in ("PutBlockList", "FlushFile")), HasPutBlockFromUrl = countif(IsSuccess and OperationName == "PutBlockFromURL") > 0, HasAppendOrPage = countif(IsSuccess and OperationName in ("AppendBlock","AppendBlockThroughCopy","SealBlob","PutPage")) > 0, LastSetBlobTierTime = maxif(TimeGenerated, IsSuccess and OperationName == "SetBlobTier"), arg_max(LogTierTs, LogTierVal), arg_max(DestTierTs, DestTierVal) by BlobId, _ResourceId, SubscriptionId, ResourceGroup, AccountName, ContainerName, BlobPath;\nlet BlockSums = BlobScoped | where StatusCode in ("200", "201", "202") and OperationName in ("PutBlock", "AppendFile") | join kind=inner (BlobAgg | where isnotnull(LastBlockCommitTime) | project BlobId, LastBlockCommitTime) on BlobId | where TimeGenerated <= LastBlockCommitTime | summarize BlockSessionBytes = sum(UploadBytes) by BlobId;\nlet ScoredBlobs = BlobAgg\n| where SuccessfulOpCount > 0\n| join kind=leftouter BlockSums on BlobId | join kind=leftouter AccountSpan on _ResourceId | join kind=leftouter AccountMeta on _ResourceId\n| where not(isnotnull(LastDeleteTime) and (isnull(LastMutatingWriteTime) or LastDeleteTime > LastMutatingWriteTime))\n| extend EffectiveRedundancy = case(ArgSku has "ZRS", "ZRS", ArgSku has "GRS", "GRS", ArgSku has "LRS", "LRS", DefaultRedundancy), IsUnsupportedConfig = (ArgSku startswith "Premium" or LogTierVal =~ "Premium" or ArgKind =~ "Storage" or HasAppendOrPage)\n| extend ValidPutBlob = isnotnull(LastPutBlobTime) and (isnull(LastMutatingWriteTime) or LastPutBlobTime >= LastMutatingWriteTime), ValidFullRead = isnotnull(LastFullReadTime) and (isnull(LastMutatingWriteTime) or LastFullReadTime >= LastMutatingWriteTime), ValidFlushPos = isnotnull(LastFlushPosTime) and (isnull(LastMutatingWriteTime) or LastFlushPosTime >= LastMutatingWriteTime), ValidBlockSession = isnotnull(LastBlockCommitTime) and coalesce(BlockSessionBytes, long(0)) > 0 and BlockCommitCount == 1 and not(HasPutBlockFromUrl) and (isnull(LastMutatingWriteTime) or LastBlockCommitTime >= LastMutatingWriteTime)\n| extend SizeBytes = case(ValidFullRead and ValidPutBlob and LastFullReadTime >= LastPutBlobTime, todouble(FullReadVal), ValidPutBlob, todouble(PutBlobVal), ValidFullRead, todouble(FullReadVal), ValidFlushPos, todouble(FlushPosVal), ValidBlockSession, todouble(BlockSessionBytes), IncludeAssumedEstimates, round(AssumedBlobSizeGB * exp2(30), 0), real(null))\n| extend SizeEstimationMethod = case(ValidFullRead and ValidPutBlob and LastFullReadTime >= LastPutBlobTime, "FullGetBlob200", ValidPutBlob, "FullPutBlob201", ValidFullRead, "FullGetBlob200", ValidFlushPos, "ADLSFlushPosition", ValidBlockSession, "BlockUploadSessionSum", IncludeAssumedEstimates, "UserAssumedSize", "Unknown")\n| extend SizeConf = case(SizeEstimationMethod in ("FullGetBlob200","FullPutBlob201","ADLSFlushPosition"), "High", SizeEstimationMethod == "BlockUploadSessionSum", "Medium", SizeEstimationMethod == "UserAssumedSize", "Low", "Insufficient Data")\n| extend HasUnresolvedSetBlobTier = isnotnull(LastSetBlobTierTime) and isempty(DestTierVal) and (isnull(LastMutatingWriteTime) or LastSetBlobTierTime > LastMutatingWriteTime)\n| extend ObservedTier = case(IsUnsupportedConfig, "Premium", DestTierVal in~ ("Hot","Cool","Cold","Archive"), strcat(toupper(substring(DestTierVal,0,1)), tolower(substring(DestTierVal,1))), HasUnresolvedSetBlobTier, "Unknown", LogTierVal in~ ("Hot","Cool","Cold","Archive"), strcat(toupper(substring(LogTierVal,0,1)), tolower(substring(LogTierVal,1))), ArgDefaultTier in~ ("Hot","Cool","Cold"), strcat(toupper(substring(ArgDefaultTier,0,1)), tolower(substring(ArgDefaultTier,1))), "Unknown")\n| extend TierConf = case(isnotempty(DestTierVal) or (not(HasUnresolvedSetBlobTier) and isnotempty(ArgDefaultTier) and LogTierVal =~ ArgDefaultTier), "High", not(HasUnresolvedSetBlobTier) and ObservedTier in ("Hot","Cool","Cold"), "Medium", "Insufficient Data")\n| where IncludeUnknownTier or ObservedTier != "Unknown"\n| join kind=leftouter PricingByRed on EffectiveRedundancy\n| extend SizeGB = SizeBytes / exp2(30), Factor = 30.4375 / coalesce(ObservationDays, RequestedDays)\n| extend pR = todouble(ReadOps)*Factor, pW = todouble(WriteOps)*Factor, pO = todouble(OtherOps)*Factor, pRetGB = (todouble(ReadBytes)/exp2(30))*Factor\n| extend HotCost = iff(isnull(SizeGB), real(null), (SizeGB*HotCap)+((pR/10000.0)*HotR)+((pW/10000.0)*HotW)+((pO/10000.0)*HotO)+(pRetGB*HotRet)), CoolCost = iff(isnull(SizeGB), real(null), (SizeGB*CoolCap)+((pR/10000.0)*CoolR)+((pW/10000.0)*CoolW)+((pO/10000.0)*CoolO)+(pRetGB*CoolRet)), ColdCost = iff(isnull(SizeGB), real(null), (SizeGB*ColdCap)+((pR/10000.0)*ColdR)+((pW/10000.0)*ColdW)+((pO/10000.0)*ColdO)+(pRetGB*ColdRet)), ArchElig = IncludeArchive and coalesce(ArchSupported, false) and not(IsUnsupportedConfig)\n| extend ArchCost = iff(not(ArchElig) or isnull(SizeGB), real(null), (SizeGB*ArchCap)+((pR/10000.0)*ArchR)+((pW/10000.0)*ArchW)+((pO/10000.0)*ArchO)+(pRetGB*ArchRet))\n| extend CurrentCost = case(ObservedTier=="Hot", HotCost, ObservedTier=="Cool", CoolCost, ObservedTier=="Cold", ColdCost, ObservedTier=="Archive", ArchCost, real(null)), SrcRank = case(ObservedTier=="Hot", 1, ObservedTier=="Cool", 2, ObservedTier=="Cold", 3, ObservedTier=="Archive", 4, 0)\n| extend SrcMinRet = case(ObservedTier=="Cool" and ArgKind !~ "BlobStorage", CoolMinDays, ObservedTier=="Cold" and ArgKind !~ "BlobStorage", ColdMinDays, ObservedTier=="Archive", ArchMinDays, 0.0), SrcCap = case(ObservedTier=="Cool", CoolCap, ObservedTier=="Cold", ColdCap, ObservedTier=="Archive", ArchCap, 0.0), SrcRead10k = case(ObservedTier=="Hot", HotR, ObservedTier=="Cool", CoolR, ObservedTier=="Cold", ColdR, ObservedTier=="Archive", ArchR, 0.0), SrcRetrGB = case(ObservedTier=="Cool", CoolRet, ObservedTier=="Cold", ColdRet, ObservedTier=="Archive", ArchRet, 0.0)\n| extend DaysInTier = iff(isnotnull(LastTierEntryOrWriteTime), todouble(datetime_diff(\'second\', WindowEnd, LastTierEntryOrWriteTime))/86400.0, real(null))\n| extend EarlyDelDays = case(SrcMinRet <= 0.0, 0.0, isnotnull(DaysInTier), max_of(0.0, SrcMinRet - DaysInTier), 0.0), HasUnprovenEarlyDel = SrcMinRet > 0.0 and isnull(DaysInTier) and coalesce(RawSpanDays, 0.0) < SrcMinRet\n| extend EarlyPenalty = iff(isnull(SizeGB), 0.0, (EarlyDelDays / 30.4375) * SrcCap * SizeGB)\n| extend tHot = iff(ObservedTier=="Hot" or SrcRank==0 or isnull(SizeGB), 0.0, (SrcRead10k/10000.0)+(SizeGB*SrcRetrGB)+EarlyPenalty), tCool = iff(ObservedTier=="Cool" or SrcRank==0 or isnull(SizeGB), 0.0, iff(2 > SrcRank, (CoolW/10000.0)+EarlyPenalty, (SrcRead10k/10000.0)+(SizeGB*SrcRetrGB)+EarlyPenalty)), tCold = iff(ObservedTier=="Cold" or SrcRank==0 or isnull(SizeGB), 0.0, iff(3 > SrcRank, (ColdW/10000.0)+EarlyPenalty, (SrcRead10k/10000.0)+(SizeGB*SrcRetrGB)+EarlyPenalty)), tArch = iff(not(ArchElig) or ObservedTier=="Archive" or SrcRank==0 or isnull(SizeGB), 0.0, (ArchW/10000.0)+EarlyPenalty)\n| extend nHot = iff(ObservedTier=="Hot" or isnull(CurrentCost), real(-1e9), ((CurrentCost-HotCost)*ProjectionMonths)-tHot), nCool = iff(ObservedTier=="Cool" or isnull(CurrentCost), real(-1e9), ((CurrentCost-CoolCost)*ProjectionMonths)-tCool), nCold = iff(ObservedTier=="Cold" or isnull(CurrentCost), real(-1e9), ((CurrentCost-ColdCost)*ProjectionMonths)-tCold), nArch = iff(not(ArchElig) or ObservedTier=="Archive" or isnull(CurrentCost), real(-1e9), ((CurrentCost-ArchCost)*ProjectionMonths)-tArch)\n| extend BestNet = max_of(nHot, nCool, nCold, nArch)\n| extend BestTier = case(BestNet <= 0.0, ObservedTier, BestNet == nHot, "Hot", BestNet == nCool, "Cool", BestNet == nCold, "Cold", BestNet == nArch, "Archive", ObservedTier), LowestScenarioTier = case(isnull(SizeGB), "Unknown", HotCost <= CoolCost and HotCost <= ColdCost, "Hot", CoolCost <= HotCost and CoolCost <= ColdCost, "Cool", "Cold")\n| extend RecommendationConfidence = case(IsUnsupportedConfig, "Low", isnull(SizeGB), "Insufficient Data", ObservedTier == "Unknown" or SizeEstimationMethod == "UserAssumedSize", "Low", SizeConf == "High" and TierConf == "High" and coalesce(RawSpanDays, 0.0) >= 14.0 and not(HasUnprovenEarlyDel) and UnclassifiedOps == 0, "High", SizeConf in ("High","Medium") and TierConf in ("High","Medium"), "Medium", "Low")\n| extend CandCost = case(BestTier=="Hot", HotCost, BestTier=="Cool", CoolCost, BestTier=="Cold", ColdCost, BestTier=="Archive", ArchCost, CurrentCost), CandTrans = case(BestTier=="Hot", tHot, BestTier=="Cool", tCool, BestTier=="Cold", tCold, BestTier=="Archive", tArch, 0.0)\n| extend mSav = iff(isnull(CurrentCost), 0.0, CurrentCost - CandCost), mPct = iff(isnull(CurrentCost) or CurrentCost <= 0.0, 0.0, ((CurrentCost - CandCost) / CurrentCost) * 100.0)\n| extend Eligible = not(IsUnsupportedConfig) and isnotnull(SizeGB) and ObservedTier in ("Hot","Cool","Cold","Archive") and SizeEstimationMethod != "UserAssumedSize" and BestTier != ObservedTier and mSav >= MinimumMonthlySavings and mPct >= MinimumSavingsPercent and BestNet > 0.0 and ConfidenceRank(RecommendationConfidence) >= MinConfRank\n| extend RecommendedTier = case(IsUnsupportedConfig, ObservedTier, isnull(SizeGB), "Insufficient Data", ObservedTier == "Unknown" or SizeEstimationMethod == "UserAssumedSize", strcat(LowestScenarioTier, " (Scenario)"), Eligible, BestTier, ObservedTier)\n| extend DstRank = case(RecommendedTier=="Hot", 1, RecommendedTier=="Cool", 2, RecommendedTier=="Cold", 3, RecommendedTier=="Archive", 4, SrcRank)\n| extend RecommendationCategory = case(IsUnsupportedConfig, "Unsupported", isnull(SizeGB), "Insufficient Data", ObservedTier == "Unknown" or SizeEstimationMethod == "UserAssumedSize", "Scenario Only", Eligible and DstRank > SrcRank, "Down-Tiering", Eligible and DstRank < SrcRank, "Up-Tiering", "Retain Current Tier")\n| extend RecommendedEstimatedCost = iff(Eligible, CandCost, CurrentCost), RecurringMonthlySavings = iff(Eligible, mSav, 0.0), OneTimeTransitionCost = iff(Eligible, CandTrans, 0.0), ProjectedNetSavings = iff(Eligible, BestNet, 0.0)\n| extend SavingsPercentage = iff(Eligible and CurrentCost > 0.0, (RecurringMonthlySavings / CurrentCost) * 100.0, 0.0), PaybackMonths = iff(Eligible and RecurringMonthlySavings > 0.0, round(OneTimeTransitionCost / RecurringMonthlySavings, 2), real(null))\n| extend RemediationCli = iff(Eligible, strcat("az storage blob set-tier --account-name ", AccountName, " --container-name \\"", ContainerName, "\\" --name \\"", BlobPath, "\\" --tier ", RecommendedTier, " --auth-mode login"), "No tier change recommended")\n| extend RecommendationReason = case(IsUnsupportedConfig, "Unsupported configuration: Premium block blob, GPv1, or Append/Page blob does not support online SetBlobTier.", isnull(SizeGB), "Insufficient data because complete blob size could not be established from observed transactions.", ObservedTier == "Unknown", strcat("Scenario only: current tier unconfirmed; ", LowestScenarioTier, " has lowest hypothetical operating cost."), SizeEstimationMethod == "UserAssumedSize", strcat("Scenario only using assumed size; ", LowestScenarioTier, " is lowest cost."), RecommendationCategory == "Down-Tiering", strcat("Move from ", ObservedTier, " to ", RecommendedTier, " because observed retrieval activity (", tostring(round(pRetGB, 3)), " GiB/mo) is low and capacity savings exceed additional transaction and retrieval costs."), RecommendationCategory == "Up-Tiering", strcat("Move from ", ObservedTier, " to ", RecommendedTier, " because historical retrieval volume (", tostring(round(pRetGB, 2)), " GiB/mo) produces higher operating costs in ", ObservedTier, " than in ", RecommendedTier, "."), BestTier != ObservedTier and BestNet <= 0.0 and mSav > 0.0, strcat("Retain ", ObservedTier, " because one-time transition/early-deletion charges ($", tostring(round(CandTrans, 2)), ") exceed ", tostring(ProjectionMonths), "-month gross savings."), strcat("Retain ", ObservedTier, " because alternative tiers do not provide sufficient projected net savings."))\n| where (CurrentTierParam == "All" or ObservedTier == CurrentTierParam) and (RecTierParam == "All" or RecommendedTier startswith RecTierParam);\nlet AcctStats = ParsedAll\n| summarize\n    EarliestLogUtc = min(TimeGenerated),\n    LatestLogUtc = max(TimeGenerated),\n    TotalTransactions = count(),\n    UnclassifiedTransactions = countif(BillingCategory == "Unclassified"),\n    SasTokensScrubbed = countif(HasSasToken)\n    by _ResourceId;\nlet BlobStats = ScoredBlobs\n| summarize\n    ObservedBlobs = count(),\n    UnknownSizeBlobs = countif(isnull(SizeGB)),\n    UnknownTierBlobs = countif(ObservedTier == "Unknown"),\n    UnsupportedBlobs = countif(RecommendationCategory == "Unsupported"),\n    LowConfidenceBlobs = countif(RecommendationConfidence == "Low"),\n    ScenarioOnlyBlobs = countif(RecommendationCategory == "Scenario Only")\n    by _ResourceId;\nAcctStats\n| join kind=leftouter BlobStats on _ResourceId\n| join kind=leftouter AccountMeta on _ResourceId\n| extend ObservedSpanDays = round(todouble(datetime_diff(\'second\', LatestLogUtc, EarliestLogUtc)) / 86400.0, 2)\n| extend CoveragePct = round(min_of(100.0, (ObservedSpanDays / RequestedDays) * 100.0), 1)\n| extend CoverageConfidence = case(CoveragePct >= 80.0, "High", CoveragePct >= 25.0, "Medium", "Low")\n| project\n    StorageAccountResourceId = _ResourceId,\n    AccountPortalUrl = MakePortalResUrl(ArgTenantId, _ResourceId, "/overview"),\n    CoverageConfidence,\n    CoveragePct,\n    ObservedSpanDays,\n    RequestedDays = round(RequestedDays, 1),\n    TotalTransactions,\n    ObservedBlobs = coalesce(ObservedBlobs, 0),\n    UnknownSizeBlobs = coalesce(UnknownSizeBlobs, 0),\n    UnknownTierBlobs = coalesce(UnknownTierBlobs, 0),\n    UnclassifiedTransactions,\n    UnsupportedBlobs = coalesce(UnsupportedBlobs, 0),\n    SasTokensScrubbed,\n    EarliestLogUtc,\n    LatestLogUtc\n| order by TotalTransactions desc'
        size: 0
        title: 'Per-Account Log Coverage, Security Hygiene & Data Quality Scorecard'
        timeContextFromParameter: 'ObservationPeriod'
        queryType: 0
        resourceType: 'microsoft.operationalinsights/workspaces'
        crossComponentResources: [
          '{Workspace}'
        ]
        visualization: 'table'
        showExportToExcel: true
        gridSettings: {
          formatters: [
            {
              columnMatch: '^(RecurringMonthlySavings|MonthlySavings|ProjectedNetSavings|ProjectedAnnualNetSavings|MonthlyDelta)$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'colors'
                thresholdsGrid: [
                  {
                    operator: '>'
                    thresholdValue: '0'
                    representation: 'green'
                  }
                  {
                    operator: '<'
                    thresholdValue: '0'
                    representation: 'redBright'
                  }
                  {
                    operator: 'Default'
                    representation: 'gray'
                  }
                ]
              }
              numberFormat: {
                unit: 0
                options: {
                  style: 'currency'
                  currency: 'USD'
                  minimumFractionDigits: 2
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^(CurrentMonthlyRetrievalCharges|OneTimeTransitionCost|TransitionCost)$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'colors'
                thresholdsGrid: [
                  {
                    operator: '>'
                    thresholdValue: '5'
                    representation: 'redBright'
                  }
                  {
                    operator: '>'
                    thresholdValue: '0.01'
                    representation: 'orange'
                  }
                  {
                    operator: 'Default'
                    representation: 'blue'
                  }
                ]
              }
              numberFormat: {
                unit: 0
                options: {
                  style: 'currency'
                  currency: 'USD'
                  minimumFractionDigits: 2
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^(CurrentMonthlyCost|OptimizedMonthlyCost|RecommendedMonthlyCost|CurrentEstimatedCost|RecommendedEstimatedCost|EstimatedHotCost|EstimatedCoolCost|EstimatedColdCost|WarmerMonthlyCost|ColderMonthlyCost)$'
              formatter: 0
              numberFormat: {
                unit: 0
                options: {
                  style: 'currency'
                  currency: 'USD'
                  minimumFractionDigits: 2
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^(CapacityPerGiBMonth|RetrievalPerGiB|ReadPer10k|WritePer10k|ListPer10k|OtherPer10k)$'
              formatter: 0
              numberFormat: {
                unit: 0
                options: {
                  style: 'currency'
                  currency: 'USD'
                  minimumFractionDigits: 4
                  maximumFractionDigits: 5
                }
              }
            }
            {
              columnMatch: '^(ObservedCapacityGiB|EstimatedCapacityGiB|EstimatedSizeGiB|MonthlyReadGiB|MonthlyRetrievedGiB|BreakEvenRetrievalGiB|SimulatedRetrievalGiB|RetrievedGiB)$'
              formatter: 0
              numberFormat: {
                unit: 0
                options: {
                  style: 'decimal'
                  useGrouping: true
                  minimumFractionDigits: 2
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^(SavingsPercentage|CoveragePct)$'
              formatter: 0
              numberFormat: {
                unit: 1
                options: {
                  style: 'decimal'
                  minimumFractionDigits: 1
                  maximumFractionDigits: 1
                }
              }
            }
            {
              columnMatch: '^(PaybackMonths|DaysSinceLastRead|ObservedSpanDays|RequestedDays)$'
              formatter: 0
              numberFormat: {
                unit: 0
                options: {
                  style: 'decimal'
                  useGrouping: true
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^(Blobs|ObservedBlobs|DownTier|UpTier|HighConf|ExcludedOrUnknown|ReadOps|WriteOps|ListOps|MonthlyReadOps|MonthlyWriteOps|MatchingBlobs|RowLimit|MinRetentionDays|TotalTransactions|UnknownSizeBlobs|UnknownTierBlobs|UnclassifiedTransactions|UnsupportedBlobs|SasTokensScrubbed|Transactions|Successful|Billable)$'
              formatter: 0
              numberFormat: {
                unit: 0
                options: {
                  style: 'decimal'
                  useGrouping: true
                  maximumFractionDigits: 0
                }
              }
            }
            {
              columnMatch: '^(CurrentTier|ObservedCurrentTier|RecommendedTier|Tier|EconomicalWinner|DefaultTier)$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'colors'
                thresholdsGrid: [
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Hot'
                    representation: 'orange'
                  }
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Cool'
                    representation: 'lightBlue'
                  }
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Cold'
                    representation: 'blue'
                  }
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Archive'
                    representation: 'purple'
                  }
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Premium'
                    representation: 'magenta'
                  }
                  {
                    operator: 'Default'
                    representation: 'gray'
                  }
                ]
              }
            }
            {
              columnMatch: '^(RecommendationConfidence|Confidence|CoverageConfidence)$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'icons'
                thresholdsGrid: [
                  {
                    operator: '=='
                    thresholdValue: 'High'
                    representation: 'success'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Medium'
                    representation: 'warning'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Low'
                    representation: 'orange'
                  }
                  {
                    operator: 'Default'
                    representation: 'unknown'
                  }
                ]
              }
            }
            {
              columnMatch: '^RecommendationCategory$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'colors'
                thresholdsGrid: [
                  {
                    operator: '=='
                    thresholdValue: 'Down-Tiering'
                    representation: 'green'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Up-Tiering'
                    representation: 'green'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Retain Current Tier'
                    representation: 'blue'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Scenario Only'
                    representation: 'orange'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Unsupported'
                    representation: 'redBright'
                  }
                  {
                    operator: 'Default'
                    representation: 'gray'
                  }
                ]
              }
            }
            {
              columnMatch: '^Supported$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'icons'
                thresholdsGrid: [
                  {
                    operator: '=='
                    thresholdValue: 'Supported'
                    representation: 'success'
                  }
                  {
                    operator: 'Default'
                    representation: 'disabled'
                  }
                ]
              }
            }
            {
              columnMatch: '^CompletenessStatus$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'icons'
                thresholdsGrid: [
                  {
                    operator: 'startsWith'
                    thresholdValue: 'COMPLETE'
                    representation: 'success'
                  }
                  {
                    operator: 'Default'
                    representation: 'warning'
                  }
                ]
              }
            }
            {
              columnMatch: '^(LastObservedRead|LastObservedWrite|EarliestLogUtc|LatestLogUtc)$'
              formatter: 6
              dateFormat: {
                showUtcTime: true
                formatName: 'shortDateTimePattern'
              }
            }
            {
              columnMatch: '^StorageAccountResourceId$'
              formatter: 13
              formatOptions: {
                linkColumn: 'AccountPortalUrl'
                linkTarget: 'Url'
                showIcon: true
              }
            }
            {
              columnMatch: '^(AccountPortalUrl|ContainerPortalUrl|RgPortalUrl|SubPortalUrl)$'
              formatter: 5
            }
          ]
          labelSettings: [
            {
              columnId: 'StorageAccountResourceId'
              label: 'Storage Account'
            }
            {
              columnId: 'Container'
              label: 'Container'
            }
            {
              columnId: 'BlobPath'
              label: 'Blob Path'
            }
            {
              columnId: 'AccountSku'
              label: 'Account SKU'
            }
            {
              columnId: 'DefaultTier'
              label: 'Default Tier'
            }
            {
              columnId: 'UsedCapacityBytes'
              label: 'Used Capacity (Avg)'
            }
            {
              columnId: 'TotalTransactions'
              label: 'Total Transactions'
            }
            {
              columnId: 'CurrentTier'
              label: 'Current Tier'
            }
            {
              columnId: 'ObservedCurrentTier'
              label: 'Current Tier'
            }
            {
              columnId: 'RecommendedTier'
              label: 'Recommended Tier'
            }
            {
              columnId: 'RecommendationCategory'
              label: 'Action Category'
            }
            {
              columnId: 'Blobs'
              label: 'Active Blobs'
            }
            {
              columnId: 'ObservedBlobs'
              label: 'Active Blobs'
            }
            {
              columnId: 'ObservedCapacityGiB'
              label: 'Capacity (GiB)'
            }
            {
              columnId: 'EstimatedCapacityGiB'
              label: 'Capacity (GiB)'
            }
            {
              columnId: 'EstimatedSizeGiB'
              label: 'Size (GiB)'
            }
            {
              columnId: 'SizeEstimationMethod'
              label: 'Size Method'
            }
            {
              columnId: 'MonthlyReadGiB'
              label: 'Monthly Read (GiB)'
            }
            {
              columnId: 'MonthlyRetrievedGiB'
              label: 'Monthly Read (GiB)'
            }
            {
              columnId: 'MonthlyReadOps'
              label: 'Monthly Read Ops'
            }
            {
              columnId: 'MonthlyWriteOps'
              label: 'Monthly Write Ops'
            }
            {
              columnId: 'ReadOps'
              label: 'Read Ops'
            }
            {
              columnId: 'WriteOps'
              label: 'Write Ops'
            }
            {
              columnId: 'ListOps'
              label: 'List Ops'
            }
            {
              columnId: 'CurrentMonthlyCost'
              label: 'Current ($/mo)'
            }
            {
              columnId: 'CurrentEstimatedCost'
              label: 'Current ($/mo)'
            }
            {
              columnId: 'OptimizedMonthlyCost'
              label: 'Optimized ($/mo)'
            }
            {
              columnId: 'RecommendedMonthlyCost'
              label: 'Recommended ($/mo)'
            }
            {
              columnId: 'RecommendedEstimatedCost'
              label: 'Recommended ($/mo)'
            }
            {
              columnId: 'MonthlySavings'
              label: 'Savings ($/mo)'
            }
            {
              columnId: 'RecurringMonthlySavings'
              label: 'Savings ($/mo)'
            }
            {
              columnId: 'MonthlyDelta'
              label: 'Monthly Savings ($/mo)'
            }
            {
              columnId: 'SavingsPercentage'
              label: 'Savings (%)'
            }
            {
              columnId: 'TransitionCost'
              label: 'Transition ($)'
            }
            {
              columnId: 'OneTimeTransitionCost'
              label: 'Transition ($)'
            }
            {
              columnId: 'CurrentMonthlyRetrievalCharges'
              label: 'Retrieval Bleed ($/mo)'
            }
            {
              columnId: 'ProjectedNetSavings'
              label: 'Net Savings ($)'
            }
            {
              columnId: 'ProjectedAnnualNetSavings'
              label: 'Net Savings ($)'
            }
            {
              columnId: 'PaybackMonths'
              label: 'Payback (Mo)'
            }
            {
              columnId: 'Confidence'
              label: 'Confidence'
            }
            {
              columnId: 'RecommendationConfidence'
              label: 'Confidence'
            }
            {
              columnId: 'CoverageConfidence'
              label: 'Coverage Confidence'
            }
            {
              columnId: 'RecommendedTierMix'
              label: 'Recommended Tier Mix'
            }
            {
              columnId: 'EstimatedHotCost'
              label: 'Hot ($/mo)'
            }
            {
              columnId: 'EstimatedCoolCost'
              label: 'Cool ($/mo)'
            }
            {
              columnId: 'EstimatedColdCost'
              label: 'Cold ($/mo)'
            }
            {
              columnId: 'LastObservedRead'
              label: 'Last Read (UTC)'
            }
            {
              columnId: 'LastObservedWrite'
              label: 'Last Write (UTC)'
            }
            {
              columnId: 'DaysSinceLastRead'
              label: 'Days Since Read'
            }
            {
              columnId: 'DownTier'
              label: 'Down-Tier Blobs'
            }
            {
              columnId: 'UpTier'
              label: 'Up-Tier Blobs'
            }
            {
              columnId: 'HighConf'
              label: 'High Confidence'
            }
            {
              columnId: 'ExcludedOrUnknown'
              label: 'Excluded / Unknown'
            }
            {
              columnId: 'ResourceGroup'
              label: 'Resource Group'
            }
            {
              columnId: 'Subscription'
              label: 'Subscription'
            }
            {
              columnId: 'RecommendationReason'
              label: 'Recommendation Rationale'
            }
            {
              columnId: 'RemediationCli'
              label: 'CLI Remediation Preview (Read-Only)'
            }
            {
              columnId: 'LifecyclePolicySnippet'
              label: 'Lifecycle Rule JSON (Read-Only Preview)'
            }
            {
              columnId: 'Component'
              label: 'Cost Component'
            }
            {
              columnId: 'MatchingBlobs'
              label: 'Matching Blobs'
            }
            {
              columnId: 'RowLimit'
              label: 'Row Limit'
            }
            {
              columnId: 'CompletenessStatus'
              label: 'Completeness Status'
            }
            {
              columnId: 'InactivityBucket'
              label: 'Read Inactivity Bucket'
            }
            {
              columnId: 'Comparison'
              label: 'Tier Comparison'
            }
            {
              columnId: 'BreakEvenRetrievalGiB'
              label: 'Break-Even Retrieval (GiB/mo)'
            }
            {
              columnId: 'SimulatedRetrievalGiB'
              label: 'Simulated Retrieval (GiB/mo)'
            }
            {
              columnId: 'WarmerMonthlyCost'
              label: 'Warmer Tier ($/mo)'
            }
            {
              columnId: 'ColderMonthlyCost'
              label: 'Colder Tier ($/mo)'
            }
            {
              columnId: 'EconomicalWinner'
              label: 'Recommended Tier'
            }
            {
              columnId: 'Tier'
              label: 'Access Tier'
            }
            {
              columnId: 'Supported'
              label: 'Availability'
            }
            {
              columnId: 'CapacityPerGiBMonth'
              label: 'Capacity ($/GiB-mo)'
            }
            {
              columnId: 'RetrievalPerGiB'
              label: 'Retrieval ($/GiB)'
            }
            {
              columnId: 'ReadPer10k'
              label: 'Read ($/10k)'
            }
            {
              columnId: 'WritePer10k'
              label: 'Write ($/10k)'
            }
            {
              columnId: 'ListPer10k'
              label: 'List ($/10k)'
            }
            {
              columnId: 'OtherPer10k'
              label: 'Other ($/10k)'
            }
            {
              columnId: 'MinRetentionDays'
              label: 'Min Retention (Days)'
            }
            {
              columnId: 'Region'
              label: 'Region'
            }
            {
              columnId: 'Redundancy'
              label: 'Redundancy'
            }
            {
              columnId: 'Currency'
              label: 'Currency'
            }
            {
              columnId: 'Unit'
              label: 'Billing Unit'
            }
            {
              columnId: 'EffectiveDate'
              label: 'Effective Date'
            }
            {
              columnId: 'PricingSource'
              label: 'Pricing Source'
            }
            {
              columnId: 'CoveragePct'
              label: 'Coverage (%)'
            }
            {
              columnId: 'ObservedSpanDays'
              label: 'Observed Span (Days)'
            }
            {
              columnId: 'RequestedDays'
              label: 'Window (Days)'
            }
            {
              columnId: 'UnknownSizeBlobs'
              label: 'Unknown Size'
            }
            {
              columnId: 'UnknownTierBlobs'
              label: 'Unknown Tier'
            }
            {
              columnId: 'UnclassifiedTransactions'
              label: 'Unclassified Ops'
            }
            {
              columnId: 'UnsupportedBlobs'
              label: 'Unsupported Blobs'
            }
            {
              columnId: 'SasTokensScrubbed'
              label: 'SAS URIs Scrubbed'
            }
            {
              columnId: 'EarliestLogUtc'
              label: 'Earliest Log (UTC)'
            }
            {
              columnId: 'LatestLogUtc'
              label: 'Latest Log (UTC)'
            }
            {
              columnId: 'OperationName'
              label: 'Operation Name'
            }
            {
              columnId: 'Category'
              label: 'Log Category'
            }
            {
              columnId: 'BillingCategory'
              label: 'Billing Category'
            }
            {
              columnId: 'Transactions'
              label: 'Total Ops'
            }
            {
              columnId: 'Successful'
              label: 'Successful Ops'
            }
            {
              columnId: 'Billable'
              label: 'Billable Ops'
            }
            {
              columnId: 'RetrievedGiB'
              label: 'Retrieved (GiB)'
            }
            {
              columnId: 'ColumnName'
              label: 'Column Name'
            }
            {
              columnId: 'ColumnType'
              label: 'Column Type'
            }
            {
              columnId: 'DataType'
              label: 'Data Type'
            }
          ]
          filter: true
        }
        exportToExcelOptions: 'visible'
      }
      name: 'sec12-dq-summary'
      conditionalVisibility: {
        parameterName: 'ActiveTab'
        comparison: 'isEqualTo'
        value: 'DataQualityAndDocs'
      }
    }
    {
      'type': 3
      content: {
        version: 'KqlItem/1.0'
        query: 'let WindowStart = {ObservationPeriod:start};\nlet WindowEnd = {ObservationPeriod:end};\nlet RequestedDays = max_of(0.0417, todouble(datetime_diff(\'second\', WindowEnd, WindowStart)) / 86400.0);\nlet NormalizationFloorDays = coalesce(todouble(\'{NormalizationFloorDays:escape}\'), 1.0);\nlet RawSub = \'{Subscription:escape}\';\nlet SubFilter = split(RawSub, \',\');\nlet FilterAllSubs = isempty(RawSub) or RawSub == \'*\' or RawSub == \'value::all\' or set_has_element(SubFilter, \'*\') or set_has_element(SubFilter, \'value::all\');\nlet RawAcct = tolower(\'{StorageAccount:escape}\');\nlet AcctFilter = split(RawAcct, \',\');\nlet FilterAllAccts = isempty(RawAcct) or RawAcct == \'*\' or RawAcct == \'value::all\' or set_has_element(AcctFilter, \'*\') or set_has_element(AcctFilter, \'value::all\');\nlet RawCont = \'{Container:escape}\';\nlet ContFilter = split(RawCont, \',\');\nlet FilterAllConts = isempty(RawCont) or RawCont == \'*\' or RawCont == \'value::all\' or set_has_element(ContFilter, \'*\') or set_has_element(ContFilter, \'value::all\');\nlet RawBlobSearch = trim(@\'["\\s]+\', \'{BlobFilter:escape}\');\nlet BlobSearch = iff(RawBlobSearch == \'<unset>\', \'\', RawBlobSearch);\nlet CurrentTierParam = iff(isempty(\'{CurrentTier:escape}\'), \'All\', \'{CurrentTier:escape}\');\nlet RecTierParam = iff(isempty(\'{RecommendedTier:escape}\'), \'All\', \'{RecommendedTier:escape}\');\nlet DefaultRedundancy = iff(isempty(\'{Redundancy:escape}\'), \'LRS\', \'{Redundancy:escape}\');\nlet ProjectionMonths = max_of(1.0, coalesce(todouble(\'{ProjectionMonths:escape}\'), 12.0));\nlet MinimumMonthlySavings = max_of(0.0, coalesce(todouble(\'{MinimumMonthlySavings:escape}\'), 1.0));\nlet MinimumSavingsPercent = max_of(0.0, coalesce(todouble(\'{MinimumSavingsPercent:escape}\'), 10.0));\nlet MinimumConfidence = iff(isempty(\'{MinimumConfidence:escape}\'), \'Medium\', \'{MinimumConfidence:escape}\');\nlet MaximumResults = max_of(1, coalesce(toint(\'{MaximumResults:escape}\'), 1000));\nlet IncludeArchive = (\'{IncludeArchive:escape}\' == \'true\');\nlet IncludeUnknownTier = (\'{IncludeUnknownTier:escape}\' != \'false\');\nlet IncludeFailedOperations = (\'{IncludeFailedOperations:escape}\' != \'false\');\nlet IncludeAssumedEstimates = (\'{IncludeAssumedEstimates:escape}\' == \'true\');\nlet AssumedBlobSizeGB = max_of(0.001, coalesce(todouble(\'{AssumedBlobSizeGB:escape}\'), 1.0));\nlet CapParts = split(\'{CustomCapRates:escape}\', \',\');\nlet RetParts = split(\'{CustomRetrRates:escape}\', \',\');\nlet OvHotCap  = todouble(tostring(CapParts[0]));\nlet OvCoolCap = todouble(tostring(CapParts[1]));\nlet OvColdCap = todouble(tostring(CapParts[2]));\nlet OvCoolRet = todouble(tostring(RetParts[0]));\nlet OvColdRet = todouble(tostring(RetParts[1]));\nlet ConfidenceRank = (c: string) { case(c == "High", 3, c == "Medium", 2, c == "Low", 1, 0) };\nlet MinConfRank = ConfidenceRank(MinimumConfidence);\nlet AccountMeta = print s = \'{AccountMetadataCompact:escape}\'\n    | mv-expand Entry = split(s, \';\') to typeof(string)\n    | where isnotempty(Entry) and Entry contains \'~\'\n    | extend p = split(Entry, \'~\')\n    | project _ResourceId = tolower(tostring(p[0])), ArgDefaultTier = tostring(p[1]), ArgSku = tostring(p[2]), ArgKind = tostring(p[3]), ArgIsHns = tobool(p[4]), ArgTenantId = tostring(p[5]);\nlet MakePortalResUrl = (tid: string, resPath: string, suffix: string) { strcat(iff(isnotempty(tid), strcat("https://portal.azure.com/#@", tid, "/resource"), "https://portal.azure.com/#resource"), resPath, suffix) };\nlet MakeContainerUrl = (tid: string, acctId: string, contName: string) { strcat(iff(isnotempty(tid), strcat("https://portal.azure.com/#@", tid, "/view"), "https://portal.azure.com/#view"), "/Microsoft_Azure_Storage/ContainerMenuBlade/~/overview/storageAccountId/", replace_string(acctId, "/", "%2F"), "/path/", contName) };\nlet PricingByRed = datatable(EffectiveRedundancy:string, HotCap:real, HotW:real, HotR:real, HotO:real, HotRet:real, ListPer10k:real, CoolCap:real, CoolW:real, CoolR:real, CoolO:real, CoolRet:real, CoolMinDays:real, ColdCap:real, ColdW:real, ColdR:real, ColdO:real, ColdRet:real, ColdMinDays:real, ArchCap:real, ArchW:real, ArchR:real, ArchO:real, ArchRet:real, ArchMinDays:real, ArchSupported:bool)\n[\n    "LRS", 0.0208,0.055, 0.0044,0.0044,0.0,0.055,  0.0152,0.10, 0.01,  0.0044,0.01,30.0, 0.0036,0.18, 0.10, 0.0044,0.03,90.0, 0.00099,0.11,5.50,0.0044,0.02,180.0,true,\n    "ZRS", 0.0260,0.0688,0.0055,0.0055,0.0,0.0688, 0.0190,0.125,0.0125,0.0055,0.01,30.0, 0.0045,0.225,0.125,0.0055,0.03,90.0, 0.0,    0.0, 0.0, 0.0,   0.0, 180.0,false,\n    "GRS", 0.0458,0.11,  0.0044,0.0044,0.0,0.11,   0.0254,0.20, 0.01,  0.0044,0.01,30.0, 0.0081,0.36, 0.10, 0.0044,0.03,90.0, 0.00299,0.21,5.50,0.0044,0.02,180.0,true\n]\n| extend HotCap = coalesce(OvHotCap, HotCap), CoolCap = coalesce(OvCoolCap, CoolCap), ColdCap = coalesce(OvColdCap, ColdCap), CoolRet = coalesce(OvCoolRet, CoolRet), ColdRet = coalesce(OvColdRet, ColdRet);\nlet EmptyLogs = datatable(TimeGenerated:datetime, _ResourceId:string, _SubscriptionId:string, AccountName:string, Category:string, OperationName:string, ObjectKey:string, Uri:string, StatusCode:string, StatusText:string, AccessTier:string, ContentLengthHeader:long, RequestBodySize:long, ResponseBodySize:long, _BilledSize:real)[];\nlet LiveEvents = union isfuzzy=true EmptyLogs, (\n    StorageBlobLogs\n    | where TimeGenerated between (WindowStart .. WindowEnd)\n    | project TimeGenerated, _ResourceId = tostring(split(tolower(tostring(_ResourceId)), "/blobservices/")[0]), _SubscriptionId = tolower(tostring(column_ifexists("_SubscriptionId", ""))), AccountName = tostring(AccountName), Category = tostring(Category), OperationName = tostring(OperationName), ObjectKey = tostring(ObjectKey), Uri = tostring(Uri), StatusCode = tostring(StatusCode), StatusText = tostring(StatusText), AccessTier = tostring(column_ifexists("AccessTier", "")), DestinationAccessTier = tostring(column_ifexists("DestinationAccessTier", "")), ContentLengthHeader = tolong(column_ifexists("ContentLengthHeader", long(0))), RequestBodySize = tolong(RequestBodySize), ResponseBodySize = tolong(ResponseBodySize), _BilledSize = todouble(column_ifexists("_BilledSize", real(1200.0)))\n);\nlet RawEvents = LiveEvents\n| extend SubscriptionId = iff(isnotempty(_SubscriptionId), _SubscriptionId, tostring(split(_ResourceId, "/")[2])), ResourceGroup = tostring(split(_ResourceId, "/")[4]), AccountName = iff(isnotempty(AccountName), AccountName, tostring(split(_ResourceId, "/")[8])), DestinationAccessTier = tostring(column_ifexists("DestinationAccessTier", ""))\n| where (FilterAllSubs or SubscriptionId in (SubFilter) or strcat("/subscriptions/", SubscriptionId) in (SubFilter)) and (FilterAllAccts or _ResourceId in (AcctFilter) or tolower(AccountName) in (AcctFilter));\nlet AccountSpan = RawEvents | summarize E = min(TimeGenerated), L = max(TimeGenerated) by _ResourceId | extend RawSpanDays = todouble(datetime_diff(\'second\', L, E)) / 86400.0 | extend ObservationDays = max_of(NormalizationFloorDays, RawSpanDays);\nlet ParsedAll = RawEvents\n| extend HasSasToken = (Uri has "sig="), CleanKey = trim(@\'["\\s]+\', ObjectKey), ParsedUri = parse_url(Uri)\n| extend ResTypeParam = tolower(tostring(ParsedUri.["Query Parameters"].restype)), FlushPositionBytes = tolong(ParsedUri.["Query Parameters"].position), RawNoSlash = trim_start("/", CleanKey)\n| extend RelPath = iff(isnotempty(RawNoSlash) and isnotempty(AccountName) and tolower(RawNoSlash) startswith strcat(tolower(AccountName), "/"), substring(RawNoSlash, strlen(AccountName) + 1), iff(tolower(RawNoSlash) == tolower(AccountName), "", iff(isnotempty(RawNoSlash), RawNoSlash, trim_start("/", tostring(ParsedUri.Path)))))\n| extend SlashIdx = indexof(RelPath, "/")\n| extend RawContainer = iff(SlashIdx < 0, RelPath, substring(RelPath, 0, SlashIdx)), RawBlob = iff(SlashIdx < 0, "", substring(RelPath, SlashIdx + 1))\n| extend IsAccountOp = isempty(RawContainer) or OperationName in ("ListContainers","ListFilesystems","GetAccountInformation","GetBlobServiceProperties","SetBlobServiceProperties","GetBlobServiceStats","GetUserDelegationKey")\n| extend ContainerName = iff(IsAccountOp, "", url_decode(RawContainer))\n| where FilterAllConts or IsAccountOp or ContainerName in (ContFilter)\n| extend IsContainerOp = IsAccountOp or isempty(RawBlob) or ResTypeParam in ("container", "filesystem") or OperationName in ("ListBlobs","CreateContainer","DeleteContainer","RestoreContainer","FindBlobsByTags","ListFilesystemDir","ListFilesystemFile","GetContainerProperties","GetContainerMetadata","GetContainerACL","SetContainerMetadata","SetContainerACL","GetContainerServiceMetadata","SetContainerServiceMetadata","CreateFilesystem","DeleteFilesystem","GetFilesystemProperties","SetFilesystemProperties")\n| extend BlobPath = iff(IsContainerOp, "", url_decode(RawBlob))\n| where isempty(BlobSearch) or IsContainerOp or BlobPath contains BlobSearch\n| extend BillingCategory = case(\n    OperationName in ("GetBlob","QueryBlobContents","ReadFile","GetFileProperties","GetPathStatus","GetPathAccessControl"), "Read",\n    OperationName in ("PutBlob","PutBlobFromURL","PutBlock","PutBlockFromURL","PutBlockList","AppendBlock","AppendBlockThroughCopy","SealBlob","PutPage","CopyBlob","CopyBlobFromURL","UndeleteBlob","CreateFilesystem","SetFilesystemProperties","CreatePathFile","CreatePathDir","AppendFile","FlushFile","SetFileProperties","SetPathAccessControl","SetPathAccessControlRecursive","RenamePathFile","RenamePathDir"), "Write",\n    OperationName in ("ListBlobs","ListContainers","CreateContainer","RestoreContainer","FindBlobsByTags","ListFilesystems","ListFilesystemDir","ListFilesystemFile"), "List",\n    OperationName in ("GetBlobProperties","GetBlobMetadata","GetBlobTags","GetBlockList","SetBlobProperties","SetBlobMetadata","SetBlobTags","SetBlobExpiry","SnapshotBlob","AcquireBlobLease","RenewBlobLease","ReleaseBlobLease","BreakBlobLease","ChangeBlobLease","LeaseFile","AbortCopyBlob","IncrementalCopyBlob","GetAccountInformation","GetBlobServiceProperties","SetBlobServiceProperties","GetBlobServiceStats","GetUserDelegationKey","BlobPreflightRequest","GetContainerProperties","GetContainerMetadata","GetContainerACL","SetContainerMetadata","SetContainerACL","GetFilesystemProperties","AcquireContainerLease","RenewContainerLease","ReleaseContainerLease","BreakContainerLease","ChangeContainerLease","GetContainerServiceMetadata","SetContainerServiceMetadata"), "Other",\n    OperationName == "SetBlobTier", "TierChange",\n    OperationName in ("DeleteBlob","DeleteContainer","DeleteFile","DeleteDirectory","DeleteFilesystem"), "Free",\n    "Unclassified")\n| extend CountsRetrievalBytes = OperationName in ("GetBlob","QueryBlobContents","ReadFile")\n| extend IsSuccess = StatusCode in ("200", "201", "202", "204", "206", "304") or StatusText in~ ("Success", "PartialContent")\n| extend IsBillableOp = BillingCategory != "Free" and (IsSuccess or (IncludeFailedOperations and StatusCode startswith "4" and not(StatusCode in ("401", "403"))));\nlet BlobScoped = ParsedAll\n| where isnotempty(BlobPath) and not(ContainerName in ("$logs", "$blobchangefeed"))\n| extend BlobId = strcat(_ResourceId, "|", ContainerName, "|", BlobPath), UploadBytes = iff(ContentLengthHeader > 0, ContentLengthHeader, coalesce(RequestBodySize, long(0))), ExplicitBlobTier = iff(IsSuccess and OperationName in ("SetBlobTier","PutBlob","PutBlockList","CopyBlob","CopyBlobFromURL","FlushFile") and isnotempty(AccessTier), AccessTier, DestinationAccessTier)\n| extend PutBlobTs = iff(StatusCode == "201" and OperationName == "PutBlob" and UploadBytes > 0, TimeGenerated, datetime(1970-01-01)), PutBlobVal = iff(StatusCode == "201" and OperationName == "PutBlob" and UploadBytes > 0, UploadBytes, long(null)), FullReadTs = iff(StatusCode == "200" and StatusText !~ "PartialContent" and OperationName in ("GetBlob", "ReadFile") and ResponseBodySize > 0, TimeGenerated, datetime(1970-01-01)), FullReadVal = iff(StatusCode == "200" and StatusText !~ "PartialContent" and OperationName in ("GetBlob", "ReadFile") and ResponseBodySize > 0, ResponseBodySize, long(null)), FlushPosTs = iff(StatusCode in ("200", "201") and OperationName == "FlushFile" and FlushPositionBytes > 0, TimeGenerated, datetime(1970-01-01)), FlushPosVal = iff(StatusCode in ("200", "201") and OperationName == "FlushFile" and FlushPositionBytes > 0, FlushPositionBytes, long(null)), LogTierTs = iff(IsSuccess and isnotempty(AccessTier), TimeGenerated, datetime(1970-01-01)), LogTierVal = iff(IsSuccess and isnotempty(AccessTier), AccessTier, ""), DestTierTs = iff(IsSuccess and isnotempty(ExplicitBlobTier), TimeGenerated, datetime(1970-01-01)), DestTierVal = iff(IsSuccess and isnotempty(ExplicitBlobTier), ExplicitBlobTier, "");\nlet BlobAgg = BlobScoped\n| summarize SuccessfulOpCount = countif(IsSuccess), LastObservedRead = maxif(TimeGenerated, IsSuccess and BillingCategory == "Read"), LastObservedWrite = maxif(TimeGenerated, IsSuccess and BillingCategory == "Write"), ReadOps = countif(IsBillableOp and BillingCategory == "Read"), WriteOps = countif(IsBillableOp and BillingCategory == "Write"), OtherOps = countif(IsBillableOp and BillingCategory in ("Other", "TierChange", "Unclassified")), UnclassifiedOps = countif(BillingCategory == "Unclassified"), ReadBytes = sumif(coalesce(ResponseBodySize, long(0)), IsSuccess and CountsRetrievalBytes), LastDeleteTime = maxif(TimeGenerated, IsSuccess and OperationName in ("DeleteBlob", "DeleteFile")), LastMutatingWriteTime = maxif(TimeGenerated, IsSuccess and OperationName in ("PutBlob","PutBlobFromURL","PutBlockList","AppendBlock","AppendBlockThroughCopy","PutPage","CopyBlob","CopyBlobFromURL","FlushFile","RenamePathFile")), LastTierEntryOrWriteTime = maxif(TimeGenerated, IsSuccess and OperationName in ("PutBlob","PutBlobFromURL","PutBlockList","CopyBlob","CopyBlobFromURL","FlushFile","SetBlobTier")), LastPutBlobTime = maxif(TimeGenerated, StatusCode == "201" and OperationName == "PutBlob" and UploadBytes > 0), arg_max(PutBlobTs, PutBlobVal), LastFullReadTime = maxif(TimeGenerated, StatusCode == "200" and StatusText !~ "PartialContent" and OperationName in ("GetBlob", "ReadFile") and ResponseBodySize > 0), arg_max(FullReadTs, FullReadVal), LastFlushPosTime = maxif(TimeGenerated, StatusCode in ("200", "201") and OperationName == "FlushFile" and FlushPositionBytes > 0), arg_max(FlushPosTs, FlushPosVal), LastBlockCommitTime = maxif(TimeGenerated, StatusCode in ("200", "201") and OperationName in ("PutBlockList", "FlushFile")), BlockCommitCount = countif(StatusCode in ("200", "201") and OperationName in ("PutBlockList", "FlushFile")), HasPutBlockFromUrl = countif(IsSuccess and OperationName == "PutBlockFromURL") > 0, HasAppendOrPage = countif(IsSuccess and OperationName in ("AppendBlock","AppendBlockThroughCopy","SealBlob","PutPage")) > 0, LastSetBlobTierTime = maxif(TimeGenerated, IsSuccess and OperationName == "SetBlobTier"), arg_max(LogTierTs, LogTierVal), arg_max(DestTierTs, DestTierVal) by BlobId, _ResourceId, SubscriptionId, ResourceGroup, AccountName, ContainerName, BlobPath;\nlet BlockSums = BlobScoped | where StatusCode in ("200", "201", "202") and OperationName in ("PutBlock", "AppendFile") | join kind=inner (BlobAgg | where isnotnull(LastBlockCommitTime) | project BlobId, LastBlockCommitTime) on BlobId | where TimeGenerated <= LastBlockCommitTime | summarize BlockSessionBytes = sum(UploadBytes) by BlobId;\nlet ScoredBlobs = BlobAgg\n| where SuccessfulOpCount > 0\n| join kind=leftouter BlockSums on BlobId | join kind=leftouter AccountSpan on _ResourceId | join kind=leftouter AccountMeta on _ResourceId\n| where not(isnotnull(LastDeleteTime) and (isnull(LastMutatingWriteTime) or LastDeleteTime > LastMutatingWriteTime))\n| extend EffectiveRedundancy = case(ArgSku has "ZRS", "ZRS", ArgSku has "GRS", "GRS", ArgSku has "LRS", "LRS", DefaultRedundancy), IsUnsupportedConfig = (ArgSku startswith "Premium" or LogTierVal =~ "Premium" or ArgKind =~ "Storage" or HasAppendOrPage)\n| extend ValidPutBlob = isnotnull(LastPutBlobTime) and (isnull(LastMutatingWriteTime) or LastPutBlobTime >= LastMutatingWriteTime), ValidFullRead = isnotnull(LastFullReadTime) and (isnull(LastMutatingWriteTime) or LastFullReadTime >= LastMutatingWriteTime), ValidFlushPos = isnotnull(LastFlushPosTime) and (isnull(LastMutatingWriteTime) or LastFlushPosTime >= LastMutatingWriteTime), ValidBlockSession = isnotnull(LastBlockCommitTime) and coalesce(BlockSessionBytes, long(0)) > 0 and BlockCommitCount == 1 and not(HasPutBlockFromUrl) and (isnull(LastMutatingWriteTime) or LastBlockCommitTime >= LastMutatingWriteTime)\n| extend SizeBytes = case(ValidFullRead and ValidPutBlob and LastFullReadTime >= LastPutBlobTime, todouble(FullReadVal), ValidPutBlob, todouble(PutBlobVal), ValidFullRead, todouble(FullReadVal), ValidFlushPos, todouble(FlushPosVal), ValidBlockSession, todouble(BlockSessionBytes), IncludeAssumedEstimates, round(AssumedBlobSizeGB * exp2(30), 0), real(null))\n| extend SizeEstimationMethod = case(ValidFullRead and ValidPutBlob and LastFullReadTime >= LastPutBlobTime, "FullGetBlob200", ValidPutBlob, "FullPutBlob201", ValidFullRead, "FullGetBlob200", ValidFlushPos, "ADLSFlushPosition", ValidBlockSession, "BlockUploadSessionSum", IncludeAssumedEstimates, "UserAssumedSize", "Unknown")\n| extend SizeConf = case(SizeEstimationMethod in ("FullGetBlob200","FullPutBlob201","ADLSFlushPosition"), "High", SizeEstimationMethod == "BlockUploadSessionSum", "Medium", SizeEstimationMethod == "UserAssumedSize", "Low", "Insufficient Data")\n| extend HasUnresolvedSetBlobTier = isnotnull(LastSetBlobTierTime) and isempty(DestTierVal) and (isnull(LastMutatingWriteTime) or LastSetBlobTierTime > LastMutatingWriteTime)\n| extend ObservedTier = case(IsUnsupportedConfig, "Premium", DestTierVal in~ ("Hot","Cool","Cold","Archive"), strcat(toupper(substring(DestTierVal,0,1)), tolower(substring(DestTierVal,1))), HasUnresolvedSetBlobTier, "Unknown", LogTierVal in~ ("Hot","Cool","Cold","Archive"), strcat(toupper(substring(LogTierVal,0,1)), tolower(substring(LogTierVal,1))), ArgDefaultTier in~ ("Hot","Cool","Cold"), strcat(toupper(substring(ArgDefaultTier,0,1)), tolower(substring(ArgDefaultTier,1))), "Unknown")\n| extend TierConf = case(isnotempty(DestTierVal) or (not(HasUnresolvedSetBlobTier) and isnotempty(ArgDefaultTier) and LogTierVal =~ ArgDefaultTier), "High", not(HasUnresolvedSetBlobTier) and ObservedTier in ("Hot","Cool","Cold"), "Medium", "Insufficient Data")\n| where IncludeUnknownTier or ObservedTier != "Unknown"\n| join kind=leftouter PricingByRed on EffectiveRedundancy\n| extend SizeGB = SizeBytes / exp2(30), Factor = 30.4375 / coalesce(ObservationDays, RequestedDays)\n| extend pR = todouble(ReadOps)*Factor, pW = todouble(WriteOps)*Factor, pO = todouble(OtherOps)*Factor, pRetGB = (todouble(ReadBytes)/exp2(30))*Factor\n| extend HotCost = iff(isnull(SizeGB), real(null), (SizeGB*HotCap)+((pR/10000.0)*HotR)+((pW/10000.0)*HotW)+((pO/10000.0)*HotO)+(pRetGB*HotRet)), CoolCost = iff(isnull(SizeGB), real(null), (SizeGB*CoolCap)+((pR/10000.0)*CoolR)+((pW/10000.0)*CoolW)+((pO/10000.0)*CoolO)+(pRetGB*CoolRet)), ColdCost = iff(isnull(SizeGB), real(null), (SizeGB*ColdCap)+((pR/10000.0)*ColdR)+((pW/10000.0)*ColdW)+((pO/10000.0)*ColdO)+(pRetGB*ColdRet)), ArchElig = IncludeArchive and coalesce(ArchSupported, false) and not(IsUnsupportedConfig)\n| extend ArchCost = iff(not(ArchElig) or isnull(SizeGB), real(null), (SizeGB*ArchCap)+((pR/10000.0)*ArchR)+((pW/10000.0)*ArchW)+((pO/10000.0)*ArchO)+(pRetGB*ArchRet))\n| extend CurrentCost = case(ObservedTier=="Hot", HotCost, ObservedTier=="Cool", CoolCost, ObservedTier=="Cold", ColdCost, ObservedTier=="Archive", ArchCost, real(null)), SrcRank = case(ObservedTier=="Hot", 1, ObservedTier=="Cool", 2, ObservedTier=="Cold", 3, ObservedTier=="Archive", 4, 0)\n| extend SrcMinRet = case(ObservedTier=="Cool" and ArgKind !~ "BlobStorage", CoolMinDays, ObservedTier=="Cold" and ArgKind !~ "BlobStorage", ColdMinDays, ObservedTier=="Archive", ArchMinDays, 0.0), SrcCap = case(ObservedTier=="Cool", CoolCap, ObservedTier=="Cold", ColdCap, ObservedTier=="Archive", ArchCap, 0.0), SrcRead10k = case(ObservedTier=="Hot", HotR, ObservedTier=="Cool", CoolR, ObservedTier=="Cold", ColdR, ObservedTier=="Archive", ArchR, 0.0), SrcRetrGB = case(ObservedTier=="Cool", CoolRet, ObservedTier=="Cold", ColdRet, ObservedTier=="Archive", ArchRet, 0.0)\n| extend DaysInTier = iff(isnotnull(LastTierEntryOrWriteTime), todouble(datetime_diff(\'second\', WindowEnd, LastTierEntryOrWriteTime))/86400.0, real(null))\n| extend EarlyDelDays = case(SrcMinRet <= 0.0, 0.0, isnotnull(DaysInTier), max_of(0.0, SrcMinRet - DaysInTier), 0.0), HasUnprovenEarlyDel = SrcMinRet > 0.0 and isnull(DaysInTier) and coalesce(RawSpanDays, 0.0) < SrcMinRet\n| extend EarlyPenalty = iff(isnull(SizeGB), 0.0, (EarlyDelDays / 30.4375) * SrcCap * SizeGB)\n| extend tHot = iff(ObservedTier=="Hot" or SrcRank==0 or isnull(SizeGB), 0.0, (SrcRead10k/10000.0)+(SizeGB*SrcRetrGB)+EarlyPenalty), tCool = iff(ObservedTier=="Cool" or SrcRank==0 or isnull(SizeGB), 0.0, iff(2 > SrcRank, (CoolW/10000.0)+EarlyPenalty, (SrcRead10k/10000.0)+(SizeGB*SrcRetrGB)+EarlyPenalty)), tCold = iff(ObservedTier=="Cold" or SrcRank==0 or isnull(SizeGB), 0.0, iff(3 > SrcRank, (ColdW/10000.0)+EarlyPenalty, (SrcRead10k/10000.0)+(SizeGB*SrcRetrGB)+EarlyPenalty)), tArch = iff(not(ArchElig) or ObservedTier=="Archive" or SrcRank==0 or isnull(SizeGB), 0.0, (ArchW/10000.0)+EarlyPenalty)\n| extend nHot = iff(ObservedTier=="Hot" or isnull(CurrentCost), real(-1e9), ((CurrentCost-HotCost)*ProjectionMonths)-tHot), nCool = iff(ObservedTier=="Cool" or isnull(CurrentCost), real(-1e9), ((CurrentCost-CoolCost)*ProjectionMonths)-tCool), nCold = iff(ObservedTier=="Cold" or isnull(CurrentCost), real(-1e9), ((CurrentCost-ColdCost)*ProjectionMonths)-tCold), nArch = iff(not(ArchElig) or ObservedTier=="Archive" or isnull(CurrentCost), real(-1e9), ((CurrentCost-ArchCost)*ProjectionMonths)-tArch)\n| extend BestNet = max_of(nHot, nCool, nCold, nArch)\n| extend BestTier = case(BestNet <= 0.0, ObservedTier, BestNet == nHot, "Hot", BestNet == nCool, "Cool", BestNet == nCold, "Cold", BestNet == nArch, "Archive", ObservedTier), LowestScenarioTier = case(isnull(SizeGB), "Unknown", HotCost <= CoolCost and HotCost <= ColdCost, "Hot", CoolCost <= HotCost and CoolCost <= ColdCost, "Cool", "Cold")\n| extend RecommendationConfidence = case(IsUnsupportedConfig, "Low", isnull(SizeGB), "Insufficient Data", ObservedTier == "Unknown" or SizeEstimationMethod == "UserAssumedSize", "Low", SizeConf == "High" and TierConf == "High" and coalesce(RawSpanDays, 0.0) >= 14.0 and not(HasUnprovenEarlyDel) and UnclassifiedOps == 0, "High", SizeConf in ("High","Medium") and TierConf in ("High","Medium"), "Medium", "Low")\n| extend CandCost = case(BestTier=="Hot", HotCost, BestTier=="Cool", CoolCost, BestTier=="Cold", ColdCost, BestTier=="Archive", ArchCost, CurrentCost), CandTrans = case(BestTier=="Hot", tHot, BestTier=="Cool", tCool, BestTier=="Cold", tCold, BestTier=="Archive", tArch, 0.0)\n| extend mSav = iff(isnull(CurrentCost), 0.0, CurrentCost - CandCost), mPct = iff(isnull(CurrentCost) or CurrentCost <= 0.0, 0.0, ((CurrentCost - CandCost) / CurrentCost) * 100.0)\n| extend Eligible = not(IsUnsupportedConfig) and isnotnull(SizeGB) and ObservedTier in ("Hot","Cool","Cold","Archive") and SizeEstimationMethod != "UserAssumedSize" and BestTier != ObservedTier and mSav >= MinimumMonthlySavings and mPct >= MinimumSavingsPercent and BestNet > 0.0 and ConfidenceRank(RecommendationConfidence) >= MinConfRank\n| extend RecommendedTier = case(IsUnsupportedConfig, ObservedTier, isnull(SizeGB), "Insufficient Data", ObservedTier == "Unknown" or SizeEstimationMethod == "UserAssumedSize", strcat(LowestScenarioTier, " (Scenario)"), Eligible, BestTier, ObservedTier)\n| extend DstRank = case(RecommendedTier=="Hot", 1, RecommendedTier=="Cool", 2, RecommendedTier=="Cold", 3, RecommendedTier=="Archive", 4, SrcRank)\n| extend RecommendationCategory = case(IsUnsupportedConfig, "Unsupported", isnull(SizeGB), "Insufficient Data", ObservedTier == "Unknown" or SizeEstimationMethod == "UserAssumedSize", "Scenario Only", Eligible and DstRank > SrcRank, "Down-Tiering", Eligible and DstRank < SrcRank, "Up-Tiering", "Retain Current Tier")\n| extend RecommendedEstimatedCost = iff(Eligible, CandCost, CurrentCost), RecurringMonthlySavings = iff(Eligible, mSav, 0.0), OneTimeTransitionCost = iff(Eligible, CandTrans, 0.0), ProjectedNetSavings = iff(Eligible, BestNet, 0.0)\n| extend SavingsPercentage = iff(Eligible and CurrentCost > 0.0, (RecurringMonthlySavings / CurrentCost) * 100.0, 0.0), PaybackMonths = iff(Eligible and RecurringMonthlySavings > 0.0, round(OneTimeTransitionCost / RecurringMonthlySavings, 2), real(null))\n| extend RemediationCli = iff(Eligible, strcat("az storage blob set-tier --account-name ", AccountName, " --container-name \\"", ContainerName, "\\" --name \\"", BlobPath, "\\" --tier ", RecommendedTier, " --auth-mode login"), "No tier change recommended")\n| extend RecommendationReason = case(IsUnsupportedConfig, "Unsupported configuration: Premium block blob, GPv1, or Append/Page blob does not support online SetBlobTier.", isnull(SizeGB), "Insufficient data because complete blob size could not be established from observed transactions.", ObservedTier == "Unknown", strcat("Scenario only: current tier unconfirmed; ", LowestScenarioTier, " has lowest hypothetical operating cost."), SizeEstimationMethod == "UserAssumedSize", strcat("Scenario only using assumed size; ", LowestScenarioTier, " is lowest cost."), RecommendationCategory == "Down-Tiering", strcat("Move from ", ObservedTier, " to ", RecommendedTier, " because observed retrieval activity (", tostring(round(pRetGB, 3)), " GiB/mo) is low and capacity savings exceed additional transaction and retrieval costs."), RecommendationCategory == "Up-Tiering", strcat("Move from ", ObservedTier, " to ", RecommendedTier, " because historical retrieval volume (", tostring(round(pRetGB, 2)), " GiB/mo) produces higher operating costs in ", ObservedTier, " than in ", RecommendedTier, "."), BestTier != ObservedTier and BestNet <= 0.0 and mSav > 0.0, strcat("Retain ", ObservedTier, " because one-time transition/early-deletion charges ($", tostring(round(CandTrans, 2)), ") exceed ", tostring(ProjectionMonths), "-month gross savings."), strcat("Retain ", ObservedTier, " because alternative tiers do not provide sufficient projected net savings."))\n| where (CurrentTierParam == "All" or ObservedTier == CurrentTierParam) and (RecTierParam == "All" or RecommendedTier startswith RecTierParam);\nParsedAll\n| summarize Transactions = count(), Successful = countif(IsSuccess), Billable = countif(IsBillableOp), RetrievedGiB = round(todouble(sumif(coalesce(ResponseBodySize, long(0)), IsSuccess and CountsRetrievalBytes)) / exp2(30), 4) by OperationName, Category, BillingCategory\n| order by Transactions desc'
        size: 0
        title: 'Diagnostic Check: Observed Operations & Billing Classification'
        timeContextFromParameter: 'ObservationPeriod'
        queryType: 0
        resourceType: 'microsoft.operationalinsights/workspaces'
        crossComponentResources: [
          '{Workspace}'
        ]
        visualization: 'table'
        showExportToExcel: true
        gridSettings: {
          labelSettings: [
            {
              columnId: 'StorageAccountResourceId'
              label: 'Storage Account'
            }
            {
              columnId: 'Container'
              label: 'Container'
            }
            {
              columnId: 'BlobPath'
              label: 'Blob Path'
            }
            {
              columnId: 'AccountSku'
              label: 'Account SKU'
            }
            {
              columnId: 'DefaultTier'
              label: 'Default Tier'
            }
            {
              columnId: 'UsedCapacityBytes'
              label: 'Used Capacity (Avg)'
            }
            {
              columnId: 'TotalTransactions'
              label: 'Total Transactions'
            }
            {
              columnId: 'CurrentTier'
              label: 'Current Tier'
            }
            {
              columnId: 'ObservedCurrentTier'
              label: 'Current Tier'
            }
            {
              columnId: 'RecommendedTier'
              label: 'Recommended Tier'
            }
            {
              columnId: 'RecommendationCategory'
              label: 'Action Category'
            }
            {
              columnId: 'Blobs'
              label: 'Active Blobs'
            }
            {
              columnId: 'ObservedBlobs'
              label: 'Active Blobs'
            }
            {
              columnId: 'ObservedCapacityGiB'
              label: 'Capacity (GiB)'
            }
            {
              columnId: 'EstimatedCapacityGiB'
              label: 'Capacity (GiB)'
            }
            {
              columnId: 'EstimatedSizeGiB'
              label: 'Size (GiB)'
            }
            {
              columnId: 'SizeEstimationMethod'
              label: 'Size Method'
            }
            {
              columnId: 'MonthlyReadGiB'
              label: 'Monthly Read (GiB)'
            }
            {
              columnId: 'MonthlyRetrievedGiB'
              label: 'Monthly Read (GiB)'
            }
            {
              columnId: 'MonthlyReadOps'
              label: 'Monthly Read Ops'
            }
            {
              columnId: 'MonthlyWriteOps'
              label: 'Monthly Write Ops'
            }
            {
              columnId: 'ReadOps'
              label: 'Read Ops'
            }
            {
              columnId: 'WriteOps'
              label: 'Write Ops'
            }
            {
              columnId: 'ListOps'
              label: 'List Ops'
            }
            {
              columnId: 'CurrentMonthlyCost'
              label: 'Current ($/mo)'
            }
            {
              columnId: 'CurrentEstimatedCost'
              label: 'Current ($/mo)'
            }
            {
              columnId: 'OptimizedMonthlyCost'
              label: 'Optimized ($/mo)'
            }
            {
              columnId: 'RecommendedMonthlyCost'
              label: 'Recommended ($/mo)'
            }
            {
              columnId: 'RecommendedEstimatedCost'
              label: 'Recommended ($/mo)'
            }
            {
              columnId: 'MonthlySavings'
              label: 'Savings ($/mo)'
            }
            {
              columnId: 'RecurringMonthlySavings'
              label: 'Savings ($/mo)'
            }
            {
              columnId: 'MonthlyDelta'
              label: 'Monthly Savings ($/mo)'
            }
            {
              columnId: 'SavingsPercentage'
              label: 'Savings (%)'
            }
            {
              columnId: 'TransitionCost'
              label: 'Transition ($)'
            }
            {
              columnId: 'OneTimeTransitionCost'
              label: 'Transition ($)'
            }
            {
              columnId: 'CurrentMonthlyRetrievalCharges'
              label: 'Retrieval Bleed ($/mo)'
            }
            {
              columnId: 'ProjectedNetSavings'
              label: 'Net Savings ($)'
            }
            {
              columnId: 'ProjectedAnnualNetSavings'
              label: 'Net Savings ($)'
            }
            {
              columnId: 'PaybackMonths'
              label: 'Payback (Mo)'
            }
            {
              columnId: 'Confidence'
              label: 'Confidence'
            }
            {
              columnId: 'RecommendationConfidence'
              label: 'Confidence'
            }
            {
              columnId: 'CoverageConfidence'
              label: 'Coverage Confidence'
            }
            {
              columnId: 'RecommendedTierMix'
              label: 'Recommended Tier Mix'
            }
            {
              columnId: 'EstimatedHotCost'
              label: 'Hot ($/mo)'
            }
            {
              columnId: 'EstimatedCoolCost'
              label: 'Cool ($/mo)'
            }
            {
              columnId: 'EstimatedColdCost'
              label: 'Cold ($/mo)'
            }
            {
              columnId: 'LastObservedRead'
              label: 'Last Read (UTC)'
            }
            {
              columnId: 'LastObservedWrite'
              label: 'Last Write (UTC)'
            }
            {
              columnId: 'DaysSinceLastRead'
              label: 'Days Since Read'
            }
            {
              columnId: 'DownTier'
              label: 'Down-Tier Blobs'
            }
            {
              columnId: 'UpTier'
              label: 'Up-Tier Blobs'
            }
            {
              columnId: 'HighConf'
              label: 'High Confidence'
            }
            {
              columnId: 'ExcludedOrUnknown'
              label: 'Excluded / Unknown'
            }
            {
              columnId: 'ResourceGroup'
              label: 'Resource Group'
            }
            {
              columnId: 'Subscription'
              label: 'Subscription'
            }
            {
              columnId: 'RecommendationReason'
              label: 'Recommendation Rationale'
            }
            {
              columnId: 'RemediationCli'
              label: 'CLI Remediation Preview (Read-Only)'
            }
            {
              columnId: 'LifecyclePolicySnippet'
              label: 'Lifecycle Rule JSON (Read-Only Preview)'
            }
            {
              columnId: 'Component'
              label: 'Cost Component'
            }
            {
              columnId: 'MatchingBlobs'
              label: 'Matching Blobs'
            }
            {
              columnId: 'RowLimit'
              label: 'Row Limit'
            }
            {
              columnId: 'CompletenessStatus'
              label: 'Completeness Status'
            }
            {
              columnId: 'InactivityBucket'
              label: 'Read Inactivity Bucket'
            }
            {
              columnId: 'Comparison'
              label: 'Tier Comparison'
            }
            {
              columnId: 'BreakEvenRetrievalGiB'
              label: 'Break-Even Retrieval (GiB/mo)'
            }
            {
              columnId: 'SimulatedRetrievalGiB'
              label: 'Simulated Retrieval (GiB/mo)'
            }
            {
              columnId: 'WarmerMonthlyCost'
              label: 'Warmer Tier ($/mo)'
            }
            {
              columnId: 'ColderMonthlyCost'
              label: 'Colder Tier ($/mo)'
            }
            {
              columnId: 'EconomicalWinner'
              label: 'Recommended Tier'
            }
            {
              columnId: 'Tier'
              label: 'Access Tier'
            }
            {
              columnId: 'Supported'
              label: 'Availability'
            }
            {
              columnId: 'CapacityPerGiBMonth'
              label: 'Capacity ($/GiB-mo)'
            }
            {
              columnId: 'RetrievalPerGiB'
              label: 'Retrieval ($/GiB)'
            }
            {
              columnId: 'ReadPer10k'
              label: 'Read ($/10k)'
            }
            {
              columnId: 'WritePer10k'
              label: 'Write ($/10k)'
            }
            {
              columnId: 'ListPer10k'
              label: 'List ($/10k)'
            }
            {
              columnId: 'OtherPer10k'
              label: 'Other ($/10k)'
            }
            {
              columnId: 'MinRetentionDays'
              label: 'Min Retention (Days)'
            }
            {
              columnId: 'Region'
              label: 'Region'
            }
            {
              columnId: 'Redundancy'
              label: 'Redundancy'
            }
            {
              columnId: 'Currency'
              label: 'Currency'
            }
            {
              columnId: 'Unit'
              label: 'Billing Unit'
            }
            {
              columnId: 'EffectiveDate'
              label: 'Effective Date'
            }
            {
              columnId: 'PricingSource'
              label: 'Pricing Source'
            }
            {
              columnId: 'CoveragePct'
              label: 'Coverage (%)'
            }
            {
              columnId: 'ObservedSpanDays'
              label: 'Observed Span (Days)'
            }
            {
              columnId: 'RequestedDays'
              label: 'Window (Days)'
            }
            {
              columnId: 'UnknownSizeBlobs'
              label: 'Unknown Size'
            }
            {
              columnId: 'UnknownTierBlobs'
              label: 'Unknown Tier'
            }
            {
              columnId: 'UnclassifiedTransactions'
              label: 'Unclassified Ops'
            }
            {
              columnId: 'UnsupportedBlobs'
              label: 'Unsupported Blobs'
            }
            {
              columnId: 'SasTokensScrubbed'
              label: 'SAS URIs Scrubbed'
            }
            {
              columnId: 'EarliestLogUtc'
              label: 'Earliest Log (UTC)'
            }
            {
              columnId: 'LatestLogUtc'
              label: 'Latest Log (UTC)'
            }
            {
              columnId: 'OperationName'
              label: 'Operation Name'
            }
            {
              columnId: 'Category'
              label: 'Log Category'
            }
            {
              columnId: 'BillingCategory'
              label: 'Billing Category'
            }
            {
              columnId: 'Transactions'
              label: 'Total Ops'
            }
            {
              columnId: 'Successful'
              label: 'Successful Ops'
            }
            {
              columnId: 'Billable'
              label: 'Billable Ops'
            }
            {
              columnId: 'RetrievedGiB'
              label: 'Retrieved (GiB)'
            }
            {
              columnId: 'ColumnName'
              label: 'Column Name'
            }
            {
              columnId: 'ColumnType'
              label: 'Column Type'
            }
            {
              columnId: 'DataType'
              label: 'Data Type'
            }
          ]
          formatters: [
            {
              columnMatch: '^(RecurringMonthlySavings|MonthlySavings|ProjectedNetSavings|ProjectedAnnualNetSavings|MonthlyDelta)$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'colors'
                thresholdsGrid: [
                  {
                    operator: '>'
                    thresholdValue: '0'
                    representation: 'green'
                  }
                  {
                    operator: '<'
                    thresholdValue: '0'
                    representation: 'redBright'
                  }
                  {
                    operator: 'Default'
                    representation: 'gray'
                  }
                ]
              }
              numberFormat: {
                unit: 0
                options: {
                  style: 'currency'
                  currency: 'USD'
                  minimumFractionDigits: 2
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^(CurrentMonthlyRetrievalCharges|OneTimeTransitionCost|TransitionCost)$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'colors'
                thresholdsGrid: [
                  {
                    operator: '>'
                    thresholdValue: '5'
                    representation: 'redBright'
                  }
                  {
                    operator: '>'
                    thresholdValue: '0.01'
                    representation: 'orange'
                  }
                  {
                    operator: 'Default'
                    representation: 'blue'
                  }
                ]
              }
              numberFormat: {
                unit: 0
                options: {
                  style: 'currency'
                  currency: 'USD'
                  minimumFractionDigits: 2
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^(CurrentMonthlyCost|OptimizedMonthlyCost|RecommendedMonthlyCost|CurrentEstimatedCost|RecommendedEstimatedCost|EstimatedHotCost|EstimatedCoolCost|EstimatedColdCost|WarmerMonthlyCost|ColderMonthlyCost)$'
              formatter: 0
              numberFormat: {
                unit: 0
                options: {
                  style: 'currency'
                  currency: 'USD'
                  minimumFractionDigits: 2
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^(CapacityPerGiBMonth|RetrievalPerGiB|ReadPer10k|WritePer10k|ListPer10k|OtherPer10k)$'
              formatter: 0
              numberFormat: {
                unit: 0
                options: {
                  style: 'currency'
                  currency: 'USD'
                  minimumFractionDigits: 4
                  maximumFractionDigits: 5
                }
              }
            }
            {
              columnMatch: '^(ObservedCapacityGiB|EstimatedCapacityGiB|EstimatedSizeGiB|MonthlyReadGiB|MonthlyRetrievedGiB|BreakEvenRetrievalGiB|SimulatedRetrievalGiB|RetrievedGiB)$'
              formatter: 0
              numberFormat: {
                unit: 0
                options: {
                  style: 'decimal'
                  useGrouping: true
                  minimumFractionDigits: 2
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^(SavingsPercentage|CoveragePct)$'
              formatter: 0
              numberFormat: {
                unit: 1
                options: {
                  style: 'decimal'
                  minimumFractionDigits: 1
                  maximumFractionDigits: 1
                }
              }
            }
            {
              columnMatch: '^(PaybackMonths|DaysSinceLastRead|ObservedSpanDays|RequestedDays)$'
              formatter: 0
              numberFormat: {
                unit: 0
                options: {
                  style: 'decimal'
                  useGrouping: true
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^(Blobs|ObservedBlobs|DownTier|UpTier|HighConf|ExcludedOrUnknown|ReadOps|WriteOps|ListOps|MonthlyReadOps|MonthlyWriteOps|MatchingBlobs|RowLimit|MinRetentionDays|TotalTransactions|UnknownSizeBlobs|UnknownTierBlobs|UnclassifiedTransactions|UnsupportedBlobs|SasTokensScrubbed|Transactions|Successful|Billable)$'
              formatter: 0
              numberFormat: {
                unit: 0
                options: {
                  style: 'decimal'
                  useGrouping: true
                  maximumFractionDigits: 0
                }
              }
            }
            {
              columnMatch: '^(CurrentTier|ObservedCurrentTier|RecommendedTier|Tier|EconomicalWinner|DefaultTier)$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'colors'
                thresholdsGrid: [
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Hot'
                    representation: 'orange'
                  }
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Cool'
                    representation: 'lightBlue'
                  }
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Cold'
                    representation: 'blue'
                  }
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Archive'
                    representation: 'purple'
                  }
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Premium'
                    representation: 'magenta'
                  }
                  {
                    operator: 'Default'
                    representation: 'gray'
                  }
                ]
              }
            }
            {
              columnMatch: '^(RecommendationConfidence|Confidence|CoverageConfidence)$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'icons'
                thresholdsGrid: [
                  {
                    operator: '=='
                    thresholdValue: 'High'
                    representation: 'success'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Medium'
                    representation: 'warning'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Low'
                    representation: 'orange'
                  }
                  {
                    operator: 'Default'
                    representation: 'unknown'
                  }
                ]
              }
            }
            {
              columnMatch: '^RecommendationCategory$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'colors'
                thresholdsGrid: [
                  {
                    operator: '=='
                    thresholdValue: 'Down-Tiering'
                    representation: 'green'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Up-Tiering'
                    representation: 'green'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Retain Current Tier'
                    representation: 'blue'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Scenario Only'
                    representation: 'orange'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Unsupported'
                    representation: 'redBright'
                  }
                  {
                    operator: 'Default'
                    representation: 'gray'
                  }
                ]
              }
            }
            {
              columnMatch: '^Supported$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'icons'
                thresholdsGrid: [
                  {
                    operator: '=='
                    thresholdValue: 'Supported'
                    representation: 'success'
                  }
                  {
                    operator: 'Default'
                    representation: 'disabled'
                  }
                ]
              }
            }
            {
              columnMatch: '^CompletenessStatus$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'icons'
                thresholdsGrid: [
                  {
                    operator: 'startsWith'
                    thresholdValue: 'COMPLETE'
                    representation: 'success'
                  }
                  {
                    operator: 'Default'
                    representation: 'warning'
                  }
                ]
              }
            }
            {
              columnMatch: '^(LastObservedRead|LastObservedWrite|EarliestLogUtc|LatestLogUtc)$'
              formatter: 6
              dateFormat: {
                showUtcTime: true
                formatName: 'shortDateTimePattern'
              }
            }
            {
              columnMatch: '^StorageAccountResourceId$'
              formatter: 13
              formatOptions: {
                linkColumn: 'AccountPortalUrl'
                linkTarget: 'Url'
                showIcon: true
              }
            }
            {
              columnMatch: '^(AccountPortalUrl|ContainerPortalUrl|RgPortalUrl|SubPortalUrl)$'
              formatter: 5
            }
          ]
        }
      }
      name: 'sec12-op-breakdown'
      customWidth: '60'
      conditionalVisibility: {
        parameterName: 'ActiveTab'
        comparison: 'isEqualTo'
        value: 'DataQualityAndDocs'
      }
    }
    {
      'type': 3
      content: {
        version: 'KqlItem/1.0'
        query: 'StorageBlobLogs | getschema | project ColumnName, ColumnType, DataType | order by ColumnName asc'
        size: 0
        title: 'Diagnostic Check: StorageBlobLogs Schema'
        timeContextFromParameter: 'ObservationPeriod'
        queryType: 0
        resourceType: 'microsoft.operationalinsights/workspaces'
        crossComponentResources: [
          '{Workspace}'
        ]
        visualization: 'table'
        showExportToExcel: true
        gridSettings: {
          labelSettings: [
            {
              columnId: 'StorageAccountResourceId'
              label: 'Storage Account'
            }
            {
              columnId: 'Container'
              label: 'Container'
            }
            {
              columnId: 'BlobPath'
              label: 'Blob Path'
            }
            {
              columnId: 'AccountSku'
              label: 'Account SKU'
            }
            {
              columnId: 'DefaultTier'
              label: 'Default Tier'
            }
            {
              columnId: 'UsedCapacityBytes'
              label: 'Used Capacity (Avg)'
            }
            {
              columnId: 'TotalTransactions'
              label: 'Total Transactions'
            }
            {
              columnId: 'CurrentTier'
              label: 'Current Tier'
            }
            {
              columnId: 'ObservedCurrentTier'
              label: 'Current Tier'
            }
            {
              columnId: 'RecommendedTier'
              label: 'Recommended Tier'
            }
            {
              columnId: 'RecommendationCategory'
              label: 'Action Category'
            }
            {
              columnId: 'Blobs'
              label: 'Active Blobs'
            }
            {
              columnId: 'ObservedBlobs'
              label: 'Active Blobs'
            }
            {
              columnId: 'ObservedCapacityGiB'
              label: 'Capacity (GiB)'
            }
            {
              columnId: 'EstimatedCapacityGiB'
              label: 'Capacity (GiB)'
            }
            {
              columnId: 'EstimatedSizeGiB'
              label: 'Size (GiB)'
            }
            {
              columnId: 'SizeEstimationMethod'
              label: 'Size Method'
            }
            {
              columnId: 'MonthlyReadGiB'
              label: 'Monthly Read (GiB)'
            }
            {
              columnId: 'MonthlyRetrievedGiB'
              label: 'Monthly Read (GiB)'
            }
            {
              columnId: 'MonthlyReadOps'
              label: 'Monthly Read Ops'
            }
            {
              columnId: 'MonthlyWriteOps'
              label: 'Monthly Write Ops'
            }
            {
              columnId: 'ReadOps'
              label: 'Read Ops'
            }
            {
              columnId: 'WriteOps'
              label: 'Write Ops'
            }
            {
              columnId: 'ListOps'
              label: 'List Ops'
            }
            {
              columnId: 'CurrentMonthlyCost'
              label: 'Current ($/mo)'
            }
            {
              columnId: 'CurrentEstimatedCost'
              label: 'Current ($/mo)'
            }
            {
              columnId: 'OptimizedMonthlyCost'
              label: 'Optimized ($/mo)'
            }
            {
              columnId: 'RecommendedMonthlyCost'
              label: 'Recommended ($/mo)'
            }
            {
              columnId: 'RecommendedEstimatedCost'
              label: 'Recommended ($/mo)'
            }
            {
              columnId: 'MonthlySavings'
              label: 'Savings ($/mo)'
            }
            {
              columnId: 'RecurringMonthlySavings'
              label: 'Savings ($/mo)'
            }
            {
              columnId: 'MonthlyDelta'
              label: 'Monthly Savings ($/mo)'
            }
            {
              columnId: 'SavingsPercentage'
              label: 'Savings (%)'
            }
            {
              columnId: 'TransitionCost'
              label: 'Transition ($)'
            }
            {
              columnId: 'OneTimeTransitionCost'
              label: 'Transition ($)'
            }
            {
              columnId: 'CurrentMonthlyRetrievalCharges'
              label: 'Retrieval Bleed ($/mo)'
            }
            {
              columnId: 'ProjectedNetSavings'
              label: 'Net Savings ($)'
            }
            {
              columnId: 'ProjectedAnnualNetSavings'
              label: 'Net Savings ($)'
            }
            {
              columnId: 'PaybackMonths'
              label: 'Payback (Mo)'
            }
            {
              columnId: 'Confidence'
              label: 'Confidence'
            }
            {
              columnId: 'RecommendationConfidence'
              label: 'Confidence'
            }
            {
              columnId: 'CoverageConfidence'
              label: 'Coverage Confidence'
            }
            {
              columnId: 'RecommendedTierMix'
              label: 'Recommended Tier Mix'
            }
            {
              columnId: 'EstimatedHotCost'
              label: 'Hot ($/mo)'
            }
            {
              columnId: 'EstimatedCoolCost'
              label: 'Cool ($/mo)'
            }
            {
              columnId: 'EstimatedColdCost'
              label: 'Cold ($/mo)'
            }
            {
              columnId: 'LastObservedRead'
              label: 'Last Read (UTC)'
            }
            {
              columnId: 'LastObservedWrite'
              label: 'Last Write (UTC)'
            }
            {
              columnId: 'DaysSinceLastRead'
              label: 'Days Since Read'
            }
            {
              columnId: 'DownTier'
              label: 'Down-Tier Blobs'
            }
            {
              columnId: 'UpTier'
              label: 'Up-Tier Blobs'
            }
            {
              columnId: 'HighConf'
              label: 'High Confidence'
            }
            {
              columnId: 'ExcludedOrUnknown'
              label: 'Excluded / Unknown'
            }
            {
              columnId: 'ResourceGroup'
              label: 'Resource Group'
            }
            {
              columnId: 'Subscription'
              label: 'Subscription'
            }
            {
              columnId: 'RecommendationReason'
              label: 'Recommendation Rationale'
            }
            {
              columnId: 'RemediationCli'
              label: 'CLI Remediation Preview (Read-Only)'
            }
            {
              columnId: 'LifecyclePolicySnippet'
              label: 'Lifecycle Rule JSON (Read-Only Preview)'
            }
            {
              columnId: 'Component'
              label: 'Cost Component'
            }
            {
              columnId: 'MatchingBlobs'
              label: 'Matching Blobs'
            }
            {
              columnId: 'RowLimit'
              label: 'Row Limit'
            }
            {
              columnId: 'CompletenessStatus'
              label: 'Completeness Status'
            }
            {
              columnId: 'InactivityBucket'
              label: 'Read Inactivity Bucket'
            }
            {
              columnId: 'Comparison'
              label: 'Tier Comparison'
            }
            {
              columnId: 'BreakEvenRetrievalGiB'
              label: 'Break-Even Retrieval (GiB/mo)'
            }
            {
              columnId: 'SimulatedRetrievalGiB'
              label: 'Simulated Retrieval (GiB/mo)'
            }
            {
              columnId: 'WarmerMonthlyCost'
              label: 'Warmer Tier ($/mo)'
            }
            {
              columnId: 'ColderMonthlyCost'
              label: 'Colder Tier ($/mo)'
            }
            {
              columnId: 'EconomicalWinner'
              label: 'Recommended Tier'
            }
            {
              columnId: 'Tier'
              label: 'Access Tier'
            }
            {
              columnId: 'Supported'
              label: 'Availability'
            }
            {
              columnId: 'CapacityPerGiBMonth'
              label: 'Capacity ($/GiB-mo)'
            }
            {
              columnId: 'RetrievalPerGiB'
              label: 'Retrieval ($/GiB)'
            }
            {
              columnId: 'ReadPer10k'
              label: 'Read ($/10k)'
            }
            {
              columnId: 'WritePer10k'
              label: 'Write ($/10k)'
            }
            {
              columnId: 'ListPer10k'
              label: 'List ($/10k)'
            }
            {
              columnId: 'OtherPer10k'
              label: 'Other ($/10k)'
            }
            {
              columnId: 'MinRetentionDays'
              label: 'Min Retention (Days)'
            }
            {
              columnId: 'Region'
              label: 'Region'
            }
            {
              columnId: 'Redundancy'
              label: 'Redundancy'
            }
            {
              columnId: 'Currency'
              label: 'Currency'
            }
            {
              columnId: 'Unit'
              label: 'Billing Unit'
            }
            {
              columnId: 'EffectiveDate'
              label: 'Effective Date'
            }
            {
              columnId: 'PricingSource'
              label: 'Pricing Source'
            }
            {
              columnId: 'CoveragePct'
              label: 'Coverage (%)'
            }
            {
              columnId: 'ObservedSpanDays'
              label: 'Observed Span (Days)'
            }
            {
              columnId: 'RequestedDays'
              label: 'Window (Days)'
            }
            {
              columnId: 'UnknownSizeBlobs'
              label: 'Unknown Size'
            }
            {
              columnId: 'UnknownTierBlobs'
              label: 'Unknown Tier'
            }
            {
              columnId: 'UnclassifiedTransactions'
              label: 'Unclassified Ops'
            }
            {
              columnId: 'UnsupportedBlobs'
              label: 'Unsupported Blobs'
            }
            {
              columnId: 'SasTokensScrubbed'
              label: 'SAS URIs Scrubbed'
            }
            {
              columnId: 'EarliestLogUtc'
              label: 'Earliest Log (UTC)'
            }
            {
              columnId: 'LatestLogUtc'
              label: 'Latest Log (UTC)'
            }
            {
              columnId: 'OperationName'
              label: 'Operation Name'
            }
            {
              columnId: 'Category'
              label: 'Log Category'
            }
            {
              columnId: 'BillingCategory'
              label: 'Billing Category'
            }
            {
              columnId: 'Transactions'
              label: 'Total Ops'
            }
            {
              columnId: 'Successful'
              label: 'Successful Ops'
            }
            {
              columnId: 'Billable'
              label: 'Billable Ops'
            }
            {
              columnId: 'RetrievedGiB'
              label: 'Retrieved (GiB)'
            }
            {
              columnId: 'ColumnName'
              label: 'Column Name'
            }
            {
              columnId: 'ColumnType'
              label: 'Column Type'
            }
            {
              columnId: 'DataType'
              label: 'Data Type'
            }
          ]
          formatters: [
            {
              columnMatch: '^(RecurringMonthlySavings|MonthlySavings|ProjectedNetSavings|ProjectedAnnualNetSavings|MonthlyDelta)$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'colors'
                thresholdsGrid: [
                  {
                    operator: '>'
                    thresholdValue: '0'
                    representation: 'green'
                  }
                  {
                    operator: '<'
                    thresholdValue: '0'
                    representation: 'redBright'
                  }
                  {
                    operator: 'Default'
                    representation: 'gray'
                  }
                ]
              }
              numberFormat: {
                unit: 0
                options: {
                  style: 'currency'
                  currency: 'USD'
                  minimumFractionDigits: 2
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^(CurrentMonthlyRetrievalCharges|OneTimeTransitionCost|TransitionCost)$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'colors'
                thresholdsGrid: [
                  {
                    operator: '>'
                    thresholdValue: '5'
                    representation: 'redBright'
                  }
                  {
                    operator: '>'
                    thresholdValue: '0.01'
                    representation: 'orange'
                  }
                  {
                    operator: 'Default'
                    representation: 'blue'
                  }
                ]
              }
              numberFormat: {
                unit: 0
                options: {
                  style: 'currency'
                  currency: 'USD'
                  minimumFractionDigits: 2
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^(CurrentMonthlyCost|OptimizedMonthlyCost|RecommendedMonthlyCost|CurrentEstimatedCost|RecommendedEstimatedCost|EstimatedHotCost|EstimatedCoolCost|EstimatedColdCost|WarmerMonthlyCost|ColderMonthlyCost)$'
              formatter: 0
              numberFormat: {
                unit: 0
                options: {
                  style: 'currency'
                  currency: 'USD'
                  minimumFractionDigits: 2
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^(CapacityPerGiBMonth|RetrievalPerGiB|ReadPer10k|WritePer10k|ListPer10k|OtherPer10k)$'
              formatter: 0
              numberFormat: {
                unit: 0
                options: {
                  style: 'currency'
                  currency: 'USD'
                  minimumFractionDigits: 4
                  maximumFractionDigits: 5
                }
              }
            }
            {
              columnMatch: '^(ObservedCapacityGiB|EstimatedCapacityGiB|EstimatedSizeGiB|MonthlyReadGiB|MonthlyRetrievedGiB|BreakEvenRetrievalGiB|SimulatedRetrievalGiB|RetrievedGiB)$'
              formatter: 0
              numberFormat: {
                unit: 0
                options: {
                  style: 'decimal'
                  useGrouping: true
                  minimumFractionDigits: 2
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^(SavingsPercentage|CoveragePct)$'
              formatter: 0
              numberFormat: {
                unit: 1
                options: {
                  style: 'decimal'
                  minimumFractionDigits: 1
                  maximumFractionDigits: 1
                }
              }
            }
            {
              columnMatch: '^(PaybackMonths|DaysSinceLastRead|ObservedSpanDays|RequestedDays)$'
              formatter: 0
              numberFormat: {
                unit: 0
                options: {
                  style: 'decimal'
                  useGrouping: true
                  maximumFractionDigits: 2
                }
              }
            }
            {
              columnMatch: '^(Blobs|ObservedBlobs|DownTier|UpTier|HighConf|ExcludedOrUnknown|ReadOps|WriteOps|ListOps|MonthlyReadOps|MonthlyWriteOps|MatchingBlobs|RowLimit|MinRetentionDays|TotalTransactions|UnknownSizeBlobs|UnknownTierBlobs|UnclassifiedTransactions|UnsupportedBlobs|SasTokensScrubbed|Transactions|Successful|Billable)$'
              formatter: 0
              numberFormat: {
                unit: 0
                options: {
                  style: 'decimal'
                  useGrouping: true
                  maximumFractionDigits: 0
                }
              }
            }
            {
              columnMatch: '^(CurrentTier|ObservedCurrentTier|RecommendedTier|Tier|EconomicalWinner|DefaultTier)$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'colors'
                thresholdsGrid: [
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Hot'
                    representation: 'orange'
                  }
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Cool'
                    representation: 'lightBlue'
                  }
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Cold'
                    representation: 'blue'
                  }
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Archive'
                    representation: 'purple'
                  }
                  {
                    operator: 'startsWith'
                    thresholdValue: 'Premium'
                    representation: 'magenta'
                  }
                  {
                    operator: 'Default'
                    representation: 'gray'
                  }
                ]
              }
            }
            {
              columnMatch: '^(RecommendationConfidence|Confidence|CoverageConfidence)$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'icons'
                thresholdsGrid: [
                  {
                    operator: '=='
                    thresholdValue: 'High'
                    representation: 'success'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Medium'
                    representation: 'warning'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Low'
                    representation: 'orange'
                  }
                  {
                    operator: 'Default'
                    representation: 'unknown'
                  }
                ]
              }
            }
            {
              columnMatch: '^RecommendationCategory$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'colors'
                thresholdsGrid: [
                  {
                    operator: '=='
                    thresholdValue: 'Down-Tiering'
                    representation: 'green'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Up-Tiering'
                    representation: 'green'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Retain Current Tier'
                    representation: 'blue'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Scenario Only'
                    representation: 'orange'
                  }
                  {
                    operator: '=='
                    thresholdValue: 'Unsupported'
                    representation: 'redBright'
                  }
                  {
                    operator: 'Default'
                    representation: 'gray'
                  }
                ]
              }
            }
            {
              columnMatch: '^Supported$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'icons'
                thresholdsGrid: [
                  {
                    operator: '=='
                    thresholdValue: 'Supported'
                    representation: 'success'
                  }
                  {
                    operator: 'Default'
                    representation: 'disabled'
                  }
                ]
              }
            }
            {
              columnMatch: '^CompletenessStatus$'
              formatter: 18
              formatOptions: {
                thresholdsOptions: 'icons'
                thresholdsGrid: [
                  {
                    operator: 'startsWith'
                    thresholdValue: 'COMPLETE'
                    representation: 'success'
                  }
                  {
                    operator: 'Default'
                    representation: 'warning'
                  }
                ]
              }
            }
            {
              columnMatch: '^(LastObservedRead|LastObservedWrite|EarliestLogUtc|LatestLogUtc)$'
              formatter: 6
              dateFormat: {
                showUtcTime: true
                formatName: 'shortDateTimePattern'
              }
            }
            {
              columnMatch: '^StorageAccountResourceId$'
              formatter: 13
              formatOptions: {
                linkColumn: 'AccountPortalUrl'
                linkTarget: 'Url'
                showIcon: true
              }
            }
            {
              columnMatch: '^(AccountPortalUrl|ContainerPortalUrl|RgPortalUrl|SubPortalUrl)$'
              formatter: 5
            }
          ]
        }
      }
      name: 'sec12-schema-diag'
      customWidth: '40'
      conditionalVisibility: {
        parameterName: 'ActiveTab'
        comparison: 'isEqualTo'
        value: 'DataQualityAndDocs'
      }
    }
    {
      'type': 1
      content: {
        json: '## Section 13: Methodology, Confidence Rubric & Known Limitations\n\n### Calculation Methodology\n1. **Stable Blob Identity & Hygiene**: Blobs are uniquely keyed by `tolower(StorageAccountResourceId) + "|" + ContainerName + "|" + DecodedBlobPath` (stripping `/blobservices/default` suffixes, surrounding `ObjectKey` quotes, and sensitive SAS query strings such as `sig=` before projection). Container-level `ListBlobs` and account-level service calls are never attributed to individual blobs.\n2. **Defensible Size Estimation**:\n   - **High Confidence**: Most recent non-invalidated HTTP `201` single-shot `PutBlob`, HTTP `200` full `GetBlob`/`ReadFile` (strictly excluding HTTP `206 PartialContent` range reads), or ADLS Gen2 `FlushFile` position.\n   - **Medium Confidence**: Complete single-commit `PutBlock` + `PutBlockList` upload session byte sum.\n   - **Insufficient Data**: When only HTTP `206` byte-range reads or metadata calls exist, size remains `null` (never `0`). Optional scenario modeling uses `Assumed GiB` only when `Assumed Sizes = Enabled` and labels results `Scenario Only`.\n3. **Access Tier Evidence**: Combines explicit blob-level `AccessTier` headers logged on `SetBlobTier`/`PutBlob` (and optional DCR `DestinationAccessTier`) with Azure Resource Graph storage account default `accessTier` and `sku` metadata.\n4. **Monthly Normalization**: Historical operations and retrieved GiB are scaled by `30.4375 / max(NormFloorDays, AccountObservedSpanDays)`.\n5. **Bidirectional Cost & Transition Engine**:\n   - Evaluates recurring monthly `Capacity + Read + Write + Other + Retrieval` across `Hot`, `Cool`, `Cold`, and optional `Archive` (excluding Archive automatically on `ZRS`/`GZRS`/`Premium` accounts).\n   - Deducts one-time transition costs (`SetBlobTier` destination write fee for cooler transitions; source read + full blob retrieval per GiB for warmer transitions; plus prorated early deletion penalties when leaving `Cool` <30d, `Cold` <90d, or `Archive` <180d on `StorageV2`).\n\n### Why Estimates Differ From Azure Invoices\n- **Log-Based Visibility**: Blobs with zero transactions during the log retention window do not emit `StorageBlobLogs` entries. Compare `Observed Capacity` with Section 2\'s **Authoritative Account `UsedCapacity`** metric panel to quantify untouched dormant ("dark") capacity.\n- **Account-Wide Pricing Tiers & Discounts**: Negotiated EA/MCA discounts, Storage Reserved Capacity commitments, tiered >50 TB/>500 TB volume brackets, geo-replication bandwidth (`GRS`), network egress, Query Acceleration, and Blob Index tags are outside transaction log scope unless modeled via custom rate overrides.\n\n### Source Repository & Documentation\n- **Main Repository**: [AzureSmartTools on GitHub](https://github.com/zmustafa/AzureSmartTools)\n- **Workbook Guides, KQL Library & Deployment Templates**: [AzureStorageFinOpsWorkbook Documentation](https://github.com/zmustafa/AzureSmartTools/tree/main/AzureStorageFinOpsWorkbook)'
      }
      name: 'sec13-methodology'
      conditionalVisibility: {
        parameterName: 'ActiveTab'
        comparison: 'isEqualTo'
        value: 'DataQualityAndDocs'
      }
    }
  ]
  isLocked: false
  fallbackResourceIds: [
    'azure monitor'
  ]
}

resource finopsWorkbook 'Microsoft.Insights/workbooks@2022-04-01' = {
  name: effectiveWorkbookGuid
  location: location
  kind: 'shared'
  tags: tags
  properties: {
    displayName: workbookDisplayName
    category: 'workbook'
    version: 'Notebook/1.0'
    sourceId: workspaceResourceId
    serializedData: string(workbookDefinition)
  }
}

output workbookResourceId string = finopsWorkbook.id
output workbookGuid string = effectiveWorkbookGuid
output workbookDisplayName string = finopsWorkbook.properties.displayName
output linkedWorkspaceResourceId string = workspaceResourceId
