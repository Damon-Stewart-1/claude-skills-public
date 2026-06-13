#!/usr/bin/env bash
# setup-crm.sh
# Reads stack.crm from the v1 trace. v1 ships HubSpot and Pipedrive as
# worked paths; Productive / custom / null are inline stubs.
#
# Property shapes documented in references/crm-property-shapes.md.
#
# HubSpot endpoints (per api-cite-table.md):
#   GET  https://api.hubapi.com/crm/v3/owners           (probe + scope owners.read)
#   POST https://api.hubapi.com/crm/v3/properties/${object}  (write; scope schemas.${object}.write)
#
# Pipedrive endpoints:
#   GET  ${BASE}/api/v1/users/me                        (probe)
#   POST ${BASE}/api/v2/personFields                    (write contact field)
#   POST ${BASE}/api/v2/dealFields                      (write deal field)
# NOTE: probe is v1, writes are v2. Do not normalize.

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
  echo "setup-crm: --trace missing or unreadable" >&2
  echo "===SLOT_DONE===2"; exit 2
fi

if [[ "${ACTION}" == "skip" ]]; then
  echo "crm slot skipped per user choice"
  echo "===SLOT_DONE===0"; exit 0
fi

SLUG="$(jq -r '.client_slug // ""' "${TRACE}")"
TOOL="$(jq -r '.stack.crm.tool // ""' "${TRACE}" | tr '[:upper:]' '[:lower:]')"
PROPS_PATH="$(jq -r '.stack.crm.properties_path // ""' "${TRACE}")"

case "${TOOL}" in
  "")
    echo "crm: tool is null in spec; nothing to do"
    echo "===SLOT_DONE===0"; exit 0
    ;;
  productive|custom)
    echo "crm: manual setup needed for ${TOOL} (v1 ships as stub)"
    echo "===SLOT_DONE===0"; exit 0
    ;;
  hubspot|pipedrive)
    : # fall through
    ;;
  *)
    echo "crm: unrecognized tool '${TOOL}'; manual setup needed"
    echo "===SLOT_DONE===0"; exit 0
    ;;
esac

if [[ "${KC_CONFIRMED}" != "1" ]]; then
  echo "crm: --keychain-confirmed not set; user did not confirm in Phase 3"
  echo "===SLOT_DONE===4"; exit 4
fi

if [[ "${DRY_RUN:-0}" == "1" ]]; then
  case "${TOOL}" in
    hubspot)
      echo "[DRY_RUN] would read keychain: ${SLUG}-hubspot-token"
      echo "[DRY_RUN] would GET https://api.hubapi.com/crm/v3/owners (verify crm.objects.owners.read)"
      echo "[DRY_RUN] would probe scope crm.schemas.contacts.write before first property write"
      if [[ -z "${PROPS_PATH}" ]]; then
        echo "[DRY_RUN] properties_path is null; would echo 'hubspot ready for manual property design' and exit 0"
      else
        echo "[DRY_RUN] would parse ${PROPS_PATH} and POST each property to /crm/v3/properties/<object>"
      fi
      ;;
    pipedrive)
      echo "[DRY_RUN] would read keychain: ${SLUG}-pipedrive-token, ${SLUG}-pipedrive-base-url"
      echo "[DRY_RUN] would GET \${BASE}/api/v1/users/me (auth probe)"
      if [[ -z "${PROPS_PATH}" ]]; then
        echo "[DRY_RUN] properties_path is null; would echo 'pipedrive ready for manual property design' and exit 0"
      else
        echo "[DRY_RUN] would parse ${PROPS_PATH} and POST each property to /api/v2/{person,deal}Fields"
      fi
      ;;
  esac
  echo "===SLOT_DONE===0"; exit 0
fi

