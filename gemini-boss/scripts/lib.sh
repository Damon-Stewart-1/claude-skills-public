#!/bin/bash
# gemini-boss safety primitives. Sourced by gemini-boss.sh and selftest.sh.
# Callers set B (block ID), SEATDIR, NAME, UUID before using the seat functions.

SIGNIN='authenticate|Enter Gemini API Key|Sign in with Google|AQ\.[A-Za-z0-9_-]{20,}|AIza[0-9A-Za-z_-]{20,}'

# screen_has [--all] PATTERN: the only screen read in the skill. Exit code only, prints nothing.
screen_has() {
  local n=6
  if [ "$1" = "--all" ]; then n=100000; shift; fi
  [ -n "$B" ] || return 1
  rex capture -b "$B" --trim 2>/dev/null | tail -n "$n" | grep -q -E -- "$1"
}

# seat_identity_ok: block sanity, process facts, screen. Any miss means nothing is sent.
seat_identity_ok() {
  [ -n "$B" ] && [[ "$B" =~ ^block:[0-9a-f-]+$ ]] && [ "$B" != "$REX_BLOCK" ] || return 1
  [ -n "$UUID" ] || return 1
  local want pid t pg tpg found=1
  want=$(sed 's#^/dev/##' "$SEATDIR/tty" 2>/dev/null); [ -n "$want" ] || return 1
  for pid in $(pgrep -f -- "$UUID"); do
    read -r t pg tpg < <(ps -o tty=,pgid=,tpgid= -p "$pid" 2>/dev/null)
    [ "$t" = "$want" ] && [ "$pg" = "$tpg" ] && { found=0; break; }
  done
  [ "$found" = 0 ] || return 1
  screen_has 'workspace \(/directory\)' && screen_has "seats/$NAME" \
    && screen_has 'Type your message' && ! screen_has 'bypass permissions|esc to interrupt'
}

# paste_line TEXT: bracketed paste, pause, Enter. Refuses unless seat_identity_ok.
paste_line() {
  seat_identity_ok || { echo "REFUSED: identity check failed" >&2; return 2; }
  rex send -b "$B" $'\e[200~'"$1"$'\e[201~'
  python3 -c 'import time; time.sleep(0.5)'
  rex send-key -b "$B" enter
}

# fuse_eval LEDGER RESETS NOW: prints armed, "left N" or spent. Touches nothing.
#   R = largest EPOCH on any "reset EPOCH" line in RESETS (0 if none).
#   W = smallest EPOCH on any "open EPOCH NAME" line in LEDGER where R < EPOCH <= NOW.
fuse_eval() {
  awk -v now="$3" -v lim=6000 '
    BEGIN { r = 0; w = "" }
    FILENAME == ARGV[1] { if ($1 == "reset" && $2 ~ /^[0-9]+$/ && $2 + 0 > r) r = $2 + 0; next }
    $1 == "open" && NF >= 3 && $2 ~ /^[0-9]+$/ { e = $2 + 0; if (e > r && e <= now + 0 && (w == "" || e < w)) w = e }
    END {
      if (w == "") print "armed"
      else if (now - w <= lim) printf "left %d\n", lim - (now - w)
      else print "spent"
    }' "$2" "$1"
}
