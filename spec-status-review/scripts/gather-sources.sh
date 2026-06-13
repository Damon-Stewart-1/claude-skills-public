#!/usr/bin/env bash
# gather-sources.sh <client_slug> [--since 100h] [--skip-live] [--spec-path <path>]
#                                 [--bq-project <id>] [--bq-dataset <name>]
#
# Phase A of the spec-status-review pipeline. Reads the spec markdown, queries
# GitHub for the matching client repo, optionally queries the named BigQuery
# project plus dataset, and writes a JSON intermediate to:
#
#   /tmp/spec-status-<slug>-<date>/sources.json
#
# Read-only. No writes to client systems. No spec edits.
#
# Honors DRY_RUN=1: prints actions, exits 0 without side effects.

set -euo pipefail

CLIENT_SLUG="${1:?usage: gather-sources.sh <client_slug> [--since 100h] [--skip-live]}"
shift

SINCE="100h"
SKIP_LIVE=0
SPEC_PATH=""
BQ_PROJECT=""
BQ_DATASET=""

while [ $# -gt 0 ]; do
  case "$1" in
    --since)       SINCE="$2";       shift 2 ;;
    --skip-live)   SKIP_LIVE=1;      shift   ;;
    --spec-path)   SPEC_PATH="$2";   shift 2 ;;
    --bq-project)  BQ_PROJECT="$2";  shift 2 ;;
    --bq-dataset)  BQ_DATASET="$2";  shift 2 ;;
    *) echo "ERROR: unknown arg: $1" >&2; exit 2 ;;
  esac
done

DRY_RUN="${DRY_RUN:-0}"
DATE_STAMP=$(date +%Y-%m-%d)
WORK_DIR="/tmp/spec-status-${CLIENT_SLUG}-${DATE_STAMP}"
ORG="Earned-Impact"
REPO_NAME="client-${CLIENT_SLUG}"
FULL_REPO="${ORG}/${REPO_NAME}"

# Convert --since to ISO 8601 timestamp. Supports Nh (hours), Nd (days).
# macOS BSD date syntax differs from GNU; we use -v.
case "$SINCE" in
  *h) SINCE_HOURS="${SINCE%h}"; SINCE_ISO=$(date -u -v-"${SINCE_HOURS}"H +%Y-%m-%dT%H:%M:%SZ) ;;
  *d) SINCE_DAYS="${SINCE%d}";  SINCE_ISO=$(date -u -v-"${SINCE_DAYS}"d  +%Y-%m-%dT%H:%M:%SZ) ;;
  *)  echo "ERROR: --since must look like 100h or 7d (got: $SINCE)" >&2; exit 2 ;;
esac

echo "==> gather-sources.sh: ${CLIENT_SLUG}"
echo "    since:   ${SINCE} (${SINCE_ISO})"
echo "    repo:    ${FULL_REPO}"
echo "    workdir: ${WORK_DIR}"

if [ "$DRY_RUN" = "1" ]; then
  echo "[DRY_RUN] would mkdir -p ${WORK_DIR}"
  echo "[DRY_RUN] would auto-discover spec at ~/.claude/plans/${CLIENT_SLUG}-spec-*.md"
  echo "[DRY_RUN] would gh api /repos/${FULL_REPO} for repo metadata"
  echo "[DRY_RUN] would gh api commits/PRs/issues since ${SINCE_ISO}"
  [ "$SKIP_LIVE" = "0" ] && echo "[DRY_RUN] would bq ls + bq show for live system"
  echo "[DRY_RUN] would write ${WORK_DIR}/sources.json"
  exit 0
fi

mkdir -p "${WORK_DIR}"

# ---------- 1. Pre-flight identity checks ----------

if ! gh auth status >/dev/null 2>&1; then
  echo "ERROR: gh auth status failed. Run gh auth login first." >&2
  exit 3
fi

GH_USER=$(gh api /user --jq '.login' 2>/dev/null || echo "unknown")
echo "    gh user: ${GH_USER}"

GCLOUD_ACCOUNT=""
if [ "$SKIP_LIVE" = "0" ]; then
  GCLOUD_ACCOUNT=$(gcloud auth list --filter='status:ACTIVE' --format='value(account)' 2>/dev/null | head -1)
  if [ -z "$GCLOUD_ACCOUNT" ]; then
    echo "ERROR: no active gcloud account. Run gcloud auth login or pass --skip-live." >&2
    exit 3
  fi
  echo "    gcloud:  ${GCLOUD_ACCOUNT}"
fi

# ---------- 2. Locate spec file ----------

if [ -z "$SPEC_PATH" ]; then
  SPEC_PATH=$(ls -t "${HOME}/.claude/plans/${CLIENT_SLUG}-spec-"*.md 2>/dev/null | grep -v backup | head -1 || true)
fi

if [ -z "$SPEC_PATH" ] || [ ! -f "$SPEC_PATH" ]; then
  echo "ERROR: no spec found at ~/.claude/plans/${CLIENT_SLUG}-spec-*.md" >&2
  echo "  Pass --spec-path <path> explicitly if the spec lives elsewhere." >&2
  exit 3
