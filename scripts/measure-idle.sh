#!/bin/bash
# Measures what Margin costs while the panel is closed and nobody uses it.
#
#   scripts/measure-idle.sh [N]
#
# N is the length of one `top` sample in seconds (default 300). Sampling runs for 10 minutes after a 60 second settle.
# MARGIN_SRC=<folder> measures another checkout of the code (for a before and after comparison).
#
# Safety: Margin runs headless (no window, menu bar item, hotkey, calendar or notification) with its files in
# /tmp/night-energy/data and its preferences in the suite com.stampui.margin.bench. Every tool it may start
# (claude, codex, agy and the login shell it asks for PATH) is a local stub that logs the call and prints `[]`,
# so nothing reaches the network or the user's own logins. Nothing here asks for a permission.
set -euo pipefail

N=${1:-300}
[[ "$N" =~ ^[0-9]+$ && "$N" -ge 5 && "$N" -le 600 ]] || { echo "N must be a number of seconds between 5 and 600" >&2; exit 2; }
REPO=$(cd "$(dirname "$0")/.." && pwd)
SRC=${MARGIN_SRC:-$REPO}
ROOT=/tmp/night-energy
SUITE=com.stampui.margin.bench
WINDOW=600
SETTLE=60

[[ "$SUITE" != "com.stampui.margin" ]] || exit 3
[[ -e "$ROOT" ]] && { echo "$ROOT already exists. Is another measurement running?" >&2; exit 3; }

free=$(df -k /System/Volumes/Data | awk 'NR==2 {print $4}')
(( free > 1500000 )) || { echo "Less than 1.5 GB free, not building." >&2; exit 3; }

echo "Building release in $SRC"
(cd "$SRC" && lockf -t 2400 /tmp/night-build.lock swift build -c release --product Margin 2>&1 | tail -3)
BIN="$SRC/.build/release/Margin"
[[ -x "$BIN" ]] || { echo "No binary at $BIN" >&2; exit 4; }

PID=""
POLLER=""
cleanup() {
  [[ -n "$POLLER" ]] && kill "$POLLER" 2>/dev/null || true
  if [[ -n "$PID" ]]; then
    pkill -TERM -P "$PID" 2>/dev/null || true
    kill -TERM "$PID" 2>/dev/null || true
    sleep 1
    kill -KILL "$PID" 2>/dev/null || true
  fi
  defaults delete "$SUITE" >/dev/null 2>&1 || true
  rm -rf "$ROOT"
}
trap cleanup EXIT INT TERM

mkdir -p "$ROOT/data/home/bin" "$ROOT/data/home/.claude"
HOMEDIR="$ROOT/data/home"
# Margin looks for logins in MARGIN_HOME/home when headless; keep a pointer at the path the task names.
ln -s "$HOMEDIR" "$ROOT/home"
STUBS="$HOMEDIR/bin"
CALLS="$ROOT/calls.log"
: > "$CALLS"
for tool in claude codex agy; do
  cat > "$STUBS/$tool" <<EOF
#!/bin/sh
echo "\$(date +%s) $tool \$*" >> "$CALLS"
echo '[]'
EOF
done
# The login shell Margin asks for PATH. It runs the probe without reading any profile, so PATH stays as given here.
cat > "$STUBS/shell" <<EOF
#!/bin/sh
echo "\$(date +%s) shell" >> "$CALLS"
for last; do :; done
exec /bin/sh -c "\$last"
EOF
chmod +x "$STUBS"/*
# One signed-in Claude login, so the session watcher has something to ask.
echo '{"oauthAccount":{"emailAddress":"bench@example.invalid","accountUuid":"bench"}}' > "$HOMEDIR/.claude/.claude.json"

defaults delete "$SUITE" >/dev/null 2>&1 || true

echo "Launching $BIN headless"
env -i HOME="$HOME" USER="$USER" TMPDIR="${TMPDIR:-/tmp}" LANG=en_US.UTF-8 \
  PATH="$STUBS:/usr/bin:/bin:/usr/sbin:/sbin" SHELL="$STUBS/shell" \
  MARGIN_HEADLESS=1 MARGIN_HOME="$ROOT/data" MARGIN_DEFAULTS="$SUITE" \
  "$BIN" >"$ROOT/stdout.log" 2>&1 &
PID=$!
sleep 2
kill -0 "$PID" 2>/dev/null || { echo "Margin quit at launch:"; cat "$ROOT/stdout.log"; exit 5; }

# Every process whose parent is Margin, seen by polling every 2 seconds.
(
  while kill -0 "$PID" 2>/dev/null; do
    ps -A -o pid=,ppid=,comm= | awk -v p="$PID" '$2 == p {print $1, $3}' >> "$ROOT/children.log"
    sleep 2
  done
) &
POLLER=$!

echo "Settling for ${SETTLE}s"
sleep "$SETTLE"
calls_before=$(wc -l < "$CALLS" | tr -d ' ')
cpu_start=$(ps -o time= -p "$PID" | tr -d ' ')
start=$(date +%s)

echo "Sampling for ${WINDOW}s in ${N}s windows"
: > "$ROOT/top.log"
for (( i = 0; i < WINDOW / N; i++ )); do
  top -l 2 -s "$N" -pid "$PID" -stats pid,cpu,idlew,power,time | awk -v p="$PID" '$1 == p' | tail -1 >> "$ROOT/top.log"
done
left=$(( start + WINDOW - $(date +%s) ))
(( left > 0 )) && sleep "$left"
cpu_end=$(ps -o time= -p "$PID" | tr -d ' ')
calls_after=$(wc -l < "$CALLS" | tr -d ' ')
seen=$(sort -u "$ROOT/children.log" 2>/dev/null | wc -l | tr -d ' ')
alive=$(kill -0 "$PID" 2>/dev/null && echo yes || echo no)

echo
echo "== Margin idle measurement =="
echo "source:         $SRC ($(cd "$SRC" && git rev-parse --short HEAD 2>/dev/null || echo 'not a git checkout'))"
echo "window:         ${WINDOW}s after ${SETTLE}s settle, top sample ${N}s"
echo "still running:  $alive"
echo "cpu time:       $cpu_start -> $cpu_end"
echo "top (pid cpu% idle-wakeups power time), one line per ${N}s sample:"
sed 's/^/  /' "$ROOT/top.log"
echo "tool calls in window (stub log): $(( calls_after - calls_before ))"
awk -v from="$start" -v to="$(( start + WINDOW ))" '$1 >= from && $1 < to {print $2, $3, $4}' "$CALLS" | sort | uniq -c | sed 's/^/  /'
echo "child processes seen by ps (whole run, 2s polling): $seen"
echo "tool calls over whole run (stub log): $calls_after"
