#!/usr/bin/env bash
# setup-bigquery.sh
# Reads stack.bigquery from the v1 trace and stands up the BigQuery dataset
# by invoking the bigquery-outbound-setup sub-skill via dispatched claude -p
# (pattern (b), per references/sub-skill-invocation.md).
#
# Flags:
#   --trace <path>           path to the v1 JSON trace (required)
#   --action setup|skip      what to do (required)
#   --keychain-confirmed     boolean; gate cleared main-instance in Phase 3
#   --override               drop existing dataset before re-running sub-skill
#
# Env:
#   DRY_RUN=1                print actions, exit 0, no side effects
#
# Last line of stdout is always ===SLOT_DONE===<exit_code>.

set -euo pipefail

TRACE=""; ACTION=""; KC_CONFIRMED=0; OVERRIDE=0
while [[ $# -gt 0 ]]; do
  case "$1" in
    --trace) TRACE="${2:-}"; shift 2 ;;
    --action) ACTION="${2:-}"; shift 2 ;;
    --keychain-confirmed) KC_CONFIRMED=1; shift ;;
    --override) OVERRIDE=1; shift ;;
    *) echo "unknown arg: $1" >&2; echo "===SLOT_DONE===2"; exit 2 ;;
  esac
done

if [[ -z "${TRACE}" || ! -f "${TRACE}" ]]; then
  echo "setup-bigquery: --trace missing or unreadable" >&2
  echo "===SLOT_DONE===2"; exit 2
fi

if [[ "${ACTION}" == "skip" ]]; then
  echo "bigquery slot skipped per user choice"
  echo "===SLOT_DONE===0"; exit 0
fi

SLUG="$(jq -r '.client_slug // ""' "${TRACE}")"
PROJECT="$(jq -r '.stack.bigquery.project // ""' "${TRACE}")"
DATASET="$(jq -r '.stack.bigquery.dataset // ""' "${TRACE}")"
DDL_PATH="$(jq -r '.stack.bigquery.ddl_path // ""' "${TRACE}")"

if [[ -z "${PROJECT}" || -z "${DATASET}" ]]; then
  echo "bigquery: stack.bigquery.{project,dataset} not in trace; nothing to set up"
  echo "===SLOT_DONE===0"; exit 0
fi

PLAN_PATH="/tmp/${SLUG}-bq-plan.md"

if [[ "${DRY_RUN:-0}" == "1" ]]; then
  echo "[DRY_RUN] would write temp plan to ${PLAN_PATH}"
  echo "[DRY_RUN]   CLIENT_SLUG=${SLUG}"
  echo "[DRY_RUN]   GCP_PROJECT=${PROJECT}"
  echo "[DRY_RUN]   DATASET=${DATASET}"
  echo "[DRY_RUN]   DDL_PATH=${DDL_PATH:-<null; sub-skill interviews>}"
  if [[ "${OVERRIDE}" == "1" ]]; then
    echo "[DRY_RUN] would run: bq rm -r -f -d ${PROJECT}:${DATASET}"
  fi
  echo "[DRY_RUN] would dispatch: claude -p --permission-mode bypassPermissions --max-budget-usd 2.00 'invoke /bigquery-outbound-setup against ${PLAN_PATH}. NO PLAN MODE.'"
  echo "[DRY_RUN]   dispatch log: ~/Claude-Stuff/jobs/spec-impl-${SLUG}-bigquery.log"
  echo "===SLOT_DONE===0"; exit 0
fi

# Real path
if [[ "${OVERRIDE}" == "1" ]]; then
  echo "bigquery override: dropping ${PROJECT}:${DATASET}"
  timeout 30s bq rm -r -f -d "${PROJECT}:${DATASET}" || {
    echo "bq rm failed; aborting"
    echo "===SLOT_DONE===3"; exit 3
  }
fi

cat > "${PLAN_PATH}" <<EOF
# BigQuery setup plan for ${SLUG}

CLIENT_SLUG=${SLUG}
GCP_PROJECT=${PROJECT}
DATASET=${DATASET}
DDL_PATH=${DDL_PATH:-}
EOF

LOG="${HOME}/Claude-Stuff/jobs/spec-impl-${SLUG}-bigquery.log"
mkdir -p "$(dirname "${LOG}")"

PROMPT="invoke /bigquery-outbound-setup against ${PLAN_PATH}. Do not interview the user; use whatever the plan provides and proceed. DRY_RUN=0. NO PLAN MODE."

if claude -p --permission-mode bypassPermissions --max-budget-usd 2.00 "${PROMPT}" > "${LOG}" 2>&1; then
  echo "bigquery sub-skill dispatch completed; see ${LOG}"
  echo "===SLOT_DONE===0"; exit 0
else
  EC=$?
  echo "bigquery sub-skill dispatch failed (exit ${EC}); see ${LOG}"
  echo "===SLOT_DONE===${EC}"; exit "${EC}"
fi
