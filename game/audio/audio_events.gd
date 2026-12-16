class_name AudioEvents
extends RefCounted
## The sound event map: every gameplay action -> which files, which bus, how loud, how varied, and whether it is heard
## in 3D. Game code only ever names an event id (Sfx.play(&"door_open"), Sfx.play_at(&"guard_huh", pos)); swapping or
## adding a sound is a one-line change here. Files are relative to res://assets/audio/ (credits in its CREDITS.md).
##
## Keys per event (all optional except files):
##   files     Array of paths; one is picked at random, never the same one twice in a row.
##   bus       &"SFX" (default), &"UI", &"Voice", &"Music", &"Ambience".
##   db        base volume in dB (default 0).
##   pitch     [min, max] random pitch range (default [1, 1]).
##   range     3D: distance in metres where it fades out completely (default 30).
##   cooldown  seconds before the same event may play again (default 0.03, stops stacking).
##   max       how many copies may sound at once (default 4); the oldest is cut.
##   loop      true for loops (siren, hums, music, ambience).
##   prefer_3d a 2D call is held for a frame and dropped if a 3D copy played (old 2D call sites + new 3D wiring).
##   duck      dB the music dips while this plays (stingers, alarms), then recovers.

const BASE: String = "res://assets/audio/"

const EVENTS: Dictionary = {
	# --- UI (menus, HUD) ---------------------------------------------------------------------------------------
	&"ui_click": {"files": ["ui/click.ogg"], "bus": &"UI"},
	&"ui_hover": {"files": ["ui/hover.ogg"], "bus": &"UI", "db": -4.0, "cooldown": 0.05, "pitch": [0.97, 1.03]},
	&"ui_back": {"files": ["ui/back.ogg"], "bus": &"UI"},
	&"ui_confirm": {"files": ["ui/confirm.ogg"], "bus": &"UI"},
	&"ui_error": {"files": ["ui/error.ogg"], "bus": &"UI"},
	&"ui_open": {"files": ["ui/open.ogg"], "bus": &"UI"},
	&"ui_toggle": {"files": ["ui/toggle.ogg"], "bus": &"UI"},
	&"ui_slider": {"files": ["ui/toggle.ogg"], "bus": &"UI", "db": -8.0, "cooldown": 0.08, "pitch": [1.1, 1.2]},
	&"ui_ready": {"files": ["ui/confirm.ogg"], "bus": &"UI", "pitch": [1.1, 1.1]}, ## lobby: a player readied up
	&"ui_join": {"files": ["ui/open.ogg"], "bus": &"UI"},                         ## lobby: someone joined
	&"ui_leave": {"files": ["ui/back.ogg"], "bus": &"UI", "pitch": [0.85, 0.85]}, ## lobby: someone left
	&"ping": {"files": ["interact/ping.ogg"], "bus": &"UI", "cooldown": 0.15, "range": 80.0},

	# --- Pickups and objectives --------------------------------------------------------------------------------
	&"pickup": {"files": ["ui/loot.ogg"], "pitch": [0.98, 1.04]},
	&"canister_pickup": {"files": ["interact/canister_pickup.ogg"], "range": 25.0},
	&"prize_grab": {"files": ["interact/prize_grab.ogg"], "duck": 6.0},
	&"loot_coin": {"files": ["ui/loot.ogg"], "db": -4.0, "pitch": [1.15, 1.3], "max": 6},

	# --- Powers (activation; 3D when a position is known so teammates hear where it happened) --------------------
	&"power_shrink": {"files": ["powers/shrink.ogg"], "range": 30.0},
	&"power_grow": {"files": ["powers/grow.ogg"], "range": 40.0},
	&"power_phase": {"files": ["powers/phase_in.ogg"], "range": 25.0},
	&"power_phase_out": {"files": ["powers/phase_out.ogg"], "range": 25.0},
	&"power_stretch": {"files": ["powers/stretch.ogg"], "range": 30.0, "pitch": [0.95, 1.05]},
	&"power_stretch_snap": {"files": ["powers/stretch_snap.ogg"], "range": 30.0},
	&"power_swap": {"files": ["powers/swap.ogg"], "range": 35.0},
	&"power_doodle": {"files": ["powers/doodle_pop.ogg"], "range": 30.0},
	&"power_doodle_draw": {"files": ["powers/doodle_draw.ogg"], "range": 20.0},
	&"power_doodle_vanish": {"files": ["powers/doodle_vanish.ogg"], "range": 25.0},
	&"power_ready": {"files": ["powers/power_ready.ogg"], "bus": &"UI", "db": -3.0},
	&"power_denied": {"files": ["powers/power_denied.ogg"], "bus": &"UI", "cooldown": 0.25},

	# --- Fusion (high-five combos) -------------------------------------------------------------------------------
	&"high_five": {"files": ["fusion/high_five_slap.ogg"], "pitch": [0.95, 1.08], "range": 35.0},
	&"fusion": {"files": ["fusion/fusion_burst.ogg"], "range": 45.0, "duck": 5.0},
	&"fusion_fail": {"files": ["stingers/oops_banjo.ogg"], "duck": 5.0},
	&"fusion_discovered": {"files": ["fusion/fusion_discovered.ogg"], "bus": &"UI", "duck": 8.0},
	&"fusion_big_door": {"files": ["fusion/fusion_big_door.ogg"], "range": 50.0},
	&"fusion_elevator": {"files": ["fusion/fusion_elevator.ogg"], "range": 40.0},
	&"fusion_pocket_rocket": {"files": ["fusion/fusion_pocket_rocket.ogg"], "range": 40.0, "pitch": [0.97, 1.05]},

	# --- Movement (footsteps are built from fs/<file> ids, see Sfx.step) -----------------------------------------
	&"jump": {"files": ["movement/jump.ogg"], "db": -6.0, "pitch": [0.92, 1.08], "range": 18.0},
	&"slide": {"files": ["movement/slide.ogg"], "db": -3.0, "pitch": [0.95, 1.05], "range": 20.0},
	&"mantle": {"files": ["movement/mantle.ogg"], "db": -4.0, "pitch": [0.95, 1.05], "range": 18.0},

	# --- Guards (voices on the Voice bus, 3D at the guard; stings are 2D so the player always hears them) ----------
	&"guard_alert": {"files": ["guards/spotted_sting.ogg"], "cooldown": 1.0, "duck": 8.0},
	&"guard_suspicious": {"files": ["guards/guard_suspicious.ogg"], "cooldown": 3.0, "db": -4.0},
	&"guard_huh": {"files": ["guards/guard_huh.ogg"], "bus": &"Voice", "pitch": [0.92, 1.08], "range": 28.0, "cooldown": 0.6, "prefer_3d": true},
	&"guard_hey": {"files": ["guards/guard_hey.ogg"], "bus": &"Voice", "pitch": [0.95, 1.05], "range": 35.0, "cooldown": 0.6, "prefer_3d": true},
	&"guard_search": {"files": ["guards/guard_search.ogg"], "bus": &"Voice", "range": 30.0, "cooldown": 2.0},
	&"guard_all_clear": {"files": ["guards/guard_all_clear.ogg"], "bus": &"Voice", "range": 30.0, "cooldown": 2.0},
	&"guard_radio": {"files": ["guards/radio_click.ogg"], "bus": &"Voice", "range": 25.0, "cooldown": 0.5},
	&"guard_step": {"files": ["guards/guard_step_01.ogg", "footsteps/walk_concrete_01.ogg", "footsteps/walk_concrete_02.ogg"], "db": -3.0, "pitch": [0.85, 0.95], "range": 22.0, "cooldown": 0.0, "max": 8},
	&"guard_keys": {"files": ["guards/guard_keys.ogg"], "db": -8.0, "range": 12.0, "cooldown": 2.0},

	# --- Alarms and the collapse ---------------------------------------------------------------------------------
	&"alarm": {"files": ["alarms/alarm_hit.ogg"], "duck": 8.0, "cooldown": 0.5},
	&"alarm_chirp": {"files": ["alarms/alarm_chirp.ogg"], "range": 30.0},
	&"alarm_denied": {"files": ["alarms/alarm_denied.ogg"], "range": 20.0},
	&"alarm_loop": {"files": ["alarms/alarm_loop.ogg"], "loop": true, "db": -8.0},
	&"collapse": {"files": ["interact/collapse_rumble.ogg"], "range": 60.0, "pitch": [0.9, 1.05], "cooldown": 0.3},
	&"countdown_tick": {"files": ["interact/countdown_tick.ogg"], "bus": &"UI", "cooldown": 0.3},

	# --- World interactions --------------------------------------------------------------------------------------
	&"door_open": {"files": ["interact/door_open.ogg"], "range": 25.0, "pitch": [0.95, 1.05]},
	&"door_close": {"files": ["interact/door_close.ogg"], "range": 25.0, "pitch": [0.95, 1.05]},
	&"lever": {"files": ["interact/lever_pull.ogg"], "range": 25.0},
	&"laser_zap": {"files": ["interact/laser_zap.ogg"], "range": 30.0},
	&"laser_hum": {"files": ["interact/laser_hum_loop.ogg"], "loop": true, "db": -12.0, "range": 9.0},
	&"vault_open": {"files": ["interact/vault_open.ogg"], "range": 45.0, "duck": 6.0},
	&"revive": {"files": ["interact/revive.ogg"], "range": 40.0},
	&"knockout": {"files": ["interact/knockout.ogg"], "range": 40.0},
	&"car_start": {"files": ["interact/car_start.ogg"], "range": 50.0},
	&"car_loop": {"files": ["interact/car_loop.ogg"], "loop": true, "db": -6.0, "range": 35.0},
	&"zipline_loop": {"files": ["interact/zipline_loop.ogg"], "loop": true, "db": -4.0, "range": 25.0},
	&"thud": {"files": ["interact/thud.ogg"], "range": 35.0, "pitch": [0.9, 1.1]},

	# --- Stingers -------------------------------------------------------------------------------------------------
	&"win": {"files": ["music/ost/ost_victory.ogg"], "bus": &"Music"},
	&"lose": {"files": ["music/ost/ost_busted.ogg"], "bus": &"Music"},
	&"heist_success": {"files": ["stingers/heist_success.ogg"], "bus": &"UI", "duck": 10.0},
	&"heist_failed": {"files": ["stingers/heist_failed.ogg"], "bus": &"UI", "duck": 10.0},
	&"level_up": {"files": ["stingers/level_up.ogg"], "bus": &"UI", "duck": 8.0},
	&"sting_collector": {"files": ["music/ost/ost_stinger_collector.ogg"], "bus": &"Music", "cooldown": 20.0, "max": 1}, ## lockdown (alarm 2): AudioDirector ducks the music for 4 s under it
	&"oops": {"files": ["stingers/oops_banjo.ogg"], "duck": 5.0},
	&"big_guy_wobble": {"files": ["stingers/wobble_tuba.ogg"], "db": -2.0, "range": 45.0, "cooldown": 4.0, "max": 1, "duck": 4.0}, ## The Wobble: out-of-tune tuba when the suit starts to wobble (AudioDirector wires BigGuy.wobble_changed)

	# --- Music (driven by AudioMusic, not played directly) ----------------------------------------------------------
	&"music_menu": {"files": ["music/ost/ost_title.ogg"], "bus": &"Music", "loop": true},
	&"music_stealth": {"files": ["music/ost/ost_stealth_museum.ogg"], "bus": &"Music", "loop": true},
	&"music_chase": {"files": ["music/ost/ost_chase.ogg"], "bus": &"Music", "loop": true},
	&"music_collapse": {"files": ["music/ost/ost_collapse.ogg"], "bus": &"Music", "loop": true},
	&"music_hq": {"files": ["music/ost/ost_hq.ogg"], "bus": &"Music", "loop": true},
	# Level 1 stealth stems (same length, sample-aligned; AudioMusicLayers plays them together, only the volume moves).
	&"music_stealth_museum_base": {"files": ["music/ost/ost_stealth_museum__base.ogg"], "bus": &"Music", "loop": true},
	&"music_stealth_museum_near": {"files": ["music/ost/ost_stealth_museum__near.ogg"], "bus": &"Music", "loop": true},
	&"music_stealth_museum_suspicion": {"files": ["music/ost/ost_stealth_museum__suspicion.ogg"], "bus": &"Music", "loop": true},
	&"music_stealth_museum_spotted": {"files": ["music/ost/ost_stealth_museum__spotted.ogg"], "bus": &"Music", "loop": true},
	# Ending-card music cues (campaign/ending_cards.gd emits music_cue(id); see CUE_EVENTS below).
	&"cue_party_waltz": {"files": ["music/ost/ost_hq.ogg"], "bus": &"Music", "loop": true},
	&"cue_sting_beret": {"files": ["music/ost/ost_stinger_hero.ogg"], "bus": &"Music"},
	&"cue_coin_clink": {"files": ["interact/prize_grab.ogg"], "bus": &"Music"},
	&"cue_theme_soft_piano": {"files": ["music/ost/ost_briefing.ogg"], "bus": &"Music", "loop": true},
	&"cue_city_roar": {"files": ["ambience/city_night.ogg"], "bus": &"Music", "loop": true},
	&"cue_sting_encore": {"files": ["music/ost/ost_stinger_collector.ogg"], "bus": &"Music"},
	&"cue_slow_clap": {"files": ["stingers/oops_banjo.ogg"], "bus": &"Music"},
	&"cue_theme_full_band": {"files": ["music/ost/ost_credits.ogg"], "bus": &"Music", "loop": true},

	# --- Ambience beds (2D) and emitters (3D) ----------------------------------------------------------------------
	&"amb_museum": {"files": ["ambience/museum_room_tone.ogg"], "bus": &"Ambience", "loop": true},
	&"amb_city": {"files": ["ambience/city_night.ogg"], "bus": &"Ambience", "loop": true, "db": -8.0},
	&"amb_hvac": {"files": ["ambience/museum_hvac.ogg"], "bus": &"Ambience", "loop": true, "db": -2.0, "range": 12.0},
	&"amb_vault": {"files": ["ambience/vault_hum.ogg"], "bus": &"Ambience", "loop": true, "range": 16.0},

	# --- Level 1 room beds and spot emitters (AudioRooms / Level01Spot, data in levels/level_01/audio_*.json) ----------
	&"amb_rain": {"files": ["level01/rain_loop.ogg"], "bus": &"Ambience", "loop": true, "db": -10.0, "range": 22.0},
	&"amb_wind": {"files": ["level01/wind_loop.ogg"], "bus": &"Ambience", "loop": true, "db": -12.0, "range": 28.0},
	&"spot_hvac": {"files": ["ambience/museum_hvac.ogg"], "bus": &"Ambience", "loop": true, "db": -4.0, "range": 11.0},
	&"spot_clock": {"files": ["level01/clock_tick.ogg"], "bus": &"Ambience", "loop": true, "db": -6.0, "range": 8.0},
	&"spot_neon": {"files": ["level01/neon_buzz.ogg"], "bus": &"Ambience", "loop": true, "db": -8.0, "range": 14.0},
	&"spot_rain": {"files": ["level01/rain_loop.ogg"], "bus": &"Ambience", "loop": true, "db": -8.0, "range": 22.0},
	&"spot_drip": {"files": ["level01/drip_loop.ogg"], "bus": &"Ambience", "loop": true, "db": -6.0, "range": 9.0},
	&"spot_wind": {"files": ["level01/wind_loop.ogg"], "bus": &"Ambience", "loop": true, "db": -8.0, "range": 28.0},
	&"spot_freezer": {"files": ["level01/freezer_hum.ogg"], "bus": &"Ambience", "loop": true, "db": -6.0, "range": 9.0},
	&"spot_case": {"files": ["level01/case_hum.ogg"], "bus": &"Ambience", "loop": true, "db": -10.0, "range": 6.0},
	&"spot_machinery": {"files": ["level01/dock_machinery.ogg"], "bus": &"Ambience", "loop": true, "db": -4.0, "range": 16.0},
}

