# Failure Modes

Recurring patterns from the manual reference implementation, plus a few that surfaced during the skill build. Each entry: what fails, why, workaround.

## 1. Em-dash hook blocks Write/Edit on prose

**What fails.** Authoring or editing any markdown, text, or prose-bearing file (README, SKILL.md, references, HTML body content) that contains an em-dash, an en-dash, or a double-hyphen used as a dash substitute.

**Why.** The hook at `~/.claude/hooks/no-em-dashes.sh` (or wherever it lives in the user's setup) scans content before Write/Edit lands. It blocks on `\-\-`, `—`, and `–`. The intent is to keep all generated prose using commas, periods, colons, or parentheses instead. Double-hyphens are an AI tell as much as em-dashes are.

**Workaround.** Pre-write scan before invoking Write or Edit:

```
grep -nE '\-\-|—|–' /tmp/draft.txt
```

If a hit shows up inside a code block, code fence, CLI flag (`--dry-run`, `--scope`), or table separator (`|---|`), it is safe; the hook excludes code regions. Hits in prose paragraphs need to be rewritten. The pattern that catches most cases: replace `word -- word` with `word, word` or two sentences.

## 2. env-guard.sh kills `vercel env add` with command-line passwords

**What fails.** Any bash command where a secret appears as a literal on the command line or inside a heredoc body. Common form: `echo "$PW" | vercel env add SITE_PASSWORD production` or a heredoc that prints the password.

**Why.** The env-guard hook (`~/ei-claude-plugin/hooks/env-guard.sh`) does static analysis on bash command bodies for secret-exposure patterns. It blocks before bash executes. The hook is correct (the secret would otherwise end up in `ps` output during the brief execution window), but the block is easy to forget.

**Workaround.** Write the password to a temp file (`umask 077` first so the file is 0600), redirect into stdin of the env-add command, delete the temp file.

```
umask 077
printf '%s' "$PASSWORD" > /tmp/<slug>-pw.txt
vercel env add SITE_PASSWORD production --scope earned-impact-fka-amp-local < /tmp/<slug>-pw.txt
rm -f /tmp/<slug>-pw.txt
```

The hook does not read file contents, only command-line bodies. Stdin redirection from a file is allowed.

## 3. Dispatch output path: never write to `~/.claude/jobs/`

**What fails.** A dispatched Claude job (`claude -p --permission-mode bypassPermissions ...`) tries to write its summary or log to `~/.claude/jobs/<name>.md`. The write silently no-ops. The dispatch exits 0 with empty output. You lose the whole job result.

**Why.** `~/.claude/` is a sensitive write path. The Write tool is blocked there even under `bypassPermissions`. Headless `claude -p` invocations hit the same block.

**Workaround.** Always write dispatch output to `~/Claude-Stuff/jobs/<name>.md` (or any non-`~/.claude/` directory). When asking a dispatched job to summarize its work, explicitly include the output path in the prompt:

> "Write a summary to `~/Claude-Stuff/jobs/<name>.md` with one line per file plus an `ALL_DONE` sentinel."

## 3b. `--max-budget-usd` cap eats reads before any Writes happen

**What fails.** A dispatched job with a tight USD cap (e.g., `--max-budget-usd 0.50`) exits with `Error: Exceeded USD budget (0.5)` before producing any output. The job's first action is reading the mandatory context files listed in the prompt; those reads alone burn through the cap if the prompt asks for more than three or four reads.

**Why.** The budget includes ALL token cost, not just generation. Each Read tool call against a meaningful file (a plan, a handover, a memory note) costs real tokens. A prompt that begins "read these 6 files first" can easily consume $0.30 to $0.60 just on the read phase, before the model is asked to write anything. The plan's $0.50 cap for Phase 4 was set without modeling read cost.

**Workaround.** Two options. Pick based on whether the dispatched job genuinely needs to read the files itself, or whether the caller can pre-load the content:

1. **Raise the cap.** For dispatched jobs with N+ mandatory file reads, set `--max-budget-usd $((N * 0.50))` as a rough rule, with a minimum of $2 for any non-trivial job. The actual cost is usually well under the cap; the cap is a runaway guard, not a target.

2. **Inline the content.** Read the files in the calling instance, paste their full content into the dispatch prompt (under XML tags or "Here is the plan: ..." preamble), and tell the dispatched job NOT to read them. Costs the caller's context, but skips the dispatched job's read phase entirely. Best when the caller already has the files loaded.

Caveat: `--max-budget-usd` is reported as a no-op on Claude Max plans. If the flag does not enforce on the user's plan, the failure mode is "the job ran longer than expected and you got a wall-time surprise" rather than a hard exit. Calibrate by user plan.

## 4. Idempotency on re-run: detect existing repo, surface menu

**What fails.** Running the skill twice on the same client slug. Without a precheck, the second run tries to `gh repo create` an existing repo and either errors mid-flight (creating a partial state) or, worse, silently writes to an unrelated repo if the name matches something else.

**Why.** The skill does not own state across runs. The user might rerun after a flaky network drop, a Vercel auth expiry, or an intentional retry. The skill must detect the existing state and ask.

**Workaround.** `create-repo.sh` runs a precheck:

```
gh api /repos/Earned-Impact/<slug> --silent && echo "exists"
```

If the repo exists, the script exits 10. The skill main turn surfaces the 3-option menu (abort / use-existing / delete-and-rebuild). Option 3 requires the user to type the repo slug verbatim before `gh repo delete` runs. Never auto-destroy.

## 5. HTML drift: markdown updated, rendered HTML stale

**What fails.** The user edits `docs/spec.md` after the initial deploy. The next push to `main` triggers a Vercel redeploy, but the rendered HTML in `pages/index.js` is still the old version. The live URL shows stale content while the source-of-truth markdown is correct.

**Why.** v1 ships a static `getStaticProps` that reads `docs/spec.md` at build time. If the user is using a pre-rendered HTML pattern instead (output from `/render`), the rendered file lives separately and the user must regen it manually after editing the markdown.

**Workaround.** Two mitigations ship in v1:

1. The git pre-push hook (installed by `create-repo.sh` from `templates/git-pre-push.tpl`) warns at push time if `docs/spec.md` is newer than `pages/index.js`. Warning only; does not block.
2. The README includes the manual regen command (`/render` against the markdown source).

v2 should add a GitHub Action that runs the renderer on every push to `main` so the rendered HTML never drifts. Out of v1 scope.

## 6. Pending GitHub invites lock permission level (deferred to v2)

**What fails.** A client collaborator is invited at one permission level (e.g., `read`). Before they accept, you decide they need `triage` or `admin`. You run `gh api -X PUT /repos/<r>/collaborators/<user> -f permission=triage`. The invite remains at the original level. The PUT does not upgrade pending invites.

**Why.** GitHub treats accepted-collaborator permission and pending-invite permission as separate states. PUT updates accepted collaborators only.

**Workaround.** Delete the invite, then re-invite at the new level:

```
gh api -X DELETE /repos/<r>/invitations/<invitation-id>
gh api -X PUT /repos/<r>/collaborators/<user> -f permission=triage
```

The skill does not invite client collaborators in v1. This entry exists so the next person who adds invite logic (v2) knows about the gotcha. Until then, all client invites are manual; the README documents the one-line command.
