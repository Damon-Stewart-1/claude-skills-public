---
name: granola-push
description: Post-call workflow. Blends your Granola meeting notes (source of truth) with the transcript for context enrichment. Drafts follow-up email, creates Productive tasks, sends via Resend. Use after any client call. Supports --dry-run.
argument-hint: "[--dry-run] [meeting title or date]"
user_invocable: true
---

# /granola-push

Blended post-call workflow: Your Notes (SoT) + Transcript (context) > Email Draft > Productive Tasks > Send Email.

Process these arguments: $ARGUMENTS

---

## Mode Detection

Check if the user passed `--dry-run` or said "dry run" in their arguments. If so, set DRY_RUN mode. In DRY_RUN mode, perform all steps through drafting but replace all write operations (email send, task creation, audit log) with a summary of what WOULD happen. Print "DRY RUN" in the output header so it is unmistakable.

---

## Step 1: Fetch Recent Meetings from Granola

Call the Granola REST API to list recent meetings:

```bash
curl -s -H "Authorization: Bearer ${GRANOLA_API_KEY}" \
  "https://public-api.granola.ai/v1/notes"
```

**If GRANOLA_API_KEY is not set or the call returns 401:** Stop and tell the user: "GRANOLA_API_KEY is not set or returned 401. Check that the key is valid in Granola Settings > API."

**If the call returns no meetings:** Tell the user: "No meetings found. You can specify a date or paste notes manually."

From the response, build a numbered list showing each meeting's title, time, and attendees. Present it to the user:

```
Recent meetings:
1. [Title] - [Time] - [Attendees]
2. [Title] - [Time] - [Attendees]
...

Which meeting? (number)
```

If the user passed a meeting title or date in their arguments, try to match it automatically. If exactly one match, confirm it. If ambiguous, show the list.

---

## Step 2: Fetch Meeting Data (Notes + Transcript)

Once the user picks a meeting, gather two data sources:

### 2a: User's Notes (Source of Truth)

First, try to read the user's handwritten notes from the Granola local cache:

```bash
python3 << 'PYEOF'
import json, sys
with open("/Users/damon/Library/Application Support/Granola/cache-v6.json") as f:
    data = json.load(f)
docs = data["cache"]["state"]["documents"]
target_title = "MEETING_TITLE_HERE"
for doc_id, doc in docs.items():
    title = doc.get("title", "")
    if target_title.lower() in title.lower():
        nm = doc.get("notes_markdown") or ""
        if nm:
            print(nm)
            sys.exit(0)
print("NO_NOTES_FOUND")
PYEOF
```

Replace `MEETING_TITLE_HERE` with the selected meeting's title. Match loosely (case-insensitive substring).

**If notes found:** These are the source of truth. Tell the user: "Found your meeting notes ([N] chars). Using these as the foundation."

**If NO_NOTES_FOUND:** Ask the user: "I couldn't find your notes in Granola's local cache for this meeting. Options: (1) Paste your notes here, (2) Skip to transcript-only mode (I'll generate a draft you can edit, but it won't have your organizational structure)."

**Important:** The local cache file version may change over time (currently `cache-v6.json`). If the file is not found, try `cache-v*.json` pattern with `glob`.

### 2b: Transcript + AI Summary (Context Enrichment)

Fetch the full meeting detail from the REST API:

```bash
curl -s -H "Authorization: Bearer ${GRANOLA_API_KEY}" \
  "https://public-api.granola.ai/v1/notes/{note_id}?include=transcript"
```

This returns:
- `transcript`: array of `{text, start_time, end_time, speaker}` entries
- `summary_markdown`: Granola's AI-generated summary
- `attendees`: array of `{name, email}`

**Transcript cap:** If transcript exceeds 300 entries, use only the first 300 to protect context. Note the truncation.

---

## Step 3: Blended Processing Pipeline

This is the core of the skill. The processing depends on whether user notes are available.

### Path A: Blended Mode (user notes + transcript)

Follow this exact order:

**Stage 1: Parse User Notes as Scaffold**

Analyze the user's notes and extract their structure:
- Section headings (bold text, headers, labeled groups like "Flag for Cole")
- Action items grouped by owner (look for @mentions, name prefixes, "Damon:", etc.)
- Sub-items and nesting (indented lists, numbered sub-lists)
- Special callout sections (flags, blockers, client questions, etc.)
- Preserve the user's exact spelling of names and terms (these override transcript spellings)

Create a mental model of the user's organizational structure. This is the skeleton that will not be changed.

**Stage 2: Enrich with Transcript Context**

For each item in the user's notes, search the transcript for the corresponding discussion. Add:
- Brief context on WHY this was discussed (1-2 sentences max)
- Specific details the user may have abbreviated (dollar amounts, dates, tool names)
- Speaker attribution where useful

