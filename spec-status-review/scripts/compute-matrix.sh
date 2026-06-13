#!/usr/bin/env bash
# compute-matrix.sh <client_slug>
#
# Phase B of the spec-status-review pipeline. Reads sources.json, parses the
# spec markdown for deliverables (Goals, Phases, Constraints, Open Questions),
# applies the DONE/IN_PROGRESS/BLOCKED/DRIFT/NOT_STARTED rubric, writes:
#
#   /tmp/spec-status-<slug>-<date>/matrix.json
#
# The matrix JSON has rows (one per deliverable) plus a counts summary.
#
# Honors DRY_RUN=1.

set -euo pipefail

CLIENT_SLUG="${1:?usage: compute-matrix.sh <client_slug>}"
DRY_RUN="${DRY_RUN:-0}"
DATE_STAMP=$(date +%Y-%m-%d)
WORK_DIR="/tmp/spec-status-${CLIENT_SLUG}-${DATE_STAMP}"
SOURCES_FILE="${WORK_DIR}/sources.json"
MATRIX_FILE="${WORK_DIR}/matrix.json"

echo "==> compute-matrix.sh: ${CLIENT_SLUG}"

if [ "$DRY_RUN" = "1" ]; then
  echo "[DRY_RUN] would read ${SOURCES_FILE}"
  echo "[DRY_RUN] would parse spec for Goals, Phases, Constraints, Open Questions"
  echo "[DRY_RUN] would write ${MATRIX_FILE}"
  exit 0
fi

if [ ! -f "${SOURCES_FILE}" ]; then
  echo "ERROR: ${SOURCES_FILE} not found. Run gather-sources.sh first." >&2
  exit 1
fi

# Recover spec content from base64 in sources.json.
SPEC_TMP=$(mktemp)
jq -r '.spec.content_b64' "${SOURCES_FILE}" | base64 -d > "${SPEC_TMP}"

# Convenience accessors.
SOURCES_COMMITS_COUNT=$(jq '.github.commits | length' "${SOURCES_FILE}")
SOURCES_PRS_MERGED=$(jq -c '.github.prs_merged' "${SOURCES_FILE}")
SOURCES_PRS_OPEN=$(jq -c '.github.prs_open' "${SOURCES_FILE}")
SOURCES_ISSUES_OPEN=$(jq -c '.github.issues_open' "${SOURCES_FILE}")
SOURCES_BQ_TABLES=$(jq -c '.live.bq_tables' "${SOURCES_FILE}")
SOURCES_WIKI=$(jq -r '.github.wiki_initialized' "${SOURCES_FILE}")
SOURCES_REPO_EXISTS=$(jq -r '.github.repo_exists' "${SOURCES_FILE}")
BQ_PROJECT=$(jq -r '.environment.bq_project // ""' "${SOURCES_FILE}")
BQ_DATASET=$(jq -r '.environment.bq_dataset // ""' "${SOURCES_FILE}")

# ---------- Spec section parsing ----------

# Extract block between two header patterns. Used to slice the spec into
# Goals / Constraints / Phases / Open Questions sections.
section_block() {
  local start="$1"
  local stop_patterns="$2"  # pipe-separated regex
  awk -v start="$start" -v stop="$stop_patterns" '
    $0 ~ start {found=1; next}
    found && $0 ~ stop {exit}
    found {print}
  ' "${SPEC_TMP}"
}

GOALS_BLOCK=$(section_block '^## Goals' '^## ')
CONSTRAINTS_BLOCK=$(section_block '^## Constraints' '^## ')
OPEN_Q_BLOCK=$(section_block '^## Open Questions' '^## ')

# Phase headers can be `## Phase 1` or `### Phase 1a` style.
# Capture lines that look like `## Phase <N>` or `### Phase <N><letter>`.
PHASE_LINES=$(grep -E '^##+ Phase ' "${SPEC_TMP}" || true)

# ---------- Helper: emit a matrix row ----------

ROWS_TMP=$(mktemp)
ROW_INDEX=0

emit_row() {
  # emit_row <item> <spec_says> <github_state> <productive> <live_system> <status> <next_action>
  local item="$1"; local spec_says="$2"; local github_state="$3"
  local productive="$4"; local live_system="$5"; local status="$6"; local next_action="$7"

  ROW_INDEX=$((ROW_INDEX + 1))
  jq -n \
    --argjson idx          "${ROW_INDEX}" \
    --arg item             "${item}" \
    --arg spec_says        "${spec_says}" \
    --arg github_state     "${github_state}" \
    --arg productive       "${productive}" \
    --arg live_system      "${live_system}" \
    --arg status           "${status}" \
    --arg next_action      "${next_action}" \
    '{
      idx: $idx,
      item: $item,
      spec_says: $spec_says,
      github_state: $github_state,
      productive: $productive,
      live_system: $live_system,
      status: $status,
      next_action: $next_action
    }' >> "${ROWS_TMP}"
}

