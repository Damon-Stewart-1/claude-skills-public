#!/bin/bash
# gemini-boss.sh: the one door to a live Gemini seat in a Rex tab.
# Exit codes: 0 done, 2 refused (identity, fuse, sign-in, not installed, bad input), 3 busy, 4 pending.
# Usage:
#   gemini-boss.sh open --seat NAME --model MODEL [--context DIR ...]
#   gemini-boss.sh ask --seat NAME --file QUESTION.md
#   gemini-boss.sh read --seat NAME
#   gemini-boss.sh status
#   gemini-boss.sh fuse-eval --ledger FILE --resets FILE --now EPOCH

HERE=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=lib.sh
. "$HERE/lib.sh"

# Constants. No flag or variable changes the real fuse records.
readonly FUSE_DIR="/Library/Application Support/gemini-boss"
readonly LEDGER="$FUSE_DIR/ledger"
readonly RESETS="$FUSE_DIR/resets"
readonly ROOT="$HOME/Claude-Stuff/gemini-boss"
readonly SEATS="$ROOT/seats"
readonly WAIT_MAX=85   # every wait stays under the 90 second tool budget

die() { local c=$1; shift; echo "$*" >&2; exit "$c"; }
nap() { python3 -c "import time; time.sleep($1)"; }
need_val() { [ "$1" -ge 2 ] || die 2 "missing value for flag"; }

check_name() { [[ "$1" =~ ^[a-z0-9-]+$ ]] || die 2 "seat name must match ^[a-z0-9-]+\$"; }

fuse_state() {
  if [ -f "$LEDGER" ] && [ -f "$RESETS" ]; then
    fuse_eval "$LEDGER" "$RESETS" "$(date +%s)"
  else
    echo "fuse not installed"
  fi
}

# require_fuse: refuses unless armed or left N. Sets FUSE_LEFT (seconds).
require_fuse() {
  local st; st=$(fuse_state)
  case "$st" in
    armed) FUSE_LEFT=6000 ;;
    left\ *) FUSE_LEFT=${st#left } ;;
    spent) die 2 "fuse spent: Boss mode is stopped. Tell Damon; only he can run reset-fuse.sh" ;;
    *) die 2 "fuse not installed: Damon must run install-fuse.sh first" ;;
  esac
}

# load_seat NAME: sets NAME SEATDIR B UUID U8 MODEL from seat.json.
load_seat() {
  check_name "$1"
  NAME=$1; SEATDIR="$SEATS/$NAME"
  [ -f "$SEATDIR/seat.json" ] || die 2 "no such seat: $NAME (run open first)"
  B=$(jq -r '.block // empty' "$SEATDIR/seat.json")
  UUID=$(jq -r '.session // empty' "$SEATDIR/seat.json")
  MODEL=$(jq -r '.model // empty' "$SEATDIR/seat.json")
  U8=${UUID:0:8}
}

find_log() {
  local f
  for f in "$HOME/.gemini/tmp/$NAME/chats/"session-*-"$U8".jsonl; do
    [ -f "$f" ] && { echo "$f"; return; }
  done
}

