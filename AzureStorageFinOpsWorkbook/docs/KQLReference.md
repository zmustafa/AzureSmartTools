# KQL Reference

All 21 standalone KQL modules under [`../queries/`](../queries) execute against the built-in `StorageBlobLogs` table using schema-safe `union isfuzzy=true` and `column_ifexists()` guards.

| File | Purpose | Primary Output Grain |
|---|---|---|
| [`01-SchemaDiscovery.kql`](../queries/01-SchemaDiscovery.kql) | Audits `StorageBlobLogs` columns and types against required/optional FinOps fields | 1 row per expected column |
| [`02-OperationDiscovery.kql`](../queries/02-OperationDiscovery.kql) | Profiles observed `OperationName`, `Category`, `StatusCode`, and byte volumes | 1 row per `(OperationName, Category)` |
| [`03-DataQuality.kql`](../queries/03-DataQuality.kql) | Computes log coverage span, missing size/tier counts, unclassified ops, and scrubbed SAS URI counts | 1 row per Storage Account |
| [`04-StorageAccountDiscovery.kql`](../queries/04-StorageAccountDiscovery.kql) | Discovers active Storage Accounts normalized without `/blobservices/default` | 1 row per Storage Account |
| [`05-ContainerDiscovery.kql`](../queries/05-ContainerDiscovery.kql) | Discovers active Containers excluding service/account-level operations | 1 row per `(Account, Container)` |
| [`06-BlobSizeEstimation.kql`](../queries/06-BlobSizeEstimation.kql) | Infers blob size (`FullPutBlob201`, `FullGetBlob200`, `ADLSFlushPosition`, `BlockUploadSessionSum`) | 1 row per active Blob |
| [`07-AccessTierDetection.kql`](../queries/07-AccessTierDetection.kql) | Resolves blob access tier and `TierConfidence` from explicit headers + optional ARG metadata | 1 row per active Blob |
| [`08-TransactionClassification.kql`](../queries/08-TransactionClassification.kql) | Maps REST/ADLS operations to `Read`, `Write`, `List`, `Other`, `TierChange`, `Free`, `Unclassified` | 1 row per `(Account, OperationName)` |
| [`09-UsageAggregation.kql`](../queries/09-UsageAggregation.kql) | Computes 30+ historical and monthly-normalized usage metrics per blob | 1 row per active Blob |
| [`10-PricingConfiguration.kql`](../queries/10-PricingConfiguration.kql) | Resolves active pricing profile and parameter overrides | 1 row per Tier |
| [`11-CostCalculation.kql`](../queries/11-CostCalculation.kql) | Calculates hypothetical recurring monthly cost under `Hot`, `Cool`, `Cold`, and `Archive` | 1 row per active Blob |
| [`12-TransitionCost.kql`](../queries/12-TransitionCost.kql) | Computes pairwise transition fees (`SetBlobTier`, retrieval, prorated early deletion) | 1 row per `(Blob, CandidateTier)` |
| [`13-TierRecommendation.kql`](../queries/13-TierRecommendation.kql) | Core bidirectional recommendation engine with confidence scoring and human-readable reasons | 1 row per active Blob |
| [`14-ExecutiveSummary.kql`](../queries/14-ExecutiveSummary.kql) | Reconciled executive KPI rollup including container/account `List` & `Other` charges | Single summary row |
| [`15-StorageAccountSummary.kql`](../queries/15-StorageAccountSummary.kql) | Storage account FinOps rollup | 1 row per Storage Account |
| [`16-ContainerSummary.kql`](../queries/16-ContainerSummary.kql) | Container FinOps rollup | 1 row per `(Account, Container)` |
| [`17-BlobRecommendations.kql`](../queries/17-BlobRecommendations.kql) | Row-limited detailed blob grid with `TotalMatchingBlobs` and `IsResultTruncated` flags | Up to `MaximumResults` rows |
| [`18-UpTieringOpportunities.kql`](../queries/18-UpTieringOpportunities.kql) | Filtered `Cold -> Hot`, `Cold -> Cool`, and `Cool -> Hot` candidates | Up to `MaximumResults` rows |
| [`19-DownTieringOpportunities.kql`](../queries/19-DownTieringOpportunities.kql) | Filtered `Hot -> Cool`, `Hot -> Cold`, and `Cool -> Cold` candidates | Up to `MaximumResults` rows |
| [`20-BreakEvenAnalysis.kql`](../queries/20-BreakEvenAnalysis.kql) | Pairwise break-even monthly retrieval GiB calculator | 3 comparison rows |
| [`21-AccessTrends.kql`](../queries/21-AccessTrends.kql) | Daily operation/cost trends and observed inactivity buckets | Daily or bucket rows |
