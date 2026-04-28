# Session Log Schema

Append entries to `~/.claude/session-log.json`. Use a Sonnet subagent to write the entry.

If the file does not exist, create it as a JSON array. Append to the existing array.

The `/bat-cave` dashboard reads this file and shows a rolling 7-day view.

## Entry Format

```json
{
  "date": "YYYY-MM-DD",
  "client": "client name or 'internal'",
  "summary": "1-2 sentence summary of what was done",
  "deliverables": ["list", "of", "key", "outputs"],
  "open_items": ["unfinished", "items"],
  "duration_approx": "estimated session length"
}
```
