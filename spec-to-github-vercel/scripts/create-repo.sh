#!/usr/bin/env bash
# create-repo.sh <client_slug> <repo_suffix>
# Creates a private GitHub repo under Earned-Impact, scaffolds the directory
# layout, installs a git pre-push warning hook, applies branch protection,
# and pushes the initial commit on main.
#
# Idempotency: if the repo already exists, exits with code 10 and a message
# telling the caller to choose --reuse or --delete-rebuild. The caller (the
# skill main turn) handles the 3-option menu.
#
# Honors DRY_RUN=1: prints actions, exits 0 without side effects.
#
# Required env: gh auth status must report Earned-Impact org access.

set -euo pipefail

CLIENT_SLUG="${1:?usage: create-repo.sh <client_slug> <repo_suffix>}"
REPO_SUFFIX="${2:?usage: create-repo.sh <client_slug> <repo_suffix>}"
ORG="Earned-Impact"
REPO_NAME="${CLIENT_SLUG}-${REPO_SUFFIX}"
FULL_REPO="${ORG}/${REPO_NAME}"
TEMPLATES_DIR="$(cd "$(dirname "$0")/../templates" && pwd)"
DRY_RUN="${DRY_RUN:-0}"

dry() {
  if [ "$DRY_RUN" = "1" ]; then
    echo "[DRY_RUN] $*"
    return 0
  fi
  return 1
}

run() {
  if dry "$*"; then return 0; fi
  eval "$@"
}

echo "==> create-repo.sh: ${FULL_REPO}"

# Idempotency precheck: does the repo already exist?
if [ "$DRY_RUN" = "1" ]; then
  echo "[DRY_RUN] gh api /repos/${FULL_REPO} --silent"
  echo "[DRY_RUN] would scaffold repo, install pre-push hook, apply branch protection, push initial commit"
  exit 0
fi

if gh api "/repos/${FULL_REPO}" --silent 2>/dev/null; then
  echo "ERROR: repo ${FULL_REPO} already exists." >&2
  echo "Caller must surface the 3-option menu (abort / use-existing / delete-and-rebuild)." >&2
  exit 10
fi

# Create the repo.
gh repo create "${FULL_REPO}" --private --description "Spec render for ${CLIENT_SLUG}" --clone=false

# Stage a working directory in /tmp and scaffold.
WORK_DIR="/tmp/${REPO_NAME}-create-$$"
mkdir -p "${WORK_DIR}"
cd "${WORK_DIR}"
git init -q
git checkout -q -b main

# Expand repo-root templates into the work dir.
# repo-root-files.tpl uses ===FILE: path=== markers; split it out.
TPL="${TEMPLATES_DIR}/repo-root-files.tpl"
if [ ! -f "${TPL}" ]; then
  echo "ERROR: missing template ${TPL}" >&2
  exit 1
fi

# Substitution via envsubst (only expands ${VAR} references; backticks and
# other shell metachars are passed through unchanged). bash heredoc expansion
# would interpret backticks in markdown as command substitution and fail.
EXPANDED=$(CLIENT_SLUG="${CLIENT_SLUG}" REPO_NAME="${REPO_NAME}" ORG="${ORG}" \
  envsubst '${CLIENT_SLUG} ${REPO_NAME} ${ORG}' < "${TPL}")

# Pre-create parent dirs for all ===FILE: paths so awk can open them.
echo "${EXPANDED}" | grep -E '^===FILE: ' | while read -r marker; do
  path=$(echo "$marker" | sed -E 's/^===FILE: (.*)===$/\1/')
  dir=$(dirname "$path")
  [ "$dir" != "." ] && mkdir -p "$dir"
done

# Split expanded text on ===FILE: markers.
echo "${EXPANDED}" | awk '
  /^===FILE: / {
    if (current_file != "") close(current_file)
    current_file = $2
    gsub(/===/, "", current_file)
    next
  }
  current_file != "" { print > current_file }
'

# Install git pre-push hook (HTML drift warning).
mkdir -p .git/hooks
cp "${TEMPLATES_DIR}/git-pre-push.tpl" .git/hooks/pre-push
chmod +x .git/hooks/pre-push

# Initial commit.
git add -A
git -c user.email="$(git config --get user.email)" \
    -c user.name="$(git config --get user.name || echo 'Damon')" \
    commit -q -m "Initial scaffold for ${REPO_NAME}"

# Push to GitHub. Use https remote so gh auth carries.
git remote add origin "https://github.com/${FULL_REPO}.git"
git push -q -u origin main

# Apply branch protection. Use --input - JSON form per gh api typing rule
# (booleans and nested objects don't survive -f flags).
gh api -X PUT "/repos/${FULL_REPO}/branches/main/protection" \
  --input - <<'PROTECTION_JSON'
{
  "required_status_checks": null,
  "enforce_admins": false,
  "required_pull_request_reviews": null,
  "restrictions": null,
  "allow_force_pushes": false,
  "allow_deletions": false
}
PROTECTION_JSON

echo "==> created ${FULL_REPO} with main protected"
echo "==> work dir: ${WORK_DIR} (left in place for deploy.sh)"
