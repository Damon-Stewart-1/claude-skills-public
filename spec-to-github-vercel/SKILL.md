---
name: spec-to-github-vercel
description: This skill should be used when the user wants to deploy a locked spec to a private GitHub repo with a password-gated Vercel render. Triggers on "deploy this spec", "ship spec to GitHub", "set up Vercel for [client]", "stand up the [client] spec repo", "deploy [client] spec". Also handles retroactive JSON-trace emission for already-deployed specs via the --trace-only flag; triggers on "emit trace for existing client", "retroactive trace for [client]", "stand up JSON trace for existing repo". Creates an Earned-Impact org private repo plus a Vercel project under earned-impact-fka-amp-local with an edge-middleware password gate. Internal-only by default; client invites are handled manually outside this skill.
effort: medium
user_invocable: true
---

# spec-to-github-vercel

Mechanical deploy harness. Takes a locked spec markdown (and optionally a rendered HTML) and produces a private GitHub repo plus a password-gated Vercel render in roughly 30 minutes.

## What this skill does

1. Creates a private GitHub repo under `Earned-Impact`, scaffolds the directory layout, sets branch protection, installs a git pre-push warning hook.
2. Stages Next.js scaffolding (middleware, login page, auth endpoint, package.json) into `/tmp/<client-slug>-vercel-staging/`.
3. Pushes the staged files, links Vercel under `earned-impact-fka-amp-local`, adds `SITE_PASSWORD` to the production environment, deploys, and verifies the gate via two curl checks.

## What this skill does NOT do

- It is not a spec writer. The user authors the spec markdown elsewhere.
- It is not a markdown-to-HTML renderer. Use `/render` for that.
- It does not invite client collaborators. Client access is handled by the user manually via `gh api`.
- It does not work cross-org. GitHub is `Earned-Impact` only. Vercel is `earned-impact-fka-amp-local` only.

## Inputs

| Input | Required | Default |
|-------|----------|---------|
| `client_slug` | yes | none (e.g., `zenith`, `kamari`) |
| `spec_path` | yes | absolute path to the locked spec markdown |
| `rendered_html_path` | no | absolute path to a pre-rendered HTML file. If omitted, the skill dispatches `/render` against `spec_path`. On render failure, falls back to a markdown-pre rendering of `docs/spec.md` (no brand styling, warning emitted). |
| `password` | no | generated 8-char if not provided |
| `repo_suffix` | yes | e.g., `spec`, `waterfall`, `dashboard` (final repo name is `{client_slug}-{repo_suffix}`) |
| `--dry-run` | no | print actions, exit without side effects |

The HTML path is also recorded in the JSON trace as `rendered_html_path` (null when the fallback fired).

## Pre-flight checks

Before running any of the three scripts, confirm:

- `gh auth status` reports an authenticated user with `Earned-Impact` org access.
- `git config user.email` reports an Earned Impact address (per the workflow rule, not the laptop default).
- `vercel --version` runs; the user is logged into the `earned-impact-fka-amp-local` scope.

If any check fails, surface the failure to the user and stop. Do not attempt to repair authentication automatically.

## Idempotency menu

If the repo already exists under `Earned-Impact/<client_slug>-<repo_suffix>`, the skill must NOT silently overwrite. Run a precheck:

```bash
gh api "/repos/Earned-Impact/<client_slug>-<repo_suffix>" --silent
```

If the precheck returns 200, surface three options to the user:

1. Abort. Stop the run; the user resolves the conflict manually.
2. Use existing. Skip the create-repo step; reuse the repo and update the Vercel project against it.
3. Delete and rebuild. Destructive. Require the user to type the repo slug verbatim to confirm before invoking `gh repo delete`.

Default is option 1 (abort). Never run option 3 without verbatim slug confirmation.

## Phase order

The work is split across three scripts in `scripts/`. Run them in order:

1. `scripts/create-repo.sh <client_slug> <repo_suffix>` writes the README, gitignore, and git pre-push hook from templates, initializes main via the GitHub API, applies branch protection, and pushes the initial commit.
2. `scripts/stage-vercel-files.sh <client_slug> <password> [--spec-path <path>] [--rendered-html <path> | --auto-render]` expands templates into `/tmp/<client_slug>-vercel-staging/`. Substitution is `envsubst` with a whitelist. JSON-safe values are pre-escaped via `jq -Rs .`. If `--rendered-html` is supplied, it is copied to `staging/public/spec.html`. If `--auto-render` is set (requires `--spec-path`), the script invokes `~/bin/render --client <spec-path>` (the print-ready brand treatment), parses the produced HTML path, and copies it. Render failure emits a warning and falls back silently (markdown-pre at runtime).
3. `scripts/deploy.sh <client_slug>` copies the staged files into the cloned repo, commits, pushes, links Vercel with the team scope, adds `SITE_PASSWORD` via the env-guard-safe temp-file pattern, deploys to production, and runs the verify curls.

All three scripts honor `DRY_RUN=1` and exit 0 without side effects if set.

## Dry-run mode

Set `DRY_RUN=1` before invoking any script. Each script prints the commands it would run and exits 0. Use this on the first run for a new client to verify the repo name, Vercel project name, and env var values before any state lands. Required for the smoke-test workflow.

## Expected client agent frontmatter

If a client has a file at `~/.claude/agents/<client_slug>.md`, the skill MAY read its frontmatter to extract metadata like `repo_owner: Earned-Impact` or `vercel_team: earned-impact-fka-amp-local`. v1 hardcodes both; reading the agent file is optional. The minimal frontmatter shape:

```yaml
---
name: <client_slug>
repo_owner: Earned-Impact
vercel_team: earned-impact-fka-amp-local
---
```

v1 does not require this file to exist.

## Failure modes

Six known patterns from the manual reference implementation. See `references/failure-modes.md` for the full catalog with workarounds. Highlights:

- The em-dash hook blocks `Write` and `Edit` on prose files. Run a pre-write scan (`grep -E '\-\-|—|–'`) before authoring any template that touches markdown.
- `env-guard.sh` kills `vercel env add <NAME> production` when the password is on the command line or in a heredoc. Workaround: write the password to `/tmp/<slug>-pw.txt`, pipe in via stdin, delete after.
- First commit to an empty `main` fails. Init main via `gh api POST /repos/.../git/commits` with an empty tree, then rebase.
- Pending GitHub invites lock permission level; cannot upgrade via PUT. Delete and re-invite.
- Vercel scope flag is mandatory or you deploy to the personal account.
- HTML drift: the rendered HTML can lag the markdown source. See HTML drift section below.

## HTML drift

If the user updates the spec markdown after deploy, the rendered HTML in the repo will be stale. v1 ships two mitigations:

1. The git pre-push hook (installed by `create-repo.sh` from `templates/git-pre-push.tpl`) warns if `spec.md` is newer than `spec.html` at push time. Warning only; does not block the push.
2. The README includes the manual regen command for `/render` so the user can rerun on demand.

Automated regen on push is deferred to v2.

## After the deploy

The skill outputs:

- The live Vercel URL.
- The password (from input or generated).
- The repo URL.
- A 2-line summary suitable for pasting into a client message: "Render: <url>. Password: <pw>."

The user handles the client invite manually if the spec is going external.
