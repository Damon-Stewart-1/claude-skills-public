---
name: spec-status-review
description: This skill should be used when the user wants a status review of a locked client spec. Triggers on "status review for [client]", "where are we on the [client] spec", "spec status review", "what's done on [client]", "review status of [client] spec", "/spec-status-review [client]". Compares the locked spec markdown to the live state of the client's GitHub repo and any downstream systems the spec names (BigQuery, HubSpot, Vercel). Produces a dated status markdown plus an EI-branded HTML render. Read-only; never writes to client systems or edits the spec.
effort: medium
user_invocable: true
---

# spec-status-review

Read-only status review. Takes one input (a client slug), reads the locked spec, queries GitHub and the live downstream system named in the spec, computes a deliverable-by-deliverable status matrix, and emits a dated status markdown plus an EI-branded HTML render.

Generalizes the manual review Damon ran on Zenith on 2026-05-17. The worked example lives at `~/.claude/plans/zenith-status-2026-05-17.md`.

## What this skill does

1. Locates the locked spec markdown for the client (latest `~/.claude/plans/<slug>-spec-*.md` by mtime, highest version on tie).
2. Reads the spec frontmatter and section headers to extract deliverables (Phases, Constraints, Open Questions, Goals).
3. Queries GitHub for evidence in the corresponding client repo (`Earned-Impact/client-<slug>`): commits, PRs, issues, wiki, file existence, in a time window (default 100 hours, override via `--since`).
4. Queries the live system named in the spec frontmatter or body: BigQuery row counts and table metadata via `INFORMATION_SCHEMA`, HubSpot list count if a key is named, Vercel project status if a project is named.
5. Computes a status for each row using the DONE / IN PROGRESS / BLOCKED / DRIFT / NOT STARTED rubric (see references).
6. Writes the status markdown to `~/.claude/plans/<slug>-status-<YYYY-MM-DD>.md` with the 7-section locked structure.
7. Invokes `~/bin/render <slug>-status-<YYYY-MM-DD>` so the Status template auto-selects (the `/render` skill keys off `status` in the filename and `kind: status` in the frontmatter) and Chrome opens the result.
8. Writes a JSON trace at `~/Claude-Stuff/spec-status/<slug>-<YYYY-MM-DD>.json` for v2 cross-client rollups.

## What this skill does NOT do

- Does not write to client systems. No `bq` writes, no `gh issue create`, no Vercel deploys, no HubSpot list mutations. Read-only.
- Does not edit the spec markdown. If the review surfaces a stale frontmatter field or a closed open question, the skill flags it as a row in Blocked / Drift and asks the user to update the spec separately.
- Does not parse the Productive queue (deferred to v2). The Comparison Matrix has a `Productive` column; every cell reads `Not yet wired` until v2 lands.
- Does not render the frontend-design HTML variant. The standard `/render` Status template runs. A richer one-shot HTML can be produced separately by invoking `/frontend-design` against the generated status markdown.
- Does not initialize or read GitHub wiki contents. Wiki status is a single boolean: `hasWikiEnabled` true plus 404 on `/wiki` means uninitialized; flag the row and move on.
- Does not interview the user. Inputs are slug plus optional flags. Anything ambiguous (multiple spec files matching the slug, more than one BQ project named) is surfaced as a single numbered question.

## Inputs

| Input | Required | Default |
|-------|----------|---------|
| `client_slug` | yes | none. Used to locate spec file and repo. |
| `--since <duration>` | no | `100h` |
| `--suffix <tag>` | no | none. If set, output file becomes `<slug>-status-<YYYY-MM-DD>-<tag>.md` |
| `--spec-path <path>` | no | auto-discovered |
| `--bq-project <id>` | no | parsed from spec frontmatter |
| `--bq-dataset <name>` | no | parsed from spec frontmatter |
| `--skip-live` | no | off. Skips the live-system queries; useful when offline or rate-limited. |

## Pre-flight checks

