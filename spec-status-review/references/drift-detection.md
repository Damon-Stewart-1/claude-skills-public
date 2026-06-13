# Drift Detection

The status rubric and the multi-tier query rule that prevents false-positive drift. A wrong call here lands in the user's `Blocked / Drift` section and wastes a re-investigation.

## The rule, stated first

When a deliverable's true state can live in more than one store (project IAM and dataset IAM, file in repo and file in deployed build, schema and row count, frontmatter and live system), query EVERY tier before flagging drift. Source of truth lives in the conjunction of all tiers. A one-tier check produces false positives because the missing tier might hold the binding the matrix is looking for.

If the matrix step cannot afford a multi-tier check (rate limit, missing credential, `--skip-live`), it must NOT flag drift on a one-tier result. Record `Live system: partial (project tier only)` and set status `INDETERMINATE`. Drift is reserved for confirmed disagreement across all known tiers.

## Worked example: Cooper's BQ access, Zenith 2026-05-17

The Zenith status review on 2026-05-17 originally flagged Cooper's dataset-level `dataEditor` binding as missing.

1. The matrix step ran `gcloud projects get-iam-policy zenith-group-outbound-bq --format=json`. Cooper appeared under `roles/bigquery.jobUser` only. Status was set to `DRIFT` with `Next action: Re-grant Cooper roles/bigquery.dataEditor on zenith_outbound`.

2. A second-pass check ran `bq show --format=prettyjson zenith-group-outbound-bq:zenith_outbound` and read the `access` block. Cooper appeared bound as `WRITER`, the dataset-API alias for `roles/bigquery.dataEditor`.

3. Both bindings existed. Roster Step 3a (project-level `jobUser`) and Step 3b (dataset-level `dataEditor`) had both been applied. The apparent drift was an artifact of the one-tier query.

The fix was NOT to regrant anything in GCP. It was to update the spec v1.3 changelog text from `Cooper roles/bigquery.dataViewer grant pending email confirmation` to `Cooper jobUser (project) plus dataEditor (dataset zenith_outbound), applied 2026-05-17`. Spec text was the stale tier; live bindings were correct. Cost: 15 minutes of investigation, plus the risk that a regrant could have introduced duplicate bindings.

## DONE vs IN PROGRESS vs BLOCKED vs DRIFT vs NOT STARTED

The matrix step assigns one of five statuses to every row:

- **DONE.** Spec, GitHub, and Live system all match. Special case: `locked-deferred` and `locked-skipped` phases are marked DONE with a note flagging the lock state.

- **IN PROGRESS.** A work artifact exists locally (repo at HEAD, scratch directory, `/tmp`, draft PR, open issue with a checklist) but the live system does not reflect it. Example: branch open with the loader script, `contacts` table still at 0 rows.

- **BLOCKED.** Spec mandates a deliverable, no artifact exists anywhere, AND a named dependency or open question gates it. The dependency must be explicit: an `Open Questions` entry, a `depends_on` field, or a `blocker:` line. Vague stuckness is NOT STARTED, not BLOCKED.

- **NOT STARTED.** Spec mandates a deliverable, no artifact exists, no named gate. Most early-phase rows in a freshly-locked spec are NOT STARTED.

- **DRIFT.** Sources actively disagree across the tiers checked. Only assigned after a multi-tier check; one-tier disagreement is INDETERMINATE.

Decision order: DONE first (cheapest; all three agree). Else DRIFT (multi-tier read). Else IN PROGRESS (local artifact). Else BLOCKED (named gate). Default NOT STARTED.

## Two more multi-tier examples worth documenting

**File-in-repo vs file-deployed-to-Vercel.** A spec may mandate that `docs/spec.md` is the partner-share view. Committing the markdown to GitHub does not mean it is in the deployed Vercel build; the build might be pinned to an older SHA, the Vercel project might be paused, or the markdown might be present but never wired into the page that renders it. To call DONE on this row, the matrix must check both:

```bash
gh api "/repos/<repo>/contents/docs/spec.md" --silent          # file in repo
curl -s -o /dev/null -w '%{http_code}' "https://<vercel-url>/" # build serves
```

If the GitHub check passes but the Vercel check returns a 404 or a stale SHA, the row is DRIFT with `Next action: Trigger Vercel redeploy from latest main, or wire the markdown into pages/index.js`.

**Schema vs row count.** A BigQuery table can have the exact columns the spec mandates and zero rows. Schema deployed; data not loaded. The most common false-DONE in early-phase outbound work. The matrix must look at `__TABLES__.row_count` separately from the column definitions:

```bash
# Schema check (DONE-ish)
bq show --format=prettyjson "${P}:${D}.contacts" | jq -r '.schema.fields[].name'

# Row count check (the second tier)
bq query --use_legacy_sql=false --format=json \
  "SELECT row_count FROM \`${P}.${D}.__TABLES__\` WHERE table_id = 'contacts'" \
  | jq -r '.[0].row_count'
```

If row_count is 0 and the spec mandates data (`Phase 1b: contacts seeded, >=50 rows`), the row is NOT STARTED, not DONE. The Zenith Phase 1b row caught this exact case: schema correct, contacts at 0 rows, status correctly NOT STARTED.

## The next-action rule

Every DRIFT row, and every NOT STARTED or BLOCKED row on the critical path, gets a concrete verb-noun next action. The `Next action` column is the only column the user reads after the Headline. Empty cells, vague cells (`Investigate`, `Look into`), or deferred cells (`Re-check next week`) all fail the rule.

Acceptable patterns:

- `Update v1.3 spec changelog to reflect dataset-level dataEditor binding`
- `Re-run loader against contacts table to populate seed rows`
- `Open PR to remove stale Phase 1a reference from README`
- `Re-dispatch FullEnrich Zenith subaccount setup with NO PLAN MODE header`
- `Stand up Porkbun account, buy 20 domains, add cditzel as admin`

The verb must be unambiguous (`Update`, `Re-run`, `Open`, `Re-dispatch`, `Stand up`, `Grant`, `Delete`, `Migrate`). The noun must be specific (a file path, a table name, an issue number, a person). If no verb-noun action can be constructed, log the row as `INDETERMINATE` with a one-line note; the user resolves the ambiguity in the next session.
