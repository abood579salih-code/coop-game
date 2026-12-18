#!/usr/bin/env bash
# Runs every game/tests/test_*.gd headless, then the multiplayer scenarios (real host + client processes on localhost).
# Prints PASS/FAIL per test; exits nonzero if anything failed. Child processes are killed on exit.
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GAME="$ROOT/game"
OUT="$(mktemp -d /tmp/capers_tests.XXXXXX)"
GODOT="${GODOT:-godot}"
BASE_PORT="${BASE_PORT:-$((20000 + RANDOM % 20000))}"
FAILED=0
PIDS=()

cleanup() {
	for pid in "${PIDS[@]:-}"; do [ -n "$pid" ] && kill "$pid" 2>/dev/null; done
	wait 2>/dev/null
	[ "${KEEP_LOGS:-0}" = 1 ] || rm -rf "$OUT"
}
trap cleanup EXIT
trap 'exit 130' INT TERM

fail() { FAILED=1; }

# Godot prints script errors on stderr/stdout without changing the exit code, so scan for them too.
scan_errors() { # file label
	# Under LAG, Godot logs 'Parameter "pinfo" is null' when a relayed packet from a peer arrives before the host's
	# reliable "peer connected" notice; the packet is dropped and nothing breaks (see docs/NETWORKING_QA.md).
	if [ -n "${LAG:-}" ] && ! grep -E "SCRIPT ERROR|Parse Error|^ERROR:|USER ERROR" "$1" | grep -vE 'Parameter "pinfo" is null|SYS_COMMAND_AUTH' | grep -q .; then return 0; fi
	if grep -qE "SCRIPT ERROR|Parse Error|^ERROR:|USER ERROR" "$1"; then
		echo "FAIL $2: engine errors in output ($1)"; grep -E "SCRIPT ERROR|Parse Error|^ERROR:|USER ERROR" "$1" | head -5
		fail; return 1
	fi
	return 0
}

# Always refresh the import/class cache: new class_name scripts are unknown to a stale .godot/global_script_class_cache.cfg.
"$GODOT" --headless --path "$GAME" --import >/dev/null 2>&1

# --- unit-style tests --------------------------------------------------------
for t in "$GAME"/tests/test_*.gd; do
	[ -n "${ONLY:-}" ] && break
	name="$(basename "$t" .gd)"
	timeout 60 "$GODOT" --headless --path "$GAME" -s "res://tests/$(basename "$t")" >"$OUT/$name.out" 2>&1
	rc=$?
	if [ $rc -eq 0 ] && grep -q "^PASS $name" "$OUT/$name.out" && scan_errors "$OUT/$name.out" "$name"; then
		echo "PASS $name"
	else
		[ $rc -ne 0 ] && { echo "FAIL $name (exit $rc)"; cat "$OUT/$name.out"; }
		fail
	fi
done

# The VFX smoke test lives next to the effects (game/vfx/test_vfx.gd) and prints its own verdict line.
if [ -z "${ONLY:-}" ]; then
	timeout 60 "$GODOT" --headless --path "$GAME" -s res://vfx/test_vfx.gd >"$OUT/test_vfx.out" 2>&1
	rc=$?
	if [ $rc -eq 0 ] && grep -q "VFX TEST: ALL PASSED" "$OUT/test_vfx.out" && scan_errors "$OUT/test_vfx.out" "test_vfx"; then
		echo "PASS test_vfx"
	else
		echo "FAIL test_vfx (exit $rc)"; cat "$OUT/test_vfx.out"; fail
	fi
fi

# PowerFx glue test (needs the autoloads, so it loads Player at runtime) prints its own verdict line.
if [ -z "${ONLY:-}" ]; then
	timeout 60 "$GODOT" --headless --path "$GAME" -s res://vfx/test_power_fx.gd >"$OUT/test_power_fx.out" 2>&1
	rc=$?
	if [ $rc -eq 0 ] && grep -q "POWER FX TEST: ALL PASSED" "$OUT/test_power_fx.out" && scan_errors "$OUT/test_power_fx.out" "test_power_fx"; then
		echo "PASS test_power_fx"
	else
		echo "FAIL test_power_fx (exit $rc)"; cat "$OUT/test_power_fx.out"; fail
	fi
fi

