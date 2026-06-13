---
name: productive-tasks-time-tracking
description: (Log session work to Productive.io as tasks & time entries) Create tasks, subtasks, and time entries from Claude Code sessions. Use when the user says "log to Productive", "create tasks", "log time", or "/productive-tasks-time-tracking". Also triggered at end of /debrief.
user_invocable: true
---

# Productive -- Log Session Work

Create tasks, subtasks, and time entries in Productive.io from Claude Code session work.

## Step 0: Check Queue

Before doing anything else, check for pending queue files from previous `/debrief` runs.

```bash
ls ~/.claude/notes/scratch/productive-queue-*.md 2>/dev/null | grep -v '.pushed$'
```

**If no files found:** Skip to Step 1 (existing flow - analyze current session).

**If files found:**

1. Read each queue file. For each file:
   - Parse YAML frontmatter between `---` delimiters if present
   - Extract: `client`, `project`, `productive_id`, `date`, `duration_approx`, `assignee`, `person_id`, `service_id`
   - If no frontmatter: use filename slug as `client`, treat `productive_id` as `"ask"`
   - If `person_id`/`service_id` are missing: default to Damon (540851 / 13091100)
   - Read the tasks table from the file body. If the table has an Assignee column, use it per-row (overrides the frontmatter assignee for that row). Look up person_id/service_id from the team roster.

2. Group files by `client` field. Present a summary:
   ```
   Found 3 queued sessions:

   1. earned-impact (2026-03-30) - "EI Design System + Plans Dashboard" - ~45 min - 7 tasks [Damon]
   2. earned-impact (2026-03-30) - "PR Engagement Prompt" - ~45 min - 5 tasks [Damon]
   3. cpi (2026-03-30) - "CPI Barr-Harris Enrichment" - ~30 min - 4 tasks [Kaelene]

   Push all, select specific clients, or skip to log current session?
   ```

3. Wait for user selection. Options:
   - "all" - process every queue file
   - client name(s) - process only those clients
   - "skip" - skip queue, go to Step 1 to log current session

4. For each selected queue file:
   - Load API token (Step 1) if not already loaded
   - If `productive_id` is a number: use it directly as PROJECT_ID, skip to task list selection (Step 2 point 3)
   - If `productive_id` is `"ask"`: run full Step 2 project selection
   - Use the queue file's tasks table as the proposed task list for Step 4
   - After successful push via Steps 3-5: rename file:
     ```bash
     mv ~/.claude/notes/scratch/productive-queue-FILENAME.md \
        ~/.claude/notes/scratch/productive-queue-FILENAME.pushed
     ```
   - Do NOT delete the file - rename to `.pushed` for audit trail

5. After processing all selected queues, ask: "Also log current session work?"
   - Yes: proceed to Step 1 then Step 2 for current session
   - No: skip to Step 6 (report results)

**Graceful degradation for legacy queue files (no frontmatter or missing fields):**
- If frontmatter is missing entirely, read the file body and extract tasks from any markdown table found
- Use the filename slug (e.g., `cpi` from `productive-queue-2026-03-30-cpi.md`) as the client
- Treat productive_id as `"ask"` and run full Step 2 project selection
- If `assignee`/`person_id`/`service_id` are missing from frontmatter, default to Damon (540851 / 13091100)
- If the tasks table has no Assignee column, treat all rows as the frontmatter assignee

---

## Step 1: Load API Token

Read the token file. If it doesn't exist, tell the user to create it:

```bash
cat ~/.claude/productive.env.local 2>/dev/null
```

If missing, say: "Create `~/.claude/productive.env.local` with your token: `PRODUCTIVE_API_TOKEN=your-token-here` then run `chmod 600 ~/.claude/productive.env.local`"

Extract the token value (everything after `=` on the `PRODUCTIVE_API_TOKEN` line). Store in a variable for this session. **Never echo the token back to the user or write it to any file.**

**Security: Never pass the token as a curl -H argument.** Command-line arguments are visible to all processes via `ps aux`. Instead, always pipe auth headers via stdin using `curl --config -`. See API call patterns below.

## Step 2: Select Project & Task List

**Never default to a project or task list. Always ask the user to confirm.**

