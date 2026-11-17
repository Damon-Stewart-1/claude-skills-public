---
name: plugin-ei-update-ship
description: "Ship a finished ei-claude-plugin change end to end: catch the branch up with main, set the plugin.json version to one patch above main, run the changed skills' tests, push, squash-merge, install with ship-plugin.sh, and verify the installed copy. Use when a plugin PR is open or ready, or when it shows CONFLICTING because main moved the version. Triggers on /plugin-ei-update-ship, 'ship the plugin', 'merge and install the plugin change', 'plugin PR is conflicting'."
user_invocable: true
---

# plugin-ei-update-ship

## The short version

- **What it does:** takes a change to `~/ei-claude-plugin` from "PR is open" to "merged, installed and checked".
- **Handles the version collision:** other sessions merge all day, so the version on the branch goes stale. The skill merges main and sets the version to one patch above main at merge time.
- **Stops on anything it should not decide:** a conflict in any file other than `plugin.json`, a failing test, or a blocked hook.
- **Asks once:** one numbered confirm before pushing and merging, skipped if you said "LFG" or already told the session to ship.
- **Input:** a PR number, a branch name, or nothing (uses the current branch).

## Usage

```
/plugin-ei-update-ship            current branch
/plugin-ei-update-ship 192        PR #192
/plugin-ei-update-ship feat/foo   branch feat/foo
```

---

## Reference for Claude

### Rules (read before stage 1)

- **Every git state change is its own Bash call.** The protect-main hook blocks the whole Bash call that contains a push to main, so chained steps before it silently never run. Reads can be chained; `merge`, `checkout`, `commit`, `push`, `pull` and `gh pr merge` each get their own call.
- **Never push to main, never bypass a hook.** If a hook blocks a step, stop and report the hook's message word for word.
- **Version rule:** the branch's `plugin.json` version must be exactly one patch above `origin/main` at merge time. Never hardcode a version from a plan.
- **Race check:** right before merging, re-read `origin/main`'s version. If it moved since stage 3, go back to stage 2.
- **`claude plugin list` is not proof.** It reads the repo folder directly, so it shows the branch's version even when nothing is installed. Only the cache folder, and tests run from inside it, count as verification.
- **Scope:** never edit skill content, never resolve a conflict in any file except `.claude-plugin/plugin.json`, never write to BigQuery, Slack or email.
- **Stop at the first failure** with a one-line reason naming the stage.

### Stage 0: resolve the target

All commands run in `~/ei-claude-plugin`.

- PR number given: `gh pr view <N> --json headRefName,number,title,url`, then check out that branch (own call).
- Branch given: check it out (own call), then `gh pr list --head <branch> --json number,title,url`.
- Nothing given: `git branch --show-current`, then look up its PR the same way.

### Stage 1: preflight

```bash
cd ~/ei-claude-plugin && git status --porcelain && git branch --show-current && git config user.email && gh auth status
```

Fail if: `git status --porcelain` prints anything, the branch is `main`, the email is not your configured git email, or `gh auth status` fails.

### Stage 2: catch up with main

```bash
cd ~/ei-claude-plugin && git fetch origin
```

```bash
cd ~/ei-claude-plugin && echo "branch: $(python3 -c 'import json;print(json.load(open(".claude-plugin/plugin.json"))["version"])')" && echo "main:   $(git show origin/main:.claude-plugin/plugin.json | python3 -c 'import json,sys;print(json.load(sys.stdin)["version"])')" && git merge-base --is-ancestor origin/main HEAD && echo "main already merged" || echo "main has moved"
```

If main has moved, merge it (own call):

```bash
cd ~/ei-claude-plugin && git merge --no-commit --no-ff origin/main
```

A non-zero exit here usually means conflicts. That is expected; continue to stage 3.

### Stage 3: version

List conflicted files:

```bash
cd ~/ei-claude-plugin && git diff --name-only --diff-filter=U
```

- **Any file other than `.claude-plugin/plugin.json`:** stop. Run `git merge --abort` (own call), list the files, and hand back to Damon. Never auto-resolve.
- **Only `plugin.json`, or nothing:** take main's file if it conflicted (own call):

```bash
cd ~/ei-claude-plugin && git checkout --theirs .claude-plugin/plugin.json
```

