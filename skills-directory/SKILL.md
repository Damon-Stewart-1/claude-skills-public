---
name: skills-directory
description: "Scan all enabled plugins and personal skills, rebuild the EI Skills Directory HTML artifact, and push it to the Earned-Impact GitHub repo. Use when skills have been added, removed, or changed and the directory page is out of date. Triggers on: '/skills-directory', 'update skills directory', 'refresh skills directory', 'rebuild skills page', 'skills html is outdated'."
---

# Skills Directory

Scans all enabled plugins and personal skills, extracts their names and descriptions, rebuilds the full EI Skills Directory HTML artifact, and commits it to GitHub.

## What this skill does

1. Reads `~/.claude/settings.json` to determine which plugins are enabled
2. Scans all SKILL.md files across every enabled plugin cache path + personal skills
3. Extracts name, description, trigger, tier (personal/team/plugin), and source plugin
4. Updates `App.tsx` in `~/ei-skills-directory/` with the full current inventory
5. Bundles to `bundle.html` via the web-artifacts-builder script
6. Copies the output to `~/Claude-Stuff/ei-skills-directory.html`
7. Commits and pushes to the `Earned-Impact/ei-skills-directory` GitHub repo

## Skill source paths

Run the scan script to regenerate the inventory JSON:

```bash
~/bin/skills-directory-scan.sh
# Output: ~/Claude-Stuff/skills-directory/inventory-YYYY-MM-DD.json
```

Then read the JSON to get current skill inventory before updating App.tsx.

Scan locations. Skip `skills-disabled/` and `_archived` subdirectories. Skip any plugin where `enabledPlugins` is `false`.

| Tier | Source path |
|------|------------|
| personal | `~/.claude/skills/*/SKILL.md` |
| team | `~/.claude/plugins/cache/ei-local-marketplace/ei-claude-plugin/*/skills/*/SKILL.md` |
| document-skills | `~/.claude/plugins/cache/anthropic-agent-skills/document-skills/*/skills/*/SKILL.md` (newest hash) |
| knowledge-work:data | `~/.claude/plugins/cache/knowledge-work-plugins/data/*/skills/*/SKILL.md` |
| knowledge-work:sales | `~/.claude/plugins/cache/knowledge-work-plugins/sales/*/skills/*/SKILL.md` |
| claude-official | `~/.claude/plugins/cache/claude-plugins-official/*/(any version)/skills/*/SKILL.md` |

## Extraction logic

For each SKILL.md:
- Parse YAML frontmatter between `---` delimiters
- Extract `name` (fall back to directory name)
- Extract `description` (first 300 chars for card; full text in modal)
- Set `trigger` to `/<name>`
- Infer `tier` and `plugin` from path

## Category assignment

First match wins:

| Category | Keywords |
|----------|----------|
| Planning | plan, grill, prd, swe-mode, weekly, daily, morning |
| Session | dispatch, jobs, clear-prep, fleet, sync, preflight |
| Client Ops | granola, intel-onboard, launch-project, new-client, quarterly-gtm, resend-email |
| Command Center | cc-write, update-weekly-plan, command-center |
| Data | bigquery, data, sql, analyze, explore, validate, viz, dashboard, statistical |
| Design | design, figma, canvas, art, theme, brand, frontend |
| Review | review, tdd, captain, improve-codebase |
| Project Mgmt | issues, stacked-pr, to-issues, productive |
| Tooling | chrome, html-gate, prompt, pdf, docx, xlsx, pptx, mcp, render, skills |

Default to "Tooling" when no match.

## Design system

The HTML uses Earned Impact tokens (canonical, sourced from `/earned-impact-design` skill and Figma node 2002:5340):

- **Fonts:** DM Serif Display (headings), Poppins (body/UI), Roboto Mono (metadata/triggers)
- **Colors:** Obsidian #131315 background, Ivory #F0F0F0 text, Power Pink #FF70DB primary accent, Sky Blue #AFD7E9 inline highlights, Fog Gray #909DA3 secondary text, full tints for category badges
- **Spacers:** xxs=4, xs=8, s=12, m=16, l=24, xl=32, 2xl=40, 3xl=48
- **Radius:** xs=4, s=8, m=12, l=16
- **Header:** Obsidian + pink 30% dividing line + organic backdrop SVG (Figma node 4049:1875) at low opacity. Stored at `~/ei-skills-directory/public/assets/organic-bg.svg`.

When rebuilding, keep the `TOKENS` constant and component layer intact. Update only the skill data arrays.

## Updating App.tsx

Source: `~/ei-skills-directory/src/App.tsx`. Update `PERSONAL_SKILLS`, `TEAM_SKILLS`, `PLUGIN_SKILLS`. Each item:

```ts
{ name: string, trigger: string, desc: string, category: string, plugin: string }
```

## Building

```bash
cd ~/ei-skills-directory
# Newest document-skills hash (do NOT hardcode - the hash changes on plugin updates)
DOC_SKILLS_DIR="$(ls -td ~/.claude/plugins/cache/anthropic-agent-skills/document-skills/*/ | head -1)"
bash "${DOC_SKILLS_DIR}skills/web-artifacts-builder/scripts/bundle-artifact.sh"
cp bundle.html ~/Claude-Stuff/ei-skills-directory.html
```

## Pushing to GitHub

Target repo: `Earned-Impact/ei-skills-directory`. Default branch is `init` (direct main pushes are blocked by an org hook).

```bash
cd ~/ei-skills-directory
git config user.email   # must be damon@earnedimpact.org
git checkout init
git add bundle.html src/App.tsx public/assets/organic-bg.svg
git commit -m "update: skills directory <date> (<N> skills)"
GH_TOKEN=$(gh auth token) git push origin init
```

## After completion

Report:
- Total skills by tier (personal, team, plugin)
- Any skills added or removed since the previous App.tsx
- GitHub commit URL
- Local: `~/Claude-Stuff/ei-skills-directory.html`
