# Pricing Configuration Guide

## 1. Built-In Retail Baseline Profiles

No external pricing APIs are queried at Workbook runtime. Built-in profiles in [`../configuration/pricing-example.json`](../configuration/pricing-example.json), [`../queries/10-PricingConfiguration.kql`](../queries/10-PricingConfiguration.kql), and the Workbook's `PricingByRed` KQL table reflect verified Microsoft Azure public Pay-As-You-Go retail rates (First 50 TB/month bracket, East US / East US 2, USD, binary GiB = $1024^3$ bytes):

| Redundancy | Tier | Capacity ($/GiB-mo) | Write ($/10k) | Read ($/10k) | List ($/10k) | Other ($/10k) | Retrieval ($/GiB) | Min Retention |
|---|---|---:|---:|---:|---:|---:|---:|---:|
| **LRS** | Hot | 0.0208 | 0.0550 | 0.0044 | 0.0550 | 0.0044 | 0.00 | 0d |
| **LRS** | Cool | 0.0152 | 0.1000 | 0.0100 | 0.0550 | 0.0044 | 0.01 | 30d |
| **LRS** | Cold | 0.0036 | 0.1800 | 0.1000 | 0.0550 | 0.0044 | 0.03 | 90d |
| **LRS** | Archive *(opt)* | 0.00099 | 0.1100 | 5.5000 | 0.0550 | 0.0044 | 0.02 | 180d |
| **ZRS** | Hot | 0.0260 | 0.0688 | 0.0055 | 0.0688 | 0.0055 | 0.00 | 0d |
| **ZRS** | Cool | 0.0190 | 0.1250 | 0.0125 | 0.0688 | 0.0055 | 0.01 | 30d |
| **ZRS** | Cold | 0.0045 | 0.2250 | 0.1250 | 0.0688 | 0.0055 | 0.03 | 90d |
| **ZRS** | Archive | *Unsupported* | — | — | — | — | — | — |
| **GRS** | Hot | 0.0458 | 0.1100 | 0.0044 | 0.1100 | 0.0044 | 0.00 | 0d |
| **GRS** | Cool | 0.0254 | 0.2000 | 0.0100 | 0.1100 | 0.0044 | 0.01 | 30d |
| **GRS** | Cold | 0.0081 | 0.3600 | 0.1000 | 0.1100 | 0.0044 | 0.03 | 90d |
| **GRS** | Archive *(opt)* | 0.00299 | 0.2100 | 5.5000 | 0.1100 | 0.0044 | 0.02 | 180d |

---

## 2. Overriding Rates Without Editing KQL

In the Workbook top bar, set **`Advanced & Rates` = `Show`** to enter negotiated Enterprise Agreement (EA) / MCA discounts or alternate regional rates that apply immediately across all tabs:

- **`Cap $/GiB (H,C,Cd)` (`CustomCapRates`)**: Comma-separated monthly capacity rates (`$/GiB-month`) for `Hot,Cool,Cold` (for example, `0.018,0.013,0.0032`). Leave individual positions blank (for example, `,0.013,`) to keep retail defaults for omitted tiers.
- **`Retr $/GiB (C,Cd)` (`CustomRetrRates`)**: Comma-separated data retrieval rates (`$/GiB`) for `Cool,Cold` (for example, `0.0085,0.025`).

When running standalone [`../queries/10-PricingConfiguration.kql`](../queries/10-PricingConfiguration.kql) directly in Log Analytics, you can also set the scalar `OverrideHotCap`, `OverrideCoolCap`, `OverrideColdCap`, `OverrideCoolRetrieval`, and `OverrideColdRetrieval` variables at the top of the query. To permanently add a new regional rate row or custom transaction rate table, edit the `PricingByRed` `datatable` definition.