fi

echo "    spec:    ${SPEC_PATH}"

# Parse frontmatter (content between the first two `---` lines).
FRONTMATTER=$(awk '/^---$/{c++; next} c==1{print} c==2{exit}' "$SPEC_PATH")

field() {
  printf '%s\n' "$FRONTMATTER" | awk -F': *' -v key="$1" '$1 == key {sub(/^[^:]*: */, ""); print; exit}'
}

SPEC_STATUS=$(field 'status')
SPEC_VERSION=$(field 'version')
[ -z "$BQ_PROJECT" ] && BQ_PROJECT=$(field 'bq-project')
[ -z "$BQ_DATASET" ] && BQ_DATASET=$(field 'bq-dataset')
SPEC_GCLOUD_ACCOUNT=$(field 'gcloud-account' | sed -E 's/ *\(.*\)$//')

echo "    spec.status:  ${SPEC_STATUS:-unknown}"
echo "    spec.version: ${SPEC_VERSION:-unknown}"
[ -n "$BQ_PROJECT" ] && echo "    bq-project:   ${BQ_PROJECT}"
[ -n "$BQ_DATASET" ] && echo "    bq-dataset:   ${BQ_DATASET}"

if [ -n "$SPEC_GCLOUD_ACCOUNT" ] && [ -n "$GCLOUD_ACCOUNT" ] && [ "$SPEC_GCLOUD_ACCOUNT" != "$GCLOUD_ACCOUNT" ]; then
  echo "WARNING: spec names gcloud-account=${SPEC_GCLOUD_ACCOUNT} but active is ${GCLOUD_ACCOUNT}" >&2
fi

# ---------- 3. GitHub queries ----------

REPO_EXISTS=0
REPO_META="{}"
COMMITS_JSON="[]"
PRS_OPEN_JSON="[]"
PRS_MERGED_JSON="[]"
ISSUES_OPEN_JSON="[]"
WIKI_INITIALIZED="null"

if gh api "/repos/${FULL_REPO}" --silent 2>/dev/null; then
  REPO_EXISTS=1
  REPO_META=$(gh api "/repos/${FULL_REPO}" --jq '{name, description, defaultBranch: .default_branch, hasWiki: .has_wiki, isPrivate: .private, pushedAt: .pushed_at}' 2>/dev/null || echo "{}")

  COMMITS_JSON=$(gh api "/repos/${FULL_REPO}/commits?since=${SINCE_ISO}&per_page=100" --jq '[.[] | {sha: .sha[0:7], message: (.commit.message | split("\n")[0]), date: .commit.author.date, author: .commit.author.name}]' 2>/dev/null || echo "[]")

  PRS_OPEN_JSON=$(gh pr list --repo "${FULL_REPO}" --state open --json number,title,createdAt,labels --limit 50 2>/dev/null || echo "[]")
  PRS_MERGED_JSON=$(gh pr list --repo "${FULL_REPO}" --state merged --search "merged:>=${SINCE_ISO}" --json number,title,mergedAt --limit 50 2>/dev/null || echo "[]")

  ISSUES_OPEN_JSON=$(gh issue list --repo "${FULL_REPO}" --state open --json number,title,labels,createdAt --limit 50 2>/dev/null || echo "[]")

  WIKI_CODE=$(curl -sI -o /dev/null -w '%{http_code}' "https://github.com/${FULL_REPO}/wiki" || echo "000")
  if [ "$WIKI_CODE" = "404" ]; then
    WIKI_INITIALIZED="false"
  elif [ "$WIKI_CODE" = "200" ]; then
    WIKI_INITIALIZED="true"
  else
    WIKI_INITIALIZED="\"http_${WIKI_CODE}\""
  fi
else
  echo "    repo:    NOT FOUND under Earned-Impact (continuing without GitHub evidence)" >&2
fi

# ---------- 4. Live system queries (BigQuery) ----------

BQ_TABLES_JSON="[]"
BQ_PROJECT_IAM_JSON="[]"
BQ_DATASET_ACCESS_JSON="[]"

