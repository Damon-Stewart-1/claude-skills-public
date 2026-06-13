#!/usr/bin/env bash
# write-status-md.sh <client_slug> [--suffix <tag>] [--no-render]
#
# Phase C of the spec-status-review pipeline. Reads matrix.json, expands the
# template via envsubst, writes the final markdown to ~/.claude/plans/,
# invokes ~/bin/render so the Status template auto-selects, and writes the
# JSON trace to ~/Claude-Stuff/spec-status/.
#
# Honors DRY_RUN=1. Honors --no-render to skip the render step (useful in
# smoke tests where opening Chrome is undesirable).

set -euo pipefail

CLIENT_SLUG="${1:?usage: write-status-md.sh <client_slug> [--suffix tag] [--no-render]}"
shift

SUFFIX=""
NO_RENDER=0

while [ $# -gt 0 ]; do
  case "$1" in
    --suffix)    SUFFIX="$2";  shift 2 ;;
    --no-render) NO_RENDER=1;  shift   ;;
    *) echo "ERROR: unknown arg: $1" >&2; exit 2 ;;
  esac
done

DRY_RUN="${DRY_RUN:-0}"
DATE_STAMP=$(date +%Y-%m-%d)
WORK_DIR="/tmp/spec-status-${CLIENT_SLUG}-${DATE_STAMP}"
SOURCES_FILE="${WORK_DIR}/sources.json"
MATRIX_FILE="${WORK_DIR}/matrix.json"
TEMPLATE_FILE="$(cd "$(dirname "$0")/../templates" && pwd)/status-markdown.tpl"

if [ -n "${SUFFIX}" ]; then
  OUT_BASENAME="${CLIENT_SLUG}-status-${DATE_STAMP}-${SUFFIX}"
else
  OUT_BASENAME="${CLIENT_SLUG}-status-${DATE_STAMP}"
fi

OUT_MD="${HOME}/.claude/plans/${OUT_BASENAME}.md"
TRACE_DIR="${HOME}/Claude-Stuff/spec-status"
TRACE_FILE="${TRACE_DIR}/${CLIENT_SLUG}-${DATE_STAMP}${SUFFIX:+-${SUFFIX}}.json"

echo "==> write-status-md.sh: ${CLIENT_SLUG}"

if [ "$DRY_RUN" = "1" ]; then
  echo "[DRY_RUN] would read ${MATRIX_FILE}"
  echo "[DRY_RUN] would expand ${TEMPLATE_FILE} via envsubst"
  echo "[DRY_RUN] would write ${OUT_MD}"
  echo "[DRY_RUN] would write ${TRACE_FILE}"
  [ "$NO_RENDER" = "0" ] && echo "[DRY_RUN] would invoke ~/bin/render ${OUT_BASENAME}"
  exit 0
fi

if [ ! -f "${MATRIX_FILE}" ]; then
  echo "ERROR: ${MATRIX_FILE} not found. Run compute-matrix.sh first." >&2
  exit 1
fi

if [ ! -f "${TEMPLATE_FILE}" ]; then
  echo "ERROR: template not found at ${TEMPLATE_FILE}" >&2
  exit 1
fi

# ---------- Build template substitution variables ----------

SPEC_PATH=$(jq -r '.spec.path' "${SOURCES_FILE}")
SPEC_VERSION=$(jq -r '.spec.version // "unknown"' "${SOURCES_FILE}")
SINCE=$(jq -r '.since' "${SOURCES_FILE}")
SINCE_ISO=$(jq -r '.since_iso' "${SOURCES_FILE}")
FULL_REPO=$(jq -r '.github.full_repo' "${SOURCES_FILE}")
BQ_PROJECT=$(jq -r '.environment.bq_project // ""' "${SOURCES_FILE}")
BQ_DATASET=$(jq -r '.environment.bq_dataset // ""' "${SOURCES_FILE}")

COUNT_DONE=$(jq -r '.counts.done' "${MATRIX_FILE}")
COUNT_IN_PROGRESS=$(jq -r '.counts.in_progress' "${MATRIX_FILE}")
COUNT_BLOCKED=$(jq -r '.counts.blocked' "${MATRIX_FILE}")
COUNT_DRIFT=$(jq -r '.counts.drift' "${MATRIX_FILE}")
COUNT_NOT_STARTED=$(jq -r '.counts.not_started' "${MATRIX_FILE}")
TOTAL_ROWS=$(jq -r '.matrix_rows' "${MATRIX_FILE}")

