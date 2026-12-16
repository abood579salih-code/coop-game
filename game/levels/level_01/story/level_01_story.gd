class_name Level01Story
extends Node
## Story layer of level 01 "Opening Night": mission briefing and debrief, The Collector on the intercom and lair TVs,
## his Monologue when a hero is caught, the 11 planned comedy beats, the Mime cameo, and subtitles for all of it.
##
## Networking: the HOST decides when every story moment happens (it watches Game, the guards, the prize and player
## positions) and broadcasts it with a reliable RPC; every peer then shows the captions and plays the local effects.
## Late joiners get the beats that already fired. Plaques and the briefing are local UI and need no network.
## Hook-up: one line at the end of Level01._build():  Level01Story.attach(self)   (see README.md in this folder).
## Every peer logs story events (story_beat, story_intercom, story_monologue, story_mime, story_debrief, caption) to the
## test log; host-only API: trigger(beat_id, variant). Test helper: --story-beats=id,id (host, under --test-log).

signal beat_played(beat_id: String, variant: String) ## every peer, after the captions are queued

const NODE_NAME: String = "Story"
const TICK: float = 0.2
const PHASE_CHECK_DELAY: float = 0.5
const TIP_COOLDOWN: float = 1.5
const GUARD_SPEAKERS: Dictionary = {"g1": "dale", "g2": "darlene", "g3": "gary", "g4": "shelly", "g5": "morris", "g6": "mo"}
const TV_FIRST_DELAY: float = 25.0 ## seconds after the lair is entered
const TV_INTERVAL: float = 70.0
const MONOLOGUE_COOLDOWN: float = 8.0
const DONUT_DELAY: float = 3.0 ## Mo says "Is that a DONUT?", walks over, bites
const ROCKET_RADIUS: float = 7.0
const ROCKET_RISE: float = 7.0 ## m/s upward near the statue = somebody got launched (Pocket Rocket flies at 32) ...
const ROCKET_MAX: float = 40.0 ## ... but faster than this in one tick is a teleport (a Swap into the crown), not a launch
const BONK_TELEPORT: float = 20.0 ## m/s over the last tick: a Swap arrival (or a 4 m+ jump in 0.2 s) ...
const BONK_TELEPORT_RADIUS: float = 3.6 ## ... landing this close to the closed vault door, then stopping
const BONK_FAST: float = 6.0 ## or a plain sprint ...
const BONK_SPRINT_RADIUS: float = 1.6 ## ... that stops this close to the door (the keypad, 2.8 m away, does not count)
const BONK_STOP: float = 1.5
const GROWN_SCALE: float = 1.6
const GROWN_RADIUS: float = 3.0 ## horizontal: a Grown collider cannot get its centre much closer to the door wall
const TURNSTILE_RADIUS: float = 1.8
const STATUE_AT: float = 60.0 / 90.0 ## collapse fractions from the design table
const PLUSH_AT: float = 80.0 / 90.0

var level: Node3D
var data: Dictionary = {}
var captions: StoryCaptions
var briefing: StoryBriefing
var mime: StoryMime

## Host state
var facts: Dictionary = {}
var _fired: Dictionary = {} ## beat id -> variant (every peer keeps a copy)
var _intercom_done: Dictionary = {}
var _accum: float = 0.0
var _caper_t: float = -1.0
var _tv_next: float = TV_FIRST_DELAY
var _tv_index: int = 0
var _getaway_t: float = -1.0
var _collapse_total: float = 90.0
var _mono_index: int = 0
var _mono_ready_at: float = 0.0
var _catches: int = 0
var _max_alarm: int = 0
var _prev_pos: Dictionary = {} ## peer -> Vector3
var _prev_speed: Dictionary = {} ## peer -> horizontal m/s
var _turnstile_inside: bool = false
var _turnstile_bumps: int = 0
var _prize_carrier: int = 0
var _plaques_seen: int = 0
var _tip_ready_at: float = 0.0
var _clock: float = 0.0

## World positions read from the level JSON
var _p_turnstile: Vector3
var _p_vault_door: Vector3
var _p_rocket: Vector3
var _p_car: Vector3
var _lobby: Rect2
var _giftshop: Rect2
var _floors: Dictionary = {}
var _level_json: Dictionary = {}


## Creates the director under `level` (every peer, same node path so RPCs line up). Call at the end of Level01._build().
static func attach(p_level: Node3D) -> Level01Story:
	var s: Level01Story = Level01Story.new()
	s.name = NODE_NAME
	s.level = p_level
	p_level.add_child(s)
	return s


