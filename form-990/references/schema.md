# Form 990 Schema Reference

## Dataset

Project: `form-990-data-2024`  
Dataset: `nonprofit_2024`

## Tables

| Table | Type | Rows | Description |
|-------|------|------|-------------|
| `nonprofit_2024.summary` | TABLE | 158,843 | Core org info, financials, governance (Part I) |
| `nonprofit_2024.mission` | TABLE | 159,474 | Mission statements, program info (Part III) |
| `nonprofit_2024.balance` | TABLE | 159,496 | Detailed balance sheet (Part X) |
| `nonprofit_2024.assets` | TABLE | 109,627 | Reconciliation, investment gains (Part XI) |
| `nonprofit_2024.header` | TABLE | ~159K | Organization addresses and contact info |
| `nonprofit_2024.compensation` | TABLE | ~250K | Executive names and titles (Part VII) |
| `nonprofit_2024.unified` | VIEW | ~159K | Joined view of all above (recommended) |
| `nonprofit_2024.outreach_list` | VIEW | filtered | Cash-holding nonprofits for APY outreach |

## Key Columns

| Column | Table | Description |
|--------|-------|-------------|
| `ORG_EIN` | all | 9-digit Employer ID Number (primary key) |
| `ORG_NAME` | summary | Organization name (ORG_NAME_L1) |
| `F9_01_REV_TOT_CY` | summary | Total revenue (current year) |
| `F9_01_EXP_TOT_CY` | summary | Total expenses (current year) |
| `F9_01_NAFB_ASSET_TOT_EOY` | summary | Total assets (end of year) |
| `F9_01_NAFB_TOT_EOY` | summary | Net assets (end of year) |
| `F9_01_ACT_GVRN_EMPL_TOT` | summary | Total employees |
| `F9_03_ORG_MISSION_PURPOSE` | mission | Mission statement |
| `F9_10_ASSET_CASH_EOY` | balance | Cash (non-interest-bearing), end of year |
| `F9_10_ASSET_SAVING_EOY` | balance | Cash (interest-bearing/savings), end of year |
| `F9_07_COMP_DTK_NAME_PERS` | compensation | Executive director / CEO name |
| `F9_07_COMP_DTK_TITLE` | compensation | Executive title |
| `F9_00_ORG_ADDR_CITY` | header | City |
| `F9_00_ORG_ADDR_STATE` | header | State |
| `F9_00_ORG_ADDR_ZIP` | header | ZIP code |
| `F9_00_ORG_WEBSITE` | header | Website URL |

## Column Prefix Map

| Prefix | Part | Content |
|--------|------|---------|
| `F9_01_*` | Part I Summary | Revenue, expenses, assets, employees |
| `F9_03_*` | Part III Mission | Mission statement, program services |
| `F9_07_*` | Part VII Compensation | Executive names, titles, compensation |
| `F9_10_*` | Part X Balance Sheet | Cash, investments, liabilities |
| `F9_11_*` | Part XI Reconciliation | Gains/losses, investment returns |

## BQ Command Patterns

```bash
# Run a query
bq query --use_legacy_sql=false "SELECT ORG_EIN, ORG_NAME FROM nonprofit_2024.unified LIMIT 10"

# Export to CSV
bq query --use_legacy_sql=false --format=csv "SELECT * FROM nonprofit_2024.unified WHERE F9_01_REV_TOT_CY > 1000000" > ~/Claude-Stuff/exports/990/large_orgs.csv

# Load CSV
bq load --autodetect --source_format=CSV nonprofit_2024.new_table ~/path/to/file.csv

# List tables
bq ls nonprofit_2024

# Show schema
bq show --schema --format=prettyjson nonprofit_2024.summary
```

## Outreach List DDL

