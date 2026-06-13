#!/usr/bin/env bash
# stage-vercel-files.sh <client_slug> <password> [--spec-path <path>]
#                                                [--rendered-html <path> | --auto-render]
# Expands templates into /tmp/<client_slug>-vercel-staging/. The deploy script
# copies these into the cloned repo. Staging in /tmp keeps the working tree
# clean until a known-good batch is ready.
#
# Substitution: envsubst with whitelist arg. JSON-safe values are pre-escaped
# via jq -Rs . (raw string to JSON string).
#
# Optional inputs:
#   --spec-path <path>      absolute path to the user's spec markdown. If
#                           supplied, copied into staging as docs/spec.md so
#                           the deployed repo's docs/spec.md reflects the
#                           real spec rather than the placeholder.
#   --rendered-html <path>  absolute path to a pre-rendered HTML file. If
#                           supplied, copied into staging as public/spec.html
#                           and pages/index.js will server-redirect to it.
#                           Wins over --auto-render if both are set.
#   --auto-render           dispatch ~/bin/render against --spec-path to
#                           generate the HTML, then route the same way. If
#                           render fails (script missing, exit non-zero, no
#                           output path parseable), emits a warning and falls
#                           back silently to markdown-pre rendering (the
#                           pages/index.js default branch).
#
# Honors DRY_RUN=1.

set -euo pipefail

CLIENT_SLUG="${1:?usage: stage-vercel-files.sh <client_slug> <password> [...]}"
PASSWORD="${2:?usage: stage-vercel-files.sh <client_slug> <password> [...]}"
shift 2

SPEC_PATH=""
RENDERED_HTML_PATH=""
AUTO_RENDER=0

while [ $# -gt 0 ]; do
  case "$1" in
    --spec-path)      SPEC_PATH="$2";          shift 2 ;;
    --rendered-html)  RENDERED_HTML_PATH="$2"; shift 2 ;;
    --auto-render)    AUTO_RENDER=1;           shift   ;;
    *) echo "ERROR: unknown arg: $1" >&2; exit 2 ;;
  esac
done

TEMPLATES_DIR="$(cd "$(dirname "$0")/../templates" && pwd)"
STAGING_DIR="/tmp/${CLIENT_SLUG}-vercel-staging"
DRY_RUN="${DRY_RUN:-0}"

# JSON-safe password (in case it contains quotes or backslashes).
PASSWORD_JSON=$(printf '%s' "${PASSWORD}" | jq -Rs .)

echo "==> stage-vercel-files.sh: ${CLIENT_SLUG} -> ${STAGING_DIR}"
[ -n "${SPEC_PATH}" ]          && echo "    spec markdown:  ${SPEC_PATH}"
[ -n "${RENDERED_HTML_PATH}" ] && echo "    rendered HTML:  ${RENDERED_HTML_PATH}"
[ "$AUTO_RENDER" = "1" ]       && echo "    auto-render:    on"

if [ "$AUTO_RENDER" = "1" ] && [ -n "${RENDERED_HTML_PATH}" ]; then
  echo "    note: --rendered-html wins over --auto-render"
fi

if [ "$AUTO_RENDER" = "1" ] && [ -z "${SPEC_PATH}" ]; then
  echo "ERROR: --auto-render requires --spec-path" >&2
  exit 2
fi

if [ "$DRY_RUN" = "1" ]; then
  echo "[DRY_RUN] would mkdir -p ${STAGING_DIR}"
  echo "[DRY_RUN] would expand middleware.js.tpl, pages-bundle.tpl, package.json.tpl"
  echo "[DRY_RUN] would substitute CLIENT_SLUG=${CLIENT_SLUG} (password redacted)"
  [ -n "${SPEC_PATH}" ]          && echo "[DRY_RUN] would cp ${SPEC_PATH} ${STAGING_DIR}/docs/spec.md"
  [ -n "${RENDERED_HTML_PATH}" ] && echo "[DRY_RUN] would cp ${RENDERED_HTML_PATH} ${STAGING_DIR}/public/spec.html"
  if [ "$AUTO_RENDER" = "1" ] && [ -z "${RENDERED_HTML_PATH}" ]; then
    echo "[DRY_RUN] would invoke ~/bin/render --client ${SPEC_PATH}, parse output path, cp to ${STAGING_DIR}/public/spec.html"
  fi
  exit 0
fi

rm -rf "${STAGING_DIR}"
mkdir -p "${STAGING_DIR}/pages/api"

# Expand a single template via envsubst. Only ${CLIENT_SLUG}, ${PASSWORD}, and
# ${PASSWORD_JSON} are substituted; backticks and other shell metachars in the
# templates pass through unchanged. (bash heredoc would interpret backticks as
# command substitution and break on markdown content.)
expand() {
  local tpl="$1"
  CLIENT_SLUG="${CLIENT_SLUG}" \
  PASSWORD="${PASSWORD}" \
  PASSWORD_JSON="${PASSWORD_JSON}" \
  envsubst '${CLIENT_SLUG} ${PASSWORD} ${PASSWORD_JSON}' < "${tpl}"
}

