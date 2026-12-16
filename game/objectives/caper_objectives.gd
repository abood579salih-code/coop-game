class_name CaperObjectives
extends Node
## Drives an Objectives node for a heist level (level 01 and, as a default, any level with the level_01 marker groups:
## escape_plant, connection, canister, keypad, code_display, prize, exit_zone, holding_cell, room_zone).
## Every peer runs this locally and derives the same lines from replicated state: Game.phase, Game.planted_escape,
## gate state (level.is_gate_open), the local hero's power slots, VaultPrize.carrier and the players' knocked_out/caged.
## Table: docs/UX_DIRECTION.md section 4 "Level 01 objectives". Also owns the first-use hint chips (B6): one chip at a
## time, shown once per topic, ticks green when the player does the action.

const THINK_EVERY: float = 0.25
const DONE_LINGER: float = 2.0
const HINT_TIME: float = 7.0
const HINT_DONE_TIME: float = 1.0
const SPRINT_HINT_AFTER: float = 14.0
const LEVER_HINT_RANGE: float = 4.0
const ESCAPE_KIND: Dictionary = {"getaway_car": "car", "zipline": "zipline"}
const POWER_HINTS: Dictionary = {
	&"shrink": "SHRINK: SQUEEZE INTO VENTS", &"stretch": "STRETCH: HOLD, AIM, LET GO",
	&"doodle": "DOODLE: HOLD AND DRAW", &"swap": "SWAP: AIM AT A MATE", &"grow": "GROW: LIFT HEAVY THINGS",
	&"phase": "PHASE: WALK THROUGH WALLS",
}
const POWER_COUNT: int = 6
const VERTICAL_M: float = 3.0 ## target this far above or below the hero: route to a stair instead

var level: Node
var objectives: Objectives

var _accum: float = 0.0
var _clock: float = 0.0
var _powers_seen: Dictionary = {}
var _done_at: Dictionary = {} ## optional id -> clock when it was completed
var _hinted: Dictionary = {} ## topic -> true (never twice)
var _hint_until: float = 0.0
var _hint_topic: String = ""
var _ride_start: float = -1.0
var _sprinted: bool = false
var _fusion_seen: bool = false


## Adds an Objectives node and a CaperObjectives driver under `p_level` (every peer, call at the end of _build).
static func attach(p_level: Node) -> CaperObjectives:
	var existing: Objectives = Objectives.of(p_level.get_tree()) if p_level.is_inside_tree() else null
	var o: Objectives = existing if existing != null else Objectives.new()
	if existing == null:
		o.name = "Objectives"
		p_level.add_child(o)
	var d: CaperObjectives = CaperObjectives.new()
	d.name = "CaperObjectives"
	d.level = p_level
	d.objectives = o
	p_level.add_child(d)
	return d


## Default for any other heist level (slice, 02, 03): the same table if the level has a prize or plant spots and no
## Objectives of its own yet. One call from main.gd after the level is added (hubs and labs are left alone).
static func attach_default(p_level: Node) -> void:
	var tree: SceneTree = p_level.get_tree()
	if tree == null or Objectives.of(tree) != null:
		return
	if tree.get_first_node_in_group(VaultPrize.PRIZE_GROUP) == null and tree.get_first_node_in_group(&"escape_plant") == null:
		return
	attach(p_level)


func _ready() -> void:
	if objectives == null:
		objectives = Objectives.of(get_tree())
	if level == null:
		level = get_parent()
	Game.phase_changed.connect(func(_p: Game.Phase) -> void: _think())
	Game.planted_escape_changed.connect(func(_id: String) -> void: _think())
	_think.call_deferred()


func _process(delta: float) -> void:
	_clock += delta
	_accum += delta
	_hint_input()
	if _accum >= THINK_EVERY:
		_accum = 0.0
		_think()


# --- the table --------------------------------------------------------------------------