# Real path
case "${TOOL}" in
  hubspot)
    HS_TOKEN="$(security find-generic-password -s "${SLUG}-hubspot-token" -w 2>/dev/null || echo "")"
    if [[ -z "${HS_TOKEN}" ]]; then
      echo "crm: keychain ${SLUG}-hubspot-token missing; Phase 3 gate did not write"
      echo "===SLOT_DONE===4"; exit 4
    fi
    OWNERS_HTTP="$(curl --max-time 5 -s -o /dev/null -w '%{http_code}' \
      -H "Authorization: Bearer ${HS_TOKEN}" \
      "https://api.hubapi.com/crm/v3/owners" || echo "000")"
    if [[ "${OWNERS_HTTP}" != "200" ]]; then
      echo "hubspot owners probe returned ${OWNERS_HTTP}; token invalid OR missing crm.objects.owners.read"
      echo "===SLOT_DONE===5"; exit 5
    fi
    if [[ -z "${PROPS_PATH}" ]]; then
      echo "hubspot owners probe 200; no properties in spec, ready for manual property design"
      echo "===SLOT_DONE===0"; exit 0
    fi
    if [[ ! -f "${PROPS_PATH}" ]]; then
      echo "hubspot: properties_path ${PROPS_PATH} not found on disk"
      echo "===SLOT_DONE===6"; exit 6
    fi
    OBJECT="$(jq -r '.object // "contacts"' "${PROPS_PATH}")"
    COUNT=0
    while read -r prop; do
      [[ -z "${prop}" ]] && continue
      RES="$(echo "${prop}" | curl --max-time 10 -s -X POST \
        -H "Authorization: Bearer ${HS_TOKEN}" \
        -H "Content-Type: application/json" \
        --data-binary @- \
        "https://api.hubapi.com/crm/v3/properties/${OBJECT}" || echo '{}')"
      echo "hubspot create property response: ${RES}"
      COUNT=$((COUNT+1))
    done < <(jq -c '.properties[]' "${PROPS_PATH}")
    echo "hubspot: posted ${COUNT} property creation requests to /${OBJECT}"
    echo "===SLOT_DONE===0"; exit 0
    ;;
  pipedrive)
    PD_TOKEN="$(security find-generic-password -s "${SLUG}-pipedrive-token" -w 2>/dev/null || echo "")"
    PD_BASE="$(security find-generic-password -s "${SLUG}-pipedrive-base-url" -w 2>/dev/null || echo "")"
    if [[ -z "${PD_TOKEN}" || -z "${PD_BASE}" ]]; then
      echo "crm: pipedrive keychain entries missing; Phase 3 gate did not write"
      echo "===SLOT_DONE===4"; exit 4
    fi
    PROBE_HTTP="$(curl --max-time 5 -s -o /dev/null -w '%{http_code}' \
      "${PD_BASE%/}/api/v1/users/me?api_token=${PD_TOKEN}" || echo "000")"
    if [[ "${PROBE_HTTP}" != "200" ]]; then
      echo "pipedrive users/me returned ${PROBE_HTTP}"
      echo "===SLOT_DONE===5"; exit 5
    fi
    if [[ -z "${PROPS_PATH}" ]]; then
      echo "pipedrive probe 200; no properties in spec"
      echo "===SLOT_DONE===0"; exit 0
    fi
    if [[ ! -f "${PROPS_PATH}" ]]; then
      echo "pipedrive: properties_path ${PROPS_PATH} not found"
      echo "===SLOT_DONE===6"; exit 6
    fi
    OBJECT="$(jq -r '.object // "contacts"' "${PROPS_PATH}")"
    if [[ "${OBJECT}" == "deals" ]]; then
      ENDPOINT="dealFields"
    else
      ENDPOINT="personFields"
    fi
    COUNT=0
    while read -r prop; do
      [[ -z "${prop}" ]] && continue
      RES="$(echo "${prop}" | curl --max-time 10 -s -X POST \
        -H "Content-Type: application/json" \
        --data-binary @- \
        "${PD_BASE%/}/api/v2/${ENDPOINT}?api_token=${PD_TOKEN}" || echo '{}')"
      echo "pipedrive create field response: ${RES}"
      COUNT=$((COUNT+1))
    done < <(jq -c '.properties[]' "${PROPS_PATH}")
    echo "pipedrive: posted ${COUNT} field creation requests to /${ENDPOINT}"
    echo "===SLOT_DONE===0"; exit 0
    ;;
esac