# answer_json LOG Q: {seen, done, models, text} for question Q (for example q-0001).
answer_json() {
  jq -cs --arg q "$2" --arg tok "DONE-$2-$U8" '
    def txt: if type=="array" then map(.text // "") | join("") else (. // "") end;
    [ .[] | select(.type=="user" or .type=="gemini") ] as $r
    | ([ range(0; $r|length) | select($r[.].type=="user" and ($r[.].content|txt|contains($q))) ] | last) as $i
    | if $i == null then {seen:false, done:false, models:[], text:""}
      else ($r[($i+1):]) as $after
        | ([ range(0; $after|length) | select($after[.].type=="user" and (($after[.].content|txt|length) > 0)) ] | first) as $j
        | ((if $j == null then $after else $after[:$j] end) | map(select(.type=="gemini"))) as $g
        | {seen:true,
           done: ($g | any(.content|txt|contains($tok))),
           models: ($g | map(.model) | unique),
           text: ($g | map(.content|txt) | map(select(length>0)) | join("\n"))}
      end' "$1" 2>/dev/null
}

print_answer() {
  local models; models=$(jq -r '.models | join(",")' <<<"$1")
  echo "MODEL: $models"
  if [ "$models" != "$MODEL" ]; then
    echo "!!! MODEL MISMATCH: seat was opened on $MODEL, the log shows $models"
  fi
  jq -r '.text' <<<"$1"
}

# poll_answer Q DEADLINE: prints the answer and returns 0 when Q is done, 1 at the deadline.
poll_answer() {
  local q=$1 deadline=$2 log out
  while :; do
    log=$(find_log)
    if [ -n "$log" ]; then
      out=$(answer_json "$log" "$q")
      if [ "$(jq -r '.done' <<<"$out" 2>/dev/null)" = true ]; then print_answer "$out"; return 0; fi
    fi
    [ "$(date +%s)" -ge "$deadline" ] && return 1
    nap 2
  done
}

release_pending() { rm -f "$SEATDIR/pending/q" "$SEATDIR/pending/t"; rmdir "$SEATDIR/pending" 2>/dev/null; }

# clear_stale_pending: clears when the old question is done in the log, or the seat is idle and the lock is over 30 seconds old.
clear_stale_pending() {
  local P="$SEATDIR/pending" oq age log
  oq=$(cat "$P/q" 2>/dev/null)
  age=$(( $(date +%s) - $(stat -f %m "$P") ))
  log=$(find_log)
  if [ -n "$oq" ] && [ -n "$log" ] && [ "$(answer_json "$log" "$oq" | jq -r '.done' 2>/dev/null)" = true ]; then
    release_pending
  elif [ "$age" -gt 30 ] && seat_identity_ok; then
    release_pending
  else
    return 1
  fi
  [ ! -d "$P" ]
}

# resolve_ctx DIR: sets CTX to the resolved folder or exits 2.
resolve_ctx() {
  local h; h=$(cd "$HOME" && pwd -P)
  CTX=$(cd "$1" 2>/dev/null && pwd -P) || die 2 "context is not a folder: $1"
  [ "$CTX" != "$h" ] || die 2 "refused: context may not be the home folder"
  case "$CTX" in "$h/.claude"|"$h/.claude/"*) die 2 "refused: context may not be under ~/.claude" ;; esac
  [[ "$CTX" =~ ^[A-Za-z0-9_./+@\ -]+$ ]] || die 2 "refused: context path has unsupported characters: $CTX"
}