Do NOT:
- Change the user's structure or hierarchy
- Rename sections or reorder items
- Promote transcript discussion points into action items
- Override the user's spelling of names (transcript speech-to-text often mangles proper nouns)

**Stage 3: Surface Missed Items**

Compare the transcript and Granola AI summary against the user's notes. Identify items that appear in the transcript but NOT in the user's notes. Categorize them:

- **Potential action items:** Someone committed to doing something ("I'll send that over", "Can you check on that")
- **Client to-dos or blockers:** Things the client/external party needs to do or is blocked on
- **Discussion context:** Important topics discussed but not captured in notes
- **Concerns or reactions:** Strong opinions, pushback, or enthusiasm from attendees

Present these separately (see output format below). These are suggestions, not additions.

**Stage 4: Flag Conflicts**

If the transcript explicitly contradicts something in the user's notes (different deadline, different owner, different decision), flag it:

"Your notes say [X]. The transcript suggests [Y] ([Speaker] at [approximate time]). Which is correct?"

Never silently resolve conflicts. Always ask.

### Path B: Transcript-Only Mode (no user notes)

If no user notes are available, generate a standard extraction from the transcript and Granola AI summary. Label the output clearly: "Generated from transcript only. Review carefully, as this may promote discussion points into action items or miss your organizational intent."

Use the Granola AI summary as a cross-reference but not as authoritative. The AI summary has the same problem we're solving: it can't distinguish "discussed" from "agreed."

---

## Step 4: Present Blended Output

### Output Format (Blended Mode)

```
## Call Summary: [Company/Meeting Title] - [Date]

Attendees: [Names and emails from Granola data]
Call Type: [Discovery / Demo / Check-in / Strategy / etc.]

### Your Notes (enriched with transcript context)

[Preserve the user's exact section structure. Under each item, add
a small italic context line from the transcript where it adds value.]

[Section: @Owner Name]
1. [User's action item as written]
   Context: [1 sentence from transcript explaining the discussion]
2. [User's action item as written]

[Section: Flag for Cole] (or whatever the user named it)
- [User's items preserved exactly]

[Section: Client Questions]
- [User's items preserved exactly]

---

### Client To-Dos and Blockers (from transcript)

Items the client or external parties need to act on:
- [Client name]: [Action needed] - [context from transcript]
- BLOCKER: [Description of what's blocking progress]

(If none found, omit this section.)

---

### Potential Additions from Transcript

Items discussed but not in your notes. Review and tell me which to keep:
1. [Potential action item] - [Who said it, brief context]
2. [Discussion topic not captured] - [Why it might matter]
3. [Concern or reaction] - [Who expressed it]

(If nothing material, say "Nothing significant found beyond your notes.")
```

### Output Format (Transcript-Only Mode)

Use the same structure as the original skill's Step 3 output, but add the "Client To-Dos and Blockers" section and label the whole thing as a draft for review.

---

## Step 5: User Review of Missed Items

After presenting the blended output, explicitly ask:

"I found [N] items in the transcript that weren't in your notes (listed under 'Potential Additions'). Want to add any of these to the main summary? Just give me the numbers, or say 'none'."

Incorporate any accepted items into the appropriate section of the summary before proceeding to email drafting.

---

## Step 6: Identify Email Recipients

Check the Granola meeting data for attendee email addresses.

**If emails are present:** List them and confirm with the user: "I'll send the follow-up to: [emails]. Correct?"

**If emails are missing for some attendees:** Ask: "I found these attendees but don't have email addresses for [names]. Who should I send this to?"

**If no external attendees (internal meeting):** Ask: "This looks like an internal meeting. Do you still want to send a follow-up email, or just create the Productive tasks?"

---

## Step 7: Draft Follow-Up Email

Draft a customer-facing follow-up email. Follow these style rules (consistent with sales:call-summary):

- **Be concise but informative.** Get to the point quickly.
- **No markdown formatting.** No asterisks, bold, or markdown syntax. Write in plain text that looks natural in any email client.
- **Use simple structure.** Short paragraphs, line breaks between sections.
- **Keep it scannable.** Use plain dashes or numbers for lists, not fancy formatting.
- **Professional but warm tone.** Not stiff, not casual.
- **Preserve the user's organizational choices.** If they had a "Flag for Cole" section, that intent should be reflected in the email (e.g., a "Quick flag" paragraph directed at Cole).

Structure:
```
Subject: [Meeting title] - Recap and Next Steps

Hi [Name],

Thanks for the time today. [1-2 sentence summary of what was covered.]

Here's what we discussed:
- [Key point 1]
- [Key point 2]

Action items on our end:
- [Item 1]
- [Item 2]

[If client has action items or blockers:]
A couple things on your side:
- [Item 1]
- [Item 2]

[Clear next step with timeline]

Best,
Damon
```

