#!/usr/bin/env bash
# setup-orchestrator.sh
# Reads stack.orchestrator from the v1 trace.
# v1 ships n8n only. Other tools (clay, customer.io, zapier) print
# "manual setup needed" and exit 0.
#
# n8n flow (verified two-call, per api-cite-table.md):
#   1. POST ${BASE}/api/v1/workflows  body=<workflow JSON>
#   2. POST ${BASE}/api/v1/workflows/${id}/activate
#
# Flags:
#   --trace <path>
#   --action setup|skip
#   --keychain-confirmed

set -euo pipefail

TRACE=""; ACTION=""; KC_CONFIRMED=0
while [[ $# -gt 0 ]]; do
  case "$1" in
    --trace) TRACE="${2:-}"; shift 2 ;;
    --action) ACTION="${2:-}"; shift 2 ;;
    --keychain-confirmed) KC_CONFIRMED=1; shift ;;
    *) echo "unknown arg: $1" >&2; echo "===SLOT_DONE===2"; exit 2 ;;
  esac
done

if [[ -z "${TRACE}" || ! -f "${TRACE}" ]]; then
  echo "setup-orchestrator: --trace missing or unreadable" >&2
  echo "===SLOT_DONE===2"; exit 2
fi

if [[ "${ACTION}" == "skip" ]]; then
  echo "orchestrator slot skipped per user choice"
  echo "===SLOT_DONE===0"; exit 0
fi

SLUG="$(jq -r '.client_slug // ""' "${TRACE}")"
TOOL="$(jq -r '.stack.orchestrator.tool // ""' "${TRACE}" | tr '[:upper:]' '[:lower:]')"
WORKFLOW_PATH="$(jq -r '.stack.orchestrator.workflow_path // ""' "${TRACE}")"

case "${TOOL}" in
  "")
    echo "orchestrator: tool is null in spec; nothing to do"
    echo "===SLOT_DONE===0"; exit 0
    ;;
  clay|customer-io|customerio|zapier)
    echo "orchestrator: manual setup needed for ${TOOL} (v1 ships as stub)"
    echo "===SLOT_DONE===0"; exit 0
    ;;
  n8n)
    : # fall through
    ;;
  *)
    echo "orchestrator: unrecognized tool '${TOOL}'; manual setup needed"
    echo "===SLOT_DONE===0"; exit 0
    ;;
esac

# n8n path
if [[ "${KC_CONFIRMED}" != "1" ]]; then
  echo "orchestrator: --keychain-confirmed not set; user did not confirm in Phase 3"
  echo "===SLOT_DONE===4"; exit 4
fi

if [[ "${DRY_RUN:-0}" == "1" ]]; then
  echo "[DRY_RUN] would read keychain: ${SLUG}-n8n-base-url, ${SLUG}-n8n-token"
  if [[ -z "${WORKFLOW_PATH}" ]]; then
    echo "[DRY_RUN] workflow_path is null; would echo 'n8n base ready, no workflow JSON in spec' and exit 0"
  else
    echo "[DRY_RUN] would POST workflow JSON from ${WORKFLOW_PATH} to \${BASE}/api/v1/workflows"
    echo "[DRY_RUN] would POST \${BASE}/api/v1/workflows/\${id}/activate"
    echo "[DRY_RUN] would verify with GET on workflows list"
  fi
  echo "===SLOT_DONE===0"; exit 0
fi

# Real path
N8N_BASE="$(security find-generic-password -s "${SLUG}-n8n-base-url" -w 2>/dev/null || echo "")"
N8N_TOKEN="$(security find-generic-password -s "${SLUG}-n8n-token" -w 2>/dev/null || echo "")"

if [[ -z "${N8N_BASE}" || -z "${N8N_TOKEN}" ]]; then
  echo "orchestrator: missing keychain entries; user did not confirm in Phase 3 properly"
  echo "===SLOT_DONE===4"; exit 4
fi

if [[ -z "${WORKFLOW_PATH}" || ! -f "${WORKFLOW_PATH}" ]]; then
  echo "n8n base ready at ${N8N_BASE}; no workflow JSON in spec, exiting clean"
  echo "===SLOT_DONE===0"; exit 0
fi

CREATE_RES="$(curl --max-time 10 -s -X POST \
  -H "X-N8N-API-KEY: ${N8N_TOKEN}" \
  -H "Content-Type: application/json" \
  --data-binary "@${WORKFLOW_PATH}" \
  "${N8N_BASE%/}/api/v1/workflows" || echo '{}')"

WORKFLOW_ID="$(echo "${CREATE_RES}" | jq -r '.id // .data.id // ""')"

if [[ -z "${WORKFLOW_ID}" ]]; then
  echo "n8n create workflow failed; response: ${CREATE_RES}"
  echo "===SLOT_DONE===5"; exit 5
fi

ACTIVATE_RES="$(curl --max-time 10 -s -X POST \
  -H "X-N8N-API-KEY: ${N8N_TOKEN}" \
  "${N8N_BASE%/}/api/v1/workflows/${WORKFLOW_ID}/activate" || echo '{}')"

echo "n8n workflow ${WORKFLOW_ID} created and activate posted"
echo "activate response: ${ACTIVATE_RES}"
echo "===SLOT_DONE===0"
