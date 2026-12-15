#!/usr/bin/env bash
# Orientation Day checks: the greybox unit test plus two bot scenarios (real host + client on localhost).
#   tools/../game/levels/level_00/tests/run_level_00_tests.sh   (from anywhere; needs godot on PATH or GODOT=...)
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
GAME="$(cd "$HERE/../../.." && pwd)"
GODOT="${GODOT:-godot}"
OUT="$(mktemp -d /tmp/l0_tests.XXXXXX)"
PORT="${BASE_PORT:-$((21000 + RANDOM % 20000))}"
FAILED=0
"$GODOT" --headless --path "$GAME" --import >/dev/null 2>&1

errors() { grep -E "SCRIPT ERROR|Parse Error|^ERROR:|USER ERROR" "$1" | grep -v "audio_driver\|init_output_device" ; }

timeout 60 "$GODOT" --headless --path "$GAME" -s res://tests/test_level_00.gd >"$OUT/unit.out" 2>&1
if grep -q "^PASS test_level_00" "$OUT/unit.out" && [ -z "$(errors "$OUT/unit.out")" ]; then echo "PASS test_level_00"; else echo "FAIL test_level_00"; cat "$OUT/unit.out"; FAILED=1; fi

scenario() { # name host_quit client_quit host_bot host_args [client_bot client_args]
	local name="$1" hq="$2" cq="$3" hb="$4" ha="$5" cb="${6:-}" ca="${7:-}" dir="$OUT/$1" logs=()
	mkdir -p "$dir"
	"$GODOT" --headless --path "$GAME" -- --host --port=$PORT --name=Host --bot="levels/level_00/tests/$hb" $ha \
		--quit-after=$hq --test-log="$dir/host.log" >"$dir/host.out" 2>&1 &
	local hp=$!
	logs+=("$dir/host.log")
	if [ -n "$cb" ]; then
		sleep 1.5
		"$GODOT" --headless --path "$GAME" -- --join=127.0.0.1 --port=$PORT --name=Client --bot="tests/bots/$cb" $ca \
			--quit-after=$cq --test-log="$dir/c1.log" >"$dir/c1.out" 2>&1 &
		logs+=("$dir/c1.log")
		wait $!
	fi
	wait $hp
	for f in "$dir"/*.out; do if [ -n "$(errors "$f")" ]; then echo "FAIL $name: engine errors in $f"; errors "$f" | head -5; FAILED=1; fi; done
	"$GODOT" --headless --path "$GAME" -s res://levels/level_00/tests/check_l0_logs.gd -- "$name" "${logs[@]}" 2>&1 | grep -E "^(PASS|FAIL|  )" | tee "$dir/check.out"
	grep -q "^PASS $name" "$dir/check.out" || FAILED=1
	PORT=$((PORT + 1))
}

L0="--level=level_00"
scenario l0_course 62 58 l0_course.json "$L0 --no-guards --trust-live=2 --warps=$(cat "$HERE/l0_course.warps")" idle.json "$L0 --no-guards"
scenario l0_doug 14 0 l0_doug.json "$L0 --warps=$(cat "$HERE/l0_doug.warps")"

echo
if [ $FAILED -eq 0 ]; then echo "LEVEL 00: ALL PASSED"; rm -rf "$OUT"; else echo "LEVEL 00: FAILURES (logs in $OUT)"; fi
exit $FAILED
