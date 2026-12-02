# Azure CLI Deployment Instructions

The deployment creates or updates **only** the `Microsoft.Insights/workbooks` resource and links it (`sourceId`) to an existing Log Analytics workspace. Repeat deployments compute a deterministic GUID from `(resourceGroup.id, workspaceResourceId, workbookDisplayName)` so updates occur in place without creating duplicate workbooks.

## Prerequisites

- Azure CLI `2.50.0` or later (`az bicep version` available for Bicep deployments)
- Existing Log Analytics workspace receiving `StorageBlobLogs`
- Minimum RBAC permissions:
  - `Monitoring Contributor` or `Workbook Contributor` on the target Resource Group
  - `Log Analytics Reader` on the Log Analytics Workspace (to view & run queries)

## Option 1: Deploy Using Bicep (`main.bicep`)

Run from the `AzureStorageFinOpsWorkbook/` directory:

```bash
SUBSCRIPTION_ID="<your-subscription-id>"
RESOURCE_GROUP="<your-workbook-rg>"
WORKSPACE_ID="/subscriptions/<sub-id>/resourceGroups/<law-rg>/providers/Microsoft.OperationalInsights/workspaces/<law-name>"

az deployment group create \
  --subscription "$SUBSCRIPTION_ID" \
  --resource-group "$RESOURCE_GROUP" \
  --template-file ./deployment/main.bicep \
  --parameters \
    workspaceResourceId="$WORKSPACE_ID" \
    workbookDisplayName="Azure Storage Tier Optimization and FinOps" \
    defaultObservationDays=30 \
    defaultPricingRegion="eastus2" \
    defaultRedundancy="LRS" \
    defaultCurrency="USD" \
    defaultMinimumMonthlySavings="1"
```

## Option 2: Deploy Using ARM Template (`azuredeploy.json`)

```bash
az deployment group create \
  --subscription "$SUBSCRIPTION_ID" \
  --resource-group "$RESOURCE_GROUP" \
  --template-file ./deployment/azuredeploy.json \
  --parameters @./deployment/azuredeploy.parameters.json \
  --parameters workspaceResourceId="$WORKSPACE_ID"
```

## Option 3: Validate With `what-if` Before Deploying

```bash
az deployment group what-if \
  --subscription "$SUBSCRIPTION_ID" \
  --resource-group "$RESOURCE_GROUP" \
  --template-file ./deployment/main.bicep \
  --parameters workspaceResourceId="$WORKSPACE_ID"
```

## Option 4: Manual Portal Gallery Import

1. Open **Azure Portal** -> **Azure Monitor** -> **Workbooks** -> **+ New**.
2. Click the **Advanced Editor (`</>`)** toolbar icon.
3. Select **Gallery Template**, paste the contents of `workbook/AzureStorageFinOps.workbook.json`, click **Apply**, select your Log Analytics Workspace, and click **Save**.
