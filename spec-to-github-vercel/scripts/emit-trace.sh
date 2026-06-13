#!/usr/bin/env bash
# emit-trace.sh
#
# Two invocation modes:
#
# 1. POSITIONAL (called from deploy.sh at end of normal flow):
#    emit-trace.sh <client-slug> <spec-path> <deploy-url> <repo> [--rendered-html-path <path>]
#
# 2. NAMED FLAGS (retroactive, called standalone via --trace-only):
#    emit-trace.sh --trace-only \
#        --client-slug <slug> \
#        --repo <Earned-Impact/repo-name> \
#        --spec-source <absolute-path-to-spec.md> \
#        [--deploy-url <url>] \
#        [--rendered-html-path <path>]
#
#    If --deploy-url is omitted, the script discovers it via gh API (canonical)
#    and cross-checks with vercel CLI. Disagreement is surfaced to stderr;
#    the script exits non-zero rather than silently picking one.
#
#    --rendered-html-path records the source HTML file shipped to public/spec.html
#    in the deployed repo. Null is acceptable (markdown-pre fallback).
#
# Vendor-token grep against the spec markdown. Writes JSON to:
#   ~/Claude-Stuff/spec-implementations/<slug>-YYYY-MM-DD.json
#
# Lossy-by-design: if a slot's primary regex misses, that slot stays null.
# v2 (spec-implementation-setup) is the reconciliation layer, not this script.
#
# Zoho is blocklisted from all slots (user standing rule).
#
# Honors DRY_RUN=1: prints would-be JSON to stdout, does not write the file.

set -euo pipefail

VERCEL_SCOPE="earned-impact-fka-amp-local"
OUTPUT_DIR="${HOME}/Claude-Stuff/spec-implementations"
DRY_RUN="${DRY_RUN:-0}"

# ---------- Arg parsing ----------

TRACE_ONLY=0
CLIENT_SLUG=""
SPEC_PATH=""
DEPLOY_URL=""
REPO=""
RENDERED_HTML_PATH=""

if [ "${1:-}" = "--trace-only" ]; then
  TRACE_ONLY=1
  shift
  while [ $# -gt 0 ]; do
    case "$1" in
      --client-slug)         CLIENT_SLUG="$2";        shift 2 ;;
      --repo)                REPO="$2";               shift 2 ;;
      --spec-source)         SPEC_PATH="$2";          shift 2 ;;
      --deploy-url)          DEPLOY_URL="$2";         shift 2 ;;
      --rendered-html-path)  RENDERED_HTML_PATH="$2"; shift 2 ;;
      *) echo "ERROR: unknown flag: $1" >&2; exit 2 ;;
    esac
  done
else
  # Positional mode (from deploy.sh).
  CLIENT_SLUG="${1:?usage: emit-trace.sh <client-slug> <spec-path> <deploy-url> <repo> [--rendered-html-path <path>]}"
  SPEC_PATH="${2:?usage: emit-trace.sh <client-slug> <spec-path> <deploy-url> <repo> [--rendered-html-path <path>]}"
  DEPLOY_URL="${3:?usage: emit-trace.sh <client-slug> <spec-path> <deploy-url> <repo> [--rendered-html-path <path>]}"
  REPO="${4:?usage: emit-trace.sh <client-slug> <spec-path> <deploy-url> <repo> [--rendered-html-path <path>]}"
  shift 4
  while [ $# -gt 0 ]; do
    case "$1" in
      --rendered-html-path)  RENDERED_HTML_PATH="$2"; shift 2 ;;
      *) echo "ERROR: unknown trailing flag: $1" >&2; exit 2 ;;
    esac
  done
fi

# Required-arg gate (both modes).
if [ -z "$CLIENT_SLUG" ] || [ -z "$SPEC_PATH" ] || [ -z "$REPO" ]; then
  echo "ERROR: --client-slug, --spec-source, and --repo are required" >&2
  exit 2
fi

if [ ! -f "$SPEC_PATH" ]; then
  echo "ERROR: spec file not found: $SPEC_PATH" >&2
  exit 2
fi

# ---------- Deploy URL discovery (--trace-only path only) ----------

