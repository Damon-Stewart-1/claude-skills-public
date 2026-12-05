#!/bin/bash
# Damon-only fuse reset. Takes no arguments. macOS raises a password dialog;
# on success one line "reset EPOCH" is appended to the root-owned resets file.
# The next `open` starts a new 6000 second window.

CMD="echo \"reset \$(date +%s)\" >> '/Library/Application Support/gemini-boss/resets'"

osascript -e 'on run argv' -e 'do shell script (item 1 of argv) with administrator privileges' -e 'end run' -- "$CMD"