# middleware.js (single file).
expand "${TEMPLATES_DIR}/middleware.js.tpl" > "${STAGING_DIR}/middleware.js"

# package.json (single file).
expand "${TEMPLATES_DIR}/package.json.tpl" > "${STAGING_DIR}/package.json"

# pages-bundle.tpl is a multi-file bundle with ===FILE: <path>=== markers.
EXPANDED_PAGES=$(expand "${TEMPLATES_DIR}/pages-bundle.tpl")
echo "${EXPANDED_PAGES}" | awk -v dest="${STAGING_DIR}" '
  /^===FILE: / {
    if (current_file != "") close(current_file)
    path = $2
    gsub(/===/, "", path)
    current_file = dest "/" path
    # Ensure parent dir exists.
    cmd = "mkdir -p \"" dest "/" path "\""
    sub(/\/[^\/]+$/, "", cmd)
    cmd = cmd "\""
    system("mkdir -p \"$(dirname \\\"" current_file "\\\")\"")
    next
  }
  current_file != "" { print > current_file }
'

# Copy real spec markdown into staging if supplied. Overwrites the placeholder
# spec.md from create-repo.sh's repo-root-files.tpl expansion.
if [ -n "${SPEC_PATH}" ]; then
  if [ ! -f "${SPEC_PATH}" ]; then
    echo "ERROR: spec markdown not found: ${SPEC_PATH}" >&2
    exit 1
  fi
  mkdir -p "${STAGING_DIR}/docs"
  cp "${SPEC_PATH}" "${STAGING_DIR}/docs/spec.md"
fi

# Resolve final HTML path: explicit > auto-render > none.
FINAL_HTML_PATH=""

if [ -n "${RENDERED_HTML_PATH}" ]; then
  if [ ! -f "${RENDERED_HTML_PATH}" ]; then
    echo "ERROR: rendered HTML not found: ${RENDERED_HTML_PATH}" >&2
    exit 1
  fi
  FINAL_HTML_PATH="${RENDERED_HTML_PATH}"
elif [ "$AUTO_RENDER" = "1" ]; then
  # Dispatch ~/bin/render --client against the spec markdown. --client mode
  # produces the print-ready EI brand treatment (Power Pink left-border TL;DR,
  # @media print rules, `details[open]`), which is the right look for an
  # internal/partner-share spec. Output path is captured from stdout.
  RENDER_BIN="${HOME}/bin/render"
  if [ ! -x "${RENDER_BIN}" ]; then
    echo "WARNING: ${RENDER_BIN} not executable; falling back to markdown-pre rendering." >&2
  else
    echo "==> auto-render: invoking ${RENDER_BIN} --client ${SPEC_PATH}"
    RENDER_LOG=$(mktemp -t stage-render.XXXXXX)
    if "${RENDER_BIN}" --client "${SPEC_PATH}" >"${RENDER_LOG}" 2>&1; then
      AUTO_HTML=$(grep -oE '/[^ ]+\.html' "${RENDER_LOG}" | tail -1 || true)
      if [ -n "${AUTO_HTML}" ] && [ -f "${AUTO_HTML}" ]; then
        FINAL_HTML_PATH="${AUTO_HTML}"
        echo "    captured: ${FINAL_HTML_PATH}"
      else
        echo "WARNING: render exited 0 but no output HTML path parsed; falling back to markdown-pre." >&2
        sed 's|^|    [render] |' "${RENDER_LOG}" >&2 || true
      fi
    else
      echo "WARNING: ${RENDER_BIN} failed; falling back to markdown-pre rendering." >&2
      sed 's|^|    [render] |' "${RENDER_LOG}" >&2 || true
    fi
    rm -f "${RENDER_LOG}"
  fi
fi

# Route the final HTML to public/spec.html so pages/index.js detects and
# server-redirects. If FINAL_HTML_PATH is empty, the deployed page falls back
# to markdown-pre rendering of docs/spec.md.
if [ -n "${FINAL_HTML_PATH}" ]; then
  mkdir -p "${STAGING_DIR}/public"
  cp "${FINAL_HTML_PATH}" "${STAGING_DIR}/public/spec.html"
fi

# Emit the resolved HTML path on a final dedicated line so callers (deploy.sh,
# the skill main turn) can parse it for the JSON trace. Empty if fallback.
echo "==> staged files:"
find "${STAGING_DIR}" -type f | sed 's|^|  |'
echo "RESOLVED_HTML_PATH=${FINAL_HTML_PATH}"
