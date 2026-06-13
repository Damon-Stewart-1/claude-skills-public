#!/usr/bin/env bash
# detect-stack.sh
# Reads a v1 JSON trace at --trace <path> and probes the four spec slots
# (bigquery, orchestrator, enrichment, crm) for existence + divergence flags.
# Output: a single JSON document on stdout matching the shape
#   {"slots":{"bigquery":{"exists":..., "detail":..., "notes":[...]}, ...},
#    "client_slug":"...", "trace_path":"..."}
#
# Every probe is wrapped in `timeout 10s` or `curl --max-time 5` per Realist #9.
# Tool comparisons are lowercased via `jq | ascii_downcase` so the real-trace
# lowercase "pipedrive" does not break casing-sensitive branches.
#
# This script is main-instance-safe. It does NOT prompt and never writes to
# Keychain. Keychain writes happen in Phase 3 of the calling skill.

set -euo pipefail

# ---------- arg parsing ----------
TRACE_PATH=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --trace) TRACE_PATH="${2:-}"; shift 2 ;;
    -h|--help) echo "Usage: $0 --trace <path-to-v1-trace.json>"; exit 0 ;;
    *) echo "unknown arg: $1" >&2; exit 2 ;;
  esac
done
if [[ -z "${TRACE_PATH}" || ! -f "${TRACE_PATH}" ]]; then
  echo "detect-stack: --trace path missing or unreadable: ${TRACE_PATH}" >&2
  exit 2
fi

# ---------- known vendor-type lookup (for divergence flagging) ----------
# Tier 0a scrapers misclassified as enrichment in v1 traces. Add rows as we
# learn. Used only to annotate notes[] on the enrichment slot.
is_scraper() {
  case "$(echo "$1" | tr '[:upper:]' '[:lower:]')" in
    apify|scrapy|playwright|browserless) return 0 ;;
    *) return 1 ;;
  esac
}

# ---------- helpers ----------
jq_lower() { jq -r "$1 // \"\" | ascii_downcase" "${TRACE_PATH}" 2>/dev/null || echo ""; }
jq_raw()   { jq -r "$1 // \"\"" "${TRACE_PATH}" 2>/dev/null || echo ""; }

CLIENT_SLUG="$(jq_raw '.client_slug')"

# ---------- BigQuery slot ----------
BQ_PROJECT="$(jq_raw '.stack.bigquery.project')"
BQ_DATASET="$(jq_raw '.stack.bigquery.dataset')"
BQ_DDL_PATH="$(jq_raw '.stack.bigquery.ddl_path')"
BQ_EXISTS="false"
BQ_DETAIL="slot not configured in spec"
BQ_NOTES='[]'

if [[ -n "${BQ_PROJECT}" && -n "${BQ_DATASET}" ]]; then
  # Probe for dataset. `bq ls` exit code is non-zero if dataset missing.
  if timeout 10s bq ls --project_id="${BQ_PROJECT}" "${BQ_DATASET}" >/dev/null 2>&1; then
    BQ_EXISTS="true"
    OBJ_COUNT="$(timeout 10s bq ls --project_id="${BQ_PROJECT}" "${BQ_DATASET}" 2>/dev/null | tail -n +3 | wc -l | tr -d ' ')"
    BQ_DETAIL="${BQ_PROJECT}:${BQ_DATASET} (${OBJ_COUNT} objects)"
  else
    BQ_EXISTS="false"
    BQ_DETAIL="${BQ_PROJECT}:${BQ_DATASET} not found (bq ls failed or timed out)"
  fi
  if [[ -z "${BQ_DDL_PATH}" ]]; then
    BQ_NOTES='["ddl_path is null in trace; sub-skill will interview to fill"]'
  fi
fi

# ---------- Orchestrator slot ----------
ORCH_TOOL="$(jq_lower '.stack.orchestrator.tool')"
ORCH_EXISTS="false"
ORCH_DETAIL="slot not configured in spec"
ORCH_NOTES='[]'

