# User Guide

## 1. Navigating the 8 FinOps Tabs

1. **Overview** ([KPIs](./images/01-overview-hero.png) | [Tiers & Capacity](./images/01b-overview-tier-and-capacity.png) | [Cost Breakdown](./images/01c-overview-cost-breakdown.png)): High-level FinOps KPI tiles (Accounts, Containers, Active Blobs, Observed Capacity, Current vs. Optimized Cost, Monthly Savings, Gross/Transition/Net Savings over Horizon, Actionable Blobs, High Confidence Count, Estimated Log Ingest Cost ROI, and Excluded / Unknown Blobs), Tier Distribution table/chart, Authoritative Account `UsedCapacity` dark-data comparison, and Cost Component Breakdown.
2. **Down-Tiering** ([Screenshot](./images/02-down-tiering.png)): Actionable blobs in `Hot` or `Cool` with low read retrieval where colder storage produces positive net savings over `Horizon (Mo)`, complete with read-only `az storage blob set-tier` CLI previews.
3. **Up-Tiering** ([Screenshot](./images/03-up-tiering.png)): Frequently accessed blobs in `Cold` or `Cool` where retrieval per-GiB and cold read transaction bleed exceed warmer capacity charges.
4. **Accounts** ([Account Rollup](./images/04-accounts-summary.png) | [Containers & Lifecycle Rules](./images/04b-containers-and-lifecycle.png)): Click non-link cells on any **Storage Account** row in Section 6 to dynamically filter Section 7 (**Container Analysis & Lifecycle Rule Generator**), and click non-link cells on any **Container** row in Section 7 to inspect its individual blobs immediately below. Clicking any **Storage Account**, **Container**, **Resource Group**, or **Subscription** hyperlink across any tab opens that Azure Portal resource directly in a **new browser tab** (`target="_blank"`), preserving your active Workbook filters and drill-down state.
5. **Blobs** ([Screenshot](./images/05-blobs-recommendations.png)): Full 27+ column FinOps table sorted by `ProjectedNetSavings` descending, with one-click **Export to CSV/Excel** and an explicit completeness/truncation status banner.
6. **Break-Even** ([Access Trends](./images/06-access-trends.png) | [Break-Even Simulator](./images/06b-breakeven-simulator.png)): Hourly/daily Read, Write, and List operation trends, observed read-inactivity buckets (`0–7d` through `>180d`), pairwise break-even GiB thresholds, and an interactive **What-If Break-Even Simulator** with cost curves across retrieval volumes.
7. **Pricing** ([Screenshot](./images/07-pricing-matrix.png)): Displays active capacity, transaction, retrieval, and minimum retention assumptions across `LRS`/`ZRS`/`GRS` and highlights any custom EA/MCA rate overrides.
8. **Data Quality** ([Screenshot](./images/08-data-quality-and-docs.png)): Per-account log coverage %, SAS query-string scrubbing audit counters, unknown size/tier counts, operation billing classification diagnostics, live `StorageBlobLogs | getschema` verification, and embedded calculation methodology documentation.

---

## 2. Parameter Reference

| UI Pill Label (`Parameter Name`) | Bar | Default | Guidance |
|---|---|---|---|
| `Workspace` (`Workspace`) | Top Bar | Deployed workspace | Target Log Analytics Workspace containing `StorageBlobLogs`. |
| `Period` (`ObservationPeriod`) | Top Bar | `Last 24 hours` | Supports `1h`–`180d` or Custom range; narrow to specific Storage Accounts before selecting multi-week windows on high-volume workspaces. |
| `Subscription` / `Storage Account` | Top Bar | `All` | Multi-select cascading filters populated via Azure Resource Graph. |
| `Current Tier` / `Target Tier` | Top Bar | `All` | Filter views to specific source or recommended destination tiers. |
| `Region` / `Redundancy` / `Currency` | Top Bar | `eastus2` / `LRS` / `USD` | Retail pricing baseline (Resource Graph SKU redundancy overrides `Redundancy` automatically). |
| `Min Savings ($/mo)` (`MinimumMonthlySavings`) | Top Bar | `1` | Minimum recurring monthly savings per blob (`0.01` or `0.001` can be used when analyzing small sub-GiB blobs). |
| `Horizon (Mo)` (`ProjectionMonths`) | Top Bar | `12` | Horizon over which recurring savings must outweigh one-time transition & early-deletion fees. |
| `Scan Mode` (`ScanMode`) | Top Bar | `Auto (Fast)` | Bounds scan volume automatically on high-throughput workspaces; switch to `Full Window` for uncapped scans. |
| `Advanced & Rates` (`ShowAdvanced`) | Top Bar | `Hide` | Set to `Show` to reveal advanced FinOps controls and custom EA/MCA rate override inputs. |
| `Container Filter` (`Container`) | Advanced | *(empty)* | Optional comma-separated container / filesystem filter (`empty` = all containers). |
| `Blob Filter` (`BlobFilter`) | Advanced | *(empty)* | Optional case-insensitive substring filter on decoded blob path. |
| `Min Savings (%)` (`MinimumSavingsPercent`) | Advanced | `10` | Minimum percentage reduction relative to current monthly operating cost. |
| `Min Confidence` (`MinimumConfidence`) | Advanced | `Medium` | Minimum evidence quality (`High`, `Medium`, `Low`) required for actionable recommendations. |
| `Max Rows` (`MaximumResults`) | Advanced | `1000` | Maximum detail rows shown in blob grids. |
| `Norm Floor` (`NormalizationFloorDays`) | Advanced | `1` | Minimum denominator days when extrapolating short log spans to monthly (`30.4375` days). |
| `Archive Tier` (`IncludeArchive`) | Advanced | `Disabled` | Enables optional offline Archive tier evaluation on eligible (`LRS`/`GRS`) accounts. |
| `Cap $/GiB (H,C,Cd)` (`CustomCapRates`) | Advanced | *(empty)* | Optional comma-separated custom capacity rates (`Hot,Cool,Cold`, e.g. `0.018,0.013,0.0032`). |
| `Retr $/GiB (C,Cd)` (`CustomRetrRates`) | Advanced | *(empty)* | Optional comma-separated custom retrieval rates (`Cool,Cold`, e.g. `0.0085,0.025`). |