if [ "$SKIP_LIVE" = "0" ] && [ -n "$BQ_PROJECT" ] && [ -n "$BQ_DATASET" ]; then
  echo "    bq live:  ${BQ_PROJECT}:${BQ_DATASET}"

  if BQ_LS_OUT=$(bq ls --format=prettyjson "${BQ_PROJECT}:${BQ_DATASET}" 2>/dev/null); then
    TABLE_IDS=$(printf '%s' "$BQ_LS_OUT" | jq -r '.[].tableReference.tableId' 2>/dev/null || true)
    if [ -n "$TABLE_IDS" ]; then
      ROWS_TMP=$(mktemp)
      printf '[' > "$ROWS_TMP"
      FIRST=1
      while IFS= read -r tid; do
        [ -z "$tid" ] && continue
        SHOW_OUT=$(bq show --format=prettyjson "${BQ_PROJECT}:${BQ_DATASET}.${tid}" 2>/dev/null || echo "{}")
        NUM_ROWS=$(printf '%s' "$SHOW_OUT" | jq -r '.numRows // "0"' 2>/dev/null || echo "0")
        LAST_MOD=$(printf '%s' "$SHOW_OUT" | jq -r '.lastModifiedTime // "null"' 2>/dev/null || echo "null")
        TBL_TYPE=$(printf '%s' "$SHOW_OUT" | jq -r '.type // "TABLE"' 2>/dev/null || echo "TABLE")
        [ "$FIRST" = "0" ] && printf ',' >> "$ROWS_TMP"
        printf '{"table":"%s","row_count":%s,"last_modified_ms":%s,"type":"%s"}' "$tid" "$NUM_ROWS" "$LAST_MOD" "$TBL_TYPE" >> "$ROWS_TMP"
        FIRST=0
      done <<< "$TABLE_IDS"
      printf ']' >> "$ROWS_TMP"
      BQ_TABLES_JSON=$(cat "$ROWS_TMP")
      rm -f "$ROWS_TMP"
    fi
  else
    echo "    bq live:  dataset not accessible (skipping table enumeration)" >&2
  fi

  BQ_PROJECT_IAM_JSON=$(gcloud projects get-iam-policy "${BQ_PROJECT}" --format=json 2>/dev/null \
    | jq -c '[.bindings[]? | {role, members}]' 2>/dev/null || echo "[]")

  BQ_DATASET_ACCESS_JSON=$(bq show --format=prettyjson "${BQ_PROJECT}:${BQ_DATASET}" 2>/dev/null \
    | jq -c '.access // []' 2>/dev/null || echo "[]")
elif [ "$SKIP_LIVE" = "1" ]; then
  echo "    bq live:  SKIPPED (--skip-live)"
fi

# ---------- 5. Assemble sources.json ----------

SPEC_B64=$(base64 < "$SPEC_PATH" | tr -d '\n')

SOURCES_FILE="${WORK_DIR}/sources.json"

jq -n \
  --arg slug          "${CLIENT_SLUG}" \
  --arg date          "${DATE_STAMP}" \
  --arg since         "${SINCE}" \
  --arg since_iso     "${SINCE_ISO}" \
  --arg spec_path     "${SPEC_PATH}" \
  --arg spec_status   "${SPEC_STATUS}" \
  --arg spec_version  "${SPEC_VERSION}" \
  --arg spec_b64      "${SPEC_B64}" \
  --arg bq_project    "${BQ_PROJECT}" \
  --arg bq_dataset    "${BQ_DATASET}" \
  --arg gcloud_acct   "${GCLOUD_ACCOUNT}" \
  --arg full_repo     "${FULL_REPO}" \
  --argjson repo_exists "${REPO_EXISTS}" \
  --argjson repo_meta    "${REPO_META}" \
  --argjson commits      "${COMMITS_JSON}" \
  --argjson prs_open     "${PRS_OPEN_JSON}" \
  --argjson prs_merged   "${PRS_MERGED_JSON}" \
  --argjson issues_open  "${ISSUES_OPEN_JSON}" \
  --argjson wiki_init    "${WIKI_INITIALIZED}" \
  --argjson bq_tables    "${BQ_TABLES_JSON}" \
  --argjson bq_project_iam   "${BQ_PROJECT_IAM_JSON}" \
  --argjson bq_dataset_access "${BQ_DATASET_ACCESS_JSON}" \
  '{
    client_slug: $slug,
    date: $date,
    since: $since,
    since_iso: $since_iso,
    spec: {
      path: $spec_path,
      status: $spec_status,
      version: $spec_version,
      content_b64: $spec_b64
    },
    environment: {
      gcloud_account: $gcloud_acct,
      bq_project: $bq_project,
      bq_dataset: $bq_dataset
    },
    github: {
      full_repo: $full_repo,
      repo_exists: ($repo_exists == 1),
      repo_meta: $repo_meta,
      commits: $commits,
      prs_open: $prs_open,
      prs_merged: $prs_merged,
      issues_open: $issues_open,
      wiki_initialized: $wiki_init
    },
    live: {
      bq_tables: $bq_tables,
      bq_project_iam: $bq_project_iam,
      bq_dataset_access: $bq_dataset_access
    }
  }' > "${SOURCES_FILE}"

echo "==> wrote ${SOURCES_FILE}"
echo "    commits: $(jq '.github.commits | length' "${SOURCES_FILE}")"
echo "    PRs (open/merged): $(jq '.github.prs_open | length' "${SOURCES_FILE}") / $(jq '.github.prs_merged | length' "${SOURCES_FILE}")"
echo "    issues open: $(jq '.github.issues_open | length' "${SOURCES_FILE}")"
echo "    bq tables: $(jq '.live.bq_tables | length' "${SOURCES_FILE}")"