Then set the version to one patch above main:

```bash
cd ~/ei-claude-plugin && python3 - <<'EOF'
import json, subprocess
main = json.loads(subprocess.check_output(["git", "show", "origin/main:.claude-plugin/plugin.json"]))["version"]
major, minor, patch = main.split(".")
target = f"{major}.{minor}.{int(patch) + 1}"
p = ".claude-plugin/plugin.json"
d = json.load(open(p))
d["version"] = target
with open(p, "w") as f:
    json.dump(d, f, indent=2)
    f.write("\n")
print(f"main {main} -> branch {target}")
EOF
```

Stage and commit (two own calls). If a merge is in progress, `--no-edit` keeps the merge message; otherwise use a plain message.

```bash
cd ~/ei-claude-plugin && git add .claude-plugin/plugin.json
```

```bash
cd ~/ei-claude-plugin && if [ -f .git/MERGE_HEAD ]; then git commit --no-edit; else git diff --cached --quiet || git commit -m "chore: set plugin version to $(python3 -c 'import json;print(json.load(open(".claude-plugin/plugin.json"))["version"])')"; fi
```

Confirm `git status --short` is empty. Record the target version as `V` and main's version as `M`.

### Stage 4: tests

Find changed skills and run each one's tests:

```bash
cd ~/ei-claude-plugin && git diff --name-only origin/main...HEAD | awk -F/ '$1=="skills"{print $2}' | sort -u
```

For each name, if `skills/<name>/tests/` exists:

```bash
cd ~/ei-claude-plugin/skills/<name> && python3 -m pytest tests -q
```

- A failing test stops the run.
- No changed skill has a `tests/` folder, or pytest collects nothing: report "no tests found for <names>". That is reported, not counted as a pass.
- Keep the raw summary line of each run for the report.

### Confirm before stage 5

Unless Damon said "LFG" or already told this session to ship, ask one numbered question and wait:

```
1. Push <branch>, merge PR #<N> (version <V>, main is <M>), and install? (yes / no)
```

### Stage 5: push and PR

```bash
cd ~/ei-claude-plugin && git push -u origin <branch>
```

- No PR yet: `gh pr create --fill` (own call), then read its number.
- PR title names an old version (any `x.y.z` other than `V`): `gh pr edit <N> --title "<title with V>"`.

### Stage 6: merge

Race check first:

```bash
cd ~/ei-claude-plugin && git fetch origin && git show origin/main:.claude-plugin/plugin.json | python3 -c 'import json,sys;print(json.load(sys.stdin)["version"])'
```

If this is not `M`, go back to stage 2. Otherwise:

```bash
cd ~/ei-claude-plugin && gh pr view <N> --json mergeable,mergeStateStatus
```

Require `"mergeable":"MERGEABLE"`. If `mergeStateStatus` is `BLOCKED` or `BEHIND`, report it and stop. GitHub sometimes returns `UNKNOWN` for a few seconds after a push; re-read once before treating it as a failure.

```bash
cd ~/ei-claude-plugin && gh pr merge <N> --squash --delete-branch
```

### Stage 7: install

Three own calls:

```bash
cd ~/ei-claude-plugin && git checkout main
```

```bash
cd ~/ei-claude-plugin && git pull --ff-only
```

```bash
cd ~/ei-claude-plugin && ./scripts/ship-plugin.sh
```

No `--bump`: the version is already in the merged PR. Confirm main's `plugin.json` now reads `V`.

### Stage 8: verify the installed copy

```bash
ls -d ~/.claude/plugins/cache/ei-local-marketplace/ei-claude-plugin/<V>/
```

Then rerun every stage 4 test from inside the cache:

```bash
cd ~/.claude/plugins/cache/ei-local-marketplace/ei-claude-plugin/<V>/skills/<name> && python3 -m pytest tests -q
```

A missing folder or a failing test here is a failed ship, even if `ship-plugin.sh` printed OK.

### Stage 9: report

One short block for Damon:

- PR URL and merge commit (`git log -1 --format=%H main`)
- Installed version `V` (main was `M` before the merge)
- Raw pytest summary lines, repo and cache, or "no tests found for <names>"
- Restart Claude Code to load the new version.