# --- multiplayer scenarios ---------------------------------------------------
# run_scenario NAME PORT_OFFSET HOST_QUIT CLIENT_QUIT HOST_BOT CLIENT_BOT...   (clients are launched 0.3 s apart)
# A bot spec is "file.json" or "file.json:--extra=arg --more" (extra process arguments, e.g. --give=shrink --carry=crate).
# ONLY=regex runs just the matching scenarios (and skips the unit tests): ONLY=pl_ tools/run_tests.sh
run_scenario() {
	local name="$1" port=$((BASE_PORT + $2)) hq="$3" cq="$4" host_spec="$5"
	[ "$2" -ge 19000 ] 2>/dev/null && port=$2 # an offset of 19000 or more is an absolute port (the df_* scenarios use 19500..19599)
	shift 5
	if [ -n "${ONLY:-}" ] && ! [[ "$name" =~ $ONLY ]]; then return; fi
	local host_bot="${host_spec%%:*}" host_extra=""
	[[ "$host_spec" == *:* ]] && host_extra="${host_spec#*:}"
	local dir="$OUT/$name"; mkdir -p "$dir"
	local pids=() logs=("$dir/host.log") i=0
	"$GODOT" --headless --path "$GAME" ${SCENE:-} -- --host --port=$port --name=Host --bot="tests/bots/$host_bot" $host_extra \
		--quit-after=$hq --test-log="$dir/host.log" >"$dir/host.out" 2>&1 &
	pids+=($!); PIDS+=($!)
	# LAG="delay=100 jitter=30 loss=2" puts game/net_extra/lag_proxy.gd between the clients and the host (see docs/NETWORKING_QA.md).
	local join_port=$port
	if [ -n "${LAG:-}" ]; then
		join_port=$((port + 500))
		local lag_args=""; for kv in $LAG; do lag_args="$lag_args --$kv"; done
		"$GODOT" --headless --path "$GAME" -s res://net_extra/lag_proxy.gd -- --listen=$join_port --target=127.0.0.1:$port $lag_args \
			--quit-after=$((hq + 2)) --stats="$dir/proxy.json" >"$dir/proxy.txt" 2>&1 &
		PIDS+=($!)
	fi
	sleep 1.5
	for spec in "$@"; do
		i=$((i + 1))
		local bot="${spec%%:*}" extra=""
		[[ "$spec" == *:* ]] && extra="${spec#*:}"
		"$GODOT" --headless --path "$GAME" ${SCENE:-} -- --join=127.0.0.1 --port=$join_port --name="Client$i" --bot="tests/bots/$bot" $extra \
			--quit-after=$cq --test-log="$dir/c$i.log" >"$dir/c$i.out" 2>&1 &
		pids+=($!); PIDS+=($!)
		logs+=("$dir/c$i.log")
		sleep 0.3
	done
	local ok=1
	for pid in "${pids[@]}"; do
		if ! timeout 40 tail --pid="$pid" -f /dev/null; then ok=0; fi
		wait "$pid" 2>/dev/null || { echo "FAIL $name: process $pid exited nonzero"; ok=0; }
	done
	for f in "$dir"/*.out; do scan_errors "$f" "$name" || ok=0; done
	[ $ok -eq 1 ] || fail
	local checker=check_logs.gd; [[ "$name" == bg_* ]] && checker=check_bg_logs.gd; [[ "$name" == sl_* || "$name" == l1_* ]] && checker=check_sl_logs.gd; [[ "$name" == mv_* ]] && checker=check_mv_logs.gd; [[ "$name" == nq_* ]] && checker=check_nq_logs.gd; [[ "$name" == gd_* ]] && checker=check_gadget_logs.gd; [[ "$name" == st_* ]] && checker=check_story_logs.gd; [[ "$name" == df_* ]] && checker=check_df_logs.gd; [[ "$name" == jar_* ]] && checker=check_jar_logs.gd; [[ "$name" == mo_* ]] && checker=check_mo_logs.gd; [[ "$name" == pb_* ]] && checker=check_pb_logs.gd
	timeout 60 "$GODOT" --headless --path "$GAME" -s res://tests/$checker -- "$name" "${logs[@]}" 2>&1 | grep -E "^(PASS|FAIL) " | tee "$dir/check.out"
	grep -q "^FAIL" "$dir/check.out" && fail
	[ -s "$dir/check.out" ] || { echo "FAIL $name: no assertion output"; fail; }
}

run_scenario four_players 0 20 14 walk_south.json walk_south.json sprint_jump_south.json walk_south.json
run_scenario interact 1 10 8 idle.json lever_puller.json
run_scenario revive 2 15 12 reviver.json pad_walker.json

# Powers and fusions in the power_lab level (ports +10..+14). --give/--carry are test helpers the host honors under --test-log.
# Bot clocks start when each player spawns, so the host (spawned first) uses later steps than the clients where they must overlap.
run_scenario pl_body 10 17 14 "pl_phase_walker.json:--level=power_lab --give=phase --carry=crate" \
	"pl_shrink_walker.json:--level=power_lab --give=shrink" "pl_doodle_walker.json:--level=power_lab --give=doodle" "pl_grow_walker.json:--level=power_lab --give=grow"
run_scenario pl_social 11 12 9 "pl_swapper.json:--level=power_lab --give=swap" "idle.json:--level=power_lab" \
	"pl_stretcher.json:--level=power_lab --give=stretch" "pl_stretcher.json:--level=power_lab --give=stretch"
run_scenario pl_fusion_a 12 14 11 "pl_hf_late.json:--level=power_lab --give=grow" "pl_hf_idle.json:--level=power_lab --give=phase" \
	"pl_rocket_actor.json:--level=power_lab --give=stretch" "pl_hf_then_idle.json:--level=power_lab --give=shrink"
run_scenario pl_fusion_b 13 17 14 "pl_hf_late.json:--level=power_lab --give=swap" "pl_hf_idle.json:--level=power_lab --give=phase" \
	"pl_bigdoor_actor.json:--level=power_lab --give=doodle" "pl_bigdoor_grow.json:--level=power_lab --give=grow"
run_scenario pl_pedestal 14 10 8 "idle.json:--level=power_lab" "pl_pedestal_user.json:--level=power_lab"

# The Big Guy (bg_*, ports +90..+99), level big_guy_lab. Client bot clocks start ~2 s after the host's; roles follow boarding order.
run_scenario bg_four 90 24 21.5 "bg_legs_a.json:--level=big_guy_lab" "bg_hat_a.json:--level=big_guy_lab" \
	"bg_arms_a.json:--level=big_guy_lab" "bg_head_a.json:--level=big_guy_lab"
run_scenario bg_two 91 20 17.5 "bg_legs_arms_b.json:--level=big_guy_lab" "bg_hat_head_b.json:--level=big_guy_lab"
run_scenario bg_bust 92 17 14.5 "bg_legs_c.json:--level=big_guy_lab" "bg_hat_c.json:--level=big_guy_lab" "bg_arms_head_c.json:--level=big_guy_lab"

# Slice level loop (sl_*, ports +30..+39), level slice. --warps=t:x,y,z;... are host-or-client test teleports (only under --test-log).
# sl_zip: client plants the zipline from the anchor roof, host robs the vault and rides the line. sl_timeout: nothing planted, 6 s collapse.
# sl_guard: a guard spots and knocks out a client standing in its cone. sl_car: client WALKS to the car spot, plants it, enters, robs, is driven out.
SL="--level=slice --no-guards"
run_scenario sl_zip 30 22 19 "sl_zip_host.json:$SL --warps=8.2:0,5.2,-16.5;10.8:-6,10.4,-2.5" "sl_zip_planter.json:$SL --warps=0.3:14,6.1,16;2.0:0,0.5,-4"
run_scenario sl_timeout 31 17 14.5 "sl_grab_host.json:$SL --collapse-seconds=6 --warps=4.5:0,0.5,-4;5.4:0,5.2,-16.5" "idle.json:$SL --collapse-seconds=6"
run_scenario sl_guard 32 12 9.5 "idle.json:--level=slice" "idle.json:--level=slice --warps=0.3:-6,0.3,-15"
run_scenario sl_car 33 26 23 "idle.json:$SL" "sl_car_walker.json:$SL --warps=10.7:0,5.2,-16.5;13.1:-8,0.3,6.5"

# Level 01 (l1_*, ports +40..+49): 2 peers. l1_full warps through the whole loop (vault door via keypad, Grow, prize, planted car exit);
# l1_guard keeps the guards on and parks the client in front of Doorman Dale.
L1="--level=level_01"
run_scenario l1_full 40 22 19.5 "l1_host.json:$L1 --no-guards --vault-code=472 --pad-entry=472 --warps=5.0:50.5,6.1,5.5;6.4:57.5,6.1,7.5;7.6:65,6.1,15;8.8:9,0.5,44" \
	"l1_client.json:$L1 --no-guards --warps=0.5:24,0.5,52;1.6:9,0.3,44.5"
run_scenario l1_guard 41 22 19.5 "idle.json:$L1" "idle.json:$L1 --warps=0.3:67,0.3,47"
# l1_softlock: a player warped to [47.3, 7.1, 36.6] (on the mezzanine plant, grid cell 23,18) walks off the pot and is not wedged between it and the wall.
run_scenario l1_softlock 47 9 7 "l1_softlock.json:$L1 --no-guards --warps=0.5:47.3,7.1,36.6"
# l1_doors (#39 door snags): four players walk through the atrium to lobby door (cell 26,10) and the gallery to atrium door (cell 13,6), hugging each jamb (+-0.55 m off the centre line).
run_scenario l1_doors 19900 10 8 "l1_door_east.json:$L1 --no-guards --warps=0.5:49,0.5,21.55" \
	"l1_door_west.json:$L1 --no-guards --warps=0.5:58,0.5,20.45" "l1_door_east.json:$L1 --no-guards --warps=0.5:23,0.5,13.55" "l1_door_west.json:$L1 --no-guards --warps=0.5:32,0.5,12.45"

# Level 01 story layer (st_*, ports +44..+46), checker tests/check_story_logs.gd. st_full: 4 peers through the whole loop
# with a 10 s collapse (statue ramp + plush wave), car plant, a launch at the statue, the busker tipped. st_beats: bonk and
# grown at the vault door, the other beats via --story-beats. st_guard: a catch starts the Monologue.
ST="--level=level_01 --no-guards --spawn-legacy"
# The truck drives 3 s after boarding + 4 s: board 2.3 s after the grab (3 s depart delay + 5 s drive) so it arrives between the plush wave (8/9 of 11 s) and the end.
run_scenario st_full 44 24 21.5 "st_host.json:$ST --collapse-seconds=11 --vault-code=472 --pad-entry=472 --warps=5.0:50.5,6.1,5.5;6.4:57.5,6.1,7.5;7.6:65,6.1,15;9.9:9,0.5,44" \
	"l1_client.json:$ST --warps=0.5:24,0.5,52;1.6:9,0.3,44.5" "st_tipper.json:$ST --warps=1.0:33,0.5,47" \
	"idle.json:$ST --warps=4.0:39,0.5,33;5.0:39,4.5,33"
run_scenario st_beats 45 12 9.5 "st_grower.json:$ST --give=grow --story-beats=turnstile_bump,mo_donut,phase_drop,plaques --warps=4.0:52,6.1,7.5" \
	"idle.json:$ST --warps=1.5:51.3,6.1,6.2"
run_scenario st_guard 46 15 12.5 "idle.json:$L1" "idle.json:$L1 --warps=0.3:67,0.3,47"

# Movement (mv_*, ports +50..+59), level move_lab: kerb step-up, 2 m ledge mantle, and the remote player's interpolated visual vs truth.
run_scenario mv_mantle 50 14 11.5 "mv_host.json:--level=move_lab" "mv_client.json:--level=move_lab"
# mv_teleport: both peers warp (8.4 m near the street spawn [23, 0, 53.8], 2.5 m, back); the other peer's visual must snap within 0.3 s.
run_scenario mv_teleport 51 12 9.5 "idle.json:$L1 --no-guards --warps=1.5:23,0.5,53.8;3.5:31.4,0.5,53.8;5.5:33.9,0.5,53.8;7.5:25,0.5,53.8" \
	"idle.json:$L1 --no-guards --warps=1.5:23,0.5,50;3.5:31.4,0.5,50;5.5:33.9,0.5,50;7.5:25,0.5,50"

# Network QA (nq_*, ports +60..+69), see docs/NETWORKING_QA.md. Join handshake, friendly endings, rejoin, lag.
# nq_rejoin and nq_lag_four run through game/net_extra/lag_proxy.gd (LAG=... for just that scenario).
run_scenario nq_version 60 8 6 idle.json "idle.json:--net-version=0"
run_scenario nq_full 61 9 7 idle.json idle.json idle.json idle.json idle.json
run_scenario nq_level 62 9 7 "idle.json:--level=power_lab" "idle.json:--level=test_level"
run_scenario nq_host_quit 63 6 9 idle.json idle.json
run_scenario nq_bad_ip 64 4 12 idle.json "idle.json:--port=9"
LAG="delay=20 cut=1:5:10" run_scenario nq_rejoin 65 28 25 idle.json "walk_south.json:--give=shrink"
LAG="delay=20 cut=1:5:10" run_scenario nq_rejoin_stale 67 28 25 "idle.json:--net-peer-timeout=30000" "walk_south.json:--give=shrink"
LAG="delay=60 jitter=30 loss=1" run_scenario nq_lag_four 66 20 17 walk_south.json walk_south.json sprint_jump_south.json walk_south.json

# Fun and difficulty (df_*, absolute ports 19500..19599), level 01, checker tests/check_df_logs.gd, see docs/design/FUN_AND_DIFFICULTY.md 5b.
# df_carry: heavy prize speeds (one holder 3.6 m/s, two 6 m/s, sprint held throughout). df_rescue: cell + 2 s bars hold. df_busted: both heroes in the
# cells = LOST "busted". df_shutter: front door shutter (late joiner) + unjumpable turnstile. df_laser: laser touch = alarm +1.
DF="--level=level_01 --no-guards"
run_scenario df_carry 19500 28 25 "df_carry_host.json:$DF --collapse-seconds=120 --warps=1.0:65,6.1,15;4.0:60,0.5,47;7.6:60,0.5,47" \
	"df_carry_client.json:$DF --collapse-seconds=120 --warps=9.0:60,0.5,47.8"
run_scenario df_rescue 19510 16 13.5 "df_rescue_host.json:$DF --warps=6.0:73,0.5,12.8" "idle.json:$DF --cage-at=2.0"
run_scenario df_busted 19520 14 11.5 "idle.json:$DF --cage-at=3.0 --warps=0.5:65,6.1,15" "idle.json:$DF --cage-at=3.0 --warps=0.5:65,6.1,17"
run_scenario df_shutter 19530 16 13.5 "df_shutter_host.json:$DF --warps=0.3:65,6.1,15;6.5:67,0.5,35" "df_turnstile_client.json:$DF --warps=3.0:65.1,0.3,29.5" \
	"df_turnstile_north.json:$DF --warps=3.0:65.1,0.3,25.0"
run_scenario df_laser 19540 10 7.5 "df_laser_host.json:$DF --warps=0.3:34.5,6.1,6" idle.json
# df_window: the gift shop window is a 3 s hold (a tap does nothing), loud, and opens the way out. df_swap: the crown canister cannot be taken from the plinth,
# only from upstairs. df_posts (guards on): on GETAWAY Gary and Shelly walk to their posts instead of the vault.
run_scenario df_window 19550 12 9.5 "df_window_host.json:$DF --warps=0.3:61,0.3,3.0" idle.json
run_scenario df_swap 19560 8 5.5 "df_swap_host.json:--level=level_01 --no-guards --warps=0.3:37.9,1.7,23.9;3.0:39.0,6.1,15.3" idle.json
# df_lockdown: alarm 2 drops shutters on the atrium doors (a late joiner sees them): the host is stopped, a Phase hero walks through.
run_scenario df_lockdown 19580 12 9.5 "df_lockdown_host.json:$DF --alarm-at=1.0:2 --warps=0.3:49.5,0.3,20.5;3.0:49.5,0.3,20.5" \
	"df_lockdown_phase.json:$DF --give=phase --warps=3.0:49.5,0.3,21.6"
# df_alarm_floor / df_alarm_cool: alarm 2 cools one level per cooldown (4 s here instead of 30); after a catch it stops at 1, otherwise it reaches 0.
run_scenario df_alarm_floor 19590 18 15.5 "idle.json:$DF --alarm-cooldown=4 --alarm-at=4.0:2 --warps=0.3:65,6.1,15" "idle.json:$DF --alarm-cooldown=4 --cage-at=2.0"
run_scenario df_alarm_cool 19591 18 15.5 "idle.json:$DF --alarm-cooldown=4 --alarm-at=4.0:2 --warps=0.3:65,6.1,15" idle.json
run_scenario df_posts 19570 30 27.5 "df_posts_host.json:--level=level_01 --warps=0.3:65,6.1,15;2.0:6,0.5,50" idle.json

# Controls (ping, quick chat, pause) over 4 real processes; see game/input/README.md.
if [ -z "${ONLY:-}" ] || [[ "controls_mp" =~ $ONLY ]]; then
	ctl_out="$("$ROOT/game/input/tests/run_controls_mp.sh" 2>&1)"; ctl_rc=$?
	echo "$ctl_out" | grep -E "^(PASS|FAIL|SKIP|ALL CONTROLS)"
	[ $ctl_rc -eq 0 ] || { echo "$ctl_out" | tail -15; fail; }
fi

# Heist gadgets (gd_*, ports +70..+79; +60..+69 are nq_*), level gadget_lab: vault code (read + type + lockdown), keycard and reader, display
# cases (smash + quiet), zipline and getaway truck. See game/gadgets/README.md.
GD="--level=gadget_lab"
run_scenario gd_four 70 28 25 "gd_host.json:$GD --vault-code=472 --pad-entry=999 --lab-getaway-at=13 --give=doodle --carry=vault_prize --warps=1.0:10,0.3,-9.5;13.5:19,0.3,3" \
	"gd_reader.json:$GD --pad-entry=known --warps=0.5:-10,0.3,-9.3;4.0:10.5,0.3,-9.6;9.0:-20,0.3,1.5" \
	"gd_card.json:$GD --warps=0.5:-10,0.3,10.5;2.5:-10,0.3,6.2;4.0:-10,0.3,10.5;9.0:20,0.3,3" \
	"gd_smasher.json:$GD --warps=0.5:6,0.3,7.5;9.0:21,0.3,3"

# Display jar (jar_*, port +70), scene jar/jar_net_lab.tscn: the host knocks out the client, the client steers the cat, the host smashes the jar.
SCENE=res://jar/jar_net_lab.tscn run_scenario jar_rescue 70 16 13 "jar_smasher.json:--jar-ko-after=2" "jar_downed.json"

# Moment framing (mo_*, ports 19700..19709; see game/moments/README.md): every peer shows the same title card.
# mo_fusion: Grow + Phase high-five (SLAP card, both names, both peers). mo_fail: Grow + Grow (OOPS card). mo_level: level 01 loop (vault card, then the planted-car payoff).
run_scenario mo_fusion 19700 14 11 "pl_hf_late.json:--level=power_lab --give=grow" "pl_hf_idle.json:--level=power_lab --give=phase"
run_scenario mo_fail 19701 12 9 "pl_hf_late.json:--level=power_lab --give=grow" "pl_hf_idle.json:--level=power_lab --give=grow"
run_scenario mo_level 19702 22 19.5 "l1_host.json:$L1 --no-guards --vault-code=472 --pad-entry=472 --warps=5.0:50.5,6.1,5.5;6.4:57.5,6.1,7.5;7.6:65,6.1,15;8.8:9,0.5,44" \
	"l1_client.json:$L1 --no-guards --warps=0.5:24,0.5,52;1.6:9,0.3,44.5"

# Phone Booth (pb_*, ports 19800..19809; see game/phone_booth/README.md): the host opens the booth (test helper), both heroes play
# their hand, every peer ends with the same loadout, and the effects show on the host (cooldown multipliers, cursed noise).
run_scenario pb_two 19800 17 14 "pb_press.json:$L1 --no-guards --give=shrink,phase --booth-at=5 --booth-auto --booth-curse --booth-juice=60" \
	"pb_press.json:$L1 --no-guards --give=shrink,phase --booth-auto --booth-curse --booth-juice=60"
# pb_swap: host (Shrink) and client (Phase) both offer a swap in the booth; the host trades their power slots and both loadouts agree.
run_scenario pb_swap 19801 15 12 "pb_press.json:$L1 --no-guards --give=shrink --booth-at=5 --booth-auto --booth-swap" \
	"pb_press.json:$L1 --no-guards --give=phase --booth-auto --booth-swap"

# Levels 00 (tutorial) and 03: their own bot scenarios (ports are random per script; see each README).
if [ -z "${ONLY:-}" ] || [[ "levels_extra" =~ $ONLY ]]; then
	for s in "$GAME/levels/level_00/tests/run_level_00_tests.sh" "$GAME/levels/level_03/tools/run_level_03_scenarios.sh"; do
		lv_out="$("$s" 2>&1)"; lv_rc=$?
		echo "$lv_out" | grep -E "^(PASS|FAIL|SKIP)" || true
		[ $lv_rc -eq 0 ] || { echo "FAIL $(basename "$s") (exit $lv_rc)"; echo "$lv_out" | tail -15; fail; }
	done
fi

echo
if [ $FAILED -eq 0 ]; then echo "ALL TESTS PASSED"; else echo "SOME TESTS FAILED (logs: set KEEP_LOGS=1 to keep $OUT)"; fi
exit $FAILED
