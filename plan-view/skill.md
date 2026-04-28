# Plan View

Render a markdown plan as EI-branded HTML in Chrome.

## Usage

```
/plan-view <plan-name>
/plan-view <full-path>
```

## Examples

- `/plan-view zenith-outbound` - opens `~/.claude/plans/zenith-outbound.md`
- `/plan-view ./local-file.md` - opens relative path
- `/plan-view /absolute/path.md` - opens absolute path

## Execution

Run the shell script:

```bash
~/bin/plan-view "<argument>"
```

The script:
1. Resolves the input to a full path (bare names look in `~/.claude/plans/`)
2. Converts markdown to HTML via `marked --gfm`
3. Wraps in EI-branded HTML (Ivory White bg, DM Serif headings, Poppins body, Prism syntax highlighting)
4. Opens `/tmp/plan-view.html` in Chrome

To refresh after edits: re-run the command or Cmd+R in Chrome (same temp file path).
