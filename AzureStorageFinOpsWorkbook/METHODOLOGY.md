# FinOps Calculation Methodology

## 1. Resource Normalization & Stable Blob Identity

1. **Storage Account Resource ID Normalization**: `StorageBlobLogs._ResourceId` is emitted as `.../storageaccounts/<account>/blobservices/default`. All queries normalize `_ResourceId = tostring(split(tolower(tostring(_ResourceId)), "/blobservices/")[0])` so resource links, filters, and Resource Graph metadata match canonical Storage Account ARM IDs.
2. **Path & Endpoint Parsing**: `ObjectKey` surrounding quotes and `/<account>/` prefixes are stripped via `trim(@'["\s]+', ObjectKey)` and URL-decoded (`url_decode()`), supporting nested virtual directories, `.blob.core.windows.net`, and `.dfs.core.windows.net` (ADLS Gen2).
3. **Scope Separation**:
   - **Account-level operations** (`ListContainers`, `GetAccountInformation`, `GetBlobServiceProperties`, etc.) -> attributed only to account totals.
   - **Container-level operations** (`ListBlobs`, `CreateContainer`, `ListFilesystemDir`, `restype=container`, etc.) -> attributed to container/account `List` & `Other` totals, never duplicated across blobs.
   - **Blob-level operations** -> keyed by `StorageAccountResourceId + "|" + ContainerName + "|" + BlobPath` (including `[version:...]` or `[snapshot:...]` qualifiers where present). Phantom paths with zero successful operations (e.g., `404 BlobNotFound` probes) are excluded from stored blob inventory while their authenticated `4xx` charges remain in transaction totals.

---

## 2. Defensible Blob Size Estimation

Stored capacity is never inferred by summing multiple downloads or treating HTTP `206 PartialContent` range reads as full object size:

| Priority | Method | Evidence | Confidence |
|---|---|---|---|
| 1 | `FullGetBlob200` / `FullPutBlob201` | Latest HTTP `200` `GetBlob`/`ReadFile` (non-`206`) or HTTP `201` single-shot `PutBlob` not invalidated by a newer mutating write | `High` |
| 2 | `ADLSFlushPosition` | Latest HTTP `200`/`201` ADLS Gen2 `FlushFile` `position` parameter not invalidated by a newer write | `High` |
| 3 | `BlockUploadSessionSum` | Sum of HTTP `201` `PutBlock`/`AppendFile` request bytes in a single uninvalidated `PutBlockList`/`FlushFile` commit session (without `PutBlockFromURL`) | `Medium` |
| 4 | `UserAssumedSize` | Applied **only** when `IncludeAssumedEstimates = true`; labeled `Scenario Only` | `Low` |
| 5 | `Unknown` | Range reads (`206`) or metadata operations only -> `EstimatedBlobSizeBytes = null` (never `0`) | `Insufficient Data` |

---

## 3. Access Tier Inference

1. **Confirmed Blob Tier (`High`)**: Explicit `AccessTier` logged on `SetBlobTier`, `PutBlob`, `PutBlockList`, `CopyBlob`, or `FlushFile` (or custom DCR `DestinationAccessTier`).
2. **Corroborated / Account Default Tier (`High` / `Medium`)**: Storage Account default `accessTier` (`Hot`, `Cool`, `Cold`) from Azure Resource Graph (`AccountMetadataCompact`) or account-level logs when no ambiguous `SetBlobTier` occurred afterward.
3. **Unknown Tier (`Insufficient Data` / `Scenario Only`)**: When neither blob-level tier headers nor account default tier metadata is available, hypothetical costs across `Hot`, `Cool`, and `Cold` are shown under `Scenario Only` without claiming actionable migration savings.

---

## 4. Monthly Projection & Recurring Operating Cost

Historical counts over `ObservationDays = max(NormalizationFloorDays, AccountObservedSpanDays)` are normalized to an average Gregorian month (`30.4375` days):

$$\text{MonthlyFactor} = \frac{30.4375}{\text{ObservationDays}}$$

For each candidate tier $T \in \{\text{Hot}, \text{Cool}, \text{Cold}, \text{Archive}\}$:

$$\text{MonthlyCost}(T) = (\text{SizeGiB} \times P_{\text{cap},T}) + \frac{\text{ProjReadOps}}{10000} P_{\text{read},T} + \frac{\text{ProjWriteOps}}{10000} P_{\text{write},T} + \frac{\text{ProjOtherOps}}{10000} P_{\text{other},T} + (\text{ProjRetrievedGiB} \times P_{\text{retr},T})$$

Container `List` operations (`ListBlobs`, `FindBlobsByTags`, `ListFilesystemDir`) are billed once at the Container and Storage Account rollup levels.

---

## 5. One-Time Tier Transition & Early Deletion Cost

- **Down-Tiering ($T_{\text{dst}}$ colder than $T_{\text{src}}$)**:
  $$\text{TransitionCost} = \frac{P_{\text{write}, T_{\text{dst}}}}{10000} + \text{EarlyDeletionPenalty}$$
- **Up-Tiering ($T_{\text{dst}}$ warmer than $T_{\text{src}}$)**:
  $$\text{TransitionCost} = \frac{P_{\text{read}, T_{\text{src}}}}{10000} + (\text{SizeGiB} \times P_{\text{retr}, T_{\text{src}}}) + \text{EarlyDeletionPenalty}$$
- **Prorated Early Deletion Penalty** (on `StorageV2` accounts when leaving `Cool` < 30d, `Cold` < 90d, or `Archive` < 180d):
  $$\text{EarlyDeletionPenalty} = \frac{\max(0, \text{MinRetentionDays}_{T_{\text{src}}} - \text{DaysInTier})}{30.4375} \times P_{\text{cap}, T_{\text{src}}} \times \text{SizeGiB}$$

---

## 6. Recommendation Selection & Break-Even Analysis

- $\text{MonthlySavings} = \text{CurrentCost} - \text{CandidateCost}$
- $\text{NetProjectedSavings} = (\text{MonthlySavings} \times \text{ProjectionMonths}) - \text{TransitionCost}$
- $\text{PaybackMonths} = \frac{\text{TransitionCost}}{\text{MonthlySavings}}$ (when $\text{MonthlySavings} > 0$)
- The engine selects the eligible tier with the **highest positive `NetProjectedSavings`** satisfying `MinimumMonthlySavings`, `MinimumSavingsPercent`, and `MinimumConfidence`.

**Break-Even Monthly Retrieval GiB** between a warmer tier $W$ and colder tier $C$:

$$\text{BreakEvenRetrievalGiB} = \frac{(\text{CapCost}_W - \text{CapCost}_C) + (\text{TxCost}_W - \text{TxCost}_C)}{P_{\text{retr},C} - P_{\text{retr},W}}$$
