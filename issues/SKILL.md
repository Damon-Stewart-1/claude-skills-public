---
name: issues
description: Manage issues in the Command Center Issues Tracker. Create, list, resolve, and push issues to Productive.io. Triggers on /issues, "add an issue", "log this issue", "resolve issue", "what issues are open".
---

# Issues Tracker Skill

Manage issues in the Command Center via `~/bin/issues.sh`.

## Base URL

`https://ei-command-center-static.vercel.app`

Auth from Keychain (`ei-command-center / ISSUES_API_TOKEN`) with fallback to `~/.claude/issues.env.local`.

## Subcommands

Parse the user's input to determine which subcommand to run. The ARGUMENTS variable contains anything after `/issues`.

### `/issues` or `/issues list`
List open issues. If a `/scope` agent is active, auto-filter by that client.

```bash
~/bin/issues.sh list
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
~/bin/issues.sh add "Issue title here"
```

### `/issues resolve <id>`
Resolve an issue by ID.

1. Ask for resolution text (required)
2. Ask for time spent in minutes (optional)
3. Confirm before POSTing

```bash
~/bin/issues.sh resolve <id> "Resolution text"
```

### `/issues push`
Trigger manual Productive push (Phase 2).

```bash
~/bin/issues.sh push
```

## Error Handling

If the API is unreachable:
1. Try to read from `~/.claude/issues-cache.json` for list operations
2. For write operations, tell the user the API is down and suggest trying again later
3. Never silently fail - always report the error

## Client Normalization
Always lowercase and trim client names before sending to the API.
