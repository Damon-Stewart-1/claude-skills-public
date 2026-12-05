---
name: gemini-boss
description: Chat with a live Gemini seat in a Rex tab that keeps memory and can read named folders. Use for multi-turn Gemini work; single questions go to /gemini.
---

# gemini-boss

A seat is a live Gemini CLI tab in Rex. Claude asks it questions through one script and reads the answers from Gemini's own log. Gemini remembers the whole chat and can read folders you name.

## When to use it

- **Boss mode:** a chat that needs memory across questions, or Gemini reading a project folder.
- **`/gemini`:** a single question. Use it instead.

## Commands

All through `~/.claude/skills/gemini-boss/scripts/gemini-boss.sh`:

- `open --seat NAME --model MODEL [--context DIR ...]` starts the seat, or reuses it if it is already live.
- `ask --seat NAME --file QUESTION.md` sends a question file and prints the answer with the model name.
- `read --seat NAME` keeps waiting for an answer after `ask` returned 4.
- `status` prints `armed`, `left N`, `spent` or `fuse not installed`.

Seat names match `^[a-z0-9-]+$`. Put the question in a file; the seat gets a short pointer to it.

## Exit codes

| Code | Meaning |
|---|---|
| 0 | Done |
| 2 | Refused (identity, fuse, sign-in, not installed, bad input) |
| 3 | Busy: another question is pending on that seat |
| 4 | Pending: run `read --seat NAME` again |

## Rules

1. Never `rex send` or `rex capture` a seat directly. Only the script talks to the pane.
2. Never wait over 90 seconds in one command. On exit 4, run `read` again.
3. On any refusal (exit 2), stop and tell Damon what the script printed. Do not retry around it.
4. Never name a context folder that holds env or secrets files. Everything Gemini reads is sent to Google. `--context` refuses the home folder and anything under `~/.claude`.
5. The fuse is one clock: Boss mode stops 6000 seconds (100 minutes) after first use. Only Damon resets it, with his Mac password.