Present the draft to the user for review. They may edit inline or ask for changes. Do not proceed until they approve.

---

## Step 8: Create Productive Tasks

**Read the Productive auth token:**

```bash
source ~/.claude/productive.env.local
```

The file exports `PRODUCTIVE_API_TOKEN` (or similar). Use the token with `curl --config -` to avoid exposing it in the process table.

**Ask the user which project and task list to use.** Show known IDs from the reference below but always ask, never default:

| Resource | ID |
|----------|-----|
| Project: EI Founders | 854085 |
| Task list: Claude-Code-Team-Setup | 2488936 |
| Task list: Corporate Documents | 2365090 |
| Task list: Outbound-Marketing-Sales | 2488596 |
| Task list: Productive Skill & Session Tooling | 2488972 |

If the meeting is for a client project not in this list, ask the user for the project ID and task list ID.

**Duplicate check first.** Before creating tasks, search for existing tasks with a similar title:

```bash
printf 'header = "Content-Type: application/vnd.api+json"\nheader = "X-Auth-Token: %s"\nheader = "X-Organization-Id: 31234"\n' "${PRODUCTIVE_API_TOKEN}" | \
  curl -s --globoff --config - \
  "https://api.productive.io/api/v2/tasks?filter[title]=[Client] Follow-up"
```

If duplicates are found, warn the user: "Found existing task(s) with similar title: [titles]. Continue creating new tasks anyway?"

**Create parent task:**

```bash
printf 'header = "Content-Type: application/vnd.api+json"\nheader = "X-Auth-Token: %s"\nheader = "X-Organization-Id: 31234"\n' "${PRODUCTIVE_API_TOKEN}" | \
  curl -s --globoff --config - -X POST \
  "https://api.productive.io/api/v2/tasks" \
  -d '{"data":{"type":"tasks","attributes":{"title":"[Client] Follow-up: [Meeting Date]","start_date":"YYYY-MM-DD"},"relationships":{"project":{"data":{"type":"projects","id":"PROJECT_ID"}},"task_list":{"data":{"type":"task_lists","id":"TASK_LIST_ID"}},"assignee":{"data":{"type":"people","id":"540851"}},"workflow_status":{"data":{"type":"workflow_statuses","id":"90400"}}}}}'
```

**Create subtasks** for each action item. Same pattern but add parent_task relationship:

```json
"parent_task": {"data": {"type": "tasks", "id": "PARENT_TASK_ID"}}
```

Use sentence case, natural language for task titles. Example: "Send revised proposal to Jane" not "TASK: Proposal revision".

**If Productive fails:** Show the exact error and the task data that was NOT created so the user can create it manually. **Do NOT proceed to email send.** The user needs to fix the issue first.

**If partial failure (parent created but a subtask fails):** Report which subtasks failed. The user can create them manually. Still proceed to email confirmation since tasks partially exist.

---

## Step 9: Confirmation Checkpoint

Before sending the email, show a summary:

```
Ready to send:

Tasks: CREATED in [Project] - [N] subtasks under "[Parent Task Title]"
Email: TO [recipients] | SUBJECT: [subject] | FROM: damon@earnedimpact.org

Send the email? (yes / edit / cancel)
```

Wait for explicit approval. If the user says "edit", let them modify the draft. If "cancel", skip email and report what was completed (tasks only).

---

## Step 10: Send Email via Resend

Send using the Resend API. Wrap the email content in the EI-branded HTML template:

```html
<div style="font-family: 'Poppins', system-ui, sans-serif; color: #131315; max-width: 640px; margin: 0 auto; padding: 24px;">
  <div style="border-bottom: 3px solid #ff70db; padding-bottom: 16px; margin-bottom: 24px;">
    <strong style="font-size: 18px;">Earned Impact</strong>
  </div>
  <!-- email body content here, converting line breaks to <br> and preserving list formatting -->
  <div style="margin-top: 32px; padding-top: 16px; border-top: 1px solid #e4e4e4; color: #909da3; font-size: 12px;">
    Sent via Claude Code
  </div>
</div>
```

Convert the plain text email draft to HTML: replace line breaks with `<br>`, preserve list formatting, keep it clean and readable.

```bash
curl -s -X POST 'https://api.resend.com/emails' \
  -H "Authorization: Bearer ${RESEND_API_KEY}" \
  -H 'Content-Type: application/json' \
  -d '{
    "from": "damon@earnedimpact.org",
    "to": ["<recipient>"],
    "subject": "<subject>",
    "html": "<html content>"
  }'
```

