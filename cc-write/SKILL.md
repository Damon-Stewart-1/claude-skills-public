---
name: cc-write
description: Headless POST helper that writes a full WEEK_DATA payload to the EI Command Center dashboard via /api/kv. Use this skill when the user says "/cc-write", "write to command center from file", "push plan to dashboard from JSON", or when a dispatch job needs to update the weekly plan without going through the Gemini chat box. NOT for human ad-hoc edits (those go through the dashboard chat box). Trigger only when there is a JSON file path to publish. Auth bearer comes from macOS Keychain.
disable-model-invocation: false
user_invocable: true
---

# /cc-write

Push a full WEEK_DATA JSON payload to the EI Command Center dashboard via authenticated POST to `/api/kv`. Built for headless dispatch jobs and skill-driven publish steps (`/leadership-plan-week`, `/leadership-plan-daily`). Humans should use the dashboard chat box for ad-hoc edits.

## When to use

- A dispatch job has produced a weekly plan JSON and needs to publish it.
- `/leadership-plan-week` Phase 5 chose `yes` (publish to dashboard).
- `/leadership-plan-daily` Step 7 chose `1` (publish updated WEEK_DATA).
- Manual recovery from a polluted local KV state (rewrite at `version + 1`).

## When NOT to use

- "Update my plan" / "add to Monday" -> dashboard chat box (writes via `/api/chat`).
- Anything where the user is in a browser already -> dashboard chat box.
- Anything where the JSON shape is uncertain -> load it into the chat box and let server-side validation surface the error.

## Inputs

One positional argument: absolute path to a JSON file containing a full WEEK_DATA payload. The JSON file MUST already match the schema enforced by `lib/kv-weekly-write.js`:

```json
{
  "weekStart": "YYYY-MM-DD",
  "version": <integer, current KV version + 1>,
  "days": [ /* exactly 7 items, each {day, date, blocks: []} */ ],
  "taskPool": [],
  "delegations": [],
  "pushedOff": []
}
```

If the file does not exist or is not valid JSON, the script exits non-zero before any network call.

## Invocation

```bash
~/bin/cc-write.sh <path-to-week-data.json>
```

The script (`~/bin/cc-write.sh`) handles all validation, Keychain auth, payload construction, POST, and read-back verification. HTTP calls are delegated to `~/bin/cc-kv.py`.

## Exit codes

- `0`: write succeeded and read-back confirmed.
- `1`: input invalid, auth failed, schema rejected, read-back mismatch, or unexpected error.
- `2`: 409 version conflict. Caller should re-read KV, bump version, and retry.

## Constraints

- Keychain lookup uses `-s ei-command-center -a ISSUES_API_TOKEN` exactly.
- URL is hardcoded to production (`ei-command-center-static.vercel.app`). For local dev, token differs - this skill is production-only.
- Do not use for partial updates. Full-replace WEEK_DATA only (per PRD locked decision).
- Do not fall back to `/api/chat` if `/api/kv` fails. Fail loud, exit non-zero.