## Ambience beds per level (Game.level_name). Unknown levels get &"default". [event id, dB offset] pairs.
const LEVEL_AMBIENCE: Dictionary = {
	"level_01": [[&"amb_museum", 0.0], [&"amb_city", 0.0]],
	"slice": [[&"amb_museum", 0.0], [&"amb_city", 0.0]],
	"default": [[&"amb_museum", -4.0]],
}

## Nodes whose script has this global class get a 3D loop attached automatically when they enter the tree.
## Any other node can opt in with node.set_meta(&"audio_loop", &"amb_hvac").
const AUTO_EMITTERS: Dictionary = {
	&"LaserGrid": &"laser_hum",
	&"VaultPrize": &"amb_vault",
}


## Ending-card cue ids (EndingCards.music_cue) -> event. "silence" (the Big Shush credits) is deliberately mapped to nothing.
const CUE_EVENTS: Dictionary = {
	"party_waltz": &"cue_party_waltz", "silence": &"", "sting_beret": &"cue_sting_beret", "coin_clink": &"cue_coin_clink",
	"theme_soft_piano": &"cue_theme_soft_piano", "city_roar": &"cue_city_roar", "sting_encore": &"cue_sting_encore",
	"slow_clap": &"cue_slow_clap", "theme_full_band": &"cue_theme_full_band",
}


static func has(id: StringName) -> bool:
	return EVENTS.has(id) or String(id).begins_with("fs/")


## The definition of `id`; "fs/<name>" ids map to footsteps/<name>.ogg. Empty when unknown.
static func get_def(id: StringName) -> Dictionary:
	if EVENTS.has(id):
		return EVENTS[id]
	var s: String = String(id)
	if s.begins_with("fs/"):
		return {"files": ["footsteps/%s.ogg" % s.substr(3)], "range": 30.0, "cooldown": 0.0, "max": 8}
	return {}


## Every file the map refers to (for the QA test).
static func all_files() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for id: StringName in EVENTS:
		for f: String in (EVENTS[id] as Dictionary)["files"]:
			if not out.has(f):
				out.append(f)
	return out
