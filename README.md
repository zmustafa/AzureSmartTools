# AzureSmartTools

Collection of read-only Azure FinOps, governance, security, and operational utilities.

---

## Featured Solution: Azure Storage Tier Optimization & FinOps Workbook

[![Deploy to Azure](https://aka.ms/deploytoazurebutton)](https://portal.azure.com/#create/Microsoft.Template/uri/https%3A%2F%2Fraw.githubusercontent.com%2Fzmustafa%2FAzureSmartTools%2Fmain%2FAzureStorageFinOpsWorkbook%2Fdeployment%2Fazuredeploy.json/createUIDefinitionUri/https%3A%2F%2Fraw.githubusercontent.com%2Fzmustafa%2FAzureSmartTools%2Fmain%2FAzureStorageFinOpsWorkbook%2Fdeployment%2FcreateUiDefinition.json)

- **[Azure Storage Tier Optimization and FinOps Workbook](./AzureStorageFinOpsWorkbook/README.md)** — Enterprise, **100% read-only** KQL-driven Azure Monitor Workbook that analyzes `StorageBlobLogs` in an existing Log Analytics Workspace to surface bidirectional access tier recommendations (**Hot** $\leftrightarrow$ **Cool** $\leftrightarrow$ **Cold**, plus optional **Archive**) for Azure Blob Storage and ADLS Gen2 with zero extra infrastructure.
  - [Full Documentation & Visual Section Tour](./AzureStorageFinOpsWorkbook/README.md)
  - [Architecture](./AzureStorageFinOpsWorkbook/ARCHITECTURE.md) | [Calculation Methodology](./AzureStorageFinOpsWorkbook/METHODOLOGY.md) | [Known Limitations](./AzureStorageFinOpsWorkbook/LIMITATIONS.md)
  - [Deployment Guide](./AzureStorageFinOpsWorkbook/docs/DeploymentGuide.md) | [User Guide](./AzureStorageFinOpsWorkbook/docs/UserGuide.md) | [21 Standalone KQL Queries](./AzureStorageFinOpsWorkbook/queries)

[![Azure Storage Tier Optimization and FinOps Workbook Preview](./AzureStorageFinOpsWorkbook/docs/images/01-overview-hero.png)](./AzureStorageFinOpsWorkbook/README.md)

---

## Additional Azure Governance & Monitoring Tools

- **[Used Space in Azure SQL and Azure Storage](./Used%20Space%20in%20Azure%20SQL%20and%20Azure%20Storage.json)** — Azure Monitor Workbook template tracking capacity utilization across Azure SQL, Storage Accounts, PostgreSQL, and Container Registries.
- **PowerShell Governance Scripts**:
  - [`AppRegistrationNearExpiry.ps1`](./AppRegistrationNearExpiry.ps1) & [`SpnExpiryChecker.ps1`](./SpnExpiryChecker.ps1) — Entra ID application secret and credential expiration auditing.
  - [`FindDeepAssignmentsBySPN.ps1`](./FindDeepAssignmentsBySPN.ps1) — Recursive Azure RBAC assignment discovery for Service Principals.
  - [`KeyVaultAccessPoliciesDump.ps1`](./KeyVaultAccessPoliciesDump.ps1) — Exports Key Vault access policies across subscriptions.
  - [`FindAzureSQLWithAllowAllWindowsAzureIps.ps1`](./FindAzureSQLWithAllowAllWindowsAzureIps.ps1) — Audits Azure SQL firewall rules allowing `0.0.0.0`.
  - [`SearchResourcesByTag.ps1`](./SearchResourcesByTag.ps1) — Cross-subscription tag discovery utility.
  - [`BulkRunBashOnLinuxVMs.ps1`](./BulkRunBashOnLinuxVMs.ps1) — Executes diagnostic Bash scripts across Linux VMs via Run Command.
