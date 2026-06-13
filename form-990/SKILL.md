---
name: form-990
description: Query, export, upload, and analyze Form 990 nonprofit data in BigQuery. Use when the user asks about "990", "nonprofit data", "form 990", "query 990", "990 tables", "nonprofit outreach list", or invokes /form-990. Covers all five workflows: querying, listing tables, exporting to CSV, uploading new data, and building the outreach list view.
user_invocable: true
---

# /form-990 - Form 990 Nonprofit Data

Unified skill for all IRS Form 990 nonprofit data operations. Dataset: `form-990-data-2024.nonprofit_2024`. See `references/schema.md` for full table and column reference.

## When to use

- Query or analyze nonprofit organizations from 990 filings
- Export filtered datasets to CSV
- Upload new CSV data to the nonprofit_2024 dataset
- Build or query the outreach_list view (see caveat below)
- View available tables and schemas

## Workflows

### 1. Query nonprofit data

Construct a BigQuery SQL query and run it:

```bash
bq query --use_legacy_sql=false "YOUR_QUERY"
```

Use the `unified` view (recommended for most queries - joins summary, mission, balance, assets). See `references/schema.md` for column reference and example queries.

### 2. List tables and schemas

```bash
# List all tables
bq ls nonprofit_2024

# Show schema for a specific table
bq show --schema --format=prettyjson nonprofit_2024.TABLE_NAME
```

See `references/schema.md` for table descriptions and row counts.

### 3. Export to CSV

Default output location: `~/Claude-Stuff/exports/990/`.

```bash
mkdir -p ~/Claude-Stuff/exports/990/
bq query --use_legacy_sql=false --format=csv "YOUR_QUERY" > ~/Claude-Stuff/exports/990/output.csv
```

Confirm the file was created and report row count.

### 4. Upload new CSV

```bash
bq load --autodetect --source_format=CSV nonprofit_2024.TABLE_NAME "/path/to/file.csv"

# Verify
bq query --use_legacy_sql=false "SELECT COUNT(*) FROM nonprofit_2024.TABLE_NAME"
```

Use `--replace` flag to overwrite an existing table.

### 5. Outreach list view

The `outreach_list` view (`nonprofit_2024.outreach_list`) contains filtered nonprofits with idle cash for a 3.10% APY campaign. See `references/schema.md` for the full DDL and campaign-projections query.

**Caveat:** The active EI Nonprofit Outbound pipeline uses `v_contacts` (2,273 rows, `form-990-data-2024.ei_outreach.v_contacts`). The `outreach_list` view may be a superseded generation. Verify before reusing for live sends.

## Example queries

```sql
-- Top nonprofits by revenue
SELECT ORG_EIN, ORG_NAME, F9_01_REV_TOT_CY as revenue
FROM `form-990-data-2024.nonprofit_2024.unified`
ORDER BY F9_01_REV_TOT_CY DESC
LIMIT 10

-- Search by name
SELECT ORG_EIN, ORG_NAME, F9_01_REV_TOT_CY
FROM `form-990-data-2024.nonprofit_2024.unified`
WHERE LOWER(ORG_NAME) LIKE '%hospital%'

-- Orgs in a state
SELECT ORG_EIN, ORG_NAME, F9_01_REV_TOT_CY
FROM `form-990-data-2024.nonprofit_2024.summary`
WHERE F9_00_ORG_ADDR_STATE = 'CA'
ORDER BY F9_01_REV_TOT_CY DESC
LIMIT 20
```

$ARGUMENTS