# ---------- Row 1: Repo existence (foundational) ----------

if [ "${SOURCES_REPO_EXISTS}" = "true" ]; then
  emit_row \
    "GitHub repo (Earned-Impact/client-${CLIENT_SLUG})" \
    "Repo expected under Earned-Impact org" \
    "Repo exists; default branch from gh api" \
    "Not yet wired" \
    "n/a" \
    "DONE" \
    "None"
else
  emit_row \
    "GitHub repo (Earned-Impact/client-${CLIENT_SLUG})" \
    "Repo expected under Earned-Impact org" \
    "Repo NOT FOUND" \
    "Not yet wired" \
    "n/a" \
    "NOT STARTED" \
    "Stand up the client repo via /spec-to-github-vercel"
fi

# ---------- Row 2: Wiki initialization (optional drift signal) ----------

case "${SOURCES_WIKI}" in
  true)
    emit_row \
      "GitHub wiki (project TOC)" \
      "Optional (TryChad pattern uses wiki as TOC)" \
      "Wiki initialized" \
      "Not yet wired" \
      "n/a" \
      "DONE" \
      "None"
    ;;
  false)
    emit_row \
      "GitHub wiki (project TOC)" \
      "Optional (TryChad pattern uses wiki as TOC)" \
      "hasWiki=true but /wiki returns 404 (uninitialized)" \
      "Not yet wired" \
      "n/a" \
      "DRIFT" \
      "Decide: initialize wiki via web UI, or remove wiki from project pattern"
    ;;
  *)
    : # repo didn't exist, skip
    ;;
esac

# ---------- Rows for each Goal ----------

# Goal table rows look like: `| G0 | Environment identity ... | gcloud ... |`
# We parse rows where the first field looks like G<digit>.
while IFS= read -r line; do
  GOAL_ID=$(echo "$line" | awk -F'|' '{gsub(/^[[:space:]]+|[[:space:]]+$/, "", $2); print $2}')
  GOAL_TEXT=$(echo "$line" | awk -F'|' '{gsub(/^[[:space:]]+|[[:space:]]+$/, "", $3); print $3}')
  # Skip non-data rows (header, separator).
  [[ "$GOAL_ID" =~ ^G[0-9]+$ ]] || continue

  STATUS="NOT STARTED"
  NEXT="Run Goal ${GOAL_ID} completion test from spec"
  GH_STATE="No PR or commit found matching this Goal"
  LIVE="No live evidence yet"

  # Heuristics: Goal text mentions BigQuery table -> check if any table is non-empty.
  if echo "$GOAL_TEXT" | grep -qiE 'BigQuery|bq query|schema|jurisdiction|consent|phone|E\.164|TCPA|PIPEDA'; then
    if [ "${BQ_PROJECT}" != "" ] && [ "$(echo "${SOURCES_BQ_TABLES}" | jq 'length')" -gt 0 ]; then
      LIVE="Dataset ${BQ_PROJECT}:${BQ_DATASET} present with $(echo "${SOURCES_BQ_TABLES}" | jq 'length') tables"
      # If all tables are 0 rows, schema deployed but data not loaded.
      NONZERO=$(echo "${SOURCES_BQ_TABLES}" | jq '[.[] | select((.row_count | tonumber) > 0)] | length')
      if [ "$NONZERO" -gt 0 ]; then
        STATUS="DONE"
        NEXT="Verify on next campaign send"
      else
        STATUS="IN PROGRESS"
        NEXT="Load contacts to populate row counts then re-run Goal ${GOAL_ID} test"
      fi
    fi
  fi

  emit_row \
    "${GOAL_ID}: $(echo "$GOAL_TEXT" | head -c 80)" \
    "Goal ${GOAL_ID} from spec" \
    "${GH_STATE}" \
    "Not yet wired" \
    "${LIVE}" \
    "${STATUS}" \
    "${NEXT}"
done <<< "${GOALS_BLOCK}"

# ---------- Rows for each Phase ----------