1. Check `references/productive-projects-wiki.md` first. If the client matches a row with a known `productive_id`, suggest that project ID to the user and confirm before proceeding.
2. Also check if `/scope` is active and the current agent file has `productive_id` in its frontmatter. If yes, that takes precedence -- suggest it and confirm.
3. If no match found, fetch recent projects and ask the user to pick:
```bash
printf 'header = "Content-Type: application/vnd.api+json"\nheader = "X-Auth-Token: %s"\nheader = "X-Organization-Id: 31234"\n' "${TOKEN}" | \
  curl -s --globoff --config - -X GET \
  "https://api.productive.io/api/v2/projects?filter[status]=1&sort=-updated_at&page[size]=10"
```
3. After project is confirmed, fetch task lists and ask user to pick:
```bash
printf 'header = "Content-Type: application/vnd.api+json"\nheader = "X-Auth-Token: %s"\nheader = "X-Organization-Id: 31234"\n' "${TOKEN}" | \
  curl -s --globoff --config - -X GET \
  "https://api.productive.io/api/v2/task_lists?filter[project_id]=${PROJECT_ID}"
```
4. Present the options using AskUserQuestion. Include the task list names and IDs so the user can pick the right one. If no task list fits, offer to create a new one.

## Step 3: Check for Duplicates

Before creating a parent task, check if one already exists for today:
```bash
printf 'header = "Content-Type: application/vnd.api+json"\nheader = "X-Auth-Token: %s"\nheader = "X-Organization-Id: 31234"\n' "${TOKEN}" | \
  curl -s --globoff --config - -X GET \
  "https://api.productive.io/api/v2/tasks?filter[project_id]=${PROJECT_ID}&filter[task_list_id]=${TASK_LIST_ID}&filter[due_date]=$(date +%Y-%m-%d)"
```

If matches found, show them and ask: "Add subtasks to an existing task, or create a new one?"

## Step 4: Generate Task List from Session

Review the conversation to identify discrete work chunks. Group by theme, not by individual tool calls.

If processing a queue file: use the tasks table from that file as the starting point. Present it for user review and edits before proceeding.

**For each chunk, determine:**
- Title (see naming guidelines below)
- Time estimate in minutes (round to nearest 5)
- Whether it's a parent task or subtask

**Present the proposed list using AskUserQuestion:**
```
Here's what I'd log to Productive:

Parent: "Debug Claude Code hooks & resolve reorg issues" (90 min)
  - "Research Stop hook architecture & alternatives" (20 min) [Damon]
  - "Test all 9 hooks end-to-end" (25 min) [Damon]
  - "Update visual dashboard with session log" (15 min) [Kaelene]
  ...

Project: EI Founders | List: Claude-Code-Team-Setup
Status: Completed | Date: 2026-03-23

Edit titles, adjust times, reassign, or remove items. Say "send" when ready.
```

If a queue file has an Assignee column in the tasks table, show the assignee per row. If all rows share the same assignee, show it once at the summary level instead.

Wait for approval before making any API calls.

## Step 5: Create Tasks & Log Time via API

**Every subtask gets a time entry.** After creating each subtask, immediately create a time entry for it using the same minute estimate. Time entries go on subtasks only (not parents) to avoid double-counting.

**Assignee resolution order** (per subtask):
1. Assignee column in the tasks table row (if present)
2. `person_id` / `service_id` from queue file frontmatter
3. Default: Damon (540851 / 13091100)

The person_id and service_id must match. Use the team roster:

| Person | person_id | service_id |
|--------|-----------|------------|
| Damon Stewart | 540851 | 13091100 |
| Abigail | 1042062 | (not tracked) |
| Kaelene Spence | (lookup) | 13091102 |
| Nikki Gombar | (lookup) | 13091103 |

If a person_id is `(lookup)`, fetch it via `GET /api/v2/people?filter[organization_id]=31234&filter[name]=FIRST_NAME` before creating tasks.

