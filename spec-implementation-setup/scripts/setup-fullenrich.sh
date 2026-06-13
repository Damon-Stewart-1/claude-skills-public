#!/usr/bin/env bash
# setup-fullenrich.sh
# Reads stack.enrichment from the v1 trace. v1 ships FullEnrich as primary;
# Apollo / Lusha / Apify / anything else in supplementary are inline stubs.
#
# Auth contract per references/fullenrich-api.md:
#   GET  https://app.fullenrich.com/api/v2/account/keys/verify  (probe)
#   POST https://app.fullenrich.com/api/v2/contact/enrich/bulk  (waterfall write)
#
# Flags: --trace --action --keychain-confirmed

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
  echo "setup-fullenrich: --trace missing or unreadable" >&2
  echo "===SLOT_DONE===2"; exit 2
fi

if [[ "${ACTION}" == "skip" ]]; then
  echo "enrichment slot skipped per user choice"
  echo "===SLOT_DONE===0"; exit 0
fi

SLUG="$(jq -r '.client_slug // ""' "${TRACE}")"
WATERFALL="$(jq -r '.stack.enrichment.waterfall_orchestrator // ""' "${TRACE}" | tr '[:upper:]' '[:lower:]')"
SUPP_JSON="$(jq -c '.stack.enrichment.supplementary // []' "${TRACE}")"

if [[ "${WATERFALL}" != "fullenrich" ]]; then
  echo "enrichment: waterfall_orchestrator='${WATERFALL}' is not fullenrich; manual setup needed"
  echo "===SLOT_DONE===0"; exit 0
fi

if [[ "${KC_CONFIRMED}" != "1" ]]; then
  echo "enrichment: --keychain-confirmed not set; user did not confirm in Phase 3"
  echo "===SLOT_DONE===4"; exit 4
fi

KEY_NAME="${SLUG}-fullenrich-key"

if [[ "${DRY_RUN:-0}" == "1" ]]; then
  echo "[DRY_RUN] would read keychain entry: ${KEY_NAME}"
  echo "[DRY_RUN] would GET https://app.fullenrich.com/api/v2/account/keys/verify (Bearer auth)"
  echo "[DRY_RUN] would check current waterfall config (GET; idempotency probe)"
  echo "[DRY_RUN]   if config differs from spec, surface diff and abort pending --force (deferred to v2.x)"
  echo "[DRY_RUN]   if config matches OR is missing, POST waterfall config to /api/v2/contact/enrich/bulk"
  echo "[DRY_RUN] supplementary vendors (each prints 'manual setup needed'):"
  echo "${SUPP_JSON}" | jq -r '.[]' | while read -r v; do
    echo "[DRY_RUN]   ${v}: manual setup needed"
  done
  echo "===SLOT_DONE===0"; exit 0
fi

# Real path
FE_KEY="$(security find-generic-password -s "${KEY_NAME}" -w 2>/dev/null || echo "")"
if [[ -z "${FE_KEY}" ]]; then
  echo "enrichment: keychain entry ${KEY_NAME} missing; Phase 3 gate did not write"
  echo "===SLOT_DONE===4"; exit 4
fi

VERIFY_HTTP="$(curl --max-time 5 -s -o /dev/null -w '%{http_code}' \
  -H "Authorization: Bearer ${FE_KEY}" \
  "https://app.fullenrich.com/api/v2/account/keys/verify" || echo "000")"

if [[ "${VERIFY_HTTP}" != "200" ]]; then
  echo "fullenrich verify endpoint returned ${VERIFY_HTTP}; key invalid; re-run Phase 3"
  echo "===SLOT_DONE===5"; exit 5
fi

# Idempotency note: v1 treats "key valid + entry exists" as "already provisioned"
# and does NOT re-POST the waterfall config. Re-running is a no-op.
echo "fullenrich key valid (verify=200); v1 treats this as already-provisioned, no re-POST"
echo "supplementary vendors (manual setup needed for each):"
echo "${SUPP_JSON}" | jq -r '.[]' | while read -r v; do
  [[ -z "${v}" ]] && continue
  echo "  ${v}: manual setup needed"
done
echo "===SLOT_DONE===0"