func _think() -> void:
	if objectives == null or not is_inside_tree():
		return
	var me: Player = local_player()
	_track(me)
	var down: Player = _downed_mate(me)
	match Game.phase:
		Game.Phase.RIDE_IN:
			objectives.clear_optionals()
			if _ride_start < 0.0:
				_ride_start = _clock
			if Game.planted_escape == "":
				_prim("Plant your getaway", _nearest(&"escape_plant", me))
			else:
				_ride_in_entry(me)
		Game.Phase.CAPER:
			_caper(me, down)
		Game.Phase.GETAWAY:
			objectives.clear_optionals()
			if down != null:
				_prim("Revive %s" % down.display_name, down)
			else:
				_getaway(me)
		Game.Phase.WON:
			objectives.clear_optionals()
			_prim("Caper complete!", null)
		Game.Phase.LOST:
			objectives.clear_optionals()
			_prim("Busted! Regroup", null)
	_hint_think(me)


## Level 01's first walk: with a Big Guy suit in the level and nobody inside it yet, point at the suit ("Find a disguise") and
## not at the doorman's door; once someone has boarded, the door. Another way in already open drops the line.
func _ride_in_entry(me: Player) -> void:
	var suit_spot: Node3D = _nearest(&"big_guy_suit", me)
	var suits: Array[Node] = get_tree().get_nodes_in_group(&"big_guy")
	if suit_spot == null or suits.is_empty() or _gate_open("front_door"):
		_prim("Find a way inside", _connection("front_door", me))
		return
	var boarded: bool = false
	for b: Node in suits:
		if "occupants" in b and not (b.get("occupants") as Array).is_empty():
			boarded = true
	if boarded:
		_prim("Walk in like you own the place", _connection("front_door", me))
	else:
		var suit_node: Node3D = _nearest(&"big_guy", me)
		_prim("Find a disguise", suit_node if suit_node != null else suit_spot)
		_show_once("suit", &"interact", "CLIMB IN: FOUR HEROES, ONE COAT")


func _caper(me: Player, down: Player) -> void:
	var holding: bool = me != null and _holds_any(me)
	var vault_open: bool = _gate_open("vault_door")
	var prize: VaultPrize = _prize()
	if down != null:
		_prim("Revive %s" % down.display_name, down)
	elif prize != null and prize.carrier != 0 and vault_open:
		_prim("Get the prize to the exit", prize)
	elif vault_open:
		_prim("Steal the Centerpiece", prize)
	elif not holding and _powers_seen.is_empty():
		_prim("Take back a power", _free_canister(me))
	else:
		var pad: Node3D = _target_switch(&"keypad", "vault_door", me)
		var near_pad: bool = pad != null and me != null and pad.global_position.distance_to(me.global_position) < 7.0
		if CodeMonitor.known_code("vault") == "" and not near_pad:
			_prim("Find the vault code", _nearest(&"code_display", me))
		else:
			_prim("Open the vault", pad)
	_caper_optionals(me)


func _caper_optionals(me: Player) -> void:
	var caged: Player = null
	for p: Node in get_tree().get_nodes_in_group(&"players"):
		if p is Player and (p as Player).caged and p != me:
			caged = p as Player
	var lines: Array[Array] = [] # [id, text, done]
	if caged != null:
		lines.append(["crew", "Free %s from the cell" % caged.display_name, false])
	lines.append(["powers", "Take back all six (%d/%d)" % [_powers_seen.size(), POWER_COUNT], _powers_seen.size() >= POWER_COUNT])
	if not _gate_known("gallery_cases") or not _gate_open("gallery_cases"):
		lines.append(["cases", "Open the display cases", false])
	elif _gate_known("gallery_cases"):
		lines.append(["cases", "Open the display cases", true])
	lines.append(["fusion", "Discover a fusion", _fusion_seen])
	var shown: int = 0
	var keep: Dictionary = {}
	for ln: Array in lines:
		var id: String = ln[0]
		var done: bool = ln[2]
		if done and not _done_at.has(id):
			_done_at[id] = _clock
		if done and _clock - float(_done_at[id]) > DONE_LINGER:
			continue
		if not done and shown >= 2:
			continue
		if not done:
			shown += 1
		keep[id] = true
		objectives.set_optional(id, ln[1], done)
	for id: String in objectives.optional.keys():
		if not keep.has(id):
			objectives.remove_optional(id)


