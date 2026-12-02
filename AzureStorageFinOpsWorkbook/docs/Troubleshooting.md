# Troubleshooting Guide

## 1. Empty Dashboard / Zero Observed Accounts

- **Cause A — Diagnostic Settings Not Attached to `blobServices/default`**: Storage account diagnostic settings configured only at the root `Microsoft.Storage/storageAccounts` level capture platform metrics, **not** `StorageBlobLogs`. Configure Diagnostic Settings on `.../storageAccounts/<name>/blobServices/default` with `StorageRead`, `StorageWrite`, and `StorageDelete` routed to your selected Log Analytics Workspace.
- **Cause B — Diagnostic Ingestion Delay**: Newly enabled Diagnostic Settings take ~2–5 minutes to initialize and ~3–10 minutes for initial `StorageBlobLogs` entries to appear.

## 2. Blobs Show `CurrentTier = Unknown` (`Scenario Only`)

- Standard `StorageBlobLogs` only populates `AccessTier` when an explicit `x-ms-access-tier` header is sent (for example, `SetBlobTier` or an explicit-tier `PutBlob`).
- Ensure the viewer holds at least `Reader` (or `Monitoring Reader`) visibility on the Storage Accounts so the Workbook's read-only Azure Resource Graph query (`AccountMetadataCompact`) can automatically supply each account's default `accessTier` and `sku`.

## 3. Blobs Show `Insufficient Data` (`EstimatedSizeGiB = null`)

- Occurs when a blob was uploaded *prior* to the log retention window and only experienced HTTP `206 PartialContent` byte-range reads or metadata operations (`GetBlobProperties`).
- By design, the Workbook never guesses full object capacity from partial range slices. To model what-if scenarios for those blobs, set **`Advanced & Rates` = `Show`**, toggle **`Assumed Sizes` = `Enabled`** (`IncludeAssumedEstimates = true`), and specify **`Assumed GiB`** (`AssumedBlobSizeGB`); results remain clearly labeled `Scenario Only`.

## 4. Sub-GiB Blobs Show `Retain Current Tier` Despite Lower Colder Cost

- By default, **`Min Savings ($/mo)` (`MinimumMonthlySavings`)** is set to `$1.00/month` per blob to avoid noisy micro-recommendations in enterprise estates. A 150 MiB blob in `Hot` costs ~$0.003/month, so moving it to `Cold` saves ~83% (~$0.0025/month), which is below `$1.00`. Set **`Advanced & Rates` = `Show`** and lower **`Min Savings ($/mo)`** to `0.001` when inspecting small individual blobs or lab workloads.

## 5. Query Timeout on Very Large Workspaces

- Narrow **`Period`** to `Last 7 days` or `Last 30 days`, select a single `Subscription` or `Storage Account` first, and rely on **Overview** and **Accounts** summary views before opening **Blobs**.
