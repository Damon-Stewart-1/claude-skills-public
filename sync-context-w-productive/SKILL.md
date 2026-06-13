---
name: sync-context-w-productive
description: "End-of-session sync WITH Productive queue: notes, session log, memory check, and Productive time entries. Use when the session is billable to a client."
user_invocable: true
---

# Context Sync (with Productive)

End-of-session wrap-up for billable client work. Syncs notes, logs the session, checks for memory-worthy items, and queues Productive time entries.

For internal / non-billable sessions (no Productive entry needed), use `/sync-no-productive` instead.

## Steps 1 + 2 (parallel)

**1. Session Notes.** Identify client/project from files touched, directories accessed, or active agent. Match to an agent in `~/.claude/agents/`. Write a concise summary to `~/.claude/notes/{category}/{slug}/session-$(date +%Y-%m-%d).md` covering what was done, key decisions, and open items. Append if file exists for today.

**2. Session Log.** Read `references/session-log-schema.md` for the JSON format. Use a Sonnet subagent to append an entry to `~/.claude/session-log.json`.

## Step 3: Memory Check

Is there anything from this session that should be saved to memory? (New client info, workflow preferences, feedback, project context.) Propose any saves and get approval.

## Step 3b: Plugin Debrief

Scan this session for gaps in the plugin system. Look for four things only:
1. A hook that should exist or a current hook that didn't catch something it should have
2. A workflow that repeated enough to warrant a new skill or an addition to an existing one
3. Something learned about a client that isn't in their agent `.md` file
4. A prompt that worked particularly well in this session and could be a reusable template. If found, propose adding it to `~/ei-claude-plugin/skills/prompt-improver/references/library.md` (create the file if it does not exist) with a 1 to 2 line description of when to use it.

For each gap found, propose a specific diff: which file in `~/ei-claude-plugin/` (hooks/, skills/, agents/), what to add or change, and why. If nothing qualifies, say "No plugin gaps found." Do not propose CLAUDE.md edits or memory file writes here -- that's Step 3.

## Step 4: Productive Queue (mandatory, never skip)

a. Identify the primary client/project. Use the active agent if loaded, or ask.

b. Determine client slug (must match agent filename in `~/.claude/agents/`).

c. Check the active agent file for `productive_id` in frontmatter/body. Use that value if found, otherwise use `"ask"`.

d. Read `references/team-roster.md` for assignee IDs.

e. Read `references/productive-queue-template.md` for the full template and quality checklist. Write the queue file using a Sonnet subagent.

The queue file must be **fully self-contained**. Any team member running `/productive-tasks-time-tracking` should be able to process it without access to this conversation.

## Step 5: Productive Push (optional)

Confirm the queue file is written: "Queued for `/productive-tasks-time-tracking`." Offer: "Want me to push to Productive now, or batch for later?"

## Step 6: Objection Tagging (conditional)

Check if any plan reviews were written or modified today:
```bash
find ~/.claude/plans/reviews -name "*.md" -newer ~/.claude/plans/reviews/objection-outcomes.md 2>/dev/null | grep -v objection-outcomes
```

If any files found, ask: "Any objections from today's plan reviews worth tagging as real or noise in `objection-outcomes.md`?" Point to the relevant review file(s). Skip this step silently if no files match.

## Step 7: Summary + Next Session

Provide 3-5 bullet summary of accomplishments, what to tackle first next time, and any open blockers. After the session log is written, offer: "Refresh /bat-cave dashboard now?"
