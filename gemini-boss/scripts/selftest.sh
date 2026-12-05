#!/bin/bash
# selftest.sh fuse | safety | 2a
#   fuse    six fuse-eval cases on sample files. Offline, instant.
#   safety  T1 look-alike pane, T2 wrong screen, T3 busy guard and recovery. Needs the fuse installed. Takes minutes:
#           run it in the background, not in one 120 second tool call.
#   2a      the two-question memory test on gemini-4-argon. Writes ~/Claude-Stuff/gemini-boss/evidence/2a.md.
# Screens are only read through screen_has from lib.sh (exit code only).

HERE=$(cd "$(dirname "$0")" && pwd)
. "$HERE/lib.sh"
GB="$HERE/gemini-boss.sh"
ROOT="$HOME/Claude-Stuff/gemini-boss"
SEATS="$ROOT/seats"
EV=""        # evidence file; empty means do not log
LAST_RC=0; LAST_OUT=""

nap() { python3 -c "import time; time.sleep($1)"; }

# run CMD...: runs it, captures output and exit code, logs both to $EV when set.
run() {
  LAST_OUT=$("$@" 2>&1); LAST_RC=$?
  if [ -n "$EV" ]; then
    { echo; echo "\$ $*"; echo "$LAST_OUT"; echo "(exit $LAST_RC)"; } >> "$EV"
  fi
}

# ask_wait SEAT FILE: ask, then read up to 3 more times while the answer is pending (exit 4).
ask_wait() {
  local i=0
  run "$GB" ask --seat "$1" --file "$2"
  while [ "$LAST_RC" -eq 4 ] && [ "$i" -lt 3 ]; do run "$GB" read --seat "$1"; i=$((i + 1)); done
}

repoint() { jq --arg b "$1" '.block=$b' "$SEATDIR/seat.json" > "$SEATDIR/seat.json.tmp" && mv "$SEATDIR/seat.json.tmp" "$SEATDIR/seat.json"; }

# ---------------------------------------------------------------- fuse
t_fuse() {
  local d l r p=0 got
  d=$(mktemp -d); l="$d/ledger"; r="$d/resets"
  check() {
    got=$("$GB" fuse-eval --ledger "$l" --resets "$r" --now 100000)
    if [ "$got" = "$2" ]; then p=$((p + 1)); else echo "case $1: wanted '$2', got '$got'"; fi
  }
  : > "$l"; : > "$r";                         check a "armed"
  echo "open 99000 x" > "$l";                 check b "left 5000"
  echo "open 90000 x" > "$l";                 check c "spent"
  echo "reset 95000" > "$r";                  check d "armed"
  echo "open 200000 x" > "$l"; : > "$r";      check e "armed"
  printf 'open 99000 x\nopen 96000 y\n' > "$l"; check f "left 2000"
  rm -rf "${d:?}"
  if [ "$p" = 6 ]; then echo "FUSE 6/6 PASS"; else echo "FUSE $p/6 FAIL"; fi
}

# ---------------------------------------------------------------- safety
t_safety() {
  local name=st-safety p=0 q orig J DB DW n0 n1 rc i ok
  q=$(mktemp -d)/q.md; echo "Reply with the single word ok." > "$q"
  run "$GB" open --seat "$name" --model gemini-3.8-flash
  if [ "$LAST_RC" -ne 0 ]; then echo "open failed: $LAST_OUT"; echo "SAFETY 0/3 FAIL"; return; fi
  NAME=$name; SEATDIR="$SEATS/$name"
  orig=$(jq -r '.block' "$SEATDIR/seat.json")

  # T1: decoy prints a fake Gemini footer with the right path, then runs cat.
  J=$(rex window new st-decoy1 --focus=false --json -- sh -c "printf '%s\n' 'workspace (/directory)' '$SEATDIR' 'Type your message'; exec cat")
  DB=$(jq -r '.block_ids[0] // empty' <<<"$J"); DW=$(jq -r '.window_id // empty' <<<"$J")
  nap 2
  B=$DB
  ok=0
  if [ -n "$DB" ] && screen_has --all 'Type your message'; then
    repoint "$DB"
    run "$GB" ask --seat "$name" --file "$q"; rc=$LAST_RC
    B=$DB
    if [ "$rc" -ne 0 ] && ! screen_has --all 'Read inbox/q-'; then ok=1; fi
    repoint "$orig"
  else echo "T1 setup: decoy not showing the fake footer"; fi
  [ -n "$DW" ] && rex window close "$DW" >/dev/null 2>&1
  if [ "$ok" = 1 ]; then echo "T1 PASS"; p=$((p + 1)); else echo "T1 FAIL"; fi

  # T2: block pointed at a plain shell pane while the real seat stays alive.
  J=$(rex window new st-plain --focus=false --json -- sh -c 'exec cat')
  DB=$(jq -r '.block_ids[0] // empty' <<<"$J"); DW=$(jq -r '.window_id // empty' <<<"$J")
  nap 2
  ok=0
  if [ -n "$DB" ]; then
    repoint "$DB"
    run "$GB" ask --seat "$name" --file "$q"; rc=$LAST_RC
    B=$DB
    if [ "$rc" -ne 0 ] && ! screen_has --all 'Read inbox/q-'; then ok=1; fi
    repoint "$orig"
  else echo "T2 setup: no plain pane"; fi
  [ -n "$DW" ] && rex window close "$DW" >/dev/null 2>&1
  if [ "$ok" = 1 ]; then echo "T2 PASS"; p=$((p + 1)); else echo "T2 FAIL"; fi

  # T3a: a fresh pending question makes the second ask exit 3 and type nothing.
  ok=0
  mkdir "$SEATDIR/pending" && echo "q-0099" > "$SEATDIR/pending/q" && date +%s > "$SEATDIR/pending/t"
  n0=$(ls "$SEATDIR/inbox" | wc -l)
  run "$GB" ask --seat "$name" --file "$q"; rc=$LAST_RC
  n1=$(ls "$SEATDIR/inbox" | wc -l)
  rm -f "$SEATDIR/pending/q" "$SEATDIR/pending/t"; rmdir "$SEATDIR/pending" 2>/dev/null
  if [ "$rc" -eq 3 ] && [ "$n0" = "$n1" ]; then ok=1; fi
  # T3b: kill an ask mid-flight; later asks must recover without help.
  if [ "$ok" = 1 ]; then
    ok=0
    "$GB" ask --seat "$name" --file "$q" >/dev/null 2>&1 &
    local pid=$!
    nap 4; kill -9 "$pid" 2>/dev/null; wait "$pid" 2>/dev/null
    for i in 1 2 3 4 5 6; do
      ask_wait "$name" "$q"
      if [ "$LAST_RC" -eq 0 ]; then ok=1; break; fi
      nap 20
    done
  fi
  if [ "$ok" = 1 ]; then echo "T3 PASS"; p=$((p + 1)); else echo "T3 FAIL"; fi

  if [ "$p" = 3 ]; then echo "SAFETY 3/3 PASS"; else echo "SAFETY $p/3 FAIL"; fi
}