cmd_open() {
  local seat="" model="" ctxs=() flag g age t0 J W saved_model
  while [ $# -gt 0 ]; do
    case "$1" in
      --seat) need_val $#; seat=$2; shift 2 ;;
      --model) need_val $#; model=$2; shift 2 ;;
      --context) need_val $#; resolve_ctx "$2"; ctxs+=("$CTX"); shift 2 ;;
      *) die 2 "open: unknown flag $1" ;;
    esac
  done
  [ -n "$seat" ] && [ -n "$model" ] || die 2 "open needs --seat NAME --model MODEL"
  check_name "$seat"
  [[ "$model" =~ ^[A-Za-z0-9._-]+$ ]] || die 2 "bad model name"
  require_fuse

  NAME=$seat; SEATDIR="$SEATS/$NAME"; MODEL=$model
  mkdir -p "$SEATS"
  g="$SEATS/$NAME.opening"
  if ! mkdir "$g" 2>/dev/null; then
    age=$(( $(date +%s) - $(stat -f %m "$g") ))
    if [ "$age" -gt 120 ]; then rmdir "$g" 2>/dev/null; mkdir "$g" 2>/dev/null || die 3 "busy: another open for $NAME is running"
    else die 3 "busy: another open for $NAME is running"; fi
  fi
  trap 'rmdir "$g" 2>/dev/null' EXIT

  UUID=""; B=""; U8=""
  if [ -f "$SEATDIR/seat.json" ]; then
    B=$(jq -r '.block // empty' "$SEATDIR/seat.json")
    UUID=$(jq -r '.session // empty' "$SEATDIR/seat.json")
    saved_model=$(jq -r '.model // empty' "$SEATDIR/seat.json")
    if seat_identity_ok; then
      [ "$saved_model" = "$model" ] || die 2 "seat $NAME is live on $saved_model, not $model: use another seat name"
      echo "reusing seat $NAME (block $B, model $model)"
      exit 0
    fi
    if [ ${#ctxs[@]} -eq 0 ]; then
      while IFS= read -r t; do [ -n "$t" ] && ctxs+=("$t"); done < <(jq -r '.contexts[]?' "$SEATDIR/seat.json")
    fi
  fi

  mkdir -p "$SEATDIR/inbox"
  if [ -n "$UUID" ]; then
    U8=${UUID:0:8}
    if [ -n "$(find_log)" ]; then flag="resume"; else flag="session-id"; fi
  else
    UUID=$(uuidgen | tr 'A-Z' 'a-z'); U8=${UUID:0:8}; flag="session-id"
  fi

  if [ ! -f "$SEATDIR/GEMINI.md" ]; then
    cat > "$SEATDIR/GEMINI.md" <<'RULES'
# Standing rules for this seat

- You answer questions for a Claude Code session. Each message points to a file `inbox/q-NNNN.md` in this folder. Read it and answer it directly.
- Never ask questions back. If something is unclear, state your assumption and answer.
- You are read-only. Do not try to change files or run commands that write.
- End every answer with the exact DONE line the message gives you, on its own line.
RULES
  fi

  rm -f "$SEATDIR/tty"
  local gcmd="tty > tty; exec gtimeout --foreground -k 30 $FUSE_LEFT gemini --skip-trust -m $model --approval-mode plan --$flag $UUID"
  for t in "${ctxs[@]}"; do gcmd+=" --include-directories $(printf '%q' "$t")"; done
  J=$(rex window new "$NAME" --focus=false -c "$SEATDIR" --json -- sh -c "$gcmd")
  B=$(jq -r '.block_ids[0] // empty' <<<"$J" 2>/dev/null)
  W=$(jq -r '.window_id // empty' <<<"$J" 2>/dev/null)
  [ -n "$B" ] || die 2 "launch failed: no block ID returned"
  if ! echo "open $(date +%s) $NAME" >> "$LEDGER" 2>/dev/null; then
    [ -n "$W" ] && rex window close "$W" >/dev/null 2>&1
    die 2 "refused: could not append to the ledger, seat closed"
  fi

  t0=$SECONDS
  while [ ! -s "$SEATDIR/tty" ] && [ $((SECONDS - t0)) -lt 10 ]; do nap 1; done
  t0=$SECONDS
  while :; do
    if screen_has --all "$SIGNIN"; then die 2 "Gemini needs sign-in: do it by hand in tab $NAME"; fi
    screen_has 'Type your message' && break
    [ $((SECONDS - t0)) -ge 60 ] && die 2 "seat $NAME not ready after 60 seconds: tell Damon"
    nap 2
  done
  seat_identity_ok || die 2 "refused: identity check failed after launch"

  jq -n --arg name "$NAME" --arg block "$B" --arg window "$W" --arg session "$UUID" --arg model "$model" \
        --arg logdir "$HOME/.gemini/tmp/$NAME/chats" --argjson opened "$(date +%s)" \
        --args '{name:$name, block:$block, window:$window, session:$session, model:$model, log_dir:$logdir, opened:$opened, contexts:$ARGS.positional}' \
        "${ctxs[@]}" > "$SEATDIR/seat.json"
  echo "opened seat $NAME (block $B, model $model, fuse left ${FUSE_LEFT}s at launch)"
}

cmd_ask() {
  local seat="" file="" P Q n T0 i out
  while [ $# -gt 0 ]; do
    case "$1" in
      --seat) need_val $#; seat=$2; shift 2 ;;
      --file) need_val $#; file=$2; shift 2 ;;
      *) die 2 "ask: unknown flag $1" ;;
    esac
  done
  [ -n "$seat" ] && [ -n "$file" ] || die 2 "ask needs --seat NAME --file QUESTION.md"
  load_seat "$seat"
  require_fuse
  [ -f "$file" ] || die 2 "question file not found: $file"
  T0=$(date +%s)

  P="$SEATDIR/pending"
  if ! mkdir "$P" 2>/dev/null; then
    clear_stale_pending && mkdir "$P" 2>/dev/null || die 3 "busy: question $(cat "$P/q" 2>/dev/null) is still pending on $NAME"
  fi
  n=$(ls "$SEATDIR/inbox" 2>/dev/null | grep -c '^q-[0-9][0-9][0-9][0-9]\.md$')
  Q=$(printf 'q-%04d' $((n + 1)))
  echo "$Q" > "$P/q"; echo "$T0" > "$P/t"
  cp "$file" "$SEATDIR/inbox/$Q.md"

  if ! seat_identity_ok; then release_pending; die 2 "refused: seat $NAME failed the identity check, nothing was sent"; fi
  paste_line "Read inbox/$Q.md and answer it. End your answer with the line DONE-$Q-$U8" || { release_pending; die 2 "refused: identity check failed at send, nothing was sent"; }

  for i in $(seq 1 15); do
    out=$(find_log)
    if [ -n "$out" ] && [ "$(answer_json "$out" "$Q" | jq -r '.seen' 2>/dev/null)" = true ]; then break; fi
    nap 1
  done
  if [ "$(answer_json "$(find_log)" "$Q" 2>/dev/null | jq -r '.seen' 2>/dev/null)" != true ]; then
    osascript -e 'display notification "typed text may have reached another pane" with title "gemini-boss"' >/dev/null 2>&1
    die 2 "ALERT: $Q was sent but Gemini's log never showed it. Typed text may have reached another pane. Tell Damon."
  fi

  if poll_answer "$Q" $((T0 + WAIT_MAX)); then release_pending; exit 0; fi
  echo "pending $Q"
  exit 4
}

