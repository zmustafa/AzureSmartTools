# Security & Minimum RBAC Permissions

## Security Posture

- **100% Read-Only Analytics**: Neither the Workbook nor its KQL queries modify storage tiers, lifecycle rules, or storage account settings.
- **Zero Key / SAS Usage**: Never requests Storage Account Shared Keys, connection strings, SAS tokens, or data-plane `Storage Blob Data Reader` permissions (blob contents are never read).
- **SAS Query-String Scrubbing**: Any `sig=` or SAS parameters logged inside `StorageBlobLogs.Uri` are discarded prior to projection.

---

## Minimum Least-Privilege Azure RBAC Roles

Do **not** grant `Owner` or `Storage Account Contributor` solely to deploy or use this Workbook.

| Persona / Action | Scope | Minimum Built-In Azure Role |
|---|---|---|
| **View Workbook & Query `StorageBlobLogs`** | Log Analytics Workspace | `Log Analytics Reader` (or `Monitoring Reader`) |
| **View Deployed Shared Workbook** | Workbook Resource / RG | `Monitoring Reader` or `Workbook Reader` |
| **Resource Graph Account SKU/Tier & Metrics Enrichment** | Storage Account RG / Subscription | `Reader` (optional; enriches SKU, default `accessTier`, HNS flag, and `UsedCapacity` metrics—degrades gracefully to workspace-only KQL if omitted) |
| **Deploy or Update Workbook (`Deploy-Workbook.ps1` / Bicep / ARM)** | Target Workbook Resource Group | `Workbook Contributor` or `Monitoring Contributor` |
