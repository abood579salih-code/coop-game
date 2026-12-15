#!/usr/bin/env bash
# Level 03 end-to-end scenarios: a real host + client on localhost, driven by bots and test warps, then the logs are
# checked for the events of the loop. Run from the repo root:  game/levels/level_03/tools/run_level_03_scenarios.sh
# (tools/run_tests.sh does not call this yet; see the README for the two lines that hook it in.)
set -u
ROOT="$(cd "$(dirname "$0")/../../../.." && pwd)"
GAME="$ROOT/game"
GODOT="${GODOT:-godot}"
PORT="${PORT:-$((20000 + RANDOM % 20000))}"
OUT="$(mktemp -d /tmp/capers_l3.XXXXXX)"
FAILED=0
L3="--level=level_03 --no-guards --menu=fish,tyre,cake --trait=vain --collapse-seconds=20"

# Host: board the deck (CAPER), carry fish, tyre, cake to the feeder, lift the Pearl, run to the tug.
"$GODOT" --headless --path "$GAME" -- --host --port=$PORT --name=Host --bot=tests/bots/l3_host.json $L3 \
	--warps="3.0:20,6.5,30;4.0:8.2,-2.4,27;5.4:67,-2.4,25.2;6.8:18.2,-2.4,29;8.2:67,-2.4,25.2;9.6:30.2,-2.4,27;11.0:67,-2.4,25.2;12.4:61,-11.4,13;14.0:27,0.5,47" \
	--quit-after=18 --test-log="$OUT/host.log" >"$OUT/host.out" 2>&1 &
HOST=$!
sleep 1.5
# Client: plant the tug on the pier, ring the east bell, free Clive.
"$GODOT" --headless --path "$GAME" -- --join=127.0.0.1 --port=$PORT --name=Client1 --bot=tests/bots/l3_client.json $L3 \
	--warps="0.5:25,0.5,46.2;2.0:83,6.5,30.4;3.6:61,-2.4,9.4" \
	--quit-after=15 --test-log="$OUT/c1.log" >"$OUT/c1.out" 2>&1 &
CLIENT=$!
wait $HOST $CLIENT

expect() { # file event [label]
	if grep -q "\"name\":\"$2\"" "$1"; then echo "PASS l3_full: $2 ${3:-}"; else echo "FAIL l3_full: no $2 in $(basename "$1") ${3:-}"; FAILED=1; fi
}
for f in "$OUT"/*.out; do
	if grep -qE "SCRIPT ERROR|Parse Error|^ERROR:|USER ERROR" "$f"; then
		echo "FAIL l3_full: engine errors in $(basename "$f")"; grep -E "SCRIPT ERROR|Parse Error|^ERROR:|USER ERROR" "$f" | head -5; FAILED=1
	fi
done
H="$OUT/host.log"
expect "$H" trait_rolled
expect "$H" menu_rolled
expect "$H" escape_planted "(client planted the tug)"
expect "$H" gerald_noise "(tug start / bell)"
expect "$H" lair_entered
expect "$H" clive_freed
expect "$H" clive_tip
expect "$H" food_picked
expect "$H" vault_opened "(three right foods)"
expect "$H" prize_grabbed
expect "$H" collapse_started
expect "$H" extracted
grep -q '"name":"phase".*"WON"\|"phase":"WON"\|WON' "$H" && echo "PASS l3_full: WON" || { echo "FAIL l3_full: no WON"; FAILED=1; }
[ "$(grep -c '"ok":true,"progress"' "$H")" -ge 3 ] && echo "PASS l3_full: 3 right foods" || { echo "FAIL l3_full: fewer than 3 right foods"; FAILED=1; }
grep -q '"id":"vault_door","open":true},"name":"gate_set"' "$OUT/c1.log" && echo "PASS l3_full: client saw the vault open" || { echo "FAIL l3_full: client never saw the vault open"; FAILED=1; }

# l3_tilt: one host, guards on, rings the east court bell six times (+72 noise): Gerald reaches the shift tier, leans
# east, the Dental Suite tilt gate swings open and Bunk Boris wakes up (noise 35).
"$GODOT" --headless --path "$GAME" -- --host --port=$((PORT + 1)) --name=Host --bot=tests/bots/l3_bell.json --level=level_03 --trait=vain \
	--warps="1.0:83,6.5,30.4" --quit-after=18 --test-log="$OUT/tilt.log" >"$OUT/tilt.out" 2>&1
T="$OUT/tilt.log"
grep -qE "SCRIPT ERROR|Parse Error|^ERROR:|USER ERROR" "$OUT/tilt.out" && { echo "FAIL l3_tilt: engine errors"; FAILED=1; }
[ "$(grep -c '"why":"Noise_bell_e"' "$T")" -ge 5 ] && echo "PASS l3_tilt: bell rung 5+ times" || { echo "FAIL l3_tilt: bell not rung"; FAILED=1; }
grep -q '"name":"boris_woke"' "$T" && echo "PASS l3_tilt: Boris woke" || { echo "FAIL l3_tilt: Boris slept through it"; FAILED=1; }
grep -q '"id":"d_rib_dental","open":true},"name":"gate"' "$T" && echo "PASS l3_tilt: tilt gate opened on the east lean" || { echo "FAIL l3_tilt: tilt gate stayed shut"; FAILED=1; }

# l3_acid: one host feeds Gerald, lifts the Pearl and stays in the vault. The acid rises (8 s collapse here) and
# captures them; the collapse then runs out (LOST).
"$GODOT" --headless --path "$GAME" -- --host --port=$((PORT + 2)) --name=Host --bot=tests/bots/l3_host.json --level=level_03 \
	--no-guards --menu=fish,tyre,cake --collapse-seconds=8 \
	--warps="3.0:20,6.5,30;4.0:8.2,-2.4,27;5.4:67,-2.4,25.2;6.8:18.2,-2.4,29;8.2:67,-2.4,25.2;9.6:30.2,-2.4,27;11.0:67,-2.4,25.2;12.4:61,-11.4,13" \
	--quit-after=24 --test-log="$OUT/acid.log" >"$OUT/acid.out" 2>&1
A="$OUT/acid.log"
grep -qE "SCRIPT ERROR|Parse Error|^ERROR:|USER ERROR" "$OUT/acid.out" && { echo "FAIL l3_acid: engine errors"; FAILED=1; }
grep -q '"name":"prize_grabbed"' "$A" && echo "PASS l3_acid: Pearl lifted" || { echo "FAIL l3_acid: no Pearl"; FAILED=1; }
grep -q '"name":"gerald_roll"' "$A" && echo "PASS l3_acid: getaway rolls" || { echo "FAIL l3_acid: no getaway roll"; FAILED=1; }
grep -q '"why":"acid_.*"name":"acid_captured"' "$A" && echo "PASS l3_acid: the acid got them" || { echo "FAIL l3_acid: nobody captured by acid"; FAILED=1; }
grep -q '"name":"collapse_expired"' "$A" && echo "PASS l3_acid: collapse ran out (LOST)" || { echo "FAIL l3_acid: collapse never ended"; FAILED=1; }

if [ $FAILED -eq 0 ]; then echo "ALL LEVEL 03 SCENARIOS PASSED"; rm -rf "$OUT"; else echo "LEVEL 03 SCENARIOS FAILED (logs in $OUT)"; fi
exit $FAILED