func _ready() -> void:
	if level == null:
		level = get_parent() as Node3D
	data = StoryData.load_data()
	_read_positions()
	captions = StoryCaptions.new()
	captions.name = "Captions"
	captions.data = data
	add_child(captions)
	captions.line_shown.connect(func(sp: String, text: String) -> void: Log.event("caption", {"speaker": sp, "text": text}))
	_build_props()
	_wire_guards()
	Game.phase_changed.connect(_on_phase)
	Net.player_joined.connect(_on_joined)
	Net.player_left.connect(func(peer_id: int) -> void:
		_prev_pos.erase(peer_id)
		_prev_speed.erase(peer_id))
	if _is_host():
		Game.alarm_level_changed.connect(_on_alarm)
		Game.planted_escape_changed.connect(func(id: String) -> void:
			if id == "car":
				trigger("truck_jingle"))
	if Game.phase == Game.Phase.RIDE_IN:
		_start_briefing()
	# Test helper (host, only under --test-log): --story-beats=id,id fires those beats 3 s in.
	if _is_host() and Log.enabled and Cli.has("story-beats"):
		get_tree().create_timer(3.0).timeout.connect(func() -> void:
			for id: String in Cli.get_value("story-beats").split(",", false):
				trigger(id))


func _is_host() -> bool:
	return not Net.is_online or multiplayer.is_server()


func _read_positions() -> void:
	var ld: Dictionary = level.get("data") if level != null and level.get("data") is Dictionary else {}
	if ld.is_empty():
		ld = StoryData.load_data("res://levels/level_01/level_01.json")
	_floors = ld.get("units", {}).get("floors", {"ground": 0.0, "upper": 6.0, "roof": 12.0})
	for c: Dictionary in ld.get("connections", []):
		match str(c.get("id", "")):
			"turnstile":
				_p_turnstile = StoryData.cell_to_world(c["cell"], _fy(c))
			"vault_door":
				_p_vault_door = StoryData.cell_to_world(c["cell"], _fy(c))
	for m: Dictionary in ld.get("markers", []):
		match str(m.get("id", "")):
			"rocket_pad":
				_p_rocket = StoryData.cell_to_world(m["cell"], _fy(m))
			"plant_car":
				_p_car = StoryData.cell_to_world(m["cell"], _fy(m))
	for r: Dictionary in ld.get("rooms", []):
		match str(r.get("id", "")):
			"lobby":
				_lobby = StoryData.rect_xz(r["rect"])
			"giftshop":
				_giftshop = StoryData.rect_xz(r["rect"])
	_level_json = ld


func _fy(entry: Dictionary) -> float:
	return float(_floors.get(str(entry.get("floor", "ground")), 0.0))


# --- props: plaques, the sign, the Mime ---------------------------------------------------

func _build_props() -> void:
	var props: Node3D = Node3D.new()
	props.name = "StoryProps"
	add_child(props)
	for p: Dictionary in data.get("plaques", []):
		var pos: Variant = _anchor_pos(str(p.get("anchor", "")))
		if pos == null:
			continue
		var pl: StoryPlaque = StoryPlaque.new()
		pl.name = "Plaque_%s" % str(p["id"])
		pl.plaque_id = str(p["id"])
		pl.text = str(p["text"])
		pl.position = pos
		pl.read.connect(_on_plaque_read)
		props.add_child(pl)
	var sign: StoryPlaque = StoryPlaque.new()
	sign.name = "Sign_no_launching"
	sign.plaque_id = "no_launching_sign"
	sign.text = str(data.get("sign_no_launching", "NO LAUNCHING PEOPLE."))
	sign.is_sign = true
	sign.position = Vector3(_statue_center().x, 1.8, _statue_south() + 1.4)
	sign.read.connect(func(_id: String, t: String) -> void: captions.say("sign", t.replace("\n", " "), 0))
	props.add_child(sign)
	var md: Dictionary = data.get("mime", {})
	if md.has("cell"):
		mime = StoryMime.new()
		mime.name = "Mime"
		mime.prompt = str(md.get("prompt", "Tip the busker"))
		mime.position = StoryData.cell_to_world(md["cell"], _fy(md))
		props.add_child(mime)
		mime.tip_requested.connect(_on_mime_tip_requested)
		mime.noticed.connect(func() -> void: captions.say_lines(md.get("look", []), 0))


func _statue_rect() -> Array:
	for m: Dictionary in _level_json.get("markers", []):
		if str(m.get("id", "")) == "statue":
			return m["rect"]
	return [18, 10, 21, 13]


