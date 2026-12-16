class_name FusionSystem
extends Node
## Host-side high-five handling. Two players within RANGE who both press `high_five` within WINDOW seconds:
## if some power of A and some power of B match a recipe (order-free) both get the fusion; otherwise both fall over.
## Created lazily on the host by FusionSystem.of(node).

const WINDOW: float = 0.6 ## a little wider so the "wants to high-five" cue is catchable
const RANGE: float = 2.0
const RANGE_SLACK: float = 0.3 ## owner-authoritative positions lag a little on the host
const FAIL_KO: float = 1.0
const RETRY_COOLDOWN: float = 1.5

static var _defs: Array[FusionDef] = []
static var _loaded: bool = false

var _last_press: Dictionary = {} ## peer id -> msec
var _blocked_until: Dictionary = {} ## peer id -> msec


static func of(from: Node) -> FusionSystem:
	var root: Node = from.get_tree().root
	var fs: FusionSystem = root.get_node_or_null("FusionSystem") as FusionSystem
	if fs == null:
		fs = FusionSystem.new()
		fs.name = "FusionSystem"
		root.add_child(fs)
	return fs


static func defs() -> Array[FusionDef]:
	if not _loaded:
		_loaded = true
		for f: String in ResourceLoader.list_directory("res://fusions/defs/"):
			if f.ends_with(".tres"):
				var d: FusionDef = load("res://fusions/defs/" + f) as FusionDef
				if d != null:
					_defs.append(d)
	return _defs


static func get_def(id: StringName) -> FusionDef:
	for d: FusionDef in defs():
		if d.id == id:
			return d
	return null


## Pure recipe matching. Returns {"def": FusionDef, "role_a": StringName, "role_b": StringName} or {} for no match.
## `slots_a` / `slots_b` are the two players' power slot arrays ("" = empty). Order-free: (A has power_a, B has power_b)
## or (A has power_b, B has power_a). The first recipe in `recipes` that fits wins.
static func match_recipe(slots_a: Array, slots_b: Array, recipes: Array) -> Dictionary:
	for r: Variant in recipes:
		var d: FusionDef = r as FusionDef
		if d == null:
			continue
		if _has(slots_a, d.power_a) and _has(slots_b, d.power_b):
			return {"def": d, "role_a": d.power_a, "role_b": d.power_b}
		if _has(slots_a, d.power_b) and _has(slots_b, d.power_a):
			return {"def": d, "role_a": d.power_b, "role_b": d.power_a}
	return {}


static func find_recipe(slots_a: Array, slots_b: Array, recipes: Array) -> FusionDef:
	var m: Dictionary = match_recipe(slots_a, slots_b, recipes)
	return null if m.is_empty() else m["def"] as FusionDef


static func _has(slots: Array, id: StringName) -> bool:
	return id != &"" and slots.has(id)


## Host: `p` pressed high_five.
func high_five(p: Player) -> void:
	if not multiplayer.is_server() or p.knocked_out or p.powers.fusion_def != null:
		return
	var now: int = Time.get_ticks_msec()
	if now < int(_blocked_until.get(p.peer_id, 0)):
		return
	_last_press[p.peer_id] = now
	Log.event("high_five", {"id": p.peer_id})
	p.play_high_five_anim.rpc()
	for n: Node in get_tree().get_nodes_in_group(&"players"):
		var q: Player = n as Player
		if q == null or q == p or q.knocked_out or q.powers.fusion_def != null:
			continue
		if now - int(_last_press.get(q.peer_id, -100000)) > int(WINDOW * 1000.0):
			continue
		if now < int(_blocked_until.get(q.peer_id, 0)):
			continue
		if q.global_position.distance_to(p.global_position) > RANGE * maxf(p.body_scale, q.body_scale) + RANGE_SLACK:
			continue
		_resolve(p, q)
		return
	# Nobody pressed yet: cue nearby teammates so they can answer inside the window.
	for n: Node in get_tree().get_nodes_in_group(&"players"):
		var q: Player = n as Player
		if q == null or q == p or q.knocked_out or q.powers.fusion_def != null:
			continue
		if q.global_position.distance_to(p.global_position) <= RANGE * 2.0 * maxf(p.body_scale, q.body_scale):
			q.powers.rpc_toast.rpc_id(q.peer_id, "%s wants to high-five (press %s)" % [Net.get_player_name(p.peer_id), Bindings.glyph(&"high_five")])


func _resolve(a: Player, b: Player) -> void:
	_last_press.erase(a.peer_id)
	_last_press.erase(b.peer_id)
	var m: Dictionary = match_recipe(a.power_slots, b.power_slots, defs())
	if m.is_empty():
		var now_ms: int = Time.get_ticks_msec()
		var ma: float = BoothLoadout.fusion_fail_mult(get_tree(), a.peer_id) # fusion_flair (Phone Booth): shorter recovery
		var mb: float = BoothLoadout.fusion_fail_mult(get_tree(), b.peer_id)
		_blocked_until[a.peer_id] = now_ms + int(RETRY_COOLDOWN * ma * 1000.0)
		_blocked_until[b.peer_id] = now_ms + int(RETRY_COOLDOWN * mb * 1000.0)
		a.knock_out(FAIL_KO * ma)
		b.knock_out(FAIL_KO * mb)
		var fail_stats: RunStats = RunStats.of(get_tree())
		if fail_stats != null:
			fail_stats.add(a.peer_id, &"fusions_failed")
			fail_stats.add(b.peer_id, &"fusions_failed")
		a.powers.rpc_fx.rpc(&"fusion_fail_vfx", (a.global_position + b.global_position) * 0.5 + Vector3.UP, Vector3.ZERO)
		Log.event("fusion_failed", {"a": a.peer_id, "b": b.peer_id, "powers_a": a.power_slots.map(func(x: StringName) -> String: return String(x)), "powers_b": b.power_slots.map(func(x: StringName) -> String: return String(x))})
		return
	var d: FusionDef = m["def"] as FusionDef
	Log.event("fusion", {"fusion": String(d.id), "a": a.peer_id, "b": b.peer_id})
	Game.stat_add("fusions")
	var ok_stats: RunStats = RunStats.of(get_tree())
	if ok_stats != null:
		ok_stats.add(a.peer_id, &"fusions_ok")
		ok_stats.add(b.peer_id, &"fusions_ok")
	a.powers.rpc_fx.rpc(&"fusion_vfx", (a.global_position + b.global_position) * 0.5 + Vector3.UP, Vector3(a.color_index, b.color_index, 0))
	a.powers.fusion_begin.rpc(d.id, m["role_a"], b.peer_id, d.duration)
	b.powers.fusion_begin.rpc(d.id, m["role_b"], a.peer_id, d.duration)
	if d.rider_radius > 0.0:
		for n: Node in get_tree().get_nodes_in_group(&"players"):
			var r: Player = n as Player
			if r == null or r == a or r == b or r.knocked_out or r.powers.fusion_def != null:
				continue
			if r.global_position.distance_to(a.global_position) <= d.rider_radius or r.global_position.distance_to(b.global_position) <= d.rider_radius:
				r.powers.fusion_begin.rpc(d.id, &"rider", a.peer_id, d.duration)
