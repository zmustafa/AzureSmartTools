# Deployment Guide

## 1. Prerequisites

1. **Existing Log Analytics Workspace**: Must receive `StorageBlobLogs` from one or more Azure Storage Accounts.
2. **Diagnostic Settings on Storage Accounts**: Configured on the **`blobServices/default`** sub-resource (`StorageRead`, `StorageWrite`, and `StorageDelete` enabled $\rightarrow$ target Log Analytics Workspace).

   ```bash
   az monitor diagnostic-settings create \
     --name "diag-storage-finops" \
     --resource "/subscriptions/<sub-id>/resourceGroups/<rg>/providers/Microsoft.Storage/storageAccounts/<account-name>/blobServices/default" \
     --workspace "/subscriptions/<law-sub-id>/resourceGroups/<law-rg>/providers/Microsoft.OperationalInsights/workspaces/<law-name>" \
     --logs '[{"category":"StorageRead","enabled":true},{"category":"StorageWrite","enabled":true},{"category":"StorageDelete","enabled":true}]'
   ```

3. **Permissions**: See [`SecurityPermissions.md`](./SecurityPermissions.md) (`Workbook Contributor` or `Monitoring Contributor` on the target Resource Group to deploy; `Log Analytics Reader` + `Reader` to view).

---

## 2. One-Click "Deploy to Azure" (Azure Portal)

### Recommended: Guided Workspace Dropdown Picker

Uses [`../deployment/createUiDefinition.json`](../deployment/createUiDefinition.json) so you can pick your existing Log Analytics Workspace from a searchable dropdown across subscriptions and regions:

[![Deploy to Azure](https://aka.ms/deploytoazurebutton)](https://portal.azure.com/#create/Microsoft.Template/uri/https%3A%2F%2Fraw.githubusercontent.com%2Fzmustafa%2FAzureSmartTools%2Fmain%2FAzureStorageFinOpsWorkbook%2Fdeployment%2Fazuredeploy.json/createUIDefinitionUri/https%3A%2F%2Fraw.githubusercontent.com%2Fzmustafa%2FAzureSmartTools%2Fmain%2FAzureStorageFinOpsWorkbook%2Fdeployment%2FcreateUiDefinition.json)

> **Opening Your Workbook After Deployment**: Once deployment finishes, click **Go to resource** and select **Open workbook** in the top toolbar (or navigate to **Azure Monitor $\rightarrow$ Workbooks**).

### Alternative: Direct ARM Parameter Form (Manual Workspace Resource ID)

Use [this direct ARM template deployment link](https://portal.azure.com/#create/Microsoft.Template/uri/https%3A%2F%2Fraw.githubusercontent.com%2Fzmustafa%2FAzureSmartTools%2Fmain%2FAzureStorageFinOpsWorkbook%2Fdeployment%2Fazuredeploy.json) if you prefer to paste a `workspaceResourceId` string manually (for example, in Azure Lighthouse / cross-tenant delegated scenarios).

---

## 3. PowerShell Deployment (`Deploy-Workbook.ps1`)

```powershell
.\deployment\Deploy-Workbook.ps1 `
    -SubscriptionId "<subscription-id>" `
    -ResourceGroupName "<resource-group>" `
    -WorkspaceResourceId "/subscriptions/<sub-id>/resourceGroups/<law-rg>/providers/Microsoft.OperationalInsights/workspaces/<law-name>" `
    -WorkbookDisplayName "Azure Storage Tier Optimization and FinOps" `
    -DefaultObservationDays 30 `
    -DefaultPricingRegion "eastus2" `
    -DefaultRedundancy "LRS" `
    -DefaultCurrency "USD" `
    -DefaultMinimumMonthlySavings "1"
```

Use `-WhatIf` to preview without deploying, or `-Tooling AzPowerShell` to deploy using `New-AzResourceGroupDeployment` against `deployment/azuredeploy.json`.

---

## 4. Bicep & ARM CLI Deployment

See [`../deployment/deploy-cli.md`](../deployment/deploy-cli.md) for `az deployment group create` commands using either `main.bicep` + `main.bicepparam` or `azuredeploy.json` + `azuredeploy.parameters.json`.

---

## 5. Idempotency & Repeat Deployments

When `workbookResourceId` is left blank (`""`), both `main.bicep` and `azuredeploy.json` compute:

```bicep
guid(resourceGroup().id, toLower(workspaceResourceId), workbookDisplayName)
```

Re-running the deployment updates the existing Azure Monitor Workbook in place rather than creating duplicate gallery entries. To deploy multiple side-by-side instances in the same Resource Group, pass distinct `-WorkbookDisplayName` or `-WorkbookResourceId` GUID values.
