extends SceneTree
## Level 1 sound QA (headless with AudioDirector.force_enabled): audio_rooms.json covers all 13 rooms, every file the
## room profiles / spot emitters use exists and is credited, spot positions sit inside their rooms, a room change tweens
## the SFX reverb and Ambience low-pass and beds, the default footstep surface follows the room (PlayerFeel.surface_of
## fallback), and lockdown (alarm level 2) ducks Ambience -6 dB and Music -3 dB and restores.

var failures: int = 0

const FAKE_GAME: String = """extends Node
signal phase_changed(p: int)
signal alarm_level_changed(level: int)
var phase: int = 1
var alarm_level: int = 0
var collapse_time_left: float = 999.0
var level_name: String = "level_01"
"""
const ROOM_IDS: Array[String] = ["street", "gallery", "dock", "atrium", "giftshop", "cells", "lobby", "security",
	"anteroom", "mezzanine", "vault", "terrace", "roof"]


func check(ok: bool, msg: String) -> void:
	if not ok:
		failures += 1
		print("  FAIL: ", msg)


func _script(src: String) -> GDScript:
	var s: GDScript = GDScript.new()
	s.source_code = src
	s.reload()
	return s


func _frames(n: int) -> void:
	for i: int in n:
		await process_frame


func _initialize() -> void:
	_data()
	await _runtime()
	var d: AudioDirector = AudioDirector._instance
	if d != null and is_instance_valid(d):
		for c: Node in d.find_children("*", "AudioStreamPlayer", true, false):
			(c as AudioStreamPlayer).stop()
		for c: Node in d.find_children("*", "AudioStreamPlayer3D", true, false):
			(c as AudioStreamPlayer3D).stop()
		d.music = null
		d._streams.clear()
		d.get_parent().remove_child(d)
		d.free()
	AudioDirector._instance = null
	await create_timer(0.3).timeout
	print("%s test_audio_level01%s" % ["PASS" if failures == 0 else "FAIL", "" if failures == 0 else " (%d)" % failures])
	quit(1 if failures > 0 else 0)


# --- data ---------------------------------------------------------------------------------------------------------