func _statue_center() -> Vector3:
	return StoryData.rect_center(_statue_rect())


func _statue_south() -> float:
	return (float(_statue_rect()[3]) + 1.0) * 2.0


## World position for a plaque anchor: "canister:<power>", "statue", "prize". Plates sit on the south side, 0.9 m up.
func _anchor_pos(anchor: String) -> Variant:
	if anchor.begins_with("canister:"):
		var power: String = anchor.substr(9)
		if power == "swap": # the crown is 10.5 m up: the plaque goes on the plinth, left of the statue's own
			var c: Vector3 = _statue_center()
			return Vector3(c.x - 1.4, 1.0, _statue_south() + 0.05)
		for c: Dictionary in _level_json.get("canisters", []):
			if str(c.get("power", "")) == power:
				return StoryData.cell_to_world(c["cell"], _fy(c)) + Vector3(0.0, 0.9, 1.2)
		return null
	if anchor == "statue":
		var s: Vector3 = _statue_center()
		return Vector3(s.x + 1.4, 1.0, _statue_south() + 0.05)
	if anchor == "prize":
		var pr: Dictionary = _level_json.get("prize", {})
		if pr.has("cell"):
			return StoryData.cell_to_world(pr["cell"], _fy(pr)) + Vector3(0.0, 0.9, 1.6)
	return null


func _on_plaque_read(plaque_id: String, text: String) -> void:
	captions.say("plaque", text, 0)
	_plaques_seen += 1
	Log.event("story_plaque", {"id": plaque_id})
	if _plaques_seen == 2: # beat 2: by the second plaque the pattern is the joke
		captions.say_lines(data.get("beats", {}).get("plaques", {}).get("lines", []), 0)
		Log.event("story_beat", {"id": "plaques", "variant": "local"})


# --- guards: barks to subtitles, catches to the Monologue, Mo's donut ----------------------

func _wire_guards() -> void:
	var mgr: GuardManager = level.get_node_or_null("GuardAI") as GuardManager
	if mgr == null:
		return
	mgr.bark.connect(func(guard_id: StringName, bark_id: StringName, line: String) -> void:
		var sp: String = GUARD_SPEAKERS.get(String(guard_id), "guard")
		captions.bark(StoryData.speaker_name(data, sp), line)
		if _is_host() and String(guard_id) == "g6" and String(bark_id) == "lure_snack":
			get_tree().create_timer(DONUT_DELAY).timeout.connect(func() -> void: trigger("mo_donut")))
	if _is_host():
		mgr.player_caught.connect(func(_g: StringName, _peer: int) -> void: _on_caught())


func _on_caught() -> void:
	_catches += 1
	facts["caught"] = true
	if _clock < _mono_ready_at:
		return
	_mono_ready_at = _clock + MONOLOGUE_COOLDOWN
	var col: Dictionary = data.get("collector", {})
	var openers: int = (col.get("caught", []) as Array).size()
	var lines: int = (col.get("monologue", []) as Array).size()
	if lines == 0:
		return
	_rpc_monologue.rpc((_catches - 1) % maxi(openers, 1), _mono_index % lines, _catches == 1)
	_mono_index += 1


@rpc("authority", "call_local", "reliable")
func _rpc_monologue(opener: int, line: int, first: bool) -> void:
	var col: Dictionary = data.get("collector", {})
	_chime()
	var op: Array = col.get("caught", [])
	if not op.is_empty():
		captions.say("collector", str(op[opener % op.size()]), 3)
	var mono: Array = col.get("monologue", [])
	captions.say("collector", str(mono[line % mono.size()]), 3)
	if first:
		captions.say_lines(data.get("intercom", {}).get("caught_hint", []), 1)
	Log.event("story_monologue", {"opener": opener, "line": line})


# --- phases and the intercom ---------------------------------------------------------------

func _start_briefing() -> void:
	briefing = StoryBriefing.new()
	briefing.name = "Briefing"
	briefing.data = data
	add_child(briefing)
	briefing.skipped.connect(func() -> void:
		captions.clear()
		Log.event("story_briefing", {"skipped": true}))
	captions.say_lines(data.get("briefing", []), 1)
	var tip: Dictionary = data.get("informant_tip", {})
	if not tip.is_empty():
		captions.say(str(tip.get("speaker", "benchley")), str(tip.get("text", "")), 1)
	Log.event("story_briefing", {"lines": (data.get("briefing", []) as Array).size()})


