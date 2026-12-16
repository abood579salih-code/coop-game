#!/usr/bin/env bash
# Orientation Day checks: the greybox unit test, then the objective scenarios (ob_l0: a bot that follows only the goal
# line, waypoint and hint chip finishes the level; ob_l0_jog: the boom gate sends a jogger back, then lets them through).
# Those live in game/objectives/tests (ports 20100..20199). Run from anywhere; needs godot on PATH or GODOT=...
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
GAME="$(cd "$HERE/../../.." && pwd)"
GODOT="${GODOT:-godot}"
OUT="$(mktemp -d /tmp/l0_tests.XXXXXX)"
FAILED=0
"$GODOT" --headless --path "$GAME" --import >/dev/null 2>&1
timeout 60 "$GODOT" --headless --path "$GAME" -s res://tests/test_level_00.gd >"$OUT/unit.out" 2>&1
if grep -q "^PASS test_level_00" "$OUT/unit.out" && ! grep -qE "SCRIPT ERROR|Parse Error" "$OUT/unit.out"; then echo "PASS test_level_00"; else echo "FAIL test_level_00"; cat "$OUT/unit.out"; FAILED=1; fi
"$GAME/objectives/tests/run_objective_tests.sh" || FAILED=1
echo
if [ $FAILED -eq 0 ]; then echo "LEVEL 00: ALL PASSED"; rm -rf "$OUT"; else echo "LEVEL 00: FAILURES (logs in $OUT)"; fi
exit $FAILED
