# GitHub Checks

`gh` CLI patterns used by `gather-sources.sh` to populate the `GitHub state` column. Read-only across the board; the skill never opens, edits, or closes anything in GitHub.

## Repo existence precheck

Before any other query fires, confirm the repo exists. A missing repo is a stop condition, not a row-level drift, because every subsequent query would 404 noisily.

```bash
gh api /repos/Earned-Impact/client-<slug> --silent
```

Non-zero exit means the repo does not exist (or the authenticated user cannot see it; check `gh auth status` first). The skill surfaces a clear error: `Repo Earned-Impact/client-<slug> not reachable. Confirm slug or run gh auth refresh.` and exits before any other call.

## Commits in time window

The default window is the last 100 hours. The matrix uses the commit count to populate `Completed in Last 100h` and to flag rows where the spec mandates work but no commits touch the relevant path.

```bash
since=$(date -u -v-100H +%Y-%m-%dT%H:%M:%SZ)
gh api "/repos/Earned-Impact/client-<slug>/commits?since=${since}" --jq 'length'
```

The `date -u -v-100H` form is macOS BSD-specific. On Linux runners use `date -u -d '100 hours ago' +%Y-%m-%dT%H:%M:%SZ`. The skill assumes BSD because it runs locally on Damon's Mac.

For per-row commit attribution (does any commit in the window touch `strategy/bigquery-outbound/**`?):

```bash
gh api "/repos/<repo>/commits?since=${since}&path=strategy/bigquery-outbound" \
  --jq '[.[] | {sha: .sha[0:7], date: .commit.author.date, msg: .commit.message | split("\n")[0]}]'
```

The `path=` query param filters commits by file path. Useful for tying matrix rows to specific paths the spec names.

## PRs (open plus merged in window)

Two queries; merge results in the script.

```bash
gh pr list --repo Earned-Impact/client-<slug> --state all \
  --search "merged:>=${since_date}" \
  --json number,title,mergedAt,state,headRefName
```

`since_date` is the calendar date (`YYYY-MM-DD`), not the ISO timestamp, because GitHub search uses date granularity. For a 100-hour window starting at an odd hour, this can include PRs merged up to 23 hours before the actual window start. Acceptable; the matrix step double-checks per-row.

For open PRs:

```bash
gh pr list --repo Earned-Impact/client-<slug> --state open \
  --json number,title,headRefName,createdAt,labels
```

Both queries write to the intermediate JSON under `prs_merged` and `prs_open`.

## Issues open

```bash
gh issue list --repo Earned-Impact/client-<slug> --state open \
  --json number,title,labels,createdAt,assignees
```

Closed issues from the window are not pulled by default, because the matrix uses open issues as `In Flight` evidence. If a future row needs closed-issue evidence, add a second call with `--state closed --search "closed:>=${since_date}"`.

## Wiki status

Two-step check. The first step lies; the second corrects it.

```bash
has_wiki=$(gh api /repos/Earned-Impact/client-<slug> --jq '.has_wiki')
# returns "true" on most repos, even ones whose wiki has never been initialized
```

`has_wiki` reflects the feature flag, not the existence of any wiki content. To detect the actual init state, hit the wiki URL and look for 404:

```bash
http=$(curl -sI -o /dev/null -w '%{http_code}' "https://github.com/Earned-Impact/client-<slug>/wiki")
# 200 = initialized; 404 = uninitialized; anything else = surface the code
```

If `has_wiki` is `true` and the URL returns 404, the matrix row reads `DRIFT (optional)` with `Next action: Decide whether to initialize the wiki (web UI only, gh CLI cannot init) or stay with the strategy/ folder pattern`. The `(optional)` qualifier matters; an uninitialized wiki is not a blocker unless the spec explicitly mandates one.

## File existence in repo at HEAD

For rows that name a specific path the spec expects to be committed:

```bash
gh api "/repos/Earned-Impact/client-<slug>/contents/strategy/bigquery-outbound/05-migration-runbook.md" --silent
```

Zero exit means the file is present at HEAD on the default branch. Non-zero means missing. The matrix uses this to distinguish `IN PROGRESS` (file exists in repo but live system not updated) from `NOT STARTED` (file absent everywhere).

For a directory existence check, query the parent and check that the array is non-empty:

```bash
gh api "/repos/<repo>/contents/strategy/bigquery-outbound" --jq 'length'
```

## The `gh api -f` typing trap

`gh api -f key=value` types every value as a string. For boolean and integer query parameters, this matters when the API rejects strings where it expects ints.

Two safer patterns:

1. **For GETs:** build the URL manually with the query string baked in.

   ```bash
   gh api "/repos/<repo>/commits?since=${since}&per_page=100" --jq 'length'
   ```

2. **For POST, PUT, or PATCH writes** (not used in this skill but worth flagging here for the next person who extends it): use `--input -` with a JSON heredoc.

   ```bash
   gh api -X PUT /repos/<r>/branches/main/protection --input - <<'JSON'
   { "required_status_checks": null, "enforce_admins": false }
   JSON
   ```

   This was the gotcha that bit branch protection setup more than once during `spec-to-github-vercel` development. Documented here as well so anyone borrowing these patterns for an extension skill knows the rule.

## Rate limits

`gh api` enforces a 5,000 req/hour limit for authenticated users. A single spec-status-review run uses well under 50 requests (repo, commits, PRs open, PRs merged, issues, wiki, plus one file-exists per matrix row). The script does not bother with backoff. If a future use case loops over many clients in one run, add a `--throttle 0.2` sleep between repos.
