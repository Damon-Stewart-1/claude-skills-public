---
name: html-gate
description: Intent router for HTML generation and rendering. Routes to /render (re-render existing artifact) or /implement-html (generate new HTML). Use when the user has explicitly invoked /html-gate or when there is ambiguity between re-rendering an existing document and generating something new from a prompt.
user_invocable: true
---

# html-gate

Routes to `~/bin/html-gate "$@"`. The binary detects argument shape and dispatches:

## Invocation

```bash
~/bin/html-gate <input>
~/bin/html-gate --client <input>
~/bin/html-gate --prompt <text>
```

## Routing table (for documentation only - the binary implements this)

| Argument shape | Routes to | Why |
|---|---|---|
| File exists at resolved path (bare plan name, relative, or absolute) | `~/bin/render <path>` | Re-render existing artifact |
| Matches `owner/repo#N` or GitHub issue URL | `~/bin/render --gh <ref>` | GitHub issue render |
| `--client` flag | `~/bin/render --client <path>` | Mode 2 client/PDF |
| `--prompt` flag | `~/bin/implement-html "<prompt>"` | Force generate |
| Anything else (no file at path, not GitHub) | `~/bin/implement-html "<prompt>"` | Fresh generation |

## When implement-html is not built

If the generate path fires and `~/bin/implement-html` does not exist, html-gate prints:

```
/implement-html is not yet built.
```

And exits 1. It does NOT silently fall back to `/render`. This is intentional.

## What html-gate does NOT do

- Does not import or modify `/render` logic
- Does not become the new `/render` -- users can still call `/render` directly
- Does not auto-detect "did the user mean a prompt that looked like a path"
