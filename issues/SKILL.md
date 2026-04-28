---
name: issues
description: Manage issues in the Command Center Issues Tracker. Create, list, resolve, and push issues to Productive.io. Triggers on /issues, "add an issue", "log this issue", "resolve issue", "what issues are open".
---

# Issues Tracker Skill

Manage issues in the Command Center via API calls to `https://ei-command-center.vercel.app`.

## Setup

The API token is stored in env var `ISSUES_API_TOKEN`. If not set, check `~/.claude/issues.env.local`:
```bash
source ~/.claude/issues.env.local 2>/dev/null
```

If the token is still missing, tell the user: "ISSUES_API_TOKEN not found. Create ~/.claude/issues.env.local with the token."

**All API calls MUST use `curl --config -` to pipe auth headers via stdin.** Never use `-H` flags directly.

## Base URL
`https://ei-command-center.vercel.app`

## Subcommands

Parse the user's input to determine which subcommand to run. The ARGUMENTS variable contains anything after `/issues`.

### `/issues` or `/issues list`
List open issues. If a `/scope` agent is active, auto-filter by that client.

```bash
source ~/.claude/issues.env.local 2>/dev/null
printf 'header = "Authorization: Bearer %s"\n' "${ISSUES_API_TOKEN}" | \
  curl -s --config - "https://ei-command-center.vercel.app/api/issues?status=open"
```

Display results as a formatted table:
```
ID           | P  | Client      | Title                          | Created
-------------|----|-----------  |--------------------------------|-----------
abc123def456 | P1 | icsw        | GA4 cron date parsing bug      | 2026-03-30
```

### `/issues add <title>`
Quick-add an issue with smart defaults.

1. Title: from the arguments after "add"
2. Client: auto-detect from active `/scope` agent. If no scope, ask the user.
3. Priority: default p2
4. Source: session
5. Show the proposed issue and ask for confirmation before POSTing.

```bash
source ~/.claude/issues.env.local 2>/dev/null
printf 'header = "Content-Type: application/json"\nheader = "Authorization: Bearer %s"\n' "${ISSUES_API_TOKEN}" | \
  curl -s --config - -X POST "https://ei-command-center.vercel.app/api/issues" \
  -d '{"title":"TITLE","client":"CLIENT","priority":"p2","source":"session"}'
```

After successful creation, sync to local cache:
```bash
# Fetch all open issues and save to cache
printf 'header = "Authorization: Bearer %s"\n' "${ISSUES_API_TOKEN}" | \
  curl -s --config - "https://ei-command-center.vercel.app/api/issues?status=open" > ~/.claude/issues-cache.json
```

### `/issues create`
Full interactive form. Ask the user for:
1. Title (required)
2. Client (required, suggest from scope if active)
3. Priority (p0/p1/p2/p3, default p2)
4. Description (optional)
5. Tags (optional, comma-separated)

Confirm all fields before POSTing.

### `/issues resolve <id>`
Resolve an issue by ID.

1. Ask for resolution text (required)
2. Ask for time spent in minutes (optional)
3. POST to `/api/issues/{id}/resolve`

```bash
source ~/.claude/issues.env.local 2>/dev/null
printf 'header = "Content-Type: application/json"\nheader = "Authorization: Bearer %s"\n' "${ISSUES_API_TOKEN}" | \
  curl -s --config - -X POST "https://ei-command-center.vercel.app/api/issues/ISSUE_ID/resolve" \
  -d '{"resolution":"RESOLUTION_TEXT","time_spent_minutes":MINUTES}'
```

### `/issues push`
Trigger manual Productive push (Phase 2). Calls `POST /api/productive/push`.

## Error Handling

If the API is unreachable:
1. Try to read from `~/.claude/issues-cache.json` for list operations
2. For write operations, tell the user the API is down and suggest trying again later
3. Never silently fail - always report the error

## Client Normalization
Always lowercase and trim client names before sending to the API.