func _data() -> void:
	var prof: Dictionary = AudioRooms.load_json(AudioRooms.PROFILE_PATH)
	var level: Dictionary = AudioRooms.load_json(AudioRooms.LEVEL_PATH)
	check(not prof.is_empty(), "audio_rooms.json loads")
	check(not level.is_empty(), "level_01.json loads")
	var level_ids: Array = []
	for r: Dictionary in level.get("rooms", []):
		level_ids.append(String(r["id"]))
	check(level_ids.size() == 13, "level_01.json has 13 rooms (got %d)" % level_ids.size())
	var rooms: Dictionary = prof.get("rooms", {})
	for id: String in ROOM_IDS:
		check(rooms.has(id), "audio_rooms.json has room %s" % id)
		check(level_ids.has(id), "level_01.json has room %s" % id)
	for id: String in rooms:
		check(ROOM_IDS.has(id), "audio_rooms.json room %s is a real room id" % id)
	for id: String in level_ids:
		check(rooms.has(id), "level_01.json room %s has a profile" % id)
	for id: String in rooms:
		var p: Dictionary = rooms[id]
		var rv: Dictionary = p.get("reverb", {})
		for k: String in ["room_size", "damping", "wet"]:
			check(rv.has(k) and float(rv[k]) >= 0.0 and float(rv[k]) <= 1.0, "%s reverb %s in 0..1" % [id, k])
		check(float(p.get("ambience_lowpass_hz", 0.0)) >= 1000.0, "%s has an ambience low-pass" % id)
		check(String(p.get("surface", "")) in ["concrete", "wood", "metal", "soft"], "%s surface is a known one" % id)
		for b: StringName in AudioRooms.BEDS:
			check((p.get("beds", {}) as Dictionary).has(String(b)), "%s has bed %s" % [id, b])
	# The brief: atrium echo, dead vault, outdoor street.
	check(float(rooms["atrium"]["reverb"]["room_size"]) >= 0.9 and float(rooms["atrium"]["reverb"]["wet"]) >= 0.35, "atrium is a huge echo")
	check(float(rooms["vault"]["reverb"]["wet"]) <= 0.05 and float(rooms["vault"]["beds"]["vault"]) > 0.0, "vault is dry with the hum up")
	check(float(rooms["street"]["reverb"]["wet"]) <= 0.05 and float(rooms["street"]["ambience_lowpass_hz"]) > float(rooms["gallery"]["ambience_lowpass_hz"]), "street is outdoors")
	var want: Dictionary = {"gallery": "wood", "dock": "metal", "atrium": "concrete", "lobby": "soft", "security": "metal",
		"vault": "concrete", "street": "concrete", "terrace": "concrete"}
	for id: String in want:
		check(String(rooms[id]["surface"]) == String(want[id]), "%s footsteps are %s" % [id, want[id]])

	# Every event the data names exists; every file exists and is credited.
	var credits: String = FileAccess.get_file_as_string("res://assets/audio/CREDITS.md")
	var events: Array = []
	for b: String in (prof.get("beds", {}) as Dictionary):
		events.append(String(prof["beds"][b]["event"]))
	var emitters: Array = Level01Spot.load_rows()
	check(emitters.size() >= 20, "audio_emitters.json lists spots (got %d)" % emitters.size())
	for e: Dictionary in emitters:
		events.append(String(e["event"]))
	var files: Array = []
	for ev: String in events:
		var def: Dictionary = AudioEvents.get_def(StringName(ev))
		check(not def.is_empty(), "event exists: %s" % ev)
		for f: String in def.get("files", []):
			if not files.has(f):
				files.append(f)
	for f: String in files:
		check(ResourceLoader.exists(AudioEvents.BASE + f), "file exists: %s" % f)
		check(load(AudioEvents.BASE + f) is AudioStream, "file loads as audio: %s" % f)
		check(credits.contains("`%s`" % f), "credited in CREDITS.md: %s" % f)
	for f: String in DirAccess.get_files_at("res://assets/audio/level01"):
		if f.ends_with(".ogg"):
			check(credits.contains("`level01/%s`" % f), "credited in CREDITS.md: level01/%s" % f)
	check(files.has("level01/clock_tick.ogg") and files.has("level01/neon_buzz.ogg") and files.has("level01/rain_loop.ogg"), "the new loops are used")

	# Spot positions lie inside their room on its floor, with sane ranges; ids are unique.
	var rects: Array = AudioRooms.rooms_from_level(level)
	var seen: Dictionary = {}
	for e: Dictionary in emitters:
		var id: String = String(e["id"])
		check(not seen.has(id), "spot id unique: %s" % id)
		seen[id] = true
		var pos: Array = e["pos"]
		var v: Vector3 = Vector3(pos[0], pos[1], pos[2])
		var r: Dictionary = {}
		for rr: Dictionary in rects:
			if String(rr["id"]) == String(e["room"]):
				r = rr
		check(not r.is_empty(), "spot %s names a real room" % id)
		if not r.is_empty():
			var inside: bool = v.x >= r["x0"] and v.x <= r["x1"] and v.z >= r["z0"] and v.z <= r["z1"] and v.y >= float(r["y"]) and v.y <= float(r["y"]) + 6.0
			check(inside, "spot %s lies inside room %s (x/z rect, floor..ceiling)" % [id, e["room"]])
		var rng: float = float(e.get("max_distance", AudioEvents.get_def(StringName(e["event"])).get("range", 15.0)))
		check(rng >= 4.0 and rng <= 40.0, "spot %s range sane (%.0f)" % [id, rng])
	# Room lookup: each room's centre finds itself, stacked floors are told apart, outside finds nothing.
	for r: Dictionary in rects:
		var c: Vector3 = Vector3((r["x0"] + r["x1"]) * 0.5, float(r["y"]), (r["z0"] + r["z1"]) * 0.5)
		var expect: StringName = r["id"]
		check(AudioRooms.room_at(rects, c + Vector3(0, 0.1, 0)) == expect, "room_at finds %s" % expect)
	check(AudioRooms.room_at(rects, Vector3(36, 0.1, 6)) == &"atrium", "ground atrium")
	check(AudioRooms.room_at(rects, Vector3(36.0, 6.0, 20.0)) == &"mezzanine", "upper floor over the atrium is the mezzanine")
	check(AudioRooms.room_at(rects, Vector3(36.0, 0.0, 20.0)) == &"atrium", "ground floor is the atrium")
	check(AudioRooms.room_at(rects, Vector3(500, 0, 500)) == &"", "outside every room")
	# Hysteresis: a step past the wall keeps the room, a long way does not.
	var gx: float = 12.0 * 2.0 + 2.0 # gallery east wall (cols 1..12 -> x 2..26)
	check(AudioRooms.room_at(rects, Vector3(gx + 0.3, 0.0, 10.0), &"gallery") == &"gallery", "doorway keeps the room briefly")
	check(AudioRooms.room_at(rects, Vector3(gx + 1.5, 0.0, 10.0), &"gallery") != &"gallery", "moving on leaves the room")