if [ "$TRACE_ONLY" = "1" ] && [ -z "$DEPLOY_URL" ]; then
  # Two-source discovery:
  #
  # 1. GitHub (canonical existence-check): confirm the repo has at least one
  #    successful Production deployment. gh deployment URLs are per-SHA and
  #    immutable, so they are NOT the user-facing URL, only proof-of-existence.
  #
  # 2. Vercel project ls (canonical user-facing URL): the production alias
  #    (e.g. https://trychad-waterfall.vercel.app), the URL Cole/SuFen visit.
  #
  # 3. Vercel ls (cross-check): the most-recent deployment URL. We compare its
  #    project subdomain prefix against the alias to confirm both point at the
  #    same project. Disagreement is surfaced rather than silently chosen.
  REPO_NAME="${REPO#*/}"

  # 1. gh canonical existence check.
  GH_DEPLOY_STATE=$(gh api "/repos/${REPO}/deployments?environment=Production&per_page=1" \
    --jq '.[0].id // empty' 2>/dev/null || true)
  if [ -z "$GH_DEPLOY_STATE" ]; then
    echo "ERROR: gh API reports no Production deployment for ${REPO}." >&2
    echo "  Pass --deploy-url explicitly if the repo is deployed via a non-GitHub path." >&2
    exit 3
  fi

  # 2. Vercel canonical alias.
  # Note: vercel CLI prints listings to stderr, not stdout. Merge before parse.
  VERCEL_ALIAS=$(vercel project ls --scope "${VERCEL_SCOPE}" 2>&1 \
    | awk -v name="${REPO_NAME}" '$1 == name {print $2; exit}')

  # 3. Vercel most-recent deployment (cross-check the project matches).
  VERCEL_RECENT=$(vercel ls --scope "${VERCEL_SCOPE}" 2>&1 \
    | grep -i "${VERCEL_SCOPE}/${REPO_NAME} " \
    | grep -oE 'https://[^ ]+\.vercel\.app' \
    | head -1 || true)

  if [ -z "$VERCEL_ALIAS" ]; then
    echo "ERROR: vercel project ls returned no production alias for ${REPO_NAME}." >&2
    echo "  gh confirms a deployment exists. Pass --deploy-url explicitly." >&2
    exit 3
  fi

  # Cross-check: does the most-recent deployment subdomain prefix-match the
  # alias's subdomain? The alias is e.g. trychad-waterfall.vercel.app;
  # the recent deploy is e.g. trychad-waterfall-kyz9jvlx2-<team>.vercel.app.
  if [ -n "$VERCEL_RECENT" ]; then
    ALIAS_HOST=$(echo "$VERCEL_ALIAS" | sed -E 's|^https?://([^.]+)\..*|\1|')
    RECENT_HOST=$(echo "$VERCEL_RECENT" | sed -E 's|^https?://([^.]+)\..*|\1|')
    case "$RECENT_HOST" in
      "${ALIAS_HOST}"*) : ;;  # prefix-match, good
      *)
        echo "ERROR: vercel project alias and most-recent deployment disagree on project name." >&2
        echo "  alias:     $VERCEL_ALIAS" >&2
        echo "  most recent: $VERCEL_RECENT" >&2
        echo "  Pass --deploy-url explicitly to resolve." >&2
        exit 3
        ;;
    esac
  fi

  DEPLOY_URL="$VERCEL_ALIAS"
  echo "deploy_url discovered: $DEPLOY_URL (gh confirmed Production deploy; vercel project alias canonical; vercel ls cross-check passed)" >&2
fi

# ---------- Vendor-token grep ----------

SPEC_CONTENT=$(cat "$SPEC_PATH")

# Helper: case-insensitive whole-word grep against $SPEC_CONTENT, returns 0/1.
has_token() {
  printf '%s' "$SPEC_CONTENT" | grep -iqE "\\b$1\\b"
}

# --- BigQuery slot ---
BQ_PROJECT="null"
BQ_DATASET="null"
BQ_DDL_PATH="null"

if has_token "BigQuery" || printf '%s' "$SPEC_CONTENT" | grep -iqE 'bq dataset|GCP project'; then
  # Try to extract a project ID from common patterns:
  #   chad-production-379416.trychad_outbound
  #   project: chad-production-379416
  #   `chad-production-379416.trychad_outbound`
  PROJ_MATCH=$(printf '%s' "$SPEC_CONTENT" \
    | grep -oE '[a-z][a-z0-9-]{5,}-[0-9]{4,}\.[a-z_][a-z0-9_]+' \
    | head -1 || true)
  if [ -n "$PROJ_MATCH" ]; then
    BQ_PROJECT="${PROJ_MATCH%%.*}"
    BQ_DATASET="${PROJ_MATCH##*.}"
  fi
fi

# --- Orchestrator slot ---
ORCH_TOOL="null"
ORCH_WORKFLOW="null"

