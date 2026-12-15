#!/usr/bin/env bash
# Level 01 automated playtest: 4 real game processes (1 host + 3 clients on localhost) driven by playtest bots.
#   tools/playtest/run_playtest.sh [scenario ...]      scenarios: route route_guards explore longway (default: all)
#   RUNS=3 tools/playtest/run_playtest.sh explore      repeat each scenario (explore uses a new seed per run)
#   OUT=dir  keep logs there (default /tmp/capers_playtest)
# Then: python3 tools/playtest/analyze.py $OUT  -> findings.json + report.md in $OUT.
# Needs godot 4.8 on PATH (or GODOT=...). Headless, no GPU needed.
set -u
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
GAME="$ROOT/game"
GODOT="${GODOT:-godot}"
OUT="${OUT:-/tmp/capers_playtest}"
RUNS="${RUNS:-1}"
BASE_PORT="${BASE_PORT:-$((20000 + RANDOM % 20000))}"
SCENE="res://tests/playtest/playtest_main.tscn"
PIDS=()
cleanup() { for pid in "${PIDS[@]:-}"; do [ -n "$pid" ] && kill "$pid" 2>/dev/null; done; wait 2>/dev/null; }
trap cleanup EXIT
trap 'exit 130' INT TERM
mkdir -p "$OUT"
"$GODOT" --headless --path "$GAME" --import >/dev/null 2>&1

# run NAME SECONDS "EXTRA ARGS FOR ALL" ROLE_HOST ROLE_C1 ROLE_C2 ROLE_C3
run() {
	local name="$1" secs="$2" extra="$3" seed="$4"; shift 4
	local dir="$OUT/$name"; rm -rf "$dir"; mkdir -p "$dir"
	local port=$((BASE_PORT)); BASE_PORT=$((BASE_PORT + 1))
	local pids=() i=0
	echo "== $name (${secs}s, roles: $*)"
	echo "{\"name\":\"$name\",\"roles\":\"$*\",\"extra\":\"$extra\",\"seed\":$seed,\"commit\":\"$(git -C "$ROOT" rev-parse --short HEAD 2>/dev/null)\"}" >"$dir/meta.json"
	for role in "$@"; do
		local net="--join=127.0.0.1"; [ $i -eq 0 ] && net="--host"
		local q=$secs; [ $i -gt 0 ] && q=$((secs - 2))
		"$GODOT" --headless --path "$GAME" "$SCENE" -- $net --port=$port --name="Bot$i" --level=level_01 $extra \
			--role="$role" --seed=$((seed * 10 + i)) --quit-after=$q --test-log="$dir/p$i.log" >"$dir/p$i.out" 2>&1 &
		pids+=($!); PIDS+=($!)
		[ $i -eq 0 ] && sleep 1.5 || sleep 0.3
		i=$((i + 1))
	done
	for pid in "${pids[@]}"; do wait "$pid"; done
}

SCEN=("$@"); [ ${#SCEN[@]} -eq 0 ] && SCEN=(route route_guards explore longway)
for s in "${SCEN[@]}"; do
	for r in $(seq 1 "$RUNS"); do
		seed=$((RANDOM + r))
		case "$s" in
			route)        run "route_r$r"        150 "--no-guards" $seed route_host route_cases route_street route_crown ;;
			route_guards) run "route_guards_r$r" 150 ""            $seed route_host route_cases route_street route_crown ;;
			explore)      run "explore_r$r"      120 ""            $seed explore explore explore explore ;;
			longway)      run "longway_r$r"      100 "--no-guards" $seed route_longway idle ;;
			*) echo "unknown scenario $s" ;;
		esac
	done
done
echo "logs in $OUT"