while IFS= read -r line; do
  [ -z "$line" ] && continue
  # Phase header: capture "Phase N..." text
  PHASE_TEXT=$(echo "$line" | sed -E 's/^#+ //; s/^Phase //')
  # locked-skipped / locked-deferred shortcut.
  if echo "$line" | grep -qiE 'locked-skipped|locked-deferred'; then
    emit_row \
      "Phase ${PHASE_TEXT}" \
      "Locked-skipped or locked-deferred in spec" \
      "n/a" \
      "Not yet wired" \
      "n/a" \
      "DONE" \
      "None (deferred)"
    continue
  fi

  GH_STATE="No commits or PRs in window match this Phase"
  STATUS="NOT STARTED"
  NEXT="Open issue or PR to start Phase ${PHASE_TEXT}"

  # Heuristic: any commit message or PR title mentions a token from the phase?
  PHASE_TOKEN=$(echo "${PHASE_TEXT}" | awk '{print tolower($1) tolower($2)}' | tr -dc 'a-z0-9')
  if [ -n "${PHASE_TOKEN}" ]; then
    COMMIT_MATCH=$(jq --arg t "${PHASE_TOKEN}" '[.github.commits[] | select((.message | ascii_downcase | gsub("[^a-z0-9]"; "")) | contains($t))] | length' "${SOURCES_FILE}")
    PR_MATCH=$(jq --arg t "${PHASE_TOKEN}" '[.github.prs_merged[] | select((.title | ascii_downcase | gsub("[^a-z0-9]"; "")) | contains($t))] | length' "${SOURCES_FILE}")
    if [ "${COMMIT_MATCH}" -gt 0 ] || [ "${PR_MATCH}" -gt 0 ]; then
      GH_STATE="${COMMIT_MATCH} commit(s), ${PR_MATCH} merged PR(s) match phase token"
      STATUS="IN PROGRESS"
      NEXT="Verify Phase ${PHASE_TEXT} completion test from spec"
    fi
  fi

  emit_row \
    "Phase ${PHASE_TEXT}" \
    "Phase mandated by spec" \
    "${GH_STATE}" \
    "Not yet wired" \
    "n/a" \
    "${STATUS}" \
    "${NEXT}"
done <<< "${PHASE_LINES}"

# ---------- Rows for each Open Question ----------

# Open Questions: numbered list under ## Open Questions. We emit one row per
# distinct question line that starts with `N.` or `**OQ#N`.
echo "${OPEN_Q_BLOCK}" | grep -E '^[0-9]+\.|\*\*OQ#?[0-9]+|^- ' | head -10 | while IFS= read -r oq_line; do
  OQ_TEXT=$(echo "$oq_line" | sed -E 's/^[0-9]+\. //; s/^- //; s/^\*\*OQ#?[0-9]+\*\*: ?//')
  [ -z "$OQ_TEXT" ] && continue
  STATUS="BLOCKED"
  NEXT="Resolve open question: $(echo "$OQ_TEXT" | head -c 60)"
  if echo "$oq_line" | grep -qiE 'RESOLVED|CLOSED|~~'; then
    STATUS="DONE"
    NEXT="None (resolved in spec)"
  fi
  emit_row \
    "Open Q: $(echo "$OQ_TEXT" | head -c 80)" \
    "Open Question carried in spec" \
    "n/a" \
    "Not yet wired" \
    "n/a" \
    "${STATUS}" \
    "${NEXT}"
done

# ---------- Assemble final matrix JSON with counts ----------

# Convert ROWS_TMP (concatenated JSON objects) to a JSON array, then count by status.
MATRIX_ROWS=$(jq -s '.' "${ROWS_TMP}")

COUNTS=$(echo "${MATRIX_ROWS}" | jq '
  reduce .[] as $r ({done:0,in_progress:0,blocked:0,drift:0,not_started:0};
    if   $r.status == "DONE"        then .done        += 1
    elif $r.status == "IN PROGRESS" then .in_progress += 1
    elif $r.status == "BLOCKED"     then .blocked     += 1
    elif $r.status == "DRIFT"       then .drift       += 1
    elif $r.status == "NOT STARTED" then .not_started += 1
    else . end
  )
')

# Top 5 next steps come from non-DONE rows in idx order.
NEXT_5=$(echo "${MATRIX_ROWS}" | jq '[.[] | select(.status != "DONE") | .next_action] | .[:5]')
BLOCKED_DRIFT=$(echo "${MATRIX_ROWS}" | jq '[.[] | select(.status == "BLOCKED" or .status == "DRIFT") | {item, status, next_action}]')

jq -n \
  --argjson rows          "${MATRIX_ROWS}" \
  --argjson counts        "${COUNTS}" \
  --argjson next_5_steps  "${NEXT_5}" \
  --argjson blocked_drift "${BLOCKED_DRIFT}" \
  '{
    rows: $rows,
    matrix_rows: ($rows | length),
    counts: $counts,
    next_5_steps: $next_5_steps,
    blocked_drift: $blocked_drift
  }' > "${MATRIX_FILE}"

echo "==> wrote ${MATRIX_FILE}"
echo "    rows: $(jq '.matrix_rows' "${MATRIX_FILE}")"
echo "    counts: $(jq -c '.counts' "${MATRIX_FILE}")"

rm -f "${SPEC_TMP}" "${ROWS_TMP}"