func _on_phase(p: Game.Phase) -> void:
	if p != Game.Phase.RIDE_IN and briefing != null and is_instance_valid(briefing):
		briefing.hide_panel()
		briefing = null
	if not _is_host():
		return
	match p:
		Game.Phase.CAPER:
			_caper_t = 0.0
			_intercom("lair_entered")
		Game.Phase.GETAWAY:
			_getaway_t = 0.0
			var col: Node = level.get("collapse") as Node if level != null else null
			if col != null and col.get("total") != null:
				_collapse_total = float(col.get("total"))
			_intercom("prize_grabbed")
		Game.Phase.WON, Game.Phase.LOST:
			_send_debrief(p == Game.Phase.WON)


func _on_alarm(lvl: int) -> void:
	_max_alarm = maxi(_max_alarm, lvl)
	if lvl >= 2:
		_intercom("alarm_2")
	elif lvl == 1:
		_intercom("alarm_1")


## Host: plays an intercom set once per run.
func _intercom(key: String) -> void:
	if not _is_host() or _intercom_done.has(key) or not data.get("intercom", {}).has(key):
		return
	_intercom_done[key] = true
	_rpc_intercom.rpc(key)


@rpc("authority", "call_local", "reliable")
func _rpc_intercom(key: String) -> void:
	_intercom_done[key] = true
	var lines: Array = data.get("intercom", {}).get(key, [])
	if lines.any(func(l: Dictionary) -> bool: return str(l.get("speaker", "")) == "collector"):
		_chime()
	captions.say_lines(lines, 2)
	Log.event("story_intercom", {"key": key})


@rpc("authority", "call_local", "reliable")
func _rpc_tv(index: int) -> void:
	var tv: Array = data.get("collector", {}).get("tv_gala", [])
	if tv.is_empty():
		return
	captions.say("collector", "[On every TV, live from the gala] " + str(tv[index % tv.size()]), 1)
	Log.event("story_tv", {"index": index})


func _chime() -> void:
	StoryAudio.play(self, StoryAudio.CHIME, -4.0)


# --- comedy beats --------------------------------------------------------------------------

## Host: fires a comedy beat on every peer, once per run. `variant` names the line list in the beat ("lines",
## "carrying_lines", "elsewhere_lines"). Returns false if it already fired or is unknown. Other systems may call
## this too (e.g. a doodled-donut gadget: `level.get_node("Story").trigger("mo_donut")`).
func trigger(beat_id: String, variant: String = "lines") -> bool:
	if not _is_host() or _fired.has(beat_id) or not data.get("beats", {}).has(beat_id):
		return false
	if not (data["beats"][beat_id] as Dictionary).has(variant):
		variant = "lines"
	_fired[beat_id] = variant
	if variant == "lines":
		facts[beat_id] = true
	_rpc_beat.rpc(beat_id, variant)
	return true


func has_fired(beat_id: String) -> bool:
	return _fired.has(beat_id)


@rpc("authority", "call_local", "reliable")
func _rpc_beat(beat_id: String, variant: String) -> void:
	_fired[beat_id] = variant
	var beat: Dictionary = data.get("beats", {}).get(beat_id, {})
	var lines: Array = beat.get(variant, beat.get("lines", []))
	if lines.any(func(l: Dictionary) -> bool: return str(l.get("speaker", "")) == "collector"):
		_chime()
	captions.say_lines(lines, 2)
	_beat_effect(beat_id)
	Log.event("story_beat", {"id": beat_id, "variant": variant})
	beat_played.emit(beat_id, variant)


## Local, every peer: sounds and props that go with a beat.
func _beat_effect(beat_id: String) -> void:
	match beat_id:
		"truck_jingle":
			StoryAudio.play_at(self, StoryAudio.JINGLE, _p_car + Vector3(0.0, 1.5, 0.0), 2.0)
		"plush_wave":
			var wave: StoryPlushWave = StoryPlushWave.new()
			wave.name = "PlushWave"
			add_child(wave)
			wave.spawn(_giftshop.grow(-0.6), float(_floors.get("ground", 0.0)), Vector3(0.0, 0.0, 1.0))
			for i: int in 4:
				StoryAudio.play_at(self, StoryAudio.SQUEAK, Vector3(_giftshop.get_center().x, 1.0, _giftshop.get_center().y),
					-2.0, 0.85 + 0.15 * float(i))


# --- the Mime --------------------------------------------------------------------------------