case "${ORCH_TOOL}" in
  "")
    ORCH_EXISTS="false"; ORCH_DETAIL="tool is null in spec; will skip slot"
    ;;
  n8n)
    N8N_BASE="$(security find-generic-password -s "${CLIENT_SLUG}-n8n-base-url" -w 2>/dev/null || echo "")"
    N8N_TOKEN="$(security find-generic-password -s "${CLIENT_SLUG}-n8n-token" -w 2>/dev/null || echo "")"
    if [[ -z "${N8N_BASE}" || -z "${N8N_TOKEN}" ]]; then
      ORCH_EXISTS="false"
      ORCH_DETAIL="n8n configured in spec; missing keychain ${CLIENT_SLUG}-n8n-{base-url,token}"
    else
      HTTP="$(curl --max-time 5 -s -o /dev/null -w '%{http_code}' \
        -H "X-N8N-API-KEY: ${N8N_TOKEN}" \
        "${N8N_BASE%/}/api/v1/workflows" 2>/dev/null || echo "000")"
      if [[ "${HTTP}" == "200" ]]; then
        ORCH_EXISTS="true"
        ORCH_DETAIL="n8n responds 200 at ${N8N_BASE}"
      else
        ORCH_EXISTS="unknown"
        ORCH_DETAIL="n8n probe returned ${HTTP}"
      fi
    fi
    ;;
  clay|customer-io|customerio|zapier)
    ORCH_EXISTS="false"
    ORCH_DETAIL="${ORCH_TOOL} requires manual confirmation; v1 ships as stub"
    ;;
  *)
    ORCH_EXISTS="false"
    ORCH_DETAIL="orchestrator tool '${ORCH_TOOL}' unrecognized; v1 ships as stub"
    ;;
esac

# ---------- Enrichment slot ----------
WATERFALL="$(jq_lower '.stack.enrichment.waterfall_orchestrator')"
SUPP_JSON="$(jq -c '.stack.enrichment.supplementary // []' "${TRACE_PATH}" 2>/dev/null || echo '[]')"
MANUAL_LR="$(jq_raw '.stack.enrichment.manual_last_resort')"

ENRICH_EXISTS="false"
ENRICH_DETAIL="slot not configured"
# Build notes array dynamically. Start empty, append divergence flags.
ENRICH_NOTES_ARR=()

# Probe FullEnrich primary if waterfall is fullenrich
if [[ "${WATERFALL}" == "fullenrich" ]]; then
  FE_KEY="$(security find-generic-password -s "${CLIENT_SLUG}-fullenrich-key" -w 2>/dev/null || echo "")"
  if [[ -z "${FE_KEY}" ]]; then
    ENRICH_EXISTS="false"
    ENRICH_DETAIL="fullenrich primary; missing keychain ${CLIENT_SLUG}-fullenrich-key"
  else
    HTTP="$(curl --max-time 5 -s -o /dev/null -w '%{http_code}' \
      -H "Authorization: Bearer ${FE_KEY}" \
      "https://app.fullenrich.com/api/v2/account/keys/verify" 2>/dev/null || echo "000")"
    if [[ "${HTTP}" == "200" ]]; then
      ENRICH_EXISTS="true"
      ENRICH_DETAIL="fullenrich key valid (200 from verify endpoint)"
    else
      ENRICH_EXISTS="unknown"
      ENRICH_DETAIL="fullenrich verify returned ${HTTP}; key may be invalid"
    fi
  fi
fi

# Flag scraper-as-enrichment misclassification (Apify case)
while read -r vendor; do
  [[ -z "${vendor}" ]] && continue
  if is_scraper "${vendor}"; then
    ENRICH_NOTES_ARR+=("\"${vendor} is a scraper, not enrichment vendor; consider 'drop ${vendor}' override\"")
  fi
done < <(echo "${SUPP_JSON}" | jq -r '.[]' 2>/dev/null)

# Flag suspicious manual_last_resort (Lusha pattern from TryChad)
if [[ -n "${MANUAL_LR}" ]]; then
  ML_LOWER="$(echo "${MANUAL_LR}" | tr '[:upper:]' '[:lower:]')"
  case "${ML_LOWER}" in
    lusha|apollo|zoominfo)
      ENRICH_NOTES_ARR+=("\"manual_last_resort='${MANUAL_LR}' is a paid vendor; v1 emit may have over-matched. Common pattern is a web-crawl fallback; verify in Phase 3\"")
      ;;
  esac
fi