# --- runtime ------------------------------------------------------------------------------------------------------

## PlayerFeel.surface_of, loaded late: the player scripts name the Log autoload, which a `-s` script cannot see at compile time.
func _surface_of(n: Node) -> StringName:
	var feel: GDScript = load("res://feel/player_feel.gd") as GDScript
	if feel == null:
		return &"?"
	return feel.call(&"surface_of", n)


func _verb() -> AudioEffectReverb:
	var sfx: int = AudioServer.get_bus_index(&"SFX")
	for i: int in AudioServer.get_bus_effect_count(sfx):
		if AudioServer.get_bus_effect(sfx, i) is AudioEffectReverb:
			return AudioServer.get_bus_effect(sfx, i) as AudioEffectReverb
	return null


func _amp(bus: StringName) -> AudioEffectAmplify:
	var b: int = AudioServer.get_bus_index(bus)
	for i: int in AudioServer.get_bus_effect_count(b):
		if AudioServer.get_bus_effect(b, i) is AudioEffectAmplify:
			return AudioServer.get_bus_effect(b, i) as AudioEffectAmplify
	return null


func _lp() -> AudioEffectLowPassFilter:
	var b: int = AudioServer.get_bus_index(&"Ambience")
	for i: int in AudioServer.get_bus_effect_count(b):
		if AudioServer.get_bus_effect(b, i) is AudioEffectLowPassFilter:
			return AudioServer.get_bus_effect(b, i) as AudioEffectLowPassFilter
	return null