```sql
CREATE OR REPLACE VIEW nonprofit_2024.outreach_list AS
SELECT DISTINCT
  s.ORG_EIN as EIN,
  s.ORG_NAME_L1 as Organization_Name,
  s.ORG_NAME_L2 as Organization_Name_Line_2,
  h.F9_00_ORG_ADDR_L1 as Street_Address,
  h.F9_00_ORG_ADDR_CITY as City,
  h.F9_00_ORG_ADDR_STATE as State,
  h.F9_00_ORG_ADDR_ZIP as ZIP_Code,
  c.F9_07_COMP_DTK_NAME_PERS as Executive_Name,
  c.F9_07_COMP_DTK_TITLE as Executive_Title,
  m.F9_03_ORG_MISSION_PURPOSE as Mission_Purpose,
  s.F9_01_REV_TOT_CY as Annual_Revenue,
  s.F9_01_EXP_TOT_CY as Annual_Expenses,
  s.F9_01_NAFB_ASSET_TOT_EOY as Total_Assets,
  s.F9_01_NAFB_TOT_EOY as Net_Assets,
  b.F9_10_ASSET_CASH_EOY as Cash_Non_Interest_Bearing,
  b.F9_10_ASSET_SAVING_EOY as Cash_Interest_Bearing,
  ROUND(SAFE_DIVIDE(b.F9_10_ASSET_CASH_EOY, s.F9_01_EXP_TOT_CY) * 12, 1) as Cash_Runway_Months,
  (b.F9_10_ASSET_CASH_EOY + IFNULL(b.F9_10_ASSET_SAVING_EOY, 0)) as Total_Liquid_Cash,
  ROUND(b.F9_10_ASSET_CASH_EOY * 0.10, 0) as Deposit_Capture_10pct,
  ROUND(b.F9_10_ASSET_CASH_EOY * 0.20, 0) as Deposit_Capture_20pct,
  ROUND(b.F9_10_ASSET_CASH_EOY * 0.10 * 0.031, 0) as Their_Annual_APY_10pct,
  ROUND(b.F9_10_ASSET_CASH_EOY * 0.20 * 0.031, 0) as Their_Annual_APY_20pct,
  CASE
    WHEN LOWER(h.F9_00_ORG_WEBSITE) IN ('n/a', '', '""') THEN NULL
    ELSE REGEXP_REPLACE(
      REGEXP_REPLACE(LOWER(h.F9_00_ORG_WEBSITE), r'^https?://(www\.)?', ''),
      r'/.*$', ''
    )
  END as Website_Domain
FROM nonprofit_2024.summary s
LEFT JOIN nonprofit_2024.header h ON s.ORG_EIN = h.ORG_EIN
LEFT JOIN nonprofit_2024.mission m ON s.ORG_EIN = m.ORG_EIN
LEFT JOIN nonprofit_2024.balance b ON s.ORG_EIN = b.ORG_EIN
LEFT JOIN (
  SELECT ORG_EIN, F9_07_COMP_DTK_NAME_PERS, F9_07_COMP_DTK_TITLE
  FROM nonprofit_2024.compensation
  WHERE LOWER(F9_07_COMP_DTK_TITLE) LIKE '%executive director%'
     OR LOWER(F9_07_COMP_DTK_TITLE) LIKE '%ceo%'
     OR LOWER(F9_07_COMP_DTK_TITLE) LIKE '%chief executive%'
     OR LOWER(F9_07_COMP_DTK_TITLE) LIKE '%president%'
  QUALIFY ROW_NUMBER() OVER (PARTITION BY ORG_EIN ORDER BY F9_07_COMP_DTK_TITLE) = 1
) c ON s.ORG_EIN = c.ORG_EIN
WHERE s.F9_01_REV_TOT_CY >= 1000000
  AND s.F9_01_REV_TOT_CY <= 10000000
  AND b.F9_10_ASSET_CASH_EOY > 0
  AND c.F9_07_COMP_DTK_NAME_PERS IS NOT NULL
  AND c.F9_07_COMP_DTK_TITLE IS NOT NULL
  AND LOWER(s.ORG_NAME_L1) NOT LIKE '%credit union%'
ORDER BY b.F9_10_ASSET_SAVING_EOY DESC
```

## Outreach Campaign Assumptions

| Assumption | Value |
|------------|-------|
| Revenue range | $1M - $10M |
| List to customer conversion | 0.03% |
| Deposit capture (conservative) | 10% |
| Deposit capture (moderate) | 20% |
| APY offered | 3.10% |
| Exclusions | Credit unions |

## Campaign Projections Query

```sql
SELECT
  COUNT(*) as Total_Prospects,
  ROUND(COUNT(*) * 0.0003, 0) as Expected_Customers,
  ROUND(SUM(Cash_Non_Interest_Bearing), 0) as Total_Addressable_Cash,
  ROUND(SUM(Deposit_Capture_10pct) * 0.0003, 0) as Expected_Deposits_10pct,
  ROUND(SUM(Deposit_Capture_20pct) * 0.0003, 0) as Expected_Deposits_20pct,
  ROUND(SUM(Their_Annual_APY_10pct) * 0.0003, 0) as Expected_APY_Paid_10pct,
  ROUND(SUM(Their_Annual_APY_20pct) * 0.0003, 0) as Expected_APY_Paid_20pct
FROM nonprofit_2024.outreach_list
```

## Active Outbound Pipeline Caveat

The `outreach_list` view may be a superseded generation of the outbound data.  
The **active EI Nonprofit Outbound pipeline** uses `v_contacts` (2,273 rows):

```sql
SELECT * FROM `form-990-data-2024.ei_outreach.v_contacts`
```

Verify `v_contacts` vs `outreach_list` recency before reusing `outreach_list` for live sends.
