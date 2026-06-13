---
name: data-architectural-review
description: "Review BigQuery schema design, table relationships, query patterns, and pipeline architecture for a dataset or project. Use when auditing data models, checking for N+1 queries, mapping table dependencies, or planning schema improvements. Complements /data:explore-data (single-table profiling) with cross-table and query-pattern analysis."
argument-hint: "[dataset or project name]"
---

# /data-architectural-review - Data Architecture Audit

Interview-style review of BigQuery data architecture. Use this when you need to understand how tables relate across a dataset, identify query performance issues, or audit schema design decisions.

**When to use this vs. /data:explore-data:**
- `explore-data`: Profile a single table (columns, nulls, distributions, quality)
- `data-architectural-review`: Audit an entire dataset or project (relationships, query patterns, pipeline design)

## Workflow

### Step 1: Identify Scope

Ask the user which dataset or project to review. Common EI datasets:

| Dataset | Project | Contents |
|---------|---------|----------|
| `icsw_intel` | earned-impact-intel | Google Ads, enrollment pipeline |
| `synchrony_intel` | earned-impact-intel | GTM events, GA4 data |
| `zenith_outbound` | zenith-group-outbound-bq | Outbound prospect data (migrated 2026-05-17) |
| `nonprofit_2024` | form-990-data-2024 | IRS 990 filings |
| `ei_outreach` | form-990-data-2024 | Activity log, contacts view |

If the user specifies a different dataset or project, proceed with that.

### Step 2: Catalog Tables

List all tables in the dataset:

```sql
SELECT table_name, table_type, creation_time, row_count, size_bytes
FROM `{project}.{dataset}.INFORMATION_SCHEMA.TABLE_STORAGE`
ORDER BY row_count DESC;
```

For each table, note:
- **Grain**: One row per what?
- **Row count**: Approximate size
- **Last modified**: Is it actively updated?
- **Table type**: TABLE, VIEW, EXTERNAL, MATERIALIZED VIEW

### Step 3: Schema Review

For each table, run:

```sql
SELECT column_name, data_type, is_nullable, is_partitioning_column, clustering_ordinal_position
FROM `{project}.{dataset}.INFORMATION_SCHEMA.COLUMNS`
WHERE table_name = '{table}'
ORDER BY ordinal_position;
```

Flag issues:
- **Missing descriptions**: Columns without DESCRIPTION in schema
- **Inconsistent naming**: snake_case vs. camelCase, abbreviations (usr vs. user)
- **Type mismatches**: STRING IDs that should be INT64, FLOAT64 for currency (should be NUMERIC)
- **Missing partitioning**: Large tables (>1GB) without partition columns
- **Missing clustering**: Tables frequently filtered/joined on specific columns without clustering

### Step 4: Relationship Mapping

Identify foreign keys by:
1. Column name patterns (`*_id`, `*_key`, `fk_*`)
2. Shared column names across tables
3. User-provided documentation

Build a relationship map:

```
┌─────────────┐      ┌─────────────┐
│   users     │──1:N─│   events    │
│  (user_id)  │      │ (user_id)   │
└─────────────┘      └─────────────┘
       │                    │
       │                    │
       │              ┌─────────────┐
       └─────────1:N──│  sessions   │
                      │ (user_id)   │
                      └─────────────┘
```

Flag issues:
- **Orphaned tables**: No apparent joins to other tables
- **Missing referential integrity**: FK values that don't exist in parent table
- **Circular dependencies**: A -> B -> C -> A
- **Over-denormalization**: Same data repeated in multiple tables

### Step 5: Query Pattern Review

If the user has access to query logs, analyze recent queries:

```sql
SELECT 
  query,
  total_bytes_processed,
  total_slot_ms,
  creation_time
FROM `region-us`.INFORMATION_SCHEMA.JOBS
WHERE job_type = 'QUERY'
  AND statement_type = 'SELECT'
  AND creation_time > TIMESTAMP_SUB(CURRENT_TIMESTAMP(), INTERVAL 7 DAY)
  AND referenced_tables.dataset_id = '{dataset}'
ORDER BY total_bytes_processed DESC
LIMIT 20;
```

Flag issues:
- **Full table scans**: Queries not using partition pruning
- **N+1 patterns**: Many small queries that should be one JOIN
- **Expensive JOINs**: Large table JOINs without appropriate keys
- **DISTINCT abuse**: Using DISTINCT to hide duplicates instead of fixing source
- **SELECT ***: Scanning all columns when only a few are needed

### Step 6: Pipeline Review

Ask the user about data loading:
- **Source**: Where does data come from? (Fivetran, manual upload, API sync, dbt)
- **Refresh cadence**: Real-time, hourly, daily, weekly?
- **Transformation layers**: Raw -> Staging -> Mart? Or flat tables?
- **Dependencies**: Which tables feed into which?

If dbt or similar is in use, request the lineage graph or manifest.json.

Flag issues:
- **No staging layer**: Raw data used directly in reports
- **Circular ETL**: Table A depends on Table B depends on Table A
- **Stale pipelines**: Tables not updated in expected timeframe
- **Missing incremental logic**: Full table rebuilds where incremental would work

### Step 7: Findings Report

Produce a summary report:

```markdown
## Data Architecture Review: {dataset}

### Overview
- Tables: X (Y views, Z materialized views)
- Total rows: ~X million
- Date range: YYYY-MM-DD to YYYY-MM-DD
- Primary key coverage: X/Y tables have clear PKs

### Architecture Diagram
[ASCII or Mermaid diagram of table relationships]

### Schema Issues
| Table | Issue | Severity | Recommendation |
|-------|-------|----------|----------------|
| ... | ... | High/Medium/Low | ... |

### Query Pattern Issues
| Pattern | Frequency | Impact | Fix |
|---------|-----------|--------|-----|
| ... | ... | ... | ... |

### Pipeline Issues
| Issue | Impact | Effort to Fix |
|-------|--------|---------------|
| ... | ... | ... |

### Top 5 Recommendations (Priority Ranked)
1. [Most impactful fix]
2. [Second most impactful]
3. ...
4. ...
5. ...

### Next Steps
- [ ] Specific action items
```

## BigQuery-Specific Checks

### Partitioning Best Practices
- Tables >1GB should be partitioned
- Partition on a date/timestamp column if queries filter by time
- Consider integer range partitioning for non-time-based filters

### Clustering Best Practices
- Cluster on columns frequently used in WHERE or JOIN
- Up to 4 clustering columns per table
- Order matters: most-filtered column first

### Cost Optimization
- Check for tables with high `total_bytes_billed` relative to value
- Identify queries that could use `LIMIT` or partition filters
- Look for materialized view opportunities (repeated expensive queries)

## Tips

- This skill works best when the user can provide access to INFORMATION_SCHEMA views
- For datasets you don't have direct access to, ask the user to run the queries and paste results
- Focus findings on actionable improvements, not theoretical perfection
- Pair with `/data:explore-data` for deep dives into specific problematic tables
