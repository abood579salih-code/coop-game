#!/usr/bin/env bash
# CAPERS performance benchmark (target: 100+ FPS on an RTX 4060 laptop).
# Usage: tools/run_perf.sh [--duration=30] [--guards=60] [--props=400] [--fullscreen] ...
# Report: perf-results/latest.txt. Exit code 0 = PASS, 1 = FAIL.
# Set GODOT to the Godot 4.8 binary if `godot` is not on PATH. HEADLESS=1 = smoke test, no FPS.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GODOT="${GODOT:-godot}"
"$GODOT" --headless --path "$ROOT/game" --import >/dev/null 2>&1 || true
FLAGS=()
[ "${HEADLESS:-0}" = "1" ] && FLAGS+=(--headless)
exec "$GODOT" "${FLAGS[@]}" --path "$ROOT/game" res://tests/perf/perf_benchmark.tscn -- --out-dir="$ROOT/perf-results" "$@"