func _runtime() -> void:
	await process_frame
	var game: Node = Node.new()
	game.set_script(_script(FAKE_GAME))
	game.name = "Game"
	root.add_child(game)
	AudioDirector.game_path = game.get_path()
	AudioDirector.force_enabled = true
	AudioBuses.ensure()
	var d: AudioDirector = AudioDirector.get_instance()
	await _frames(3)
	check(d != null and d.is_inside_tree(), "director exists")
	check(d.get_node_or_null("AudioRooms") == null, "no AudioRooms before the level_01 ambience")
	var plain_surface: StringName = _surface_of(Node.new())
	check(plain_surface == &"concrete", "outside the level the footstep fallback is concrete")

	d.set_ambience("level_01")
	await _frames(3)
	var rooms: AudioRooms = d.get_node_or_null("AudioRooms") as AudioRooms
	check(rooms != null, "level_01 ambience creates AudioRooms")
	if rooms == null:
		return
	check(rooms.spots != null and rooms.spots.spots.size() == Level01Spot.load_rows().size(), "every spot emitter spawned")
	var n3d: int = 0
	for s: Node3D in rooms.spots.spots:
		if s.get_child_count() > 0 and s.get_child(0) is AudioStreamPlayer3D:
			n3d += 1
			var p3: AudioStreamPlayer3D = s.get_child(0) as AudioStreamPlayer3D
			check(p3.max_distance >= 4.0 and p3.bus == &"Ambience", "spot %s has a range and the Ambience bus" % s.name)
	check(n3d == rooms.spots.spots.size(), "every spot has a 3D player (%d)" % n3d)
	var tags: int = 0
	for p: AudioStreamPlayer in d.amb_beds():
		if p.has_meta(&"bed"):
			tags += 1
	check(tags == 2, "director beds are tagged for AudioRooms (%d)" % tags)

	var verb: AudioEffectReverb = _verb()
	var lp: AudioEffectLowPassFilter = _lp()
	check(verb != null and lp != null, "SFX reverb and Ambience low-pass found")
	# A room change tweens the bus parameters (not an instant jump), then settles on the profile.
	rooms.set_room(&"street")
	rooms.advance(3.0)
	check(verb.room_size < 0.3 and verb.wet < 0.06, "street: almost no reverb (%.2f / %.2f)" % [verb.room_size, verb.wet])
	check(lp.cutoff_hz > 15000.0, "street: Ambience open (%.0f Hz)" % lp.cutoff_hz)
	rooms.set_room(&"atrium")
	check(rooms.room_id == &"atrium", "room id follows")
	rooms.advance(0.05)
	check(verb.room_size > 0.2 and verb.room_size < 0.85, "atrium tween is under way (room_size %.2f)" % verb.room_size)
	rooms.advance(0.4)
	var mid: float = verb.wet
	check(mid > 0.04 and mid < 0.34, "atrium wet half way (%.3f)" % mid)
	rooms.advance(1.0)
	check(is_equal_approx(verb.room_size, 0.9) and is_equal_approx(verb.wet, 0.35), "atrium settles: room_size .9 wet .35 (%.3f / %.3f)" % [verb.room_size, verb.wet])
	check(absf(verb.damping - 0.25) < 0.001, "atrium damping")
	check(absf(lp.cutoff_hz - 8000.0) < 20.0, "atrium Ambience low-pass 8 kHz (%.0f)" % lp.cutoff_hz)
	check(AudioRooms.default_surface() == &"concrete", "atrium footsteps concrete (marble)")
	rooms.set_room(&"vault")
	rooms.advance(2.0)
	check(verb.wet <= 0.021 and verb.room_size < 0.2, "vault is dry and dead (%.3f)" % verb.wet)
	check(absf(lp.cutoff_hz - 4500.0) < 20.0, "vault Ambience low-pass 4.5 kHz")
	var vault_bed: AudioStreamPlayer = rooms.get_node_or_null("Bed_vault") as AudioStreamPlayer
	var rain_bed: AudioStreamPlayer = rooms.get_node_or_null("Bed_rain") as AudioStreamPlayer
	check(vault_bed != null and vault_bed.volume_db > -5.0, "vault hum bed is up in the vault")
	rooms.set_room(&"street")
	rooms.advance(2.0)
	check(vault_bed.volume_db <= -79.0, "vault hum bed is off on the street")
	check(rain_bed != null and rain_bed.volume_db > -15.0, "rain bed is up on the street (%.1f)" % rain_bed.volume_db)
	for p: AudioStreamPlayer in d.amb_beds():
		p.set_meta(&"faded", true) # pretend the 2.5 s fade-in finished
	rooms.advance(0.01)
	for p: AudioStreamPlayer in d.amb_beds():
		if p.get_meta(&"bed") == &"amb_museum":
			check(p.volume_db <= -30.0, "museum bed muffled away on the street (%.1f)" % p.volume_db)
		if p.get_meta(&"bed") == &"amb_city":
			check(p.volume_db > float(p.get_meta(&"base_db")), "city bed lifted on the street")

	# Footsteps follow the room: a collider with no surface falls back to the room's, one with a surface keeps it.
	var floor_node: Node = Node.new()
	for pair: Array in [[&"gallery", &"wood"], [&"dock", &"metal"], [&"lobby", &"soft"], [&"security", &"metal"],
			[&"vault", &"concrete"], [&"street", &"concrete"], [&"terrace", &"concrete"]]:
		rooms.set_room(pair[0])
		check(_surface_of(floor_node) == pair[1], "%s: unmarked floor sounds %s" % [pair[0], pair[1]])
	rooms.set_room(&"gallery")
	var marked: Node = Node.new()
	marked.set_meta(&"surface", &"metal")
	check(_surface_of(marked) == &"metal", "an explicit surface beats the room default")
	floor_node.free()
	marked.free()

	# The player drives it: a body in the "players" group in the dock switches the room on the next poll.
	var body: Node3D = Node3D.new()
	body.add_to_group(&"players")
	root.add_child(body)
	body.global_position = Vector3(12.0, 0.0, 30.0) # dock: cols 1..12, rows 13..18 -> x 2..26, z 26..38
	rooms._poll_player()
	check(rooms.room_id == &"dock", "player in the dock -> dock (got %s)" % rooms.room_id)
	body.global_position = Vector3(36.0, 6.0, 20.0) # upper floor above the atrium
	rooms._poll_player()
	check(rooms.room_id == &"mezzanine", "player upstairs -> mezzanine (got %s)" % rooms.room_id)
	body.queue_free()

	# Lockdown: alarm level 2 ducks Ambience -6 dB and Music -3 dB, level 1 or 0 restores.
	var amb_amp: AudioEffectAmplify = _amp(&"Ambience")
	var mus_amp: AudioEffectAmplify = _amp(&"Music")
	check(amb_amp != null and mus_amp != null, "duck effects on Ambience and Music")
	check(absf(amb_amp.volume_db) < 0.01 and absf(mus_amp.volume_db) < 0.01, "not ducked at alarm 0")
	game.emit_signal(&"alarm_level_changed", 1)
	rooms.advance(2.0)
	check(absf(amb_amp.volume_db) < 0.01, "alarm 1 does not duck")
	game.emit_signal(&"alarm_level_changed", 2)
	check(rooms.is_ducking(), "alarm 2 starts the duck")
	rooms.advance(0.1)
	check(amb_amp.volume_db < -1.0 and amb_amp.volume_db > -6.0, "duck is a tween (%.2f dB)" % amb_amp.volume_db)
	rooms.advance(1.0)
	check(absf(amb_amp.volume_db + 6.0) < 0.01, "Ambience -6 dB under lockdown (%.2f)" % amb_amp.volume_db)
	check(absf(mus_amp.volume_db + 3.0) < 0.01, "Music -3 dB under lockdown (%.2f)" % mus_amp.volume_db)
	check(AudioBuses.music_filter() != null and AudioServer.get_bus_effect(AudioServer.get_bus_index(&"Music"), 0) is AudioEffectLowPassFilter, "the music tension filter is still effect 0")
	game.emit_signal(&"alarm_level_changed", 1)
	rooms.advance(3.0)
	check(absf(amb_amp.volume_db) < 0.01 and absf(mus_amp.volume_db) < 0.01, "ducks restored when the alarm drops")
	game.emit_signal(&"alarm_level_changed", 3)
	rooms.advance(1.0)
	check(amb_amp.volume_db < -5.9, "alarm 3 ducks too")
	game.emit_signal(&"alarm_level_changed", 0)
	rooms.advance(3.0)

	# Leaving the level hands the mix back.
	d.set_ambience("")
	await _frames(3)
	check(d.get_node_or_null("AudioRooms") == null, "AudioRooms is removed with the ambience")
	check(is_equal_approx(verb.room_size, 0.55) and is_equal_approx(verb.wet, 0.1), "reverb restored to the designer default")
	check(AudioRooms.default_surface() == &"concrete", "surface fallback back to concrete")
	check(lp.cutoff_hz >= 19999.0, "Ambience low-pass open again")