**If RESEND_API_KEY is not set:** Ask the user for it.

**If Resend returns an error:** Show the exact error. The email was not sent. Tasks were already created (by design). Common issues: unverified domain (use `onboarding@resend.dev` for testing), rate limit, invalid recipient.

**For testing before earnedimpact.org is verified in Resend:** Use `onboarding@resend.dev` as the from address and send only to `damon@earnedimpact.org`.

---

## Step 11: Save Call Notes

After completing the workflow, save the blended summary to the standard notes location:

```
~/.claude/notes/clients/{client-slug}/call-{YYYY-MM-DD}.md
```

Where `{client-slug}` matches the agent filename convention in `~/.claude/agents/` (e.g., `zenith`, `cpi`, `synchrony`). Ask the user to confirm the slug if unclear.

This file naming matches the `/sync-context` convention (`~/.claude/notes/{category}/{slug}/session-{YYYY-MM-DD}.md`) so notes are discoverable in the same directory tree.

If a file already exists for this client and date (multiple calls in one day), append a suffix: `call-{YYYY-MM-DD}-2.md`.

---

## Step 12: Audit Log

Append a single JSON line to `~/Claude-Stuff/post-call-log.json`:

```json
{"meeting_id":"<id>","title":"<title>","date":"<ISO date>","recipients":["<emails>"],"productive_task_ids":["<parent_id>","<subtask_ids>"],"notes_file":"<path to saved notes>","status":"<sent|tasks_only|dry_run|partial_failure>","timestamp":"<ISO timestamp>"}
```

If the file doesn't exist, create it. Append, don't overwrite.

In DRY_RUN mode, still append but set status to "dry_run".

---

## Step 13: Completion Summary

Print a final summary:

```
Post-call complete:
- Meeting: [Title] ([Date])
- Mode: Blended (your notes + transcript) | Transcript-only
- Email: SENT to [recipients] | Subject: [subject]
- Productive: Task #[ID] created with [N] subtasks in [Project]
- Notes saved: ~/.claude/notes/clients/[slug]/call-[date].md
- Audit log: Entry appended
```

---

## Authority Hierarchy (for Claude's reference)

When processing meeting data, follow this precedence:

| Dimension | Authoritative Source | Why |
|-----------|---------------------|-----|
| Action items and owners | User's notes | User wrote it down because it matters |
| Proper nouns and spelling | User's notes | User knows names better than speech-to-text |
| Section structure and tone | User's notes | Output should reflect the user's mental model |
| What was discussed (detail) | Transcript | More complete, catches things user missed |
| Missing context and "why" | Transcript | Fills in reasoning behind terse notes |
| Chronological order | Transcript | Has timestamps; user notes may be out of order |
| Conflicts | Flag for user | Never silently resolve |

---

## Granola API Reference

- **Base URL:** `https://public-api.granola.ai/v1/`
- **Auth:** `Authorization: Bearer $GRANOLA_API_KEY` (env var, already exported)
- **List meetings:** `GET /v1/notes`
- **Get meeting detail:** `GET /v1/notes/{note_id}?include=transcript`
- **Rate limit:** 25 burst / 5 req/sec

## Granola Local Cache

- **Location:** `~/Library/Application Support/Granola/cache-v6.json` (version may change)
- **User notes field:** `cache.state.documents.{doc_id}.notes_markdown`
- **Match by:** title (case-insensitive substring match against meeting title)
- **Limitation:** Cache holds ~20 recent documents. Older meetings may not have notes available locally.

---

## Productive API Reference

- **Base URL:** `https://api.productive.io/api/v2`
- **Auth:** `X-Auth-Token` + `X-Organization-Id: 31234` via `curl --config -` (never as -H arguments)
- **Token source:** `~/.claude/productive.env.local` (accepted security exception)
- **Token permissions:** Read + create only. Cannot update or delete.
- **Create task:** `POST /api/v2/tasks`
- **Search tasks:** `GET /api/v2/tasks?filter[title]=...`
- **Always use `--globoff`** (zsh interprets brackets)
- **Damon's person ID:** 540851
- **Open status ID:** 90400

---

## Important Notes

- This skill is session-bound (interactive). It requires user confirmation at multiple points. It does NOT work via `/dispatch` or cron.
- Skills cannot invoke other skills. All API patterns (Resend, Productive, Granola) are embedded directly above.
- Never expose API tokens in shell arguments. Use `curl --config -` for Productive. Resend and Granola use env vars in header strings (not visible in process table with curl).
- The from address `damon@earnedimpact.org` requires domain verification in Resend. Until verified, use `onboarding@resend.dev` for testing (send only to `damon@earnedimpact.org`).
