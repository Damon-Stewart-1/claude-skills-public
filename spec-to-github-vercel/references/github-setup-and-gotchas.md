# GitHub Setup and Gotchas

How `create-repo.sh` builds a private repo under the `Earned-Impact` org, plus the six recurring gotchas the manual workflow hit.

## Repo create

```
gh repo create Earned-Impact/<slug> --private --description "..." --clone=false
```

The `--clone=false` flag is important. The script stages files in `/tmp/<repo>-create-$$/` and pushes from there. Cloning into the working dir first creates a chicken-and-egg problem with the empty-main scenario (see gotcha 4 below).

## Directory scaffold

The repo opens with:

- `docs/` source markdown for the spec, plus a `.gitkeep`.
- `pages/` Next.js pages (auto-detected by Vercel after `package.json` lands).
- Root: `README.md`, `.gitignore`, `package.json`, `middleware.js`.
- `.git/hooks/pre-push` the HTML-drift warning (warning only, does not block).

The expanded scaffold comes from `templates/repo-root-files.tpl`, which uses `===FILE: path===` markers to bundle the README, gitignore, and any other root-level files into one template. `create-repo.sh` runs an awk split to write each section to its destination path.

## Branch protection

After the initial push to `main`, lock it down. Use `gh api --input -` (JSON body), not `-f` field flags. Boolean and null values need JSON typing or GitHub rejects them with errors like `"true" is not a boolean`.

```
gh api -X PUT /repos/Earned-Impact/<slug>/branches/main/protection --input - <<'JSON'
{
  "required_status_checks": null,
  "enforce_admins": false,
  "required_pull_request_reviews": null,
  "restrictions": null,
  "allow_force_pushes": false,
  "allow_deletions": false
}
JSON
```

For internal spec repos a permissive policy is fine. Force-push and delete are off; no required reviews because the repo is one-person on the EI side. If a future repo needs gitleaks or secret-scanning gates, add the keys to the JSON body (`security_and_analysis[secret_scanning][status]=enabled` etc.) and quote any bracketed keys in zsh.

## Idempotency precheck

Before any create call, ask GitHub if the repo already exists:

```
gh api /repos/Earned-Impact/<slug> --silent
```

Exit 0 means the repo is already there. The script exits 10 with a message; the skill main turn surfaces the 3-option menu:

1. Abort. Stop; the user resolves the conflict.
2. Use existing. Skip create-repo entirely. Run stage + deploy against the existing repo.
3. Delete and rebuild. The user must type the repo slug verbatim before `gh repo delete Earned-Impact/<slug> --yes` runs.

Default is option 1. Never run option 3 without the verbatim slug confirmation.

## The six gotchas

1. **Em-dash hook on prose.** The hook blocks `Write` and `Edit` on any prose file that contains an em-dash, en-dash, or double-hyphen used as a dash substitute. README templates, commit messages, PR descriptions, and any markdown in the repo all trigger it. Rewrite with commas, periods, colons, or parentheses. Code files (.js, .json, .sh, .py) are excluded.

2. **Pending GitHub invites lock their permission level.** Sending `gh api -X PUT /repos/<r>/collaborators/<user> -f permission=admin` on a user with a pending invite does not upgrade the invite. The change applies only if the invite has been accepted. To change a pending invite, delete it first (`gh api -X DELETE /repos/<r>/invitations/<id>`) then re-invite at the new level.

3. **Vercel scope flag is mandatory.** `vercel link` without `--scope earned-impact-fka-amp-local` deploys to the personal account. There is no warning. Always pass the scope on link, env add, and deploy. See `vercel-setup.md`.

4. **First commit to empty main fails.** `gh repo create` makes a repo with no default branch HEAD. Pushing a feature branch and then opening a PR against `main` returns 404. Fix: scaffold files locally, commit on `main` first, push `main` with `-u origin main`. The branch then exists; subsequent feature branches and PRs work.

5. **HTML drift on push.** Markdown source and rendered HTML live in the same repo. They can fall out of sync if the user edits the markdown without rerunning `/render`. The git pre-push hook warns at push time but does not block. The README documents the manual regen command. Automated regen is v2.

6. **`gh api -f` types everything as a string.** Fields the API expects as boolean, integer, or null get rejected. Always use `--input -` with a JSON heredoc when the body has non-string values. This bit branch protection setup more than once.
