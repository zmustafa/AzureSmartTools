# Azure Storage Tier Optimization and FinOps Workbook

[![Deploy to Azure](https://aka.ms/deploytoazurebutton)](https://portal.azure.com/#create/Microsoft.Template/uri/https%3A%2F%2Fraw.githubusercontent.com%2Fzmustafa%2FAzureSmartTools%2Fmain%2FAzureStorageFinOpsWorkbook%2Fdeployment%2Fazuredeploy.json/createUIDefinitionUri/https%3A%2F%2Fraw.githubusercontent.com%2Fzmustafa%2FAzureSmartTools%2Fmain%2FAzureStorageFinOpsWorkbook%2Fdeployment%2FcreateUiDefinition.json)

An enterprise-grade, **100% read-only**, KQL-driven **Azure Monitor Workbook** that analyzes historical Azure Blob Storage and Azure Data Lake Storage (ADLS) Gen2 transactions (`StorageBlobLogs`) inside your existing **Log Analytics Workspace** to surface bidirectional access tier optimization opportunities across **Hot**, **Cool**, **Cold**, and optional **Archive** tiers.

![Azure Storage Tier Optimization and FinOps Workbook — Overview](./docs/images/01-overview-hero.png)

> **Estimation & FinOps Positioning**: This workbook produces defensible, log-based operating cost estimates, transition payback calculations, and tier recommendations—not complete static blob inventory or authoritative Azure billing invoice reconciliation.

---

## Table of Contents

1. [Why This Workbook?](#1-why-this-workbook)
2. [Zero-Infrastructure Architecture](#2-zero-infrastructure-architecture)
3. [Prerequisites & Connecting Storage Accounts](#3-prerequisites--connecting-storage-accounts)
4. [One-Click & IaC Deployment](#4-one-click--iac-deployment)
5. [Visual Tour of All 8 Tabs & 13 FinOps Sections](#5-visual-tour-of-all-8-tabs--13-finops-sections)
6. [Workbook Parameters & Rate Overrides](#6-workbook-parameters--rate-overrides)
7. [Security, Hygiene & Least-Privilege RBAC](#7-security-hygiene--least-privilege-rbac)
8. [Testing & Validation Suite](#8-testing--validation-suite)
9. [Repository & Documentation Index](#9-repository--documentation-index)

---

## 1. Why This Workbook?

Most storage cost dashboards only look at moving cold data down from `Hot` to `Cool`. In real enterprise estates, **two-way tiering mistakes** drive unexpected Azure Storage spend:

- **Over-provisioned Warm Storage (Down-Tiering)**: Terabytes of backups, exports, Parquet partitions, and checkpoints sitting in `Hot` or `Cool` with near-zero reads.
- **Retrieval & Cold-Read Bleed (Up-Tiering)**: Datasets placed in `Cold` or `Cool` that are repeatedly scanned by Spark/Databricks, AI training pipelines, or analytics jobs—incurring `$0.01–$0.03/GiB` retrieval fees and `$0.10/10k` read transaction charges that far exceed `Hot` capacity costs.
- **Hidden Migration & Early-Deletion Traps**: Switching tiers prematurely (`<30d` in `Cool`, `<90d` in `Cold`, `<180d` in `Archive`) or paying per-GiB warmer-bound retrieval charges can wipe out months of recurring savings unless modeled upfront.

### Key Capabilities

- **Bidirectional Cost & Payback Engine**: Evaluates monthly `Capacity + Read + Write + Other + Retrieval` across `Hot`, `Cool`, `Cold`, and optional `Archive`, deducting one-time `SetBlobTier` write/read charges, warmer-bound retrieval fees, and prorated early-deletion penalties over a configurable `Horizon (Mo)` window.
- **Zero Extra Infrastructure**: Deploys **only** a single `Microsoft.Insights/workbooks` resource. No Function Apps, no Automation Accounts, no Storage Inventory containers, no custom databases, and no outbound external pricing API calls.
- **Defensible Size & Tier Evidence**:
  - Infers object size from verified full transfers (`PutBlob` HTTP `201`, full `GetBlob`/`ReadFile` HTTP `200`, ADLS Gen2 `FlushFile` position, or complete single-commit `PutBlock` + `PutBlockList` upload sessions)—strictly excluding HTTP `206 PartialContent` range reads from being mistaken for full object size.
  - Never sums repeated downloads into stored capacity and never substitutes `0` bytes for unknown sizes.
  - Combines explicit `SetBlobTier` / `PutBlob` access-tier headers with read-only **Azure Resource Graph** account metadata (`sku.name`, `kind`, `isHnsEnabled`, and default `accessTier`).
- **Actionable Read-Only Previews**: Generates copy-pasteable `az storage blob set-tier` CLI commands per blob and Azure Storage Lifecycle Management rule JSON snippets per container—without ever mutating your storage estate.
- **New-Tab Portal Deep Links**: Clicking any **Storage Account**, **Container**, **Resource Group**, or **Subscription** across any table opens that Azure resource in a **new browser tab** (`target="_blank"`), preserving your active Workbook filters and drill-down selections.

---

## 2. Zero-Infrastructure Architecture

```mermaid
flowchart LR
    subgraph Estate["Customer Storage Estate"]
        SA1["Azure Blob Storage\n(StorageV2 / LRS / ZRS / GRS)"]
        SA2["ADLS Gen2 Accounts\n(Hierarchical Namespace)"]
        SA3["Premium Block Blob\n(Auto-Flagged Unsupported)"]
    end

    subgraph Telemetry["Existing Azure Native Telemetry (Read-Only)"]
        DIAG["Diagnostic Settings\n(blobServices/default:\nStorageRead, StorageWrite, StorageDelete)"]
        LAW[("Log Analytics Workspace\n(StorageBlobLogs)")]
        ARG["Azure Resource Graph\n(SKU, Default AccessTier, HNS, TenantId)"]
        MET["Azure Monitor Metrics\n(Authoritative Account UsedCapacity)"]
    end

    subgraph FinOps["Azure Monitor Workbook (Single Resource)"]
        WB["Azure Storage Tier Optimization\n& FinOps Workbook\n(8 Tabs / 13 Sections)"]
    end

    SA1 & SA2 & SA3 --> DIAG --> LAW
    LAW --> WB
    ARG -. "Read-only metadata" .-> WB
    MET -. "Dark-data comparison" .-> WB
```

For full design boundaries and component details, see [ARCHITECTURE.md](./ARCHITECTURE.md).

---

## 3. Prerequisites & Connecting Storage Accounts

1. **An existing Azure Log Analytics Workspace** receiving `StorageBlobLogs` from one or more Storage Accounts.
2. **Storage Account Diagnostic Settings** enabled on the **`blobServices/default`** sub-resource (Storage Account root-level diagnostics do not emit blob transaction logs—configure them under **Storage Account $\rightarrow$ Monitoring $\rightarrow$ Diagnostic settings $\rightarrow$ blob**).

### Enable `StorageBlobLogs` on a Storage Account (Azure CLI)

If a Storage Account is not yet sending blob logs to your Log Analytics Workspace, enable it with:

```bash
STORAGE_ACCOUNT_ID="/subscriptions/<sub-id>/resourceGroups/<rg>/providers/Microsoft.Storage/storageAccounts/<account-name>"
WORKSPACE_ID="/subscriptions/<law-sub-id>/resourceGroups/<law-rg>/providers/Microsoft.OperationalInsights/workspaces/<workspace-name>"

az monitor diagnostic-settings create \
  --name "diag-storage-finops" \
  --resource "${STORAGE_ACCOUNT_ID}/blobServices/default" \
  --workspace "${WORKSPACE_ID}" \
  --logs '[
    {"category": "StorageRead",   "enabled": true},
    {"category": "StorageWrite",  "enabled": true},
    {"category": "StorageDelete", "enabled": true}
  ]'
```

> **Observation Window Tip**: Allow `5–15 minutes` after first enabling diagnostics for initial transactions to appear in `StorageBlobLogs`. For production tiering decisions, `30+ days` of log history is recommended to capture weekly/monthly access cycles.

---

## 4. One-Click & IaC Deployment

### Option A: One-Click Deploy to Azure (Workspace Dropdown Picker)

Click the button below to launch the guided Azure Portal blade. It uses [`deployment/createUiDefinition.json`](./deployment/createUiDefinition.json) so you can **pick your existing Log Analytics Workspace directly from a searchable dropdown** across subscriptions and regions:

[![Deploy to Azure](https://aka.ms/deploytoazurebutton)](https://portal.azure.com/#create/Microsoft.Template/uri/https%3A%2F%2Fraw.githubusercontent.com%2Fzmustafa%2FAzureSmartTools%2Fmain%2FAzureStorageFinOpsWorkbook%2Fdeployment%2Fazuredeploy.json/createUIDefinitionUri/https%3A%2F%2Fraw.githubusercontent.com%2Fzmustafa%2FAzureSmartTools%2Fmain%2FAzureStorageFinOpsWorkbook%2Fdeployment%2FcreateUiDefinition.json)

> **Opening Your Workbook After Deployment**: Once deployment completes, click **Go to resource** and select **Open workbook** in the top toolbar (or open **Azure Monitor $\rightarrow$ Workbooks**).

### Option B: PowerShell (`Deploy-Workbook.ps1`)

Idempotently deploys or updates the Workbook in place using a deterministic GUID (`guid(resourceGroupId, workspaceId, displayName)`):

```powershell
.\AzureStorageFinOpsWorkbook\deployment\Deploy-Workbook.ps1 `
    -SubscriptionId "<subscription-id>" `
    -ResourceGroupName "<workbook-resource-group>" `
    -WorkspaceResourceId "/subscriptions/<sub-id>/resourceGroups/<law-rg>/providers/Microsoft.OperationalInsights/workspaces/<law-name>"
```

### Option C: Azure CLI with Bicep or ARM JSON

```bash
# Deploy via Bicep
az deployment group create \
  --subscription "<subscription-id>" \
  --resource-group "<workbook-resource-group>" \
  --template-file ./AzureStorageFinOpsWorkbook/deployment/main.bicep \
  --parameters workspaceResourceId="/subscriptions/<sub-id>/resourceGroups/<law-rg>/providers/Microsoft.OperationalInsights/workspaces/<law-name>"

# Or deploy via compiled ARM template
az deployment group create \
  --subscription "<subscription-id>" \
  --resource-group "<workbook-resource-group>" \
  --template-file ./AzureStorageFinOpsWorkbook/deployment/azuredeploy.json \
  --parameters workspaceResourceId="/subscriptions/<sub-id>/resourceGroups/<law-rg>/providers/Microsoft.OperationalInsights/workspaces/<law-name>"
```

See [`docs/DeploymentGuide.md`](./docs/DeploymentGuide.md) and [`deployment/deploy-cli.md`](./deployment/deploy-cli.md) for parameter files, `-WhatIf` previews, and multi-instance deployments.

---

## 5. Visual Tour of All 8 Tabs & 13 FinOps Sections

The Workbook is organized into **8 lazy-evaluated tabs** (`conditionalVisibility` ensures only the active tab executes KQL queries) spanning **13 analytical sections**:

| Tab | Sections Included | Purpose & Key Outputs |
|---|---|---|
| **Overview** | **Sections 1, 2, 3** | Executive FinOps KPIs, Log Analytics ingestion ROI, current vs. recommended tier distribution, authoritative `UsedCapacity` dark-data comparison, and cost component breakdown. |
| **Down-Tiering** | **Section 4** | Blobs in `Hot` or `Cool` with low retrieval volume where moving to a colder tier yields positive net savings after transition fees. Includes copy-pasteable `az storage blob set-tier` commands. |
| **Up-Tiering** | **Section 5** | Frequently read blobs in `Cold` or `Cool` where retrieval per-GiB and cold read fees exceed warmer storage capacity costs (`Retrieval Bleed $/mo`). |
| **Accounts** | **Sections 6, 7** | Interactive master-detail workflow: select an Account in Section 6 to filter Containers & Lifecycle Policy JSON rules in Section 7; select a Container to inspect its individual blobs below. |
| **Blobs** | **Section 8** | Full 27+ column blob-level FinOps table sorted by `ProjectedNetSavings` with result completeness/truncation status and one-click CSV/Excel export. |
| **Break-Even** | **Sections 9, 10** | Historical Read/Write/List operation trends, read-inactivity age buckets (`0–7d` to `>180d`), pairwise analytical break-even GiB thresholds, and an interactive **What-If Cost Simulator**. |
| **Pricing** | **Section 11** | Displays the active retail pricing matrix (`Hot`, `Cool`, `Cold`, `Archive` across `LRS`/`ZRS`/`GRS`) and highlights any active custom EA/MCA rate overrides. |
| **Data Quality** | **Sections 12, 13** | Per-account log coverage % and confidence, SAS token scrubbing audit count, unknown size/tier diagnostics, operation billing classification audit, live `StorageBlobLogs` schema check, and embedded methodology/limitations guide. |

---

### Tab 1: Overview (Sections 1, 2 & 3)

- **Section 1 — Executive Summary KPIs**: Surfaces headline FinOps tiles—*Storage Accounts*, *Containers*, *Active Blobs*, *Observed Capacity (GiB)*, *Current Cost ($/mo)*, *Optimized Cost ($/mo)*, *Monthly Savings ($/mo)*, *Gross Savings*, *Transition Cost*, *Net Savings*, *Actionable Blobs*, *High Confidence Count*, *Estimated Log Ingest Cost ($/mo ROI)*, and *Excluded / Unknown Blobs*.
- **Section 2 — Storage Tier Distribution & Dark-Data Comparison**: Compares observed `StorageBlobLogs` capacity by tier against recommended target tier capacity, paired with an **Authoritative Account `UsedCapacity`** panel (merging live Azure Monitor Metrics with Azure Resource Graph SKU/tier metadata) so FinOps teams can quantify untouched "dark data" alongside logged active blobs.
- **Section 3 — Cost Breakdown (Current vs. Optimized)**: Splits monthly spend across *Capacity*, *Data Retrieval*, *Read Transactions*, *Write Transactions*, *List Transactions* (modeled as tier-invariant overhead), and *Other Operations*.

![Overview — Executive FinOps KPIs](./docs/images/01-overview-hero.png)

![Overview — Section 2 Tier Distribution & Authoritative Capacity](./docs/images/01b-overview-tier-and-capacity.png)

![Overview — Section 3 Monthly Operating Cost Breakdown](./docs/images/01c-overview-cost-breakdown.png)

---

### Tab 2: Down-Tiering (Section 4)

Ranks `Hot -> Cool`, `Hot -> Cold`, `Cool -> Cold`, and optional `-> Archive` candidates by `ProjectedNetSavings`, displaying `Size (GiB)`, `MonthlyReadGiB`, `Current ($/mo)`, `Recommended ($/mo)`, `Savings ($/mo)`, `Transition ($)`, `Payback (Mo)`, `Confidence`, plain-English `Explanation`, and a read-only Azure CLI remediation preview.

![Tab 2 — Down-Tiering Opportunities](./docs/images/02-down-tiering.png)

---

### Tab 3: Up-Tiering (Section 5)

Highlights `Cold -> Hot`, `Cold -> Cool`, and `Cool -> Hot` candidates bleeding money on cold data retrieval and read operations (`Retrieval Bleed ($/mo)`), ensuring frequently scanned AI/analytics datasets move back to warmer storage when economical.

![Tab 3 — Up-Tiering Opportunities](./docs/images/03-up-tiering.png)

---

### Tab 4: Accounts & Container Drill-Down (Sections 6 & 7)

- **Section 6 — Storage Account Analysis**: Rolls up blob + non-blob container/account operations per Storage Account (`AccountSku`, `Capacity (GiB)`, `Savings ($/mo)`, `Net Savings ($)`, `DownTier` / `UpTier` counts, `ResourceGroup`, and `Subscription`). Clicking any account row dynamically filters Section 7.
- **Section 7 — Container Analysis, Lifecycle Policy Preview & Blob Drill-Down**: Summarizes container-level costs, recommended tier mix (`Hot | Cool | Cold`), and auto-generates a read-only **Azure Storage Lifecycle Management JSON rule** (`tierToCool`, `tierToCold`, `enableAutoTierToHotFromCool`) for containers with down-tiering savings. Clicking a container filters the **Contextual Blob Drill-Down** grid underneath.

![Tab 4 — Section 6 Storage Account FinOps Summary](./docs/images/04-accounts-summary.png)

![Tab 4 — Section 7 Container Summary, Lifecycle Rule JSON & Blob Drill-Down](./docs/images/04b-containers-and-lifecycle.png)

---

### Tab 5: Blobs (Section 8)

Complete 27+ column per-blob engineering view sorted by `ProjectedNetSavings`, including `SizeEstimationMethod` (`FullPutBlob201`, `FullGetBlob200`, `ADLSFlushPosition`, `BlockUploadSessionSum`), side-by-side `EstimatedHotCost` / `EstimatedCoolCost` / `EstimatedColdCost`, `LastObservedRead`, `DaysSinceLastRead`, one-click CSV/Excel export, and a **Completeness Status Banner** indicating whether all matching blobs are shown or capped at `Max Rows`.

![Tab 5 — Individual Observed Blob Recommendations](./docs/images/05-blobs-recommendations.png)

---

### Tab 6: Break-Even & Access Trends (Sections 9 & 10)

- **Section 9 — Access Pattern Analysis**: Plots Read, Write, and List operations over time (auto-binned hourly for $\le 48\text{h}$ windows or daily for $>2\text{d}$ windows) alongside blob read-inactivity buckets (`0–7d`, `8–30d`, `31–60d`, `61–90d`, `91–180d`, `>180d`, and `No Read Observed`).
- **Section 10 — Break-Even Analysis & What-If Simulator**: Computes exact monthly retrieval GiB break-even points for `Hot vs. Cool`, `Cool vs. Cold`, and `Hot vs. Cold` using tunable `Blob Size (GiB)`, `Read Ops / Mo`, `Write Ops / Mo`, and `Retrieval (GiB / Mo)` inputs, plotted as intersecting cost curves across retrieval volumes.

![Tab 6 — Section 9 Access Pattern Trends & Read-Inactivity Distribution](./docs/images/06-access-trends.png)

![Tab 6 — Section 10 Break-Even Thresholds & What-If Cost Curve Simulator](./docs/images/06b-breakeven-simulator.png)

---

### Tab 7: Pricing (Section 11)

Audits every active rate (`$/GiB-month`, `$/GiB retrieved`, `$/10k Read/Write/List/Other`, minimum retention days, effective date, and `[Custom Override]` status) used by the KQL cost engine across `LRS`, `ZRS`, and `GRS`.

![Tab 7 — Active Tier Pricing Matrix](./docs/images/07-pricing-matrix.png)

---

### Tab 8: Data Quality & Methodology (Sections 12 & 13)

- **Section 12 — Data Quality, SAS Scrubbing & Schema Diagnostics**: Reports per-account log span coverage %, `UnknownSizeBlobs`, `UnknownTierBlobs`, `UnsupportedBlobs` (`Premium_LRS`, GPv1, Append/Page blobs), `SasTokensScrubbed` security hygiene count, operation billing classification breakdown, and live `StorageBlobLogs | getschema` validation.
- **Section 13 — Methodology, Confidence Rubric & Known Limitations**: Embedded reference explaining size inference precedence, normalization math, early-deletion formulas, and why log-based estimates differ from monthly Azure invoices.

![Tab 8 — Data Quality, SAS Scrubbing & Schema Diagnostics](./docs/images/08-data-quality-and-docs.png)

---

## 6. Workbook Parameters & Rate Overrides

### Top Filter Bar (Always Visible)

| UI Pill Label (`Parameter Name`) | Default | Description |
|---|---|---|
| `Workspace` (`Workspace`) | Deployed workspace | Target Log Analytics Workspace containing `StorageBlobLogs`. |
| `Period` (`ObservationPeriod`) | `Last 24 hours` | Lookback window (`1h`, `4h`, `12h`, `24h`, `3d`, `7d`, `14d`, `30d`, `60d`, `90d`, `180d`, or custom range). |
| `Subscription` (`Subscription`) | `All` | Multi-select subscription filter populated via Azure Resource Graph. |
| `Storage Account` (`StorageAccount`) | `All` | Cascading multi-select Storage Account filter populated via Azure Resource Graph. |
| `Current Tier` / `Target Tier` | `All` | Filter results to specific source or recommended destination tiers. |
| `Region` / `Redundancy` / `Currency` | `eastus2` / `LRS` / `USD` | Retail pricing baseline (per-account SKU redundancy from Resource Graph overrides `Redundancy` automatically). |
| `Min Savings ($/mo)` (`MinimumMonthlySavings`) | `1` | Minimum recurring monthly dollar savings per blob (`0.01` or `0.001` can be used for small-object analysis). |
| `Horizon (Mo)` (`ProjectionMonths`) | `12` | Payback horizon over which recurring savings must exceed one-time transition & early-deletion costs. |
| `Scan Mode` (`ScanMode`) | `Auto (Fast)` | Automatically bounds lookback volume on high-throughput workspaces when `Storage Account = All`; set to `Full Window` for uncapped scans. |
| `Advanced & Rates` (`ShowAdvanced`) | `Hide` | Toggle to `Show` to reveal advanced FinOps thresholds and custom EA/MCA rate overrides. |

### Advanced Thresholds & Custom Rate Overrides (`Advanced & Rates = Show`)

| UI Pill Label (`Parameter Name`) | Default | Description |
|---|---|---|
| `Container Filter` (`Container`) | *(empty)* | Optional comma-separated container / filesystem filter (`empty` = all containers). |
| `Blob Filter` (`BlobFilter`) | *(empty)* | Case-insensitive substring filter on decoded blob path across all tabs. |
| `Min Savings (%)` (`MinimumSavingsPercent`) | `10` | Minimum percentage reduction vs. current monthly operating cost. |
| `Min Confidence` (`MinimumConfidence`) | `Medium` | Minimum evidence tier (`High`, `Medium`, `Low`) required for actionable recommendations. |
| `Max Rows` (`MaximumResults`) | `1000` | Maximum detail rows rendered per blob table (summary KPIs always aggregate all matching blobs). |
| `Norm Floor` (`NormalizationFloorDays`) | `1` | Minimum denominator floor (`max(NormFloorDays, AccountObservedSpanDays)`) preventing noisy extrapolation on short log spans. |
| `Archive Tier` (`IncludeArchive`) | `Disabled` | Opt-in evaluation of offline `Archive` tier (automatically excluded on `ZRS`/`GZRS`/`Premium` accounts). |
| `Unknown Tiers` (`IncludeUnknownTier`) | `Include` | Includes blobs with unconfirmed current tier as `Scenario Only`. |
| `4xx Failures` (`IncludeFailedOperations`) | `Include Billable` | Includes billable client `4xx` requests (excluding unauthenticated `401`/`403`) in transaction totals. |
| `Assumed Sizes` / `Assumed GiB` | `Disabled` / `1` | Optional what-if sizing for HTTP `206` range-read-only blobs (strictly labeled `Scenario Only`). |
| `Cap $/GiB (H,C,Cd)` (`CustomCapRates`) | *(empty)* | Optional comma-separated custom capacity rates (`Hot,Cool,Cold`, e.g. `0.018,0.013,0.0032`) for EA/MCA discounts. |
| `Retr $/GiB (C,Cd)` (`CustomRetrRates`) | *(empty)* | Optional comma-separated custom retrieval rates (`Cool,Cold`, e.g. `0.0085,0.025`). |

---

## 7. Security, Hygiene & Least-Privilege RBAC

- **Strictly Read-Only**: Contains zero ARM write actions, webhooks, or data-plane storage calls.
- **Credential & SAS Hygiene**: Automatically strips query strings (`sig=`, `sv=`, `se=`, `sp=`) from logged `Uri` values before projecting `BlobPath` and tracks scrubbed URIs in Section 12 (`SasTokensScrubbed`).
- **Minimum Azure RBAC**:
  - **Viewing the Workbook**: `Reader` on the Workbook resource group + `Log Analytics Reader` on the Log Analytics Workspace (+ `Reader` on Storage Accounts to enrich SKU/default tier via Azure Resource Graph and view `UsedCapacity` metrics).
  - **Deploying the Workbook**: `Workbook Contributor` (or `Monitoring Contributor`) on the target Resource Group.
  - Full role matrix: [`docs/SecurityPermissions.md`](./docs/SecurityPermissions.md).

---

## 8. Testing & Validation Suite

All cost formulas and decision rules are backed by self-contained, zero-dependency KQL tests using inline `datatable()` fixtures in [`tests/`](./tests) that can be pasted directly into any Log Analytics or Azure Data Explorer query window:

- [`tests/CostCalculationTests.kql`](./tests/CostCalculationTests.kql) — **6 unit assertions** (`COST-01`–`COST-06`) verifying recurring `Hot`/`Cool`/`Cold` operating cost math, cooler `SetBlobTier` write fees, warmer retrieval + prorated early-deletion penalties (`Cold` 90-day retention), and analytical break-even retrieval GiB equations.
- [`tests/RecommendationTests.kql`](./tests/RecommendationTests.kql) — **15 end-to-end acceptance scenarios** (`TC01`–`TC15`) covering `Hot -> Cool`, `Cool -> Cold`, `Cold -> Hot` up-tiering, retain-current-tier, early-deletion transition penalty blocking, HTTP `206` range-read unknown size handling, partial-read retrieval counting, repeated-download capacity deduplication, multi-container duplicate filenames, short-span confidence capping, empty-workspace handling, `ZRS` Archive exclusion, `Premium` unsupported flagging, and multi-level rollup reconciliation.
- [`tests/TestScenarios.md`](./tests/TestScenarios.md) — Expected inputs, formulas, and pass criteria for all 15 scenarios.

---

## 9. Repository & Documentation Index

| Path | Description |
|---|---|
| [`workbook/AzureStorageFinOps.workbook.json`](./workbook/AzureStorageFinOps.workbook.json) | Self-contained `Notebook/1.0` Azure Monitor Workbook definition. |
| [`deployment/azuredeploy.json`](./deployment/azuredeploy.json) | Compiled ARM template used by the **Deploy to Azure** button and CLI/PowerShell deployments. |
| [`deployment/createUiDefinition.json`](./deployment/createUiDefinition.json) | Azure Portal UI definition providing the searchable Log Analytics Workspace dropdown selector. |
| [`deployment/main.bicep`](./deployment/main.bicep) & [`main.bicepparam`](./deployment/main.bicepparam) | Typed Bicep template and example parameter file with deterministic Workbook GUID generation. |
| [`deployment/Deploy-Workbook.ps1`](./deployment/Deploy-Workbook.ps1) & [`deploy-cli.md`](./deployment/deploy-cli.md) | Idempotent PowerShell installer (`-WhatIf` supported) and Azure CLI deployment commands. |
| [`ARCHITECTURE.md`](./ARCHITECTURE.md) | Component boundaries, data flow, and read-only governance model. |
| [`METHODOLOGY.md`](./METHODOLOGY.md) | Complete mathematical specification: size hierarchy, tier precedence, normalization, transition/early-deletion equations, break-even derivation, and confidence rubric. |
| [`LIMITATIONS.md`](./LIMITATIONS.md) | Transparent explanation of unlogged dark data, tiered capacity brackets, GRS replication, and invoice variance. |
| [`docs/DeploymentGuide.md`](./docs/DeploymentGuide.md) | Step-by-step onboarding, diagnostic settings configuration, and deployment reference. |
| [`docs/UserGuide.md`](./docs/UserGuide.md) | End-user walkthrough of all 8 tabs, drill-downs, new-tab resource navigation, and filters. |
| [`docs/PricingConfiguration.md`](./docs/PricingConfiguration.md) | How embedded retail rate tables work and how to model negotiated EA/MCA discounts. |
| [`docs/KQLReference.md`](./docs/KQLReference.md) & [`queries/01..21.kql`](./queries) | Catalog of 21 standalone, documented KQL analytical queries (`01-SchemaDiscovery.kql` through `21-AccessTrends.kql`). |
| [`docs/SecurityPermissions.md`](./docs/SecurityPermissions.md) | Least-privilege RBAC roles and SAS/PII data hygiene controls. |
| [`docs/Troubleshooting.md`](./docs/Troubleshooting.md) | Solutions for empty results, missing `blobServices/default` diagnostics, `Unknown` sizes/tiers, and query timeouts. |
| [`docs/images/`](./docs/images) | High-resolution (`2x` Retina) screenshots of all 8 tabs and 13 FinOps sections. |
| [`configuration/`](./configuration) | Reference JSON catalogs for retail storage rates ([`pricing-example.json`](./configuration/pricing-example.json)) and operation billing categories ([`operation-classification.json`](./configuration/operation-classification.json)). |
