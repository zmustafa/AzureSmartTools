# Architecture

## 1. Mandatory Two-Component Solution Boundary

The solution introduces **zero compute, database, custom table, or background pipeline infrastructure**. It operates strictly across two components:

1. **Existing Azure Log Analytics Workspace** ingesting `StorageBlobLogs` from existing Storage Account `blobServices/default` diagnostic settings.
2. **Azure Monitor Workbook (`Microsoft.Insights/workbooks`)** executing all normalization, estimation, pricing, transition, break-even, and recommendation analytics natively in KQL.

```mermaid
flowchart TD
    A[Existing Azure Storage Accounts] --> B[Existing blobServices/default Diagnostic Settings]
    B --> C[Existing Log Analytics Workspace]
    C --> D[StorageBlobLogs Table]
    D --> E[Azure Monitor Workbook]
    ARG[Native Workbook Azure Resource Graph Query] -. Read-Only SKU / Kind / HNS / Default Tier / TenantId .-> E
    MET[Azure Monitor Metrics + Merge/1.0] -. Authoritative Account UsedCapacity .-> E
    E --> F[KQL FinOps & Bidirectional Optimization Engine]
    F --> G[Read-Only Tier Recommendations, CLI/Lifecycle Previews & Break-Even Analysis]
```

### Automatic Read-Only Azure Resource Graph & Metrics Enrichment
Standard `StorageBlobLogs` records blob-level `AccessTier` headers when explicitly supplied on operations such as `SetBlobTier` or `PutBlob`, while leaving `AccessTier` empty on requests that inherit the storage account's default tier. Furthermore, `StorageBlobLogs._ResourceId` is emitted with a `/blobservices/default` subresource suffix and does not expose account redundancy (`LRS` vs. `ZRS` vs. `GRS`) or `Premium` SKU kind.

A hidden Workbook parameter (`AccountMetadataCompact`) runs a native read-only Azure Resource Graph query (`microsoft.resourcegraph/resources`) to pass compact account metadata (`id~defaultTier~sku~kind~isHnsEnabled~tenantId`) into KQL, while Section 2 combines Azure Monitor `UsedCapacity` platform metrics with Resource Graph metadata via `Merge/1.0`:
- Automatically detects **account default tier** (`Hot`, `Cool`, `Cold`) when blobs inherit account defaults.
- Automatically identifies **redundancy** (`LRS`, `ZRS`, `GRS`) and blocks **Archive** recommendations on `ZRS`/`GZRS` accounts and all online tiering on `Premium` or legacy `Storage` (GPv1) accounts.
- Builds tenant-aware new-tab Azure Portal deep links (`target="_blank"`) for Storage Accounts, Containers, Resource Groups, and Subscriptions so clicking resources never navigates away from the active Workbook state.
- Degrades gracefully to empty metadata (using the Workbook's `Fallback Redundancy` parameter) if the viewer only holds Log Analytics workspace RBAC.

---

## 2. Performance & Scalability Design

1. **Early Time & Resource Predicate Pushdown**: Every KQL query filters `TimeGenerated between (WindowStart .. WindowEnd)` inside the `StorageBlobLogs` scan before string parsing or aggregation.
2. **Lazy Tab Evaluation (`conditionalVisibility`)**: All 8 dashboard tabs use Workbook `conditionalVisibility` bound to `ActiveTab`, ensuring Azure Monitor only runs KQL queries for the active tab.
3. **Join-Minimized Single-Pass Classification**: Operations are classified via inline KQL `case()` expressions and pricing is resolved via a single 3-row pivoted redundancy lookup rather than multi-way high-cardinality joins.
4. **Decoupled Summary & Detail Caps**: Executive, Account, and Container totals aggregate the complete matching dataset before `take MaximumResults` is applied to blob detail grids, and Tab 5 displays an explicit truncation banner whenever `TotalMatchingBlobs > MaximumResults`.

---

## 3. Read-Only & Security Architecture

- **No Mutation Capabilities**: The Workbook and deployment scripts never invoke `SetBlobTier`, modify storage accounts, or create lifecycle management policies.
- **No Secrets or Data-Plane Access**: Requires no storage account shared keys, SAS tokens, or `Storage Blob Data Reader` permissions.
- **URI Secret Scrubbing**: Query strings in `StorageBlobLogs.Uri` are parsed only for structural flags (`restype`, `position`, `snapshot`, `versionid`) and discarded immediately so SAS signatures (`sig=`) are never projected into Workbook tables or exports.