func _on_mime_tip_requested(peer_id: int) -> void:
	if _clock < _tip_ready_at:
		return
	_tip_ready_at = _clock + TIP_COOLDOWN
	var first: bool = not bool(facts.get("mime_tipped", false))
	facts["mime_tipped"] = true
	_rpc_mime_tip.rpc(peer_id, first)


@rpc("authority", "call_local", "reliable")
func _rpc_mime_tip(peer_id: int, first: bool) -> void:
	if mime != null:
		mime.play_tip(first)
	var md: Dictionary = data.get("mime", {})
	captions.say_lines(md.get("tip" if first else "tip_again", []), 1)
	if first:
		StoryMime.save_tipped("level_01")
		CampaignState.set_mime_tipped(Meta.profile(), 1)
		Meta.save_profile()
	Log.event("story_mime", {"by": peer_id, "first": first})


# --- debrief (beat 11, the newspaper) -----------------------------------------------------------

func _send_debrief(won: bool) -> void:
	if _fired.has("headlines"):
		return
	facts["won"] = won
	facts["lost"] = not won
	facts["ghost"] = _max_alarm == 0
	facts["loud"] = _max_alarm >= 2
	facts["truck"] = Game.planted_escape == "car"
	if _catches > 0:
		facts["caught"] = true
	var heads: Array[String] = StoryData.pick_headlines(data, facts, int(Time.get_ticks_usec() % 100000))
	var escape_names: Dictionary = {"car": "Ice-cream truck", "zipline": "Zipline", "": "The long way"}
	var alarm_names: Array[String] = ["calm", "suspicious", "lockdown", "lockdown+"]
	var stats: Array = [
		["Escape plan", escape_names.get(Game.planted_escape, Game.planted_escape)],
		["Highest alarm", alarm_names[clampi(_max_alarm, 0, 3)]],
		["Heroes caught", str(_catches)],
		["Things that will be in the paper", "%d of 11" % _count_beats()],
		["Busker tipped", "yes" if facts.get("mime_tipped", false) else "no"],
	]
	_fired["headlines"] = "lines"
	_rpc_debrief.rpc(won, heads, stats)


func _count_beats() -> int:
	var n: int = 1 # the front page itself
	for id: String in StoryData.BEAT_IDS:
		if id != "headlines" and _fired.has(id):
			n += 1
	if _plaques_seen >= 2 and not _fired.has("plaques"):
		n += 1
	return n


@rpc("authority", "call_local", "reliable")
func _rpc_debrief(won: bool, heads: Array, stats: Array) -> void:
	captions.clear()
	var d: StoryDebrief = StoryDebrief.new()
	d.name = "Debrief"
	d.data = data
	d.won = won
	d.headlines = heads
	d.stats = stats
	add_child(d)
	get_tree().create_timer(1.5).timeout.connect(func() -> void:
		captions.say_lines(data.get("debrief_win" if won else "debrief_fail", []), 2))
	Log.event("story_debrief", {"won": won, "headline": heads[0] if heads.size() > 0 else ""})


# --- late joiners ------------------------------------------------------------------------------

func _on_joined(peer_id: int, _info: Dictionary) -> void:
	if not Net.is_host() or peer_id == 1:
		return
	_rpc_sync.rpc_id(peer_id, _fired.keys(), _intercom_done.keys(), bool(facts.get("mime_tipped", false)))


@rpc("authority", "call_remote", "reliable")
func _rpc_sync(fired: Array, intercoms: Array, mime_tipped: bool) -> void:
	for id: Variant in fired:
		_fired[str(id)] = "lines"
	for k: Variant in intercoms:
		_intercom_done[str(k)] = true
	if mime_tipped and mime != null:
		mime.tipped = true


# --- host watchers -------------------------------------------------------------------------------

func _process(delta: float) -> void:
	_clock += delta
	if not _is_host():
		return
	if _caper_t >= 0.0 and Game.phase == Game.Phase.CAPER:
		_caper_t += delta
		if _caper_t >= _tv_next and _tv_index < (data.get("collector", {}).get("tv_gala", []) as Array).size():
			_rpc_tv.rpc(_tv_index)
			_tv_index += 1
			_tv_next += TV_INTERVAL
	if _getaway_t >= 0.0 and Game.phase == Game.Phase.GETAWAY:
		_getaway_t += delta
		if _getaway_t >= _collapse_total * STATUE_AT:
			if trigger("statue_ramp"):
				facts["statue_fell"] = true
		if _getaway_t >= _collapse_total * PLUSH_AT:
			if trigger("plush_wave"):
				facts["plush"] = true
	_accum += delta
	if _accum >= TICK:
		_watch(_accum)
		_accum = 0.0


