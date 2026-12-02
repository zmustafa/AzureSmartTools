<#
.SYNOPSIS
    Deploys or updates the Azure Storage Tier Optimization and FinOps Workbook.

.DESCRIPTION
    Idempotently creates or updates ONLY the Microsoft.Insights/workbooks resource
    linked to an existing Azure Log Analytics workspace. Uses a deterministic GUID
    when WorkbookResourceId is omitted so repeat executions update in place without
    creating duplicate workbooks.

.EXAMPLE
    .\Deploy-Workbook.ps1 `
        -SubscriptionId "00000000-0000-0000-0000-000000000000" `
        -ResourceGroupName "rg-monitoring" `
        -WorkspaceResourceId "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-monitoring/providers/Microsoft.OperationalInsights/workspaces/law-prod"
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [Parameter(Mandatory = $true)]
    [ValidateNotNullOrEmpty()]
    [string]$SubscriptionId,

    [Parameter(Mandatory = $true)]
    [ValidateNotNullOrEmpty()]
    [string]$ResourceGroupName,

    [Parameter(Mandatory = $true)]
    [ValidatePattern('^/subscriptions/[^/]+/resourceGroups/[^/]+/providers/Microsoft\.OperationalInsights/workspaces/[^/]+$')]
    [string]$WorkspaceResourceId,

    [Parameter(Mandatory = $false)]
    [string]$WorkbookDisplayName = 'Azure Storage Tier Optimization and FinOps',

    [Parameter(Mandatory = $false)]
    [string]$WorkbookResourceId = '',

    [Parameter(Mandatory = $false)]
    [string]$Location = '',

    [Parameter(Mandatory = $false)]
    [ValidateSet(1, 3, 7, 30, 60, 90, 180)]
    [int]$DefaultObservationDays = 1,

    [Parameter(Mandatory = $false)]
    [string]$DefaultPricingRegion = 'eastus2',

    [Parameter(Mandatory = $false)]
    [ValidateSet('LRS', 'ZRS', 'GRS')]
    [string]$DefaultRedundancy = 'LRS',

    [Parameter(Mandatory = $false)]
    [string]$DefaultCurrency = 'USD',

    [Parameter(Mandatory = $false)]
    [string]$DefaultMinimumMonthlySavings = '1',

    [Parameter(Mandatory = $false)]
    [ValidateSet('AzureCLI', 'AzPowerShell')]
    [string]$Tooling = 'AzureCLI'
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$bicepPath = Join-Path $scriptDir 'main.bicep'
$armPath   = Join-Path $scriptDir 'azuredeploy.json'
$wbPath    = Join-Path (Split-Path -Parent $scriptDir) 'workbook\AzureStorageFinOps.workbook.json'

if (-not (Test-Path $wbPath)) {
    throw "Workbook JSON artifact not found at: $wbPath"
}
$null = Get-Content -Raw $wbPath | ConvertFrom-Json

$deploymentName = "storage-finops-wb-$(Get-Date -Format 'yyyyMMddHHmmss')"
$targetDesc = "Workbook '$WorkbookDisplayName' in RG '$ResourceGroupName' (Subscription '$SubscriptionId')"

if (-not $PSCmdlet.ShouldProcess($targetDesc, 'Deploy Microsoft.Insights/workbooks')) {
    return
}

if ($Tooling -eq 'AzureCLI') {
    $templateToUse = if (Test-Path $bicepPath) { $bicepPath } else { $armPath }
    $cliArgs = @(
        'deployment', 'group', 'create',
        '--subscription', $SubscriptionId,
        '--resource-group', $ResourceGroupName,
        '--name', $deploymentName,
        '--template-file', $templateToUse,
        '--parameters',
        "workspaceResourceId=$WorkspaceResourceId",
        "workbookDisplayName=$WorkbookDisplayName",
        "workbookResourceId=$WorkbookResourceId",
        "defaultObservationDays=$DefaultObservationDays",
        "defaultPricingRegion=$DefaultPricingRegion",
        "defaultRedundancy=$DefaultRedundancy",
        "defaultCurrency=$DefaultCurrency",
        "defaultMinimumMonthlySavings=$DefaultMinimumMonthlySavings"
    )
    if (-not [string]::IsNullOrWhiteSpace($Location)) {
        $cliArgs += "location=$Location"
    }
    $cliArgs += @('--output', 'json')
    $rawOut = & az @cliArgs
    if ($LASTEXITCODE -ne 0) {
        throw "Azure CLI deployment failed with exit code $LASTEXITCODE."
    }
    $result = $rawOut | ConvertFrom-Json
    [pscustomobject]@{
        ProvisioningState   = $result.properties.provisioningState
        WorkbookResourceId  = $result.properties.outputs.workbookResourceId.value
        WorkbookGuid        = $result.properties.outputs.workbookGuid.value
        WorkbookDisplayName = $result.properties.outputs.workbookDisplayName.value
        LinkedWorkspaceId   = $result.properties.outputs.linkedWorkspaceResourceId.value
    }
}
else {
    if (-not (Get-Command New-AzResourceGroupDeployment -ErrorAction SilentlyContinue)) {
        throw 'Az.Resources PowerShell module is not installed. Use -Tooling AzureCLI or install Az.Resources.'
    }
    $null = Set-AzContext -SubscriptionId $SubscriptionId
    $tplParams = @{
        workspaceResourceId          = $WorkspaceResourceId
        workbookDisplayName          = $WorkbookDisplayName
        workbookResourceId           = $WorkbookResourceId
        defaultObservationDays       = $DefaultObservationDays
        defaultPricingRegion         = $DefaultPricingRegion
        defaultRedundancy            = $DefaultRedundancy
        defaultCurrency              = $DefaultCurrency
        defaultMinimumMonthlySavings = $DefaultMinimumMonthlySavings
    }
    if (-not [string]::IsNullOrWhiteSpace($Location)) {
        $tplParams['location'] = $Location
    }
    $res = New-AzResourceGroupDeployment -Name $deploymentName -ResourceGroupName $ResourceGroupName -TemplateFile $armPath -TemplateParameterObject $tplParams
    [pscustomobject]@{
        ProvisioningState   = $res.ProvisioningState
        WorkbookResourceId  = $res.Outputs['workbookResourceId'].Value
        WorkbookGuid        = $res.Outputs['workbookGuid'].Value
        WorkbookDisplayName = $res.Outputs['workbookDisplayName'].Value
        LinkedWorkspaceId   = $res.Outputs['linkedWorkspaceResourceId'].Value
    }
}