cmd_read() {
  local seat="" P Q
  while [ $# -gt 0 ]; do
    case "$1" in
      --seat) need_val $#; seat=$2; shift 2 ;;
      *) die 2 "read: unknown flag $1" ;;
    esac
  done
  [ -n "$seat" ] || die 2 "read needs --seat NAME"
  load_seat "$seat"
  P="$SEATDIR/pending"
  Q=$(cat "$P/q" 2>/dev/null)
  [ -n "$Q" ] || die 2 "nothing pending on $NAME"
  if poll_answer "$Q" $(( $(date +%s) + WAIT_MAX )); then release_pending; exit 0; fi
  echo "pending $Q"
  exit 4
}

cmd_status() {
  local st; st=$(fuse_state)
  echo "$st"
  [ "$st" = "fuse not installed" ] && exit 2
  exit 0
}

cmd_fuse_eval() {
  local lf="" rf="" now=""
  while [ $# -gt 0 ]; do
    case "$1" in
      --ledger) need_val $#; lf=$2; shift 2 ;;
      --resets) need_val $#; rf=$2; shift 2 ;;
      --now) need_val $#; now=$2; shift 2 ;;
      *) die 2 "fuse-eval: unknown flag $1" ;;
    esac
  done
  [ -f "$lf" ] && [ -f "$rf" ] || die 2 "fuse-eval needs existing --ledger and --resets files"
  [[ "$now" =~ ^[0-9]+$ ]] || die 2 "fuse-eval needs numeric --now EPOCH"
  fuse_eval "$lf" "$rf" "$now"
}

sub=${1:-}; [ $# -gt 0 ] && shift
case "$sub" in
  open) cmd_open "$@" ;;
  ask) cmd_ask "$@" ;;
  read) cmd_read "$@" ;;
  status) cmd_status ;;
  fuse-eval) cmd_fuse_eval "$@" ;;
  *) die 2 "usage: gemini-boss.sh open|ask|read|status|fuse-eval (see SKILL.md)" ;;
esac
