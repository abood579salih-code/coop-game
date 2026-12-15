#!/usr/bin/env bash
# 4-process check of ping, quick chat and the pause menu (needs ControlsLayer in main.gd, see game/input/README.md).
# Usage: game/input/tests/run_controls_mp.sh [level]   (default power_lab). The host runs with real PlayerInput
# (no bot), so the pause check also proves GatedPlayerInput swapped in; clients are idle bots.
set -u
GAME="$(cd "$(dirname "$0")/../.." && pwd)"
GODOT="${GODOT:-godot}"
LEVEL="${1:-power_lab}"
PORT=$((20000 + RANDOM % 20000))
OUT="$(mktemp -d /tmp/controls_mp.XXXXXX)"
if ! grep -q "ControlsLayer" "$GAME/main.gd"; then echo "SKIP controls_mp: main.gd does not add ControlsLayer yet"; exit 0; fi
"$GODOT" --headless --path "$GAME" -- --host --port=$PORT --name=Host --level=$LEVEL --controls-selftest \
	--quit-after=13 --test-log="$OUT/host.log" >"$OUT/host.out" 2>&1 &
sleep 1.5
for i in 1 2 3; do
	"$GODOT" --headless --path "$GAME" -- --join=127.0.0.1 --port=$PORT --name=Client$i --level=$LEVEL --bot=tests/bots/idle.json \
		--controls-selftest --quit-after=10.5 --test-log="$OUT/c$i.log" >"$OUT/c$i.out" 2>&1 &
	sleep 0.3
done
wait
rc=0
if grep -qE "SCRIPT ERROR|Parse Error|^ERROR:" "$OUT"/*.out; then echo "FAIL controls_mp: engine errors"; grep -hE "SCRIPT ERROR|^ERROR:" "$OUT"/*.out | head; rc=1; fi
"$GODOT" --headless --path "$GAME" -s res://input/tests/check_controls_logs.gd -- "$OUT/host.log" "$OUT/c1.log" "$OUT/c2.log" "$OUT/c3.log" 2>&1 | grep -E "^(PASS|FAIL) " | tee "$OUT/check.out"
grep -q "^FAIL" "$OUT/check.out" && rc=1
[ $rc -eq 0 ] && echo "ALL CONTROLS MP CHECKS PASSED (logs in $OUT)"
exit $rc
