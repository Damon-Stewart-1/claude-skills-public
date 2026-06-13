#!/usr/bin/env bash
# deploy.sh <client_slug> <repo_suffix> <password>
# Copies staged Vercel files into the cloned repo, commits, pushes, links
# Vercel under earned-impact-fka-amp-local, adds SITE_PASSWORD via the
# env-guard-safe temp-file pattern, deploys to production, runs verify curls.
#
# Honors DRY_RUN=1.

set -euo pipefail

CLIENT_SLUG="${1:?usage: deploy.sh <client_slug> <repo_suffix> <password>}"
REPO_SUFFIX="${2:?usage: deploy.sh <client_slug> <repo_suffix> <password>}"
PASSWORD="${3:?usage: deploy.sh <client_slug> <repo_suffix> <password>}"
ORG="Earned-Impact"
REPO_NAME="${CLIENT_SLUG}-${REPO_SUFFIX}"
FULL_REPO="${ORG}/${REPO_NAME}"
VERCEL_SCOPE="earned-impact-fka-amp-local"
STAGING_DIR="/tmp/${CLIENT_SLUG}-vercel-staging"
WORK_DIR_GLOB="/tmp/${REPO_NAME}-create-*"
DRY_RUN="${DRY_RUN:-0}"
PW_FILE="/tmp/${CLIENT_SLUG}-pw.txt"

echo "==> deploy.sh: ${FULL_REPO} on ${VERCEL_SCOPE}"

if [ "$DRY_RUN" = "1" ]; then
  echo "[DRY_RUN] would cd into work dir matching ${WORK_DIR_GLOB}"
  echo "[DRY_RUN] would cp -r ${STAGING_DIR}/* ."
  echo "[DRY_RUN] would commit + push Vercel scaffolding"
  echo "[DRY_RUN] would vercel link --scope ${VERCEL_SCOPE}"
  echo "[DRY_RUN] would write password to ${PW_FILE}, pipe into vercel env add SITE_PASSWORD production, rm ${PW_FILE}"
  echo "[DRY_RUN] would vercel --prod"
  echo "[DRY_RUN] would curl-verify 302/401 without cookie, 200 with cookie"
  exit 0
fi

# Locate the work dir created by create-repo.sh.
WORK_DIR=$(ls -dt ${WORK_DIR_GLOB} 2>/dev/null | head -1 || true)
if [ -z "${WORK_DIR}" ] || [ ! -d "${WORK_DIR}" ]; then
  echo "ERROR: no work dir found matching ${WORK_DIR_GLOB}" >&2
  echo "Run create-repo.sh first or clone the repo into a fresh /tmp dir." >&2
  exit 1
fi

cd "${WORK_DIR}"

# Copy staged Vercel files into the repo.
if [ ! -d "${STAGING_DIR}" ]; then
  echo "ERROR: staging dir ${STAGING_DIR} not found. Run stage-vercel-files.sh first." >&2
  exit 1
fi
cp -r "${STAGING_DIR}/." .

# Commit + push.
git add -A
git commit -q -m "Add Vercel scaffolding (middleware password gate, pages)"
git push -q origin main

# Link Vercel. The --yes flag avoids the interactive prompt.
vercel link --yes --scope "${VERCEL_SCOPE}" --project "${REPO_NAME}" >/dev/null

# Add SITE_PASSWORD via env-guard-safe temp-file pattern.
# Reason: env-guard.sh blocks `vercel env add NAME production` when the password
# appears on the command line or in a heredoc string. stdin redirection from a
# file is allowed. Delete the temp file after.
umask 077
printf '%s' "${PASSWORD}" > "${PW_FILE}"
vercel env add SITE_PASSWORD production --scope "${VERCEL_SCOPE}" < "${PW_FILE}"
rm -f "${PW_FILE}"

# Deploy.
DEPLOY_URL=$(vercel --prod --scope "${VERCEL_SCOPE}" --yes 2>&1 | grep -oE 'https://[^ ]+\.vercel\.app' | tail -1)
if [ -z "${DEPLOY_URL}" ]; then
  echo "ERROR: could not parse deploy URL from vercel output" >&2
  exit 1
fi

echo "==> deployed: ${DEPLOY_URL}"

# Verify the gate. Two GET checks (not HEAD).
# Without cookie: expect 302 (redirect to /login) or 401.
NO_COOKIE_CODE=$(curl -s -o /dev/null -w '%{http_code}\n' "${DEPLOY_URL}/")
echo "==> no-cookie HTTP code: ${NO_COOKIE_CODE}"
case "${NO_COOKIE_CODE}" in
  302|401|403) echo "    gate is working (request blocked or redirected)" ;;
  *)           echo "    WARNING: expected 302/401/403, got ${NO_COOKIE_CODE}" ;;
esac

# With cookie: expect 200.
WITH_COOKIE_CODE=$(curl -s -o /dev/null -w '%{http_code}\n' \
  -H "Cookie: auth=${PASSWORD}" "${DEPLOY_URL}/")
echo "==> with-cookie HTTP code: ${WITH_COOKIE_CODE}"
case "${WITH_COOKIE_CODE}" in
  200) echo "    cookie auth works" ;;
  *)   echo "    WARNING: expected 200 with cookie, got ${WITH_COOKIE_CODE}" ;;
esac

# Emit JSON trace for v2 (spec-implementation-setup) to consume.
# DRY_RUN propagates via env (the trace script reads ${DRY_RUN:-0}).
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
SPEC_ABS_PATH="${WORK_DIR}/docs/spec.md"
# If stage-vercel-files.sh dropped a rendered HTML in staging, record its
# absolute path in the trace. Null when the deploy fell back to markdown-pre.
STAGED_HTML="${STAGING_DIR}/public/spec.html"
TRACE_ARGS=("${CLIENT_SLUG}" "${SPEC_ABS_PATH}" "${DEPLOY_URL}" "${FULL_REPO}")
if [ -f "${STAGED_HTML}" ]; then
  TRACE_ARGS+=(--rendered-html-path "${STAGED_HTML}")
fi
if [ -f "${SPEC_ABS_PATH}" ]; then
  TRACE_FILE=$(bash "${SCRIPT_DIR}/emit-trace.sh" "${TRACE_ARGS[@]}")
  echo "==> JSON trace: ${TRACE_FILE}"
else
  echo "WARNING: no docs/spec.md in work dir; skipping JSON trace emit." >&2
fi

echo ""
echo "==> SUMMARY"
echo "    Repo: https://github.com/${FULL_REPO}"
echo "    Render: ${DEPLOY_URL}"
echo "    Password: ${PASSWORD}"