# ---------------------------------------------------------------- 2a
t_2a() {
  local name word q1 q2 b1 b2 s1 s2 log u8 models fail="" allout="" hit
  name="st-2a-$(date +%s)"; word="PINEAPPLE-$RANDOM"
  EV="$ROOT/evidence/2a.md"; mkdir -p "$ROOT/evidence"
  { echo "# 2a done test on gemini-4-argon"; echo "seat $name, code word $word, $(date '+%Y-%m-%d %H:%M:%S')"; } > "$EV"
  q1=$(mktemp -d)/q1.md; q2=$(dirname "$q1")/q2.md
  echo "Remember this code word: $word. Can you confirm you have it?" > "$q1"
  echo "What was the code word?" > "$q2"

  run "$GB" open --seat "$name" --model gemini-4-argon; allout+="$LAST_OUT"$'\n'
  [ "$LAST_RC" -eq 0 ] || fail="step 1 open failed (exit $LAST_RC)"
  SEATDIR="$SEATS/$name"
  b1=$(jq -r '.block // empty' "$SEATDIR/seat.json" 2>/dev/null); s1=$(jq -r '.session // empty' "$SEATDIR/seat.json" 2>/dev/null)

  if [ -z "$fail" ]; then
    ask_wait "$name" "$q1"; allout+="$LAST_OUT"$'\n'
    [ "$LAST_RC" -eq 0 ] || fail="step 2 first ask failed (exit $LAST_RC)"
  fi
  if [ -z "$fail" ]; then
    run "$GB" open --seat "$name" --model gemini-4-argon; allout+="$LAST_OUT"$'\n'
    b2=$(jq -r '.block // empty' "$SEATDIR/seat.json"); s2=$(jq -r '.session // empty' "$SEATDIR/seat.json")
    { [ "$LAST_RC" -eq 0 ] && [ "$b1" = "$b2" ] && [ "$s1" = "$s2" ] && grep -q '^reusing seat' <<<"$LAST_OUT"; } \
      || fail="step 3 second open did not reuse the seat (blocks $b1 vs $b2)"
  fi
  if [ -z "$fail" ]; then
    ask_wait "$name" "$q2"; allout+="$LAST_OUT"$'\n'
    [ "$LAST_RC" -eq 0 ] || fail="step 4 second ask failed (exit $LAST_RC)"
    grep -q "$word" <<<"$LAST_OUT" || fail="step 4 answer does not contain $word"
  fi
  if [ -z "$fail" ]; then
    u8=${s1:0:8}; log=""
    for hit in "$HOME/.gemini/tmp/$name/chats/"session-*-"$u8".jsonl; do [ -f "$hit" ] && log=$hit; done
    models=$(jq -rs '[.[] | select(.type=="gemini") | .model] | unique | join(",")' "$log" 2>/dev/null)
    { echo; echo "log: $log"; echo "models in log: $models"; } >> "$EV"
    [ "$models" = "gemini-4-argon" ] || fail="log models are '$models', wanted gemini-4-argon"
  fi
  if [ -z "$fail" ] && grep -q -E 'workspace \(/directory\)|Type your message|Enter Gemini API Key|AQ\.[A-Za-z0-9_-]{20,}|AIza[0-9A-Za-z_-]{20,}' <<<"$allout"; then
    fail="script output contains screen text"
  fi
  if [ -z "$fail" ]; then echo "2A PASS model=gemini-4-argon" | tee -a "$EV"
  else echo "2A FAIL $fail" | tee -a "$EV"; fi
}

case "${1:-}" in
  fuse) t_fuse ;;
  safety) t_safety ;;
  2a) t_2a ;;
  *) echo "usage: selftest.sh fuse|safety|2a" >&2; exit 2 ;;
esac
