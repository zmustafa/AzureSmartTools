# Synthetic FinOps Validation & Test Scenarios

All synthetic test scripts in `tests/` execute purely in KQL using `datatable()` constructs—requiring **zero additional infrastructure** and **zero live `StorageBlobLogs` data** to run.

## Test Files

| File | Purpose |
|---|---|
| [`SyntheticTestData.kql`](./SyntheticTestData.kql) | Canonical synthetic `StorageBlobLogs` dataset covering SAS scrubbing, quoted `ObjectKey` values, multi-tier transitions, HTTP `206` range reads, repeated downloads, duplicate filenames across containers, short log spans, and ZRS/GRS/Premium SKUs. |
| [`CostCalculationTests.kql`](./CostCalculationTests.kql) | Deterministic unit assertions (`COST-01` .. `COST-06`) validating recurring capacity/transaction/retrieval math, cooler write transition fees, warmer retrieval + prorated early deletion charges, and analytical break-even retrieval GiB. |
| [`RecommendationTests.kql`](./RecommendationTests.kql) | End-to-end automated verification of all **15 mandatory acceptance scenarios (`TC01` .. `TC15`)**, returning `PASS`/`FAIL` per scenario. |

## Scenario Matrix (`TC01` – `TC15`)

| ID | Scenario | Input Setup | Expected Result |
|---|---|---|---|
| **TC01** | Hot to Cool | 1,000 GiB blob in `Hot` GRS with 1,200 GiB read over 30 days | Recommends **`Cool`** (`Down-Tiering`) where Cool beats both Hot capacity and Cold retrieval |
| **TC02** | Cool to Cold | 500 GiB blob in `Cool` LRS (30d elapsed, 0 reads) | Recommends **`Cold`** (`Down-Tiering`) with `$0` early deletion |
| **TC03** | Cold to Hot | 200 GiB blob in `Cold` LRS with 400 GiB read volume | Recommends **`Hot`** (`Up-Tiering`) when retrieval savings outweigh Hot capacity |
| **TC04** | Retain Current Tier | 100 GiB blob in `Hot` LRS with 200 GiB read volume | **`Retain Current Tier`** (`Hot`) |
| **TC05** | Transition Penalty | 1,000 GiB blob entered `Cold` 1 day ago (89d early deletion penalty + retrieval > 12-mo gross savings) | Rejects migration -> **`Retain Current Tier`** (`Cold`) |
| **TC06** | Unknown Blob Size | Only HTTP `206` byte-range reads, no full `PutBlob`/`GetBlob 200` | Marks size `null` and classifies **`Insufficient Data`** |
| **TC07** | Unknown Current Tier | Full `200` read on account with no tier evidence | Classifies **`Scenario Only`** without claiming verified savings |
| **TC08** | Partial Blob Reads | `3 x 10 GiB` HTTP `206` range reads | Counts `30 GiB` retrieval volume while keeping stored size `null` |
| **TC09** | Repeated Downloads | 50 GiB blob uploaded once and downloaded 4 times (`200 GiB`) | Counts `50 GiB` stored capacity once and `200 GiB` retrieval volume |
| **TC10** | Missing Pricing | Account SKU lacks destination-tier pricing rates | Flags cost as `null` and classifies **`Insufficient Data`** |
| **TC11** | Multiple Containers | `container-alpha/shared-name.parquet` (Hot idle) and `container-beta/shared-name.parquet` (Cold heavy-read) | Treats as 2 separate blobs (`Cold` and `Hot` respectively) |
| **TC12** | Incomplete Logging | Account has only `2.0` days of log span in a 30-day window | Caps confidence at **`Medium`** (never `High`) and flags short span |
| **TC13** | Empty Workspace | Empty `StorageBlobLogs` table (`0` rows) | Returns clean empty-state / `0` counts with zero KQL errors |
| **TC14** | Unsupported Tier | `Standard_ZRS` with `IncludeArchive=true` + `Premium_LRS` block blob | Excludes `Archive` on ZRS (picks `Cold`) and flags `Premium` as **`Unsupported`** |
| **TC15** | Aggregation Validation | Multi-blob savings summed at Blob, Container, Account, and Executive levels | Reconciles identically (`< $0.0001` delta) with zero duplicate capacity or list charges |