# ---------- Generate dynamic sections ----------

# Title-case the slug for the title (zenith -> Zenith, trychad-sufen -> Trychad Sufen).
TITLE_CLIENT=$(echo "${CLIENT_SLUG}" | awk -F'-' '{for(i=1;i<=NF;i++){$i=toupper(substr($i,1,1)) substr($i,2)}; print}' OFS=' ')

# 1-paragraph TL;DR. Top action comes from next_5_steps[0]; if none, "no next action".
TOP_ACTION=$(jq -r '.next_5_steps[0] // "Hold; nothing immediately actionable."' "${MATRIX_FILE}")

TLDR="As of ${DATE_STAMP}, ${COUNT_DONE} of ${TOTAL_ROWS} deliverables are done, ${COUNT_IN_PROGRESS} in progress, ${COUNT_BLOCKED} blocked, ${COUNT_DRIFT} in drift, ${COUNT_NOT_STARTED} not started. Spec at ${SPEC_PATH} (${SPEC_VERSION}). Top action: ${TOP_ACTION}"

# Comparison Matrix markdown table.
MATRIX_TABLE=$(jq -r '
  ["| # | Item | Spec says | GitHub state | Productive | Live system | Status | Next action |",
   "|---|------|-----------|--------------|------------|-------------|--------|-------------|"] as $hdr |
  [.rows[] | "| \(.idx) | \(.item) | \(.spec_says) | \(.github_state) | \(.productive) | \(.live_system) | \(.status) | \(.next_action) |"] as $body |
  ($hdr + $body) | join("\n")
' "${MATRIX_FILE}")

# Completed in window: rows with status DONE that came from non-foundational origin
# (we use the matrix; the auto-discovery + commit summary lives in GitHub events).
COMPLETED_BULLETS=$(jq -r '
  [.rows[] | select(.status == "DONE") | "- " + .item] | .[:10] | join("\n")
' "${MATRIX_FILE}")
[ -z "${COMPLETED_BULLETS}" ] && COMPLETED_BULLETS="- No DONE deliverables identified in this window."

# Also fold in raw commits + merged PRs from the window for chronology.
COMMITS_LINES=$(jq -r '
  [.github.commits[] | "- " + (.date | split("T")[0]) + ": " + .message + " (" + .sha + ")"] | .[:10] | join("\n")
' "${SOURCES_FILE}")
PRS_LINES=$(jq -r '
  [.github.prs_merged[] | "- " + (.mergedAt | split("T")[0]) + ": PR #" + (.number | tostring) + " " + .title] | join("\n")
' "${SOURCES_FILE}")

ACTIVITY_BLOCK="${COMPLETED_BULLETS}"
[ -n "${COMMITS_LINES}" ] && ACTIVITY_BLOCK="${ACTIVITY_BLOCK}

### Commits in window
${COMMITS_LINES}"
[ -n "${PRS_LINES}" ] && ACTIVITY_BLOCK="${ACTIVITY_BLOCK}

### PRs merged in window
${PRS_LINES}"

# In-flight bullets: rows with status IN PROGRESS.
IN_FLIGHT_BULLETS=$(jq -r '
  [.rows[] | select(.status == "IN PROGRESS") | "- " + .item + ". Next: " + .next_action] | join("\n")
' "${MATRIX_FILE}")
[ -z "${IN_FLIGHT_BULLETS}" ] && IN_FLIGHT_BULLETS="- Nothing currently in flight."

# Blocked / Drift bullets.
BLOCKED_DRIFT_BULLETS=$(jq -r '
  [.rows[] | select(.status == "BLOCKED" or .status == "DRIFT") |
    "**" + .status + ": " + .item + "**. " + .next_action] | join("\n\n")
' "${MATRIX_FILE}")
[ -z "${BLOCKED_DRIFT_BULLETS}" ] && BLOCKED_DRIFT_BULLETS="No blocked or drift items detected."

# Next Steps numbered list.
NEXT_STEPS=$(jq -r '
  [.next_5_steps[] | .] | to_entries |
  [.[] | "\(.key + 1). \(.value)"] | join("\n")
' "${MATRIX_FILE}")
[ -z "${NEXT_STEPS}" ] && NEXT_STEPS="1. No outstanding next steps; everything is DONE."

# Open Questions roll-up.
OPEN_Q_BULLETS=$(jq -r '
  [.rows[] | select(.item | startswith("Open Q")) |
    "- " + (.status) + ": " + (.item | sub("^Open Q: "; ""))] | join("\n")
' "${MATRIX_FILE}")
[ -z "${OPEN_Q_BULLETS}" ] && OPEN_Q_BULLETS="- No open questions parsed from spec."

# Headline: 2-4 sentences synthesizing the counts.
HEADLINE="The last ${SINCE} window shows ${COUNT_DONE} of ${TOTAL_ROWS} deliverables done. ${COUNT_IN_PROGRESS} are in flight; ${COUNT_BLOCKED} are blocked; ${COUNT_DRIFT} show drift across sources. ${COUNT_NOT_STARTED} have not started yet. The single most important next action is: ${TOP_ACTION}"

# ---------- Expand template ----------

# Use envsubst with whitelist (backticks and other shell metachars in template
# pass through unchanged). Multi-line vars must be exported.
export TITLE_CLIENT SINCE DATE_STAMP TLDR HEADLINE MATRIX_TABLE ACTIVITY_BLOCK IN_FLIGHT_BULLETS BLOCKED_DRIFT_BULLETS NEXT_STEPS OPEN_Q_BULLETS SPEC_PATH SPEC_VERSION FULL_REPO BQ_PROJECT BQ_DATASET

envsubst '${TITLE_CLIENT} ${SINCE} ${DATE_STAMP} ${TLDR} ${HEADLINE} ${MATRIX_TABLE} ${ACTIVITY_BLOCK} ${IN_FLIGHT_BULLETS} ${BLOCKED_DRIFT_BULLETS} ${NEXT_STEPS} ${OPEN_Q_BULLETS} ${SPEC_PATH} ${SPEC_VERSION} ${FULL_REPO} ${BQ_PROJECT} ${BQ_DATASET}' < "${TEMPLATE_FILE}" > "${OUT_MD}"

echo "==> wrote ${OUT_MD}"

# ---------- Write JSON trace ----------

mkdir -p "${TRACE_DIR}"

# Build sources_checked array dynamically.
SOURCES_CHECKED='["spec"]'
SOURCES_CHECKED=$(echo "${SOURCES_CHECKED}" | jq --argjson b "$([ "$(jq -r .github.repo_exists "${SOURCES_FILE}")" = "true" ] && echo true || echo false)" 'if $b then . + ["github"] else . end')
SOURCES_CHECKED=$(echo "${SOURCES_CHECKED}" | jq --argjson b "$([ "$(jq -r '.live.bq_tables | length' "${SOURCES_FILE}")" != "0" ] && echo true || echo false)" 'if $b then . + ["bigquery"] else . end')

jq -n \
  --arg slug          "${CLIENT_SLUG}" \
  --arg spec_path     "${SPEC_PATH}" \
  --arg spec_version  "${SPEC_VERSION}" \
  --argjson matrix_rows "${TOTAL_ROWS}" \
  --argjson counts      "$(jq -c '.counts' "${MATRIX_FILE}")" \
  --argjson next_5      "$(jq -c '.next_5_steps' "${MATRIX_FILE}")" \
  --argjson blocked     "$(jq -c '.blocked_drift' "${MATRIX_FILE}")" \
  --argjson sources     "${SOURCES_CHECKED}" \
  --arg out_md         "${OUT_MD}" \
  '{
    client_slug: $slug,
    spec_path: $spec_path,
    spec_version: $spec_version,
    sources_checked: $sources,
    matrix_rows: $matrix_rows,
    counts: $counts,
    next_5_steps: $next_5,
    blocked_drift: $blocked,
    status_md_path: $out_md,
    generated_at: (now | todate)
  }' > "${TRACE_FILE}"

echo "==> wrote trace: ${TRACE_FILE}"

# ---------- Invoke render ----------

if [ "${NO_RENDER}" = "0" ]; then
  if [ -x "${HOME}/bin/render" ]; then
    echo "==> invoking ~/bin/render ${OUT_BASENAME}"
    "${HOME}/bin/render" "${OUT_BASENAME}" || echo "WARNING: render returned non-zero" >&2
  else
    echo "WARNING: ~/bin/render not executable; skipping render step" >&2
  fi
fi

# ---------- One-line summary ----------

echo ""
echo "==> SUMMARY"
echo "    ${CLIENT_SLUG}: ${COUNT_DONE}/${TOTAL_ROWS} done, ${COUNT_BLOCKED} blocked, top action: ${TOP_ACTION}"
echo "    status_md: ${OUT_MD}"
echo "    trace:     ${TRACE_FILE}"
