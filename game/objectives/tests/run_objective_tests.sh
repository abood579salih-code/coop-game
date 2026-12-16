#!/usr/bin/env bash
# Objective scenarios (real host + client on localhost): ob_l1 follows level 01's primary objective through
# RIDE_IN -> CAPER -> GETAWAY -> WON (reuses the l1_full bots). Ports 20100..20199. Run from anywhere.
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
GAME="$(cd "$HERE/../.." && pwd)"
GODOT="${GODOT:-godot}"
OUT="$(mktemp -d /tmp/ob_tests.XXXXXX)"
PORT="${BASE_PORT:-20100}"
FAILED=0
"$GODOT" --headless --path "$GAME" --import >/dev/null 2>&1
errors() { grep -E "SCRIPT ERROR|Parse Error|^ERROR:|USER ERROR" "$1" | grep -v "audio_driver\|init_output_device"; }

scenario() { # name host_quit client_quit host_spec client_spec
	local name="$1" hq="$2" cq="$3" hs="$4" cs="$5" dir="$OUT/$1" logs=()
	mkdir -p "$dir"
	local hb="${hs%%:*}" he="${hs#*:}" cb="${cs%%:*}" ce="${cs#*:}"
	"$GODOT" --headless --path "$GAME" -- --host --port=$PORT --name=Host --bot="$hb" $he --quit-after=$hq --test-log="$dir/host.log" >"$dir/host.out" 2>&1 &
	local hp=$!
	logs+=("$dir/host.log")
	sleep 1.5
	"$GODOT" --headless --path "$GAME" -- --join=127.0.0.1 --port=$PORT --name=Client --bot="$cb" $ce --quit-after=$cq --test-log="$dir/c1.log" >"$dir/c1.out" 2>&1 &
	local cp=$!
	logs+=("$dir/c1.log")
	wait $cp; wait $hp
	for f in "$dir"/*.out; do if [ -n "$(errors "$f")" ]; then echo "FAIL $name: engine errors in $f"; errors "$f" | head -5; FAILED=1; fi; done
	"$GODOT" --headless --path "$GAME" -s res://objectives/tests/check_objective_logs.gd -- "$name" "${logs[@]}" 2>&1 | grep -E "^(PASS|FAIL|  )" | tee "$dir/check.out"
	if grep -q "^FAIL" "$dir/check.out"; then
		if [ "${RETRIED:-0}" = 0 ]; then # bot timing is real-time: a loaded machine can miss the plant window once
			echo "(retrying $name once)"; RETRIED=1; PORT=$((PORT + 1)); FAILED=0; scenario "$@"; RETRIED=0; return
		fi
		FAILED=1
	fi
	[ -s "$dir/check.out" ] || { echo "FAIL $name: no assertion output"; FAILED=1; }
	PORT=$((PORT + 1))
}

L1="--level=level_01"
scenario ob_l1 22 19.5 "tests/bots/l1_host.json:$L1 --no-guards --vault-code=472 --pad-entry=472 --warps=5.0:50.5,6.1,5.5;6.4:57.5,6.1,7.5;7.6:65,6.1,15;8.8:9,0.5,44" \
	"tests/bots/l1_client.json:$L1 --no-guards --warps=0.5:24,0.5,52;1.6:9,0.3,44.5"

echo
if [ $FAILED -eq 0 ]; then echo "OBJECTIVES: ALL PASSED"; rm -rf "$OUT"; else echo "OBJECTIVES: FAILURES (logs in $OUT)"; fi
exit $FAILED