func _getaway(me: Player) -> void:
	var prize: VaultPrize = _prize()
	if prize != null and prize.carrier != 0 and (me == null or prize.carrier != me.peer_id):
		var carrier: Player = _player_by_peer(prize.carrier)
		_prim("Get out before the lair comes down", carrier if carrier != null else prize)
	elif prize != null and prize.carrier == 0:
		_prim("Grab the prize and run", prize)
	else:
		_prim("Get out before the lair comes down", _exit_zone(me))


# --- target lookup (all from replicated nodes / groups) -----------------------------------

func local_player() -> Player:
	var me: int = multiplayer.get_unique_id() if multiplayer.has_multiplayer_peer() else 1
	return _player_by_peer(me)


func _player_by_peer(peer: int) -> Player:
	for n: Node in get_tree().get_nodes_in_group(&"players"):
		if n is Player and (n as Player).peer_id == peer:
			return n as Player
	return null


func _downed_mate(me: Player) -> Player:
	var best: Player = null
	var best_d: float = INF
	for n: Node in get_tree().get_nodes_in_group(&"players"):
		var p: Player = n as Player
		if p == null or p == me or not p.knocked_out or p.caged:
			continue
		var d: float = p.global_position.distance_squared_to(me.global_position) if me != null else 0.0
		if d < best_d:
			best_d = d
			best = p
	return best


func _holds_any(p: Player) -> bool:
	for s: StringName in p.power_slots:
		if s != &"":
			return true
	return false


func _track(me: Player) -> void:
	if me == null:
		return
	for s: StringName in me.power_slots:
		if s != &"":
			_powers_seen[s] = true
	if me.powers != null and me.powers.fusion_def != null:
		_fusion_seen = true
	if Input.is_action_pressed(&"sprint"):
		_sprinted = true


func _in_level(n: Node) -> bool:
	return level != null and level.is_ancestor_of(n)


func _nodes(group: StringName) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for n: Node in get_tree().get_nodes_in_group(group):
		if n is Node3D and _in_level(n):
			out.append(n as Node3D)
	return out


func _nearest(group: StringName, me: Player, filter: Callable = Callable()) -> Node3D:
	var best: Node3D = null
	var best_d: float = INF
	for n: Node3D in _nodes(group):
		if filter.is_valid() and not bool(filter.call(n)):
			continue
		var d: float = n.global_position.distance_squared_to(me.global_position) if me != null else 0.0
		if d < best_d:
			best_d = d
			best = n
	return best


func _connection(id: String, me: Player) -> Node3D:
	return _nearest(&"connection", me, func(n: Node3D) -> bool: return str(n.get_meta("id", "")) == id)


func _free_canister(me: Player) -> Node3D:
	return _nearest(&"canister", me, func(n: Node3D) -> bool:
		var g: String = str(n.get_meta("gate", ""))
		return str(n.get_meta("power", "")) != "swap" and not g.begins_with("case") and g != "vault")


## The lever/keypad/card reader whose `target` is `gate`, nearest first.
func _target_switch(group: StringName, gate: String, me: Player) -> Node3D:
	return _nearest(group, me, func(n: Node3D) -> bool: return str(n.get_meta("target", "")) == gate)


func _prize() -> VaultPrize:
	var n: Node = get_tree().get_first_node_in_group(VaultPrize.PRIZE_GROUP)
	return n as VaultPrize