The skill runs three identity checks before any read fires:

1. `gh auth status` reports an authenticated user with access to the `Earned-Impact` org. If not, surface the error and stop.
2. `gcloud auth list` shows an active row (`*`) for the expected gcloud account. If the spec frontmatter names a `gcloud-account:`, that account must match.
3. If the spec names a Vercel project, `vercel whoami --scope earned-impact-fka-amp-local` succeeds.

These match the G0 pattern from the Zenith spec: verify environment identity at read time, not after.

## Phase order

The work is split across three scripts in `scripts/`. Run them in order:

1. `scripts/gather-sources.sh <slug> [--since 100h] [--skip-live]` reads the spec, queries GitHub, queries the live system, writes a JSON intermediate to `/tmp/spec-status-<slug>-<date>/sources.json`.
2. `scripts/compute-matrix.sh <slug>` reads the intermediate JSON, applies the status rubric, writes `/tmp/spec-status-<slug>-<date>/matrix.json` with rows plus a counts summary.
3. `scripts/write-status-md.sh <slug> [--suffix <tag>]` reads the matrix JSON, expands `templates/status-markdown.tpl` via `envsubst`, writes the final markdown to `~/.claude/plans/`, invokes `~/bin/render`, writes the JSON trace to `~/Claude-Stuff/spec-status/`.

All three scripts honor `DRY_RUN=1` and exit 0 without side effects if set.

## Output structure

The status markdown has fixed sections in this order, matching the Zenith worked example:

1. **Frontmatter:** `title`, `kind: status` (triggers Status template), `owner: Damon`, `status: live`, `due: rolling`, `tldr` (1-paragraph synthesis written from the counts summary plus the top 1 to 2 next actions).
2. **Headline:** 2 to 4 sentences. What the window produced structurally, what is still not done.
3. **Comparison Matrix:** rows for every deliverable identified in the spec, columns for `Item`, `Spec says`, `GitHub state`, `Productive` (always `Not yet wired` in v1), `Live system`, `Status`, `Next action`.
4. **Completed in Last 100h:** bulleted list, each line dated and sourced.
5. **In Flight:** items with work artifact local or partial.
6. **Blocked / Drift:** items where sources disagree, plus a one-paragraph cause for each.
7. **Next Steps:** numbered list, 3 to 7 items, every entry ends in a verb-noun action.
8. **Open Questions:** carried forward from the spec, with resolution status.

## Drift-detection rule

When a deliverable references multi-tier state (project-level IAM plus dataset-level IAM, file in repo plus file deployed, schema plus row count), the matrix logic must query every tier before flagging drift. Project IAM and dataset IAM live in separate stores; checking one tier produces false-positive drift. The Zenith run hit this exact failure on Cooper's BQ access. See `references/drift-detection.md` for the worked example and the rule.

## Idempotency

Re-running on the same day overwrites the same dated file. This is acceptable; the file is a derived artifact, not a destructive write. If the user wants two snapshots in one day, pass `--suffix evening` and the second run lands at `<slug>-status-<date>-evening.md`.

## Failure modes

See `references/github-checks.md`, `references/live-system-checks.md`, and `references/drift-detection.md` for the recurring patterns. The two highest-leverage ones:

- `gh api` returns 200 with `hasWikiEnabled: true` even for repos whose wiki has never been initialized. Always cross-check by hitting `/wiki` and looking for 404.
- `bq query` against `INFORMATION_SCHEMA.PARTITIONS` returns zero rows for both an empty table and a missing table. Distinguish with `bq show --format=prettyjson <project>:<dataset>.<table>` first.

## After the review

The skill outputs:

- The status markdown path.
- The rendered HTML path (Chrome opens it automatically).
- The JSON trace path.
- A one-line summary: `<slug>: <done>/<total> done, <blocked> blocked, top action: <verb-noun>`.

The user reads the rendered HTML, decides which Next Steps to act on, and can re-run any time. Nothing in this skill mutates client state.