for tok in n8n Clay Make Zapier "Pipedrive workflow" "Hubspot workflow"; do
  if printf '%s' "$SPEC_CONTENT" | grep -iqE "\\b${tok}\\b"; then
    # Lowercase the tool name for the JSON value.
    ORCH_TOOL=$(printf '%s' "$tok" | tr '[:upper:]' '[:lower:]' | tr -d ' ')
    break
  fi
done

# --- Enrichment slot ---
WATERFALL_ORCH="null"
SUPPLEMENTARY="[]"
MANUAL_LAST_RESORT="null"

if has_token "FullEnrich"; then
  WATERFALL_ORCH='"FullEnrich"'
fi

SUPP_ITEMS=()
for tok in Apollo Lusha Hunter ZoomInfo Clearbit Apify; do
  if has_token "$tok"; then
    SUPP_ITEMS+=("\"$tok\"")
  fi
done
if [ ${#SUPP_ITEMS[@]} -gt 0 ]; then
  SUPPLEMENTARY="[$(IFS=,; echo "${SUPP_ITEMS[*]}")]"
fi

# Manual last resort: Lusha within 50 chars of "manual" or "last resort"?
if printf '%s' "$SPEC_CONTENT" | grep -iqE 'Lusha.{0,50}(manual|last resort)|^.{0,50}(manual|last resort).{0,50}Lusha'; then
  MANUAL_LAST_RESORT='"Lusha"'
fi

# --- CRM slot ---
CRM_TOOL="null"
CRM_PROPS_PATH="null"

for tok in HubSpot Pipedrive Salesforce; do
  if has_token "$tok"; then
    CRM_TOOL=$(printf '"%s"' "$(printf '%s' "$tok" | tr '[:upper:]' '[:lower:]')")
    break
  fi
done

# --- Zoho blocklist (defense-in-depth; should be unreachable above) ---
if printf '%s' "$WATERFALL_ORCH$SUPPLEMENTARY$MANUAL_LAST_RESORT$CRM_TOOL$ORCH_TOOL" \
   | grep -iq zoho; then
  echo "ERROR: Zoho appeared in emit output. This is a standing user-rule violation." >&2
  exit 4
fi

# ---------- Build JSON ----------

DATE_STAMP=$(date +%Y-%m-%d)
ISO_NOW=$(date -u +%Y-%m-%dT%H:%M:%SZ)
OUTPUT_FILE="${OUTPUT_DIR}/${CLIENT_SLUG}-${DATE_STAMP}.json"

# Helper: JSON-escape a value or emit "null".
json_val() {
  if [ "$1" = "null" ] || [ -z "$1" ]; then
    echo "null"
  else
    printf '%s' "$1" | jq -Rs .
  fi
}

JSON_BODY=$(cat <<EOF
{
  "client_slug": $(json_val "$CLIENT_SLUG"),
  "spec_source": $(json_val "$SPEC_PATH"),
  "rendered_html_path": $(json_val "$RENDERED_HTML_PATH"),
  "deploy_url": $(json_val "$DEPLOY_URL"),
  "repo": $(json_val "$REPO"),
  "deployed_at": $(json_val "$ISO_NOW"),
  "stack": {
    "bigquery": {
      "project": $(json_val "$BQ_PROJECT"),
      "dataset": $(json_val "$BQ_DATASET"),
      "ddl_path": $(json_val "$BQ_DDL_PATH")
    },
    "orchestrator": {
      "tool": $(json_val "$ORCH_TOOL"),
      "workflow_path": $(json_val "$ORCH_WORKFLOW")
    },
    "enrichment": {
      "waterfall_orchestrator": ${WATERFALL_ORCH},
      "supplementary": ${SUPPLEMENTARY},
      "manual_last_resort": ${MANUAL_LAST_RESORT}
    },
    "crm": {
      "tool": ${CRM_TOOL},
      "properties_path": $(json_val "$CRM_PROPS_PATH")
    }
  }
}
EOF
)

# Validate the JSON parses.
if ! printf '%s' "$JSON_BODY" | jq -e . >/dev/null 2>&1; then
  echo "ERROR: emitted JSON does not parse." >&2
  printf '%s\n' "$JSON_BODY" >&2
  exit 5
fi

# ---------- Write (or dry-run print) ----------

if [ "$DRY_RUN" = "1" ]; then
  echo "[DRY_RUN] would write to: $OUTPUT_FILE"
  echo "[DRY_RUN] JSON content:"
  printf '%s\n' "$JSON_BODY"
  exit 0
fi

mkdir -p "$OUTPUT_DIR"
printf '%s\n' "$JSON_BODY" > "$OUTPUT_FILE"

echo "$OUTPUT_FILE"
