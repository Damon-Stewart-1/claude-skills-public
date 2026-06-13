---
name: spec-implementation-setup
description: "Use this skill to stand up the BigQuery dataset, orchestrator workflow, FullEnrich enrichment subaccount, and CRM properties that a v1 spec deploy already described. Triggers on 'set up the [client] stack', 'implement the [client] spec', 'stand up infrastructure for [client]', 'build out [client] BQ + CRM + enrichment', 'run spec-implementation-setup for [client]', or any request to operationalize a locked spec after spec-to-github-vercel has emitted its JSON trace. Reads the trace at ~/Claude-Stuff/spec-implementations/<client>-<date>.json, detects what already exists per slot, presents an override-able summary, gates all Keychain writes main-instance with explicit confirmation, then dispatches up to four setup scripts in parallel."
---

# /spec-implementation-setup

Consumes a v1 trace from `spec-to-github-vercel` and operationalizes the four-slot stack the spec describes (BigQuery, orchestrator, enrichment, CRM). Detects what's already provisioned, presents an override surface, dispatches up to four setup scripts in parallel.

## What this skill does

Reads `~/Claude-Stuff/spec-implementations/<client_slug>-<date>.json`, probes each of four slots for existence, presents a one-screen summary with v1-emit divergence flags surfaced, lets the user override defaults, gates all Keychain writes main-instance, then dispatches the four setup scripts. Polls for completion sentinels, aggregates per-slot pass/fail.

## What this skill does NOT do

Does not scrape contacts. Does not enrich real prospects. Does not set up cron jobs. Does not invite client users. Does not run end-to-end synthetic-contact tests. Does not write to Keychain inside dispatched scripts; all Keychain confirmations are main-instance.

## Inputs

- Client slug. Required. Resolves to the latest trace at `~/Claude-Stuff/spec-implementations/<slug>-*.json`. If multiple traces exist for the slug, use the most recent by filename date.
- Optional flags: `--trace <explicit path>` to override slug-resolution, `DRY_RUN=1` env var for read-only mode.

## Pre-flight checks

Run once at the top of every invocation:

```bash
command -v jq bq gh vercel security || { echo "missing dependency"; exit 1; }
```

Confirm the trace JSON parses (`jq . <trace>`), confirm `gcloud config get-value account` returns an email with bq access for the project named in the trace.

## Phase order

1. detect-stack.sh against the trace. Output is the slot map JSON.
2. Present-and-confirm (this turn, main-instance). Show the four slots, surface v1 divergence notes, accept overrides, gate Keychain writes.
3. Dispatch the four setup scripts in parallel, with BQ-override serialization if applicable. Poll for `===SLOT_DONE===<code>` sentinels.
4. Aggregate per-slot pass/fail. Print a final report.

## Hybrid UX layer

After detect-stack.sh runs, print this one-screen summary using the slot map JSON:

```
Stack detection for <client_slug> (from v1 trace <date>):

  [SKIP]  bigquery: <bq.detail>
  [SETUP] orchestrator: <orch.detail>
  [SETUP] enrichment.fullenrich: <enrich.detail>
  [SETUP] crm.<crm.tool>: <crm.detail>

  v1 trace notes (lossy emit; review):
    <each note from any slot.notes[], one per line>

Override defaults? (slot names / "all" / "drop <vendor>" / "set <slot.field> <value>" / ENTER):
```

**Override grammar:**

- `<slot>`: flip skip<->setup for that slot. If the action is destructive (BQ override means drop dataset), follow with a slug-typed confirmation: print `Type '<client_slug>' to confirm dataset deletion:` and require an exact slug match. Anything else aborts the override.
- `drop <vendor>`: remove `<vendor>` from `enrichment.supplementary[]`. Corrects v1 over-matches like Apify.
- `set <slot>.<field> <value>`: override a lossy v1 field. Example: `set enrichment.manual_last_resort gemini-website-crawl`.
- `all`: flip every slot to setup, applying per-slot destructive confirmations one at a time.
- ENTER: accept defaults.

After overrides settle, for each slot that needs a Keychain entry to write (FullEnrich key, HubSpot token, Pipedrive token + base URL, n8n token + base URL), print this gate **once per missing key** and wait for the user:

```
About to write Keychain entry '<client_slug>-<vendor>-<kind>' (irreversible).
Type 'yes' to proceed, or anything else to skip this slot:
```

If the user types anything other than `yes`, the slot is forced to SKIP for this run. If the user types `yes`, prompt for the secret value (read silently via `read -s`), then write via:

```bash
security add-generic-password -T /usr/bin/security -A \
  -s "<client_slug>-<vendor>-<kind>" -a "$(whoami)" -w "${SECRET}"
```

The `-T /usr/bin/security -A` flags bypass the GUI ACL dialog that otherwise hangs the prompt under any non-Terminal launcher. After all gates settle, dispatched scripts receive the `--keychain-confirmed` flag indicating the gate cleared. Setup scripts never prompt; if they hit a missing Keychain entry without `--keychain-confirmed`, they exit non-zero with "user did not confirm Keychain write in Phase 3."

## Keychain naming convention

`${client_slug}-${vendor}-${kind}` per-client. Examples: `trychad-fullenrich-key`, `trychad-pipedrive-token`, `trychad-pipedrive-base-url`, `acme-hubspot-token`. Optional `earned-impact-${vendor}-key` for shared exploratory queries that do not bill to a specific client.

## Per-slot detail

**BigQuery.** `setup-bigquery.sh` invokes `bigquery-outbound-setup` as a sub-skill via dispatched `claude -p` per the pattern locked in `references/sub-skill-invocation.md`. If the user picked override on a populated dataset, the script first runs `bq rm -r -f -d $PROJECT:$DATASET` and then dispatches the sub-skill against a fresh dataset.

**Orchestrator.** `setup-orchestrator.sh` ships n8n only. Two-call flow: `POST /api/v1/workflows` then `POST /api/v1/workflows/:id/activate`. Other tools (clay, customer.io, zapier) print "manual setup needed" and exit 0.

**Enrichment.** `setup-fullenrich.sh` handles FullEnrich primary via the Bearer-token contract in `references/fullenrich-api.md`. Supplementary vendors (Apollo, Lusha, anything else) print "manual setup needed" and exit 0 until v2.x upgrades.

**CRM.** `setup-crm.sh` handles HubSpot and Pipedrive. HubSpot probes `crm.objects.owners.read` via `GET /crm/v3/owners` and verifies `crm.schemas.contacts.write` on first property write. Pipedrive requires both `${slug}-pipedrive-token` and `${slug}-pipedrive-base-url` (per-company subdomain, user provides in Phase 3). Property shapes documented in `references/crm-property-shapes.md`.

## Dispatch and polling

All four scripts dispatch via `claude -p --permission-mode bypassPermissions --max-budget-usd 2.00`. Output to `~/Claude-Stuff/jobs/spec-impl-${slug}-${slot}.log`. Main instance polls every 10s, greps each log for `===SLOT_DONE===<code>`, times out at 15 minutes total. If BQ slot is OVERRIDE (drop + rebuild), serialize: BQ runs first, others wait for the BQ sentinel before launching.

## Dry-run mode

`DRY_RUN=1` propagates from main-instance env through every dispatched script and into the sub-skill call for BigQuery. Each script prints what it would do, emits `===SLOT_DONE===0`, and exits without side effects. No Keychain writes, no API calls, no `bq` mutations.

## Failure modes

- Trace file missing or unparseable: abort at pre-flight.
- Sub-skill not loaded in the dispatched session: setup-bigquery.sh detects via missing sentinel and falls back to pattern (c) main-instance invocation (documented in `references/sub-skill-invocation.md`).
- Keychain GUI dialog hangs: every `security add-generic-password` uses `-T /usr/bin/security -A` to suppress.
- bq syntax errors: setup-bigquery.sh uses the verified `bq rm -r -f -d $P:$D` form per Realist #4 of the adversarial review.
- n8n `/import` endpoint does not exist: setup-orchestrator.sh uses the verified two-call create + activate flow.
- FullEnrich waterfall POST not idempotent: setup-fullenrich.sh checks current config (via verify endpoint) before posting; skips POST if key valid AND existing config matches. Re-run requires `--force` (deferred to v2.x).
- Dispatch budget exhausted before sentinel: main instance reports "slot failed at $X budget; raise cap and re-run that slot."
- Polling timeout (15 min): main instance reports which slots stalled, leaves logs in place for inspection.

## Verification expectations

Per-slot health checks only:
- bq: `bq ls --project_id=$P $D` returns >= 13 tables + 4 views (per `bigquery-outbound-setup` convention).
- n8n: workflow listed via `GET /api/v1/workflows` with `active: true`.
- FullEnrich: verify endpoint returns 200 with the written key.
- CRM: properties listed via `GET /crm/v3/properties/<object>` (HubSpot) or `GET /api/v2/<object>Fields` (Pipedrive).

End-to-end synthetic-contact tests across the stack are deferred to v2.x.
