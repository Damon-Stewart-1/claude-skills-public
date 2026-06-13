# Live System Checks

How `gather-sources.sh` populates the `Live system` column. The spec frontmatter names one or more downstream systems (BigQuery dataset, HubSpot list, Vercel project); this file documents the read patterns for each. All queries are read-only.

## BigQuery: distinguish missing from empty BEFORE INFORMATION_SCHEMA

The most common failure mode in earlier manual runs: `bq query` against `INFORMATION_SCHEMA.PARTITIONS` returns zero rows for both an empty table and a missing table. The matrix cannot tell those apart from the partitions output, and a missing table silently looks like an empty one. Always probe with `bq show` first.

```bash
bq show --format=prettyjson "${PROJECT}:${DATASET}.${TABLE}"
```

Non-zero exit means the table does not exist. The matrix row reads `Live system: table missing` and the status moves to `DRIFT` if the spec expected the table to exist.

Zero exit gives JSON with two fields the matrix cares about:

```bash
row_count=$(bq show --format=prettyjson "${PROJECT}:${DATASET}.${TABLE}" | jq -r '.numRows')
last_modified=$(bq show --format=prettyjson "${PROJECT}:${DATASET}.${TABLE}" | jq -r '.lastModifiedTime')
```

`numRows` is a string in the JSON; cast to int before comparing. `lastModifiedTime` is a Unix epoch in milliseconds; divide by 1000 and feed to `date -r` for a readable timestamp.

## Cheap row count via `__TABLES__`

When the matrix needs row counts for many tables in one shot (the Zenith Headline rollup wanted "every operational table at 0 rows" as a single statement), `__TABLES__` is faster and cheaper than per-table `bq show`:

```bash
bq query --use_legacy_sql=false --format=json "
SELECT table_id, row_count, TIMESTAMP_MILLIS(last_modified_time) AS last_modified
FROM \`${PROJECT}.${DATASET}.__TABLES__\`
WHERE table_id IN ('contacts','phone_activity','email_sends','domains','linkedin_activity')
"
```

`__TABLES__` is a pseudo-table that exists in every dataset; it does not scan any table data, so it does not bill against query bytes. Use it whenever the matrix needs `row_count > 0` evidence across more than two tables.

`SELECT COUNT(*)` is the wrong tool for this; it scans the full table and bills bytes. Only fall back to COUNT when `__TABLES__.row_count` is stale (it can lag streaming inserts by minutes; not relevant for batch-loaded outbound tables).

## Multi-table enumeration

When the spec names a dataset but not specific tables (e.g., `bq-dataset: zenith_outbound`), enumerate first:

```bash
bq ls --format=prettyjson "${PROJECT}:${DATASET}" | jq -r '.[] | .tableReference.tableId'
```

Then loop the row_count check over each. The Zenith run used this to produce "9 base tables + 6 views, all empty" as a one-line Headline summary.

To split base tables from views in the loop, read the `type` field from `bq ls --format=prettyjson`: `TABLE` for base tables, `VIEW` for views.

## Health-check views that should return 0

A spec may name views that are themselves QA checks: their correct steady-state output is zero rows. The Zenith spec named `v_qa_uncompliant_send`, `v_qa_duplicates`, `v_qa_pipeda_overdue`. Run each and confirm zero:

```bash
bq query --use_legacy_sql=false --format=json \
  "SELECT COUNT(*) AS c FROM \`${PROJECT}.${DATASET}.v_qa_uncompliant_send\`" \
  | jq -r '.[0].c'
```

If the view returns non-zero, the matrix row for that view flips to `DRIFT` with `Next action: Investigate <view-name> rows; QA invariant violated`. If zero, the row reads `DONE` with note `0 rows = invariant holds (empty-table baseline)`.

The phrase "empty-table baseline" is the Zenith convention: while the table has no real data yet, the QA view trivially returns 0. Once data lands, re-running the status review may flip this row if the invariant breaks. Worth flagging in the row note so a future run does not interpret the post-load 0 as the same signal.

## IAM checks: query EVERY tier

GCP project IAM and per-dataset IAM live in separate stores. A user can be bound at one tier and not the other. To avoid the false-positive drift documented in `drift-detection.md`, always query both:

```bash
# Project-level IAM
gcloud projects get-iam-policy "${PROJECT}" --format=json \
  | jq '.bindings[] | {role, members}'

# Dataset-level IAM (the `access` block)
bq show --format=prettyjson "${PROJECT}:${DATASET}" \
  | jq '.access[] | select(has("userByEmail") or has("groupByEmail"))'
```

The dataset-level `access` block uses the dataset-API role aliases, not the IAM role names: `WRITER` is the alias for `roles/bigquery.dataEditor`, `READER` is `roles/bigquery.dataViewer`, `OWNER` is `roles/bigquery.dataOwner`. Translate before comparing against spec text.

The matrix should record both tier results in `Live system` (`Project: Cooper jobUser; Dataset: Cooper WRITER (= dataEditor)`) so the next reviewer does not have to re-query to understand why a row is `DONE`.

## HubSpot list membership

If the spec mentions a HubSpot list and a Keychain entry exists for the client:

```bash
key=$(security find-generic-password -s "hubspot-<slug>-api-key" -w 2>/dev/null) || true
if [[ -n "$key" ]]; then
  count=$(curl -s -H "Authorization: Bearer ${key}" \
    "https://api.hubapi.com/crm/v3/lists/${LIST_ID}/memberships" \
    | jq '.total')
else
  count="N/A (no Keychain key)"
fi
```

Mark the row `N/A` rather than `DRIFT` when no key is set. The spec might be naming a list the client owns directly, with no EI API access; that is not drift, it is a scope boundary. Surface the missing key in `Next action` so the user can decide whether to obtain one.

## Vercel project status

The Vercel CLI prints listings to stderr, not stdout, which trips naive shell parsing. Always merge with `2>&1` before piping to awk:

```bash
alias=$(vercel project ls --scope earned-impact-fka-amp-local 2>&1 \
  | awk -v p="${PROJECT_NAME}" '$1 == p {print $2}')
```

If `alias` is empty, the project does not exist under the EI scope. If non-empty, it is the production hostname (e.g., `zenith-outbound.vercel.app`). To confirm the deployment is healthy:

```bash
http=$(curl -s -o /dev/null -w '%{http_code}' "https://${alias}")
# 200 or 401 (password-gated, healthy) = up; 5xx or 000 = down
```

A 401 is a healthy response for password-gated EI projects; treat it as up. A 5xx or a connection failure is `DRIFT`.

## The `--skip-live` escape hatch

`gather-sources.sh` honors `--skip-live`, which short-circuits every check in this file and writes `Live system: skipped (--skip-live)` into every matrix row. Useful when offline, when a credential expired and the user wants the GitHub-only view before fixing it, or when running the skill purely as a spec-parsing dry run.