func _exit_zone(me: Player) -> Node3D:
	var planted: String = Game.planted_escape
	var planted_zone: Node3D = _nearest(&"exit_zone", me, func(n: Node3D) -> bool:
		return planted != "" and ESCAPE_KIND.get(str(n.get_meta("escape", "")), "") == planted)
	if planted_zone != null:
		return planted_zone
	return _nearest(&"exit_zone", me, func(n: Node3D) -> bool: return not bool(n.get_meta("needs_plant", true)))


func _gate_known(id: String) -> bool:
	for g: Node in get_tree().get_nodes_in_group(&"gate"):
		if _in_level(g) and str(g.get_meta("gate_id", "")) == id:
			return true
	return false


func _gate_open(id: String) -> bool:
	return level != null and level.has_method("is_gate_open") and bool(level.call("is_gate_open", id))


# --- first-use hint chips (B6) ---------------------------------------------------------

func _hint_think(me: Player) -> void:
	if me == null:
		return
	if _hint_topic != "" and _clock >= _hint_until:
		_end_hint()
	if _hint_topic != "":
		return
	if Game.phase == Game.Phase.RIDE_IN and not _sprinted and _ride_start >= 0.0 and _clock - _ride_start > SPRINT_HINT_AFTER:
		_show_hint("sprint", &"sprint", "HOLD TO SPRINT")
		return
	if Game.phase == Game.Phase.CAPER and not _hinted.has("ping"):
		_show_hint("ping", &"ping", "PING WHAT YOU SEE")
		return
	for i: int in me.power_slots.size():
		var s: StringName = me.power_slots[i]
		if s != &"" and POWER_HINTS.has(s) and not _hinted.has("power_%s" % s):
			_show_hint("power_%s" % s, &"power_1" if i == 0 else &"power_2", String(POWER_HINTS[s]))
			return
	if Game.phase != Game.Phase.WON and Game.alarm_level > 0 and not _hinted.has("chat"):
		_show_hint("chat", &"quick_chat", "SHOUT TO YOUR CREW")
		return
	for m: Node3D in _nodes(&"lever") + _nodes(&"keypad"):
		if not _hinted.has("lever") and m.global_position.distance_to(me.global_position) < LEVER_HINT_RANGE:
			_show_hint("lever", &"interact", "USE THE SWITCH")
			return


## One-line chip shown once per topic (a no-op while another chip is up).
func _show_once(topic: String, action: StringName, words: String) -> void:
	if _hinted.has(topic) or _hint_topic != "":
		return
	_show_hint(topic, action, words)


## Sets the primary line. A target more than VERTICAL_M above or below the local hero is swapped for the nearest stair or
## ladder (the waypoint would point through the ceiling) and the waypoint gets an UPSTAIRS / DOWNSTAIRS note.
func _prim(text: String, target: Node3D) -> void:
	var me: Player = local_player()
	var routed: Node3D = target
	var note: String = ""
	if me != null and target != null and is_instance_valid(target):
		var dy: float = target.global_position.y - me.global_position.y
		if absf(dy) > VERTICAL_M:
			var stair: Node3D = _nearest(&"connection", me, func(n: Node3D) -> bool: return str(n.get_meta("type", "")) in ["stairs", "ladder"])
			if stair != null:
				routed = stair
				note = "UPSTAIRS" if dy > 0.0 else "DOWNSTAIRS"
	objectives.set_primary(text, routed)
	objectives.set_note(note)


func _show_hint(topic: String, action: StringName, words: String) -> void:
	_hinted[topic] = true
	_hint_topic = topic
	_hint_until = _clock + HINT_TIME
	objectives.hint(action, words)


func _hint_input() -> void:
	if _hint_topic == "" or objectives.hint_action == &"" or objectives.hint_is_done:
		return
	if InputMap.has_action(objectives.hint_action) and Input.is_action_just_pressed(objectives.hint_action):
		objectives.finish_hint()
		_hint_until = _clock + HINT_DONE_TIME


func _end_hint() -> void:
	_hint_topic = ""
	objectives.clear_hint()
