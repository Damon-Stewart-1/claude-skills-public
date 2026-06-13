# Source Parsing

How `gather-sources.sh` turns the locked spec markdown into a deliverable list the Comparison Matrix iterates over. Covers frontmatter fields, section parsing, and version resolution.

## Frontmatter fields

The spec frontmatter is the source of truth for environment identity and routing. Read these keys between the two `---` fences at the top of the file. Awk works well; jq does not, because the body is YAML-ish but not strict.

Required-ish fields (the skill reads each if present, falls back to a sensible default otherwise):

| Field | Purpose | Default |
|---|---|---|
| `status` | Must be `locked` for the skill to proceed | none; abort if missing |
| `version` | Used as tiebreaker when two spec files share an mtime | `v0.0` |
| `bq-project` | GCP project queried for `Live system` column | parsed from body if absent |
| `bq-dataset` | BigQuery dataset queried for table state | parsed from body if absent |
| `gcloud-account` | Compared against `gcloud auth list` active row | none; skip gcloud preflight if absent |
| `jurisdictions` | Compliance scope; affects which QA views to run | empty list |
| `automation_vendor` | Names the LinkedIn or outreach vendor; the matrix flags vendor row as locked if present | empty |
| `render` | If `client`, the skill passes `--client` to `~/bin/render` | local |

Frontmatter values can appear two ways:

```yaml
bq-project: zenith-group-outbound-bq
jurisdictions:
  - US
  - CA
```

Both styles parse. For block-scalar lists (the second form), accumulate lines that start with two spaces and a hyphen until the next non-indented key.

Awk extraction pattern (between the two fences):

```bash
awk '/^---$/{c++;next} c==1' "$spec_path"
```

That gives you just the frontmatter body. Pipe to a second awk pass to pull individual keys, or to a small Python helper if a downstream consumer needs structured types.

## Section parsing

The spec body has predictable section headers. The matrix is built from four of them:

1. **Goals.** A markdown table introduced by `## Goals`. Each row except the header is a deliverable. The first column holds a `G0`, `G1`, ... id; the second holds the goal text; later columns hold verification or owner. Pull rows by reading lines that start with `| G` and stripping pipes.

2. **Phases.** Headings of the form `## Phase N: <name>` or `### Phase N: <name>`. Each phase is a deliverable. Capture the phase number, the name, and the body until the next `##` or `###`. The body usually contains a `status:` marker (`status: locked-active`, `status: locked-deferred`, `status: locked-skipped`); pull it for the rubric step.

3. **Constraints.** A numbered list (`1.`, `2.`, ...) under `## Constraints`. Each numbered item is a deliverable. The first sentence is the constraint statement; if a constraint includes an explicit verification command (`verify with: bq show ...`), capture it as `verify_cmd` on the row so the matrix step can run it.

4. **Open Questions.** A numbered list under `## Open Questions`. Each item is a deliverable with status `OPEN` unless prefixed with `~~strikethrough~~` (closed) or `RESOLVED:` (closed). Closed open questions still produce a row, with status `DONE`, so the matrix shows the trail.

Rows from all four sections are concatenated in the order Goals, Phases, Constraints, Open Questions. The `#` column in the matrix is the running index.

## Skip rule for locked-deferred and locked-skipped phases

A Phase whose status line reads `locked-skipped` or `locked-deferred` is a deliberate non-deliverable. These rows DO go into the matrix, but the status column is pre-filled `DONE` with a `Next action` of `None` and a note in `Spec says` that flags the lock state (e.g., `Phase 8 reporting: locked-deferred to v2; Cole uses HubSpot SSoT`). This prevents the matrix from churning on intentionally parked work, while still making the parked state visible.

## Versioned spec resolution

A client often has multiple spec files as the spec evolves: a dated base, plus `-v1.1-backup.md`, `.v1.2.backup.md`, etc. The rule is simple:

1. Glob `~/.claude/plans/<slug>-spec-*.md`.
2. Sort by mtime descending. The newest wins.
3. If two files share an mtime to the second (rare; happens after a rename or `cp -p`), break the tie by reading the `version:` field in each frontmatter and picking the higher version string.

The version comparator splits on the dot after `v` and compares numerically:

```bash
# "v1.3" vs "v1.2" -> 1.3 > 1.2 -> 1.3 wins
version_a="${a#v}"; version_b="${b#v}"
# numeric compare via awk
```

If either file lacks a `version:` field, treat it as `v0.0` (loses every tiebreaker). The skill logs the chosen spec path to the intermediate JSON so a reviewer can confirm which file drove the matrix.

## Worked example, from the Zenith spec

Three concrete extractions from `~/.claude/plans/zenith-spec-2026-05-15.md` v1.3:

**Goal row to matrix row.** The Goals table contains a row like:

```
| G1 | All contacts carry `jurisdiction`, `consent_basis_canada`, `tcpa_consent_basis` columns | bq show contacts |
```

This becomes matrix row `Item: Compliance schema (G1-G6)`, `Spec says: jurisdiction, consent_basis_canada, tcpa_consent_basis, phone_e164, last_interaction_date columns required on contacts`, `verify_cmd: bq show contacts`. The matrix step then runs the verify command and writes the result into `Live system`.

**Phase to matrix row.** A heading like `## Phase 2: FullEnrich Zenith subaccount` with body `status: locked-active`, `completion: API key in Keychain + setup report file + 10-row test >=50% match` becomes matrix row `Item: Phase 2 FullEnrich Zenith subaccount`, `Spec says: API key fullenrich-zenith-api-key in Keychain, setup report at ~/Claude-Stuff/zenith-outbound/fullenrich-setup-report.md, 10-row test >=50% match`. The body's `completion:` line is the most compact verifiable description, so the parser prefers it over the freeform phase prose.

**Constraint to matrix row.** Constraint 17 reads: `17. Verify gcloud auth list shows damon@earnedimpact.org as active before any bq write. (verify with: gcloud auth list)`. This becomes matrix row `Item: Identity verification rule (G0, Constraint 17)`, `Spec says: Verify gcloud auth list shows damon@earnedimpact.org as active before any bq write`, `verify_cmd: gcloud auth list`. The matrix step parses the active row marker (`*`) and writes the email into `Live system`.
