# Sub-skill invocation pattern

This skill's BigQuery slot calls `bigquery-outbound-setup` as a sub-skill rather than absorbing its DDL-generation logic. The Skill tool is turn-level, callable only from a Claude conversation, not from a bash script. Phase 0.5 verified which of three invocation patterns works under dispatch.

## Patterns considered

(a) **Inline absorb.** Rewrite `bigquery-outbound-setup`'s read-plan + generate-DDL + execute logic directly into `setup-bigquery.sh`. Cost: ~500 lines of duplication, loses every future improvement landed in the canonical skill, defeats the purpose of having a sub-skill.

(b) **Dispatched sub-skill.** `setup-bigquery.sh` writes a temp plan file with the extracted parameters (CLIENT_SLUG, GCP_PROJECT, DATASET, CRM, SEGMENTS, GEOS), then shells out via `claude -p --permission-mode bypassPermissions "invoke /bigquery-outbound-setup against <plan-path>"`. The dispatched session runs the Skill tool inside its own context. Output is captured to the dispatch log; sentinel `===SLOT_DONE===<code>` is appended.

(c) **Main-instance orchestration.** v2's main turn invokes the sub-skill directly via the Skill tool. The other 3 slots can still dispatch in parallel; only the BQ slot stays main-instance. Cost: removes parallelism for BQ (which is usually the heaviest slot), but eliminates the dispatch-context-cost risk that bit Phase 4 of v1.

## Verification result

**Pattern locked: (b) dispatched sub-skill.**

Phase 0.5.1 test (2026-05-15): a `claude -p` dispatched job invoked the Skill tool against `bigquery-outbound-setup` with a synthetic "test-mode" arg and wrote `PATTERN_B_WORKS: skill invoked successfully via Skill tool from dispatched session` to `/tmp/sub-skill-test-result.txt` before the dispatched session hit its budget cap. The cap fired AFTER the skill loaded and produced the expected sentinel string. The dispatched session was able to see `/bigquery-outbound-setup` in its available-skills list and call it. Conclusion: dispatched sessions inherit the full skill registry from the launching shell environment.

## How `setup-bigquery.sh` uses pattern (b)

The script reads `stack.bigquery.{project,dataset,ddl_path}` from the v1 trace, plus any user-supplied overrides from Phase 3. It then:

1. Writes a temp plan to `/tmp/${client_slug}-bq-plan.md` containing the canonical fields `bigquery-outbound-setup` interviews for (CLIENT_SLUG, GCP_PROJECT, DATASET, CRM, SEGMENTS, GEOS, INGESTION, AUTOMATION_TOOL). If any field is null in the trace, leave it blank; the sub-skill will infer or ask.
2. Constructs the dispatch invocation:

```bash
PROMPT="invoke /bigquery-outbound-setup against /tmp/${SLUG}-bq-plan.md. Do not ask interview questions; use whatever the plan provides and proceed. DRY_RUN=${DRY_RUN:-0}. NO PLAN MODE."
claude -p --permission-mode bypassPermissions --max-budget-usd 2.00 "$PROMPT" \
  > ~/Claude-Stuff/jobs/spec-impl-${SLUG}-bigquery.log 2>&1
```

3. Budget cap is $2.00 (not $0.50) because the sub-skill reads multiple files (its own SKILL.md, the plan, optionally memory) before generating DDL. v1 Phase 4 died on $0.50 with 6 mandatory reads. The dispatch-budget memory at `feedback_dispatch_for_verbatim_fidelity.md` documents the floor.
4. `DRY_RUN=1` propagates via the env var. The sub-skill's Phase 2 generates the DDL file but Phase 3 (execute) is gated on `DRY_RUN != 1`.
5. After the dispatch returns, `setup-bigquery.sh` appends `===SLOT_DONE===0` (or the exit code) to the log. The main instance polls for this sentinel.

## Fallback to pattern (c)

If a future dispatched-session-cannot-load-skills regression appears (e.g., the skill registry changes shape), the script falls back to pattern (c) by emitting `BQ_SLOT_REQUIRES_MAIN_INSTANCE` as its only output and exiting non-zero. The main instance, seeing that sentinel, breaks parallelism and invokes the Skill tool directly in its own turn. This branch is not exercised in v1 ship; documented for v2.x resilience.

## What this pattern does NOT verify

Pattern (b) works because `bigquery-outbound-setup` is a personal-tier skill in `~/.claude/skills/` and is loaded by every Claude Code session on this machine. If `spec-implementation-setup` is later ported to `ei-claude-plugin` and a teammate runs it without the canonical `bigquery-outbound-setup` installed in their plugin set, pattern (b) will fail because the dispatched session will not have the sub-skill in its registry. Mitigation: the port phase (Phase 7) checks that `bigquery-outbound-setup` is reachable in `~/ei-claude-plugin/skills/` before declaring ALL_PHASES_COMPLETE. If not present, copy or symlink the personal-tier version into the plugin before commit.