# Compose notes array
if [[ ${#ENRICH_NOTES_ARR[@]} -gt 0 ]]; then
  ENRICH_NOTES="[$(IFS=,; echo "${ENRICH_NOTES_ARR[*]}")]"
else
  ENRICH_NOTES='[]'
fi

# ---------- CRM slot ----------
CRM_TOOL="$(jq_lower '.stack.crm.tool')"
CRM_PROPS="$(jq_raw '.stack.crm.properties_path')"
CRM_EXISTS="false"
CRM_DETAIL="slot not configured"
CRM_NOTES='[]'

case "${CRM_TOOL}" in
  "")
    CRM_EXISTS="false"; CRM_DETAIL="tool is null in spec"
    ;;
  hubspot)
    HS_TOKEN="$(security find-generic-password -s "${CLIENT_SLUG}-hubspot-token" -w 2>/dev/null || echo "")"
    if [[ -z "${HS_TOKEN}" ]]; then
      CRM_EXISTS="false"
      CRM_DETAIL="hubspot configured; missing keychain ${CLIENT_SLUG}-hubspot-token"
    else
      HTTP_OWN="$(curl --max-time 5 -s -o /dev/null -w '%{http_code}' \
        -H "Authorization: Bearer ${HS_TOKEN}" \
        "https://api.hubapi.com/crm/v3/owners" 2>/dev/null || echo "000")"
      if [[ "${HTTP_OWN}" == "200" ]]; then
        CRM_EXISTS="true"
        CRM_DETAIL="hubspot owners probe 200 (crm.objects.owners.read confirmed). schemas.contacts.write scope verified on first write attempt in Phase 4"
      else
        CRM_EXISTS="unknown"
        CRM_DETAIL="hubspot owners probe returned ${HTTP_OWN}"
      fi
    fi
    ;;
  pipedrive)
    PD_TOKEN="$(security find-generic-password -s "${CLIENT_SLUG}-pipedrive-token" -w 2>/dev/null || echo "")"
    PD_BASE="$(security find-generic-password -s "${CLIENT_SLUG}-pipedrive-base-url" -w 2>/dev/null || echo "")"
    if [[ -z "${PD_TOKEN}" || -z "${PD_BASE}" ]]; then
      CRM_EXISTS="false"
      CRM_DETAIL="pipedrive configured; missing keychain ${CLIENT_SLUG}-pipedrive-{token,base-url}"
      CRM_NOTES='["pipedrive base-url is per-company subdomain; user provides in Phase 3"]'
    else
      HTTP="$(curl --max-time 5 -s -o /dev/null -w '%{http_code}' \
        "${PD_BASE%/}/api/v1/users/me?api_token=${PD_TOKEN}" 2>/dev/null || echo "000")"
      if [[ "${HTTP}" == "200" ]]; then
        CRM_EXISTS="true"
        CRM_DETAIL="pipedrive users/me 200 at ${PD_BASE}"
      else
        CRM_EXISTS="unknown"
        CRM_DETAIL="pipedrive users/me returned ${HTTP}"
      fi
    fi
    ;;
  productive|custom|*)
    CRM_EXISTS="false"
    CRM_DETAIL="crm '${CRM_TOOL}' not in v1 ship scope; manual setup needed"
    ;;
esac

if [[ -z "${CRM_PROPS}" && "${CRM_TOOL}" != "" ]]; then
  if [[ "${CRM_NOTES}" == "[]" ]]; then
    CRM_NOTES='["properties_path is null in trace; no custom properties to create"]'
  fi
fi

# ---------- assemble output ----------
jq -n \
  --arg slug "${CLIENT_SLUG}" \
  --arg trace "${TRACE_PATH}" \
  --argjson bq_exists "$([[ "${BQ_EXISTS}" == "true" ]] && echo true || ([[ "${BQ_EXISTS}" == "false" ]] && echo false || echo '"unknown"'))" \
  --arg bq_detail "${BQ_DETAIL}" \
  --argjson bq_notes "${BQ_NOTES}" \
  --argjson orch_exists "$([[ "${ORCH_EXISTS}" == "true" ]] && echo true || ([[ "${ORCH_EXISTS}" == "false" ]] && echo false || echo '"unknown"'))" \
  --arg orch_detail "${ORCH_DETAIL}" \
  --argjson orch_notes "${ORCH_NOTES}" \
  --argjson enrich_exists "$([[ "${ENRICH_EXISTS}" == "true" ]] && echo true || ([[ "${ENRICH_EXISTS}" == "false" ]] && echo false || echo '"unknown"'))" \
  --arg enrich_detail "${ENRICH_DETAIL}" \
  --argjson enrich_notes "${ENRICH_NOTES}" \
  --argjson crm_exists "$([[ "${CRM_EXISTS}" == "true" ]] && echo true || ([[ "${CRM_EXISTS}" == "false" ]] && echo false || echo '"unknown"'))" \
  --arg crm_detail "${CRM_DETAIL}" \
  --argjson crm_notes "${CRM_NOTES}" \
  '{
    client_slug: $slug,
    trace_path: $trace,
    slots: {
      bigquery:     { exists: $bq_exists,     detail: $bq_detail,     notes: $bq_notes },
      orchestrator: { exists: $orch_exists,   detail: $orch_detail,   notes: $orch_notes },
      enrichment:   { exists: $enrich_exists, detail: $enrich_detail, notes: $enrich_notes },
      crm:          { exists: $crm_exists,    detail: $crm_detail,    notes: $crm_notes }
    }
  }'