func _watch(dt: float) -> void:
	_watch_gates()
	_watch_turnstile()
	_watch_prize()
	for n: Node in get_tree().get_nodes_in_group(&"players"):
		var p: Player = n as Player
		if p == null:
			continue
		var pos: Vector3 = p.global_position
		var prev: Vector3 = _prev_pos.get(p.peer_id, pos)
		var v: Vector3 = (pos - prev) / maxf(dt, 0.001)
		var hspeed: float = Vector2(v.x, v.z).length()
		var prev_speed: float = float(_prev_speed.get(p.peer_id, 0.0))
		_prev_pos[p.peer_id] = pos
		_prev_speed[p.peer_id] = hspeed
		# Beat 4: somebody shot upward right in front of the "no launching" sign.
		if v.y > ROCKET_RISE and v.y < ROCKET_MAX and Vector2(pos.x - _p_rocket.x, pos.z - _p_rocket.z).length() < ROCKET_RADIUS and pos.y < 12.0:
			trigger("no_launching")
		var door_d: float = pos.distance_to(_p_vault_door + Vector3(0.0, 1.0, 0.0))
		var door_shut: bool = not _gate_open("vault_door")
		# Beat 6: arrived very fast (a Swap teleport) or sprinting, and stopped dead against the closed vault door.
		if door_shut and hspeed < BONK_STOP and ((prev_speed > BONK_TELEPORT and door_d < BONK_TELEPORT_RADIUS)
				or (prev_speed > BONK_FAST and door_d < BONK_SPRINT_RADIUS)):
			trigger("swap_bonk")
		# Beat 7: Grown in the vault doorway (it is a normal-size door).
		var door_h: float = Vector2(pos.x - _p_vault_door.x, pos.z - _p_vault_door.z).length()
		if door_h < GROWN_RADIUS and absf(pos.y - _p_vault_door.y) < 2.0 and p.body_scale >= GROWN_SCALE:
			trigger("grown_stuck", "carrying_lines" if p.carried_id == VaultPrize.CARRY_ID else "lines")
			facts["grown_stuck"] = true


func _gate_open(id: String) -> bool:
	return level != null and level.has_method("is_gate_open") and bool(level.call("is_gate_open", id))


func _watch_gates() -> void:
	if _gate_open("gallery_cases"):
		_intercom("cases_open")
	if _gate_open("vault_door"):
		_intercom("vault_open")


## Beat 3: the Big Guy (group big_guy) walks into the closed turnstile twice. Each entry into the radius is one bump.
func _watch_turnstile() -> void:
	if _gate_open("turnstile") or _fired.has("turnstile_bump"):
		return
	var inside: bool = false
	for n: Node in get_tree().get_nodes_in_group(&"big_guy"):
		var b: Node3D = n as Node3D
		if b != null and Vector2(b.global_position.x - _p_turnstile.x, b.global_position.z - _p_turnstile.z).length() < TURNSTILE_RADIUS:
			inside = true
	if inside and not _turnstile_inside:
		_turnstile_bumps += 1
		if _turnstile_bumps >= 2:
			trigger("turnstile_bump")
	_turnstile_inside = inside


## Beat 8: the carrier phased and lost the Centerpiece. On Desk Darlene's side of the floor (the lobby) she signs for it.
func _watch_prize() -> void:
	var prize: VaultPrize = level.get("prize") as VaultPrize if level != null else null
	if prize == null:
		return
	if prize.carrier == 0 and _prize_carrier != 0:
		# Phase clears carried_id before the holder's `phasing` flag replicates, so look again a moment later.
		var who: int = _prize_carrier
		get_tree().create_timer(PHASE_CHECK_DELAY).timeout.connect(_check_phase_drop.bind(who))
	_prize_carrier = prize.carrier


func _check_phase_drop(peer_id: int) -> void:
	var prize: VaultPrize = level.get("prize") as VaultPrize if level != null else null
	if prize == null or _fired.has("phase_drop"):
		return
	for n: Node in get_tree().get_nodes_in_group(&"players"):
		var p: Player = n as Player
		if p != null and p.peer_id == peer_id and p.phasing:
			var in_lobby: bool = _lobby.has_point(Vector2(prize.global_position.x, prize.global_position.z))
			trigger("phase_drop", "lines" if in_lobby else "elsewhere_lines")
			if in_lobby:
				facts["phase_drop"] = true

