---
name: render
description: Multi-source HTML renderer with EI design system. Replaces /plan-view. Renders markdown plans, client documents (print-ready), and GitHub issues as branded HTML. Three modes: default (local, Chrome), --client (print-ready PDF, Safari), --gh (GitHub issue via gh CLI).
user_invocable: true
---

# Render

Render any markdown document or GitHub issue as EI-branded HTML.

## Usage

```
/render <input>                    -- Mode 1: local plan/doc, opens Chrome
/render --client <input>           -- Mode 2: print-ready PDF, opens Safari
/render --gh <owner/repo#N>        -- Mode 3: GitHub issue, opens Chrome
/render --template <name> <input>  -- override template: plan | status | longform
```

## Inputs

**Mode 1 and 2 (file):**
- Bare name: looks in `~/.claude/plans/` (adds .md if missing)
- Relative path: `./local-file.md`
- Absolute path: `/full/path/to/file.md`

**Mode 3 (GitHub):**
- Shorthand: `owner/repo#N`
- Full URL: `https://github.com/owner/repo/issues/N`

## Execution

Run the shell script:

```bash
~/bin/render [--client|--gh] [--template plan|status|longform] "<argument>"
```

## Output paths

| Mode | Directory |
|------|-----------|
| Mode 1 (local) | `~/Claude-Stuff/rendered/local/{slug}-{YYYYMMDD-HHMMSS}.html` |
| Mode 2 (client) | `~/Claude-Stuff/rendered/client/{slug}-{YYYYMMDD-HHMMSS}.html` |
| Mode 3 (GitHub) | `~/Claude-Stuff/rendered/gh/{org}-{repo}-issue-{N}-{YYYYMMDD-HHMMSS}.html` |

## Template auto-selection

The script picks a template automatically from source signals. No user selection needed.

| Template | Signals |
|----------|---------|
| Implementation Plan (default) | `## Phase` headers, file under `~/.claude/plans/`, `phases:` frontmatter |
| Status Report | Filename contains `status`, `weekly`, `report`; or `kind: status` frontmatter |
| Long-form Document | Markdown >800 words without phase structure; Mode 3 issues >300 words |

Override with `--template plan|status|longform`.

## Design system

- Canvas: Ivory White (`#F0F0F0`) across all modes
- TL;DR: dark-inverted (Mode 1/3) or Power Pink left-border (Mode 2/client)
- Done/success: Ember Orange (`#F35F36`) timeline dots
- Attention/blocked: Power Pink (`#FF70DB`) left borders and dots
- Typography: DM Serif Display (headings), Poppins (body), Roboto Mono (labels/meta)
- 12px font floor on all text
- Sticky sidebar (Owner, Status, Due, Timeline) from frontmatter fields

## Mode 2 specifics

- Sanitizes secrets before render (sk-, ghp_, Bearer, passwords, connection strings)
- Opens Safari for print-to-PDF workflow
- Mandatory `@media print` block: `print-color-adjust: exact`, `details[open]`, `position: static`, no overflow clipping, `break-inside: avoid` on sections
- Power Pink left-border TL;DR (professional PDF tone, less ink than dark-inverted)
- No debug footer or internal metadata

## Mode 3 specifics

- Preflight checks `gh auth status`, fails with actionable message if stale
- Fetches: number, title, body, state, labels, assignees, comments, createdAt, updatedAt, url
- Renders: state badge (open/closed), label chips, sticky sidebar (state, assignees, dates), comments in chronological order
- TL;DR: first paragraph of issue body (or first 280 chars)

## Frontmatter fields honored

| Field | Used for |
|-------|---------|
| `title:` | Document title (overrides H1) |
| `tldr:` | TL;DR block content (priority 1; falls back to ## Context first para, then H1 first para) |
| `kind:` | `status` triggers Status template |
| `owner:` | Sidebar Owner panel |
| `status:` | Sidebar Status panel |
| `due:` | Sidebar Due panel |
| `phases:` | Comma-separated phase list for milestone timeline |

## Auto-derived sidebar panels

When frontmatter owner/status/due are absent, the sidebar derives:
- **Open Questions count** from `## Open Questions` section item count
- **Risks count** from `## Risks` section item count
- **Last Updated** from file mtime

## Section chips and collapse

- Every `## Header` gets an oat-chip numbered badge (e.g., `01`, `02`) via a single html.parser pass
- Documents with > 5 sections auto-collapse into `<details>` blocks (first 5 open); an "Expand all" button appears
- Mode 2 (client/PDF): `@media print` forces all `<details>` open so nothing is hidden in the PDF

## Risk chip map

When `## Risks` section exists with 1+ items, a neutral oat chip map appears above the body content. Each chip anchor-jumps to its risk item with a 1.4s highlight flash. Severity coloring is deferred to v2.

## What /render does NOT do

- Does not generate content from a prompt (that is /html or /frontend-design)
- Does not modify the source file
- Does not fetch non-GitHub URLs (pipe through /chrome-headless first, then pass output)
- Does not render PRs, file blobs, or repo READMEs (deferred to v2)
- Does not generate SVG diagrams with auto-computed coordinates

## Retiring /plan-view

`~/bin/plan-view` now redirects to `/render`. Delete after 30 days (after ~2026-06-11).
