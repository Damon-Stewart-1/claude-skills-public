#!/bin/bash
# One-time fuse setup. Damon runs this at the keyboard: macOS raises one password dialog.
# Creates /Library/Application Support/gemini-boss/ with:
#   folder   root:wheel 755
#   resets   root:wheel 644   (only root can append; a session cannot reset the fuse)
#   ledger   current user 644, flag sappnd (append-only; lines cannot be edited or removed)
# Safe to run twice: existing files are kept.

ME=$(id -un)
CMD="D='/Library/Application Support/gemini-boss'; mkdir -p \"\$D\" && touch \"\$D/ledger\" \"\$D/resets\" && chown root:wheel \"\$D\" \"\$D/resets\" && chown $ME \"\$D/ledger\" && chmod 755 \"\$D\" && chmod 644 \"\$D/ledger\" \"\$D/resets\" && chflags sappnd \"\$D/ledger\""

osascript -e 'on run argv' -e 'do shell script (item 1 of argv) with administrator privileges' -e 'end run' -- "$CMD"