### Parent Task
```bash
printf 'header = "Content-Type: application/vnd.api+json"\nheader = "X-Auth-Token: %s"\nheader = "X-Organization-Id: 31234"\n' "${TOKEN}" | \
  curl -s --globoff --config - -X POST \
  "https://api.productive.io/api/v2/tasks" \
  -d '{"data":{"type":"tasks","attributes":{"title":"TITLE","initial_estimate":MINUTES,"start_date":"YYYY-MM-DD","due_date":"YYYY-MM-DD"},"relationships":{"project":{"data":{"type":"projects","id":"PROJECT_ID"}},"task_list":{"data":{"type":"task_lists","id":"TASK_LIST_ID"}},"assignee":{"data":{"type":"people","id":"PERSON_ID"}},"workflow_status":{"data":{"type":"workflow_statuses","id":"STATUS_ID"}},"deal":{"data":{"type":"deals","id":"3709281"}}}}}'
```

### Subtask
Same as parent but add `parent_task` relationship:
```json
"parent_task": {"data": {"type": "tasks", "id": "PARENT_ID"}}
```

### Time Entry
```bash
printf 'header = "Content-Type: application/vnd.api+json"\nheader = "X-Auth-Token: %s"\nheader = "X-Organization-Id: 31234"\n' "${TOKEN}" | \
  curl -s --globoff --config - -X POST \
  "https://api.productive.io/api/v2/time_entries" \
  -d '{"data":{"type":"time_entries","attributes":{"date":"YYYY-MM-DD","time":MINUTES,"note":"OPTIONAL NOTE"},"relationships":{"person":{"data":{"type":"people","id":"PERSON_ID"}},"service":{"data":{"type":"services","id":"SERVICE_ID"}},"task":{"data":{"type":"tasks","id":"TASK_ID"}}}}}'
```

## Step 6: Report Results

After all API calls complete, report:
- Number of tasks/subtasks created (with links if possible)
- Any failures and why
- Total time logged
- Queue files renamed to `.pushed` (list them)

## Key IDs

```
Organization: 31234

Team:
  Damon Stewart:  person 540851,  service 13091100
  Kaelene Spence: person (lookup), service 13091102
  Nikki Gombar:   person (lookup), service 13091103
  Discretionary:  service 13091104

Statuses:
  Completed:   95305
  Not Started: 114173
  In Progress: 95297
  Open:        90400

Budget (EI Founder Work): 3709281

Known Projects (reference only -- always confirm with user):
  EI Founders (854085)
  Earned Impact | Launch 2026 (859192)

IMPORTANT: Do NOT hardcode task list IDs. Always fetch via API
and present to the user for selection. Task lists change frequently.

New task list creation requires board + folder IDs:
  Board: 1034239, Folder: 1034239

API Capabilities:
  GET, POST, PATCH, DELETE -- all supported
  Duplicates can be deleted via DELETE /api/v2/tasks/{id}

Known Project IDs: see references/productive-projects-wiki.md for the full list.
```

## Task Naming Guidelines

- Sentence case, natural language, action-oriented
- Start with a verb when possible: "Review...", "Set up...", "Debug...", "Create..."
- Use "&" not "and" for compound actions
- No prefixes, ticket numbers, or phase labels
- Good: "Set up Claude Code config & hooks"
- Good: "Review overdue task report & handle overdue work"
- Bad: "Phase 1: Safety & Cleanup"
- Bad: "REORG-ISSUE-001: Fix hooks"

## Assignee Lookup

Default assignee is Damon (540851). If user names someone else:
- "Kaelene" or "Nikki" -- use their person ID (look up via API if not cached)
- To find a person ID: `GET /api/v2/people?filter[organization_id]=31234&filter[name]=FIRST_NAME`

## Workflow

The default workflow is: **create tasks + log time in one pass**. After user approves the proposed task list:

1. Create parent task
2. For each subtask: create subtask, then immediately create a time entry for it
3. Report totals (tasks created, time logged)

The skill also supports:
- **Log time only**: User says "log 2 hours to [task name]". Search for the task, confirm match, create time entry without creating new tasks.
- **Create specific task**: User says "create a task called X". Create directly after confirmation, with time entry.

## Important

- **Never store or echo the API token** in output, memory files, or any file other than productive.env.local
- **Always get user approval** before making any POST requests
- **Use --globoff** with all curl commands (zsh bracket interpretation)
- **initial_estimate is in minutes**, not hours
- Parse the JSON response from each POST to extract the created task ID (needed for subtask creation)
- If an API call fails, show the error and ask the user what to do -- don't retry blindly
