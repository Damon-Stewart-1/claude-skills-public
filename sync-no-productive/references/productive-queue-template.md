# Productive Queue File Template

Write queue files to `~/.claude/notes/scratch/productive-queue-{YYYY-MM-DD}-{client-slug}.md`. Use today's date. If a file already exists for this client and date, append a suffix (`-s2`, `-s3`).

Use a Sonnet subagent to write the file.

## Required Frontmatter

```markdown
---
client: {client-slug}
project: {human-readable project name}
productive_id: {project ID number, or "ask" if unknown}
date: YYYY-MM-DD
status: queued
assignee: {full name}
person_id: {person_id from team-roster.md}
service_id: {service_id from team-roster.md}
duration_approx: {estimated total minutes as integer}
---
```

## Required Body

```markdown
# Productive Queue - {Client Name} - {Date}

## Session Summary
{2-4 sentences: what was done, what the deliverables were, what state things are in now. Written so a teammate who wasn't in this session can understand the work.}

## Tasks to Log

| Task | Time (est) | Assignee | Notes |
|------|-----------|----------|-------|
| {task title: sentence case, starts with action verb} | {N} min | {first name} | {what was done and why, specific enough to stand alone} |
```

## Quality Checklist
- Every task title starts with a verb (Review, Create, Debug, Set up, etc.)
- Notes column explains the *what* and *why*, not just "did stuff"
- Time estimates round to nearest 5 minutes
- If the session touched multiple clients, write one queue file per client
- If multiple team members were involved, include rows for each person
