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

## 2. Enterprise Performance & Large-Estate Scalability Design

1. **Extent-Index Predicate Pushdown**: Every KQL query pushes `TimeGenerated`, `_SubscriptionId`, and `AccountName` / `_ResourceId` filters directly into the raw `StorageBlobLogs` scan before string normalization, allowing Kusto to prune irrelevant data shards without decompressing them.
2. **Single-Scan `materialize()` + Distributed Shuffle (`hint.shufflekey`)**: All blob, container, and account metrics (including `PutBlock`/`AppendFile` session byte totals, non-blob `List` operations, log coverage spans, and SAS scrubbing counts) are computed in a **single** distributed `summarize hint.shufflekey = _ResourceId` pass wrapped in `materialize(...)`—eliminating secondary `StorageBlobLogs` self-joins, `parse_url()` JSON allocations, and pre-aggregation `url_decode()` calls.
3. **Single-Query Tab Consolidation (`Merge/1.0`) & Lazy Tab Evaluation**: All 8 tabs use `conditionalVisibility` so only the active tab runs, and **Overview** consolidates all 5 executive visuals (KPI Tiles, Tier Distribution Table, Recommended Capacity Chart, Cost Breakdown Table, and Cost Chart) onto a **single** shared KQL query (`ov-master-engine`) via in-browser `Merge/1.0` projections.
4. **High-Scale Parameter Bar (`10,000` Accounts & `200`-Metric Guard)**: Cascading parameter dropdowns use 7-day-bounded Kusto dictionary lookups (`summarize by _ResourceId` prior to string splitting), `AccountMetadataCompact` encodes up to `10,000` storage accounts keyed by `AccountName` with `broadcast` joins, and `MetricStorageAccounts` caps at the top `200` active accounts to stay within Azure Monitor Metrics batch limits.
5. **Bounded `top` Before String Formatting**: Detail grids apply `top MaximumResults by ProjectedNetSavings desc` ($O(N \log K)$ heap) prior to constructing CLI remediation commands, rationale strings, and Portal URLs, while summary KPIs always reflect the complete matching dataset.

---

## 3. Read-Only & Security Architecture

- **No Mutation Capabilities**: The Workbook and deployment scripts never invoke `SetBlobTier`, modify storage accounts, or create lifecycle management policies.
- **No Secrets or Data-Plane Access**: Requires no storage account shared keys, SAS tokens, or `Storage Blob Data Reader` permissions.
- **URI Secret Scrubbing**: Query strings in `StorageBlobLogs.Uri` are parsed only for structural flags (`restype`, `position`, `snapshot`, `versionid`) and discarded immediately so SAS signatures (`sig=`) are never projected into Workbook tables or exports.
