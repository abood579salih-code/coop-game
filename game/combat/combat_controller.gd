class_name CombatController
extends Node
## Child of every Player (named "Combat"). Element primary (LMB `fire`), Q (`element_1`) and R (`element_2`).
## Owner: input, instant local tracer, then request_* RPC to the host. Host: validates sender, knocked_out, cooldown,
## re-checks the aim origin (within 2 m of the host's copy of the head), resolves hits against guards, then broadcasts cosmetic RPCs.
## Numbers live in element_defs.gd. Guard hp / statuses live in GuardManager (damage_guard, apply_burn, apply_stagger).

signal hit_confirmed(down: bool) ## owner: the host says a shot hurt a guard
signal fired(element: StringName)

const HOST_SLACK: float = 0.85 ## host accepts a shot after 85% of the rate (network jitter)
const WALL_TICK: float = 0.2

var player: Player
var heat: Dictionary = ElementDefs.new_heat() ## owner prediction
var hud: CombatHud

var _fire_cd: float = 0.0
var _cd: Dictionary = {"q": 0.0, "r": 0.0}       ## owner side
var _cd_max: Dictionary = {"q": 1.0, "r": 1.0}
var _host_heat: Dictionary = ElementDefs.new_heat()
var _host_fire_cd: float = 0.0
var _host_cd: Dictionary = {"q": 0.0, "r": 0.0}
var _walls: Array = []        ## host: {"centre", "right", "left", "peer", "next"}
var _slicks: Array = []       ## host: {"centre", "left", "inside": Dictionary guard id -> true}
var _bulwarks: Array = []     ## every peer: StaticBody3D, oldest first
var _bulwark_seq: int = 0     ## host counter, sent in the spawn RPC so names match everywhere
var _ray: PhysicsRayQueryParameters3D


func _ready() -> void:
	player = get_parent() as Player
	if player == null:
		return
	if player.is_multiplayer_authority():
		hud = CombatHud.new()
		hud.name = "CombatHud"
		add_child(hud)
		if Cli.has("element"):
			var el: StringName = StringName(Cli.get_value("element").to_lower())
			if ElementDefs.ALL.has(el):
				get_tree().create_timer(1.0).timeout.connect(func() -> void: _request_set_element(el))


func element() -> StringName:
	return player.element if player != null else ElementDefs.EMBER


func _unhandled_input(event: InputEvent) -> void:
	if player == null or not player.is_multiplayer_authority():
		return
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).physical_keycode == KEY_F9:
		var i: int = ElementDefs.ALL.find(element())
		_request_set_element(ElementDefs.ALL[(i + 1) % ElementDefs.ALL.size()])


func _physics_process(delta: float) -> void:
	if player == null:
		return
	if multiplayer.is_server():
		_host_tick(delta)
	if not player.is_multiplayer_authority():
		return
	_fire_cd = maxf(_fire_cd - delta, 0.0)
	for k: String in _cd:
		_cd[k] = maxf(float(_cd[k]) - delta, 0.0)
	var p: Dictionary = ElementDefs.primary(element())
	ElementDefs.heat_tick(heat, p, delta)
	if not (player.knocked_out or player.caged or player.sealed):
		if _pressed(&"fire") and _fire_cd <= 0.0 and ElementDefs.heat_can_fire(heat):
			_owner_fire(p)
		if _just(&"element_1"):
			_owner_ability("q")
		if _just(&"element_2"):
			_owner_ability("r")
	if hud != null:
		hud.set_state(float(heat["heat"]), not ElementDefs.heat_can_fire(heat), float(p["heat_per_shot"]) > 0.0,
			float(_cd["q"]) / float(_cd_max["q"]), float(_cd["r"]) / float(_cd_max["r"]))


func _pressed(action: StringName) -> bool:
	return InputMap.has_action(action) and player.input_source != null and player.input_source.is_pressed(action)


func _just(action: StringName) -> bool:
	return InputMap.has_action(action) and player.input_source != null and player.input_source.just_pressed(action)


# --- aim ---------------------------------------------------------------------------------------------------------

func _space() -> PhysicsDirectSpaceState3D:
	var w: World3D = player.get_world_3d()
	return w.direct_space_state if w != null else null


func _excludes() -> Array[RID]:
	var out: Array[RID] = []
	for n: Node in get_tree().get_nodes_in_group(&"players"):
		if n is CollisionObject3D:
			out.append((n as CollisionObject3D).get_rid())
	return out


## First wall hit along from -> to (mask 1, players excluded), or an empty Dictionary.
func _wall_hit(from: Vector3, to: Vector3) -> Dictionary:
	var space: PhysicsDirectSpaceState3D = _space()
	if space == null:
		return {}
	if _ray == null:
		_ray = PhysicsRayQueryParameters3D.new()
	_ray.from = from
	_ray.to = to
	_ray.collision_mask = 1
	_ray.exclude = _excludes()
	return space.intersect_ray(_ray)


func head_pos() -> Vector3:
	return player.global_position + Vector3.UP * (ElementDefs.HEAD_HEIGHT * player.body_scale)


## Owner: {"origin", "dir"} from the head toward the point the screen-centre crosshair ray hits (40 m).
func compute_aim() -> Dictionary:
	var head: Vector3 = head_pos()
	var cam: Camera3D = player.get_viewport().get_camera_3d() if player.get_viewport() != null else null
	if cam == null or DisplayServer.get_name() == "headless":
		var a: Dictionary = player.powers.make_aim()
		return {"origin": head, "dir": ElementDefs.clamp_dir(a["dir"])}
	var centre: Vector2 = player.get_viewport().get_visible_rect().size * 0.5
	var from: Vector3 = cam.project_ray_origin(centre)
	var cdir: Vector3 = cam.project_ray_normal(centre)
	from += cdir * maxf(from.distance_to(head) - 0.2, 0.0) # start the ray level with the head: ignore stuff behind the player
	var to: Vector3 = from + cdir * ElementDefs.AIM_RANGE
	var hit: Dictionary = _wall_hit(from, to)
	var wall_d: float = from.distance_to(hit["position"]) if not hit.is_empty() else -1.0
	var bases: Array = []
	var gm: GuardManager = _guards()
	if gm != null:
		for b: GuardBrain in gm.brains:
			if not b.knocked_out:
				bases.append(b.pos)
	var target: Vector3 = ElementDefs.aim_point(from, cdir, wall_d, bases)
	return {"origin": head, "dir": ElementDefs.clamp_dir(target - head, cdir)}


# --- owner side ---------------------------------------------------------------------------------------------------

func _owner_fire(p: Dictionary) -> void:
	var aim: Dictionary = compute_aim()
	var origin: Vector3 = aim["origin"]
	var dir: Vector3 = aim["dir"]
	_fire_cd = float(p["rate"])
	ElementDefs.heat_fire(heat, p)
	var end: Vector3 = origin + dir * float(p["range"])
	var wh: Dictionary = _wall_hit(origin, end)
	if not wh.is_empty():
		end = wh["position"]
	CombatFx.tracer(get_tree(), origin + dir * 0.4, end, ElementDefs.tracer_color(element()), element())
	fired.emit(element())
	request_fire.rpc_id(1, origin, dir)


func _owner_ability(slot: String) -> void:
	var d: Dictionary = ElementDefs.get_def(element())[slot]
	if float(_cd[slot]) > 0.0:
		return
	_cd[slot] = float(d["cooldown"])
	_cd_max[slot] = float(d["cooldown"])
	var aim: Dictionary = compute_aim()
	if slot == "q":
		request_q.rpc_id(1, aim["origin"], aim["dir"])
	else:
		request_r.rpc_id(1, aim["origin"], aim["dir"])


func _request_set_element(el: StringName) -> void:
	request_set_element.rpc_id(1, el)


# --- host side ----------------------------------------------------------------------------------------------------

func _host_tick(delta: float) -> void:
	_host_fire_cd = maxf(_host_fire_cd - delta, 0.0)
	for k: String in _host_cd:
		_host_cd[k] = maxf(float(_host_cd[k]) - delta, 0.0)
	ElementDefs.heat_tick(_host_heat, ElementDefs.primary(element()), delta)
	_slick_tick(delta)
	for i: int in range(_walls.size() - 1, -1, -1):
		var w: Dictionary = _walls[i]
		w["left"] = float(w["left"]) - delta
		w["next"] = float(w["next"]) - delta
		if float(w["next"]) <= 0.0:
			w["next"] = WALL_TICK
			_wall_effect(w)
		if float(w["left"]) <= 0.0:
			_walls.remove_at(i)


func _guards() -> GuardManager:
	return get_tree().get_first_node_in_group(&"guard_manager") as GuardManager


func _sender() -> int:
	var s: int = multiplayer.get_remote_sender_id()
	return 1 if s == 0 else s


func _valid_sender() -> bool:
	return multiplayer.is_server() and player != null and _sender() == player.peer_id and not player.knocked_out and not player.caged and not player.sealed


@rpc("any_peer", "call_local", "reliable")
func request_set_element(el: StringName) -> void:
	if not multiplayer.is_server() or player == null or _sender() != player.peer_id or not ElementDefs.ALL.has(el):
		return
	rpc_set_element.rpc(el)


@rpc("any_peer", "call_local", "reliable")
func rpc_set_element(el: StringName) -> void:
	if _sender() != 1 or player == null or not ElementDefs.ALL.has(el):
		return
	player.element = el
	_cd = {"q": 0.0, "r": 0.0}
	_host_cd = {"q": 0.0, "r": 0.0}
	heat = ElementDefs.new_heat()
	_host_heat = ElementDefs.new_heat()


@rpc("any_peer", "call_local", "reliable")
func request_fire(origin: Vector3, dir: Vector3) -> void:
	if not _valid_sender():
		return
	var el: StringName = element()
	var p: Dictionary = ElementDefs.primary(el)
	if _host_fire_cd > 0.0 or not ElementDefs.heat_can_fire(_host_heat):
		return
	_host_fire_cd = float(p["rate"]) * HOST_SLACK
	ElementDefs.heat_fire(_host_heat, p)
	var o: Vector3 = ElementDefs.clean_origin(origin, head_pos())
	var d: Vector3 = ElementDefs.clamp_dir(dir, Vector3.FORWARD)
	var res: Dictionary = resolve_shot(o, d, p, _sender())
	rpc_shot_fx.rpc(o, res["end"], el)
	if res["guard"] != &"":
		if _sender() == 1:
			rpc_hit_confirm(res["down"])
		else:
			rpc_hit_confirm.rpc_id(_sender(), res["down"])


## Host: ray vs walls then guards. Applies damage and statuses. Returns {"end": Vector3, "guard": StringName, "down": bool}.
func resolve_shot(o: Vector3, d: Vector3, p: Dictionary, from_peer: int) -> Dictionary:
	var range_m: float = float(p["range"])
	var wall_d: float = range_m
	var wh: Dictionary = _wall_hit(o, o + d * range_m)
	if not wh.is_empty():
		wall_d = o.distance_to(wh["position"])
	var gm: GuardManager = _guards()
	var best_id: StringName = &""
	var best_d: float = wall_d
	if gm != null:
		for b: GuardBrain in gm.brains:
			if b.knocked_out:
				continue
			var t: float = ElementDefs.ray_vs_capsule(o, d, best_d, b.pos)
			if t >= 0.0 and t < best_d:
				best_d = t
				best_id = b.id
	var down: bool = false
	var el: StringName = element()
	var hit_kind: StringName = &"jet" if el == ElementDefs.TIDE else (&"puff" if el == ElementDefs.GALE else &"bolt")
	ElementInteractable.try_hit(o + d * best_d, el, hit_kind) # barricade / fuse box (game/stealth/)
	if gm != null:
		gm.shot_noise(player.global_position)
		if best_id != &"":
			if ElementDefs.steam_triggers(gm.soaked_left(best_id), el):
				_steam(gm, best_id)
			down = gm.damage_guard(best_id, float(p["damage"]), from_peer, player.global_position)
			if not down:
				if float(p.get("soak", 0.0)) > 0.0:
					gm.apply_soaked(best_id, float(p["soak"]))
				if float(p.get("push", 0.0)) > 0.0:
					var gb: GuardBrain = gm.get_guard(best_id)
					if gb != null:
						push_guard(gb, _flat(d), float(p["push"]))
				if float(p["burn_time"]) > 0.0:
					gm.apply_burn(best_id, float(p["burn_time"]), from_peer, player.global_position)
				if float(p["stagger"]) > 0.0:
					gm.apply_stagger(best_id, float(p["stagger"]))
	return {"end": o + d * best_d, "guard": best_id, "down": down}


@rpc("any_peer", "call_local", "reliable")
func request_q(_origin: Vector3, dir: Vector3) -> void:
	if not _valid_sender() or float(_host_cd["q"]) > 0.0:
		return
	var el: StringName = element()
	var d: Dictionary = ElementDefs.get_def(el)["q"]
	_host_cd["q"] = float(d["cooldown"]) * HOST_SLACK
	var fwd: Vector3 = _flat(ElementDefs.clamp_dir(dir, Vector3.FORWARD))
	if el == ElementDefs.EMBER:
		var centre: Vector3 = player.global_position + fwd * float(d["ahead"])
		var right: Vector3 = fwd.cross(Vector3.UP).normalized()
		_walls.append({"centre": centre, "right": right, "left": float(d["duration"]), "peer": _sender(), "next": 0.0})
		rpc_wall.rpc(centre, right, float(d["duration"]), float(d["length"]))
	elif el == ElementDefs.TIDE:
		var c: Vector3 = player.global_position + fwd * float(d["ahead"])
		_slicks.append({"centre": c, "left": float(d["duration"]), "inside": {}})
		rpc_puddle.rpc(c, float(d["diameter"]), float(d["duration"]))
	elif el == ElementDefs.GALE:
		_gust(fwd, d)
	else:
		_bulwark_seq += 1
		var pos: Vector3 = player.global_position + fwd * float(d["ahead"]) + Vector3.UP * (ElementDefs.BULWARK_SIZE.y * 0.5)
		rpc_bulwark.rpc(_bulwark_seq, pos, atan2(-fwd.x, -fwd.z))


@rpc("any_peer", "call_local", "reliable")
func request_r(origin: Vector3, dir: Vector3) -> void:
	if not _valid_sender() or float(_host_cd["r"]) > 0.0:
		return
	var el: StringName = element()
	var d: Dictionary = ElementDefs.get_def(el)["r"]
	_host_cd["r"] = float(d["cooldown"]) * HOST_SLACK
	var o: Vector3 = ElementDefs.clean_origin(origin, head_pos())
	var cd: Vector3 = ElementDefs.clamp_dir(dir, Vector3.FORWARD)
	var gm: GuardManager = _guards()
	if el == ElementDefs.TIDE:
		_lifeline(o, cd, d)
		return
	if el == ElementDefs.GALE:
		_updraft(o, cd, d)
		return
	var centre: Vector3
	if el == ElementDefs.EMBER:
		var reach: float = float(d["max_range"])
		var wh: Dictionary = _wall_hit(o, o + cd * reach)
		centre = wh["position"] if not wh.is_empty() else o + cd * reach
	else:
		centre = player.global_position
	var radius: float = float(d["radius"])
	ElementInteractable.try_hit(centre, el, &"flare", radius)
	if gm != null:
		gm.shot_noise(centre, 22.0, 0.3)
		for b: GuardBrain in gm.brains:
			if b.knocked_out or b.pos.distance_to(centre) > radius + 0.3:
				continue
			if ElementDefs.steam_triggers(gm.soaked_left(b.id), el):
				_steam(gm, b.id)
			var dmg: bool = gm.damage_guard(b.id, float(d["damage"]), _sender(), player.global_position)
			if el == ElementDefs.STONE and not dmg:
				gm.apply_stagger(b.id, float(d["stagger"]))
	if el == ElementDefs.EMBER:
		rpc_burst.rpc(centre, radius, true)
	else:
		rpc_burst.rpc(centre, radius, false)


func _wall_effect(w: Dictionary) -> void:
	var d: Dictionary = ElementDefs.DEFS[ElementDefs.EMBER]["q"]
	var half_len: float = float(d["length"]) * 0.5
	for i: int in range(-int(half_len), int(half_len) + 1): # sample the wall every metre (barricades smoulder)
		ElementInteractable.try_hit(w["centre"] + (w["right"] as Vector3) * float(i), ElementDefs.EMBER, &"wall", 0.4)
	var gm: GuardManager = _guards()
	if gm == null:
		return
	for b: GuardBrain in gm.brains:
		if b.knocked_out:
			continue
		if ElementDefs.in_wall(b.pos, w["centre"], w["right"], float(d["length"]) * 0.5, float(d["thickness"]) * 0.5):
			if ElementDefs.steam_triggers(gm.soaked_left(b.id), ElementDefs.EMBER):
				_steam(gm, b.id)
			gm.apply_burn(b.id, WALL_TICK + 0.8, int(w["peer"]), w["centre"])
			gm.apply_blind(b.id, float(d["blind"]))


## Host: Soaked + Ember damage. Clears Soaked on that guard and blinds every guard within STEAM_RADIUS of it.
func _steam(gm: GuardManager, guard_id: StringName) -> void:
	var src: GuardBrain = gm.get_guard(guard_id)
	if src == null:
		return
	gm.clear_soaked(guard_id)
	for b: GuardBrain in gm.brains:
		if not b.knocked_out and b.pos.distance_to(src.pos) <= ElementDefs.STEAM_RADIUS:
			gm.apply_blind(b.id, ElementDefs.STEAM_BLIND)
	rpc_burst.rpc(src.pos, ElementDefs.STEAM_RADIUS, false)
	StealthEvents.say(get_tree(), "Steam! Guards blinded.")


## Host: move a guard `dist` m along flat unit `dir`, stopping short of walls (mask 1 ray at chest height).
func push_guard(b: GuardBrain, dir: Vector3, dist: float) -> void:
	var from: Vector3 = b.pos + Vector3.UP
	var wh: Dictionary = _wall_hit(from, from + dir * (dist + ElementDefs.PUSH_MARGIN))
	var free: float = from.distance_to(wh["position"]) if not wh.is_empty() else -1.0
	var travel: float = ElementDefs.push_travel(dist, free)
	b.pos += dir * travel


func _slick_tick(delta: float) -> void:
	if _slicks.is_empty():
		return
	var gm: GuardManager = _guards()
	var d: Dictionary = ElementDefs.DEFS[ElementDefs.TIDE]["q"]
	for i: int in range(_slicks.size() - 1, -1, -1):
		var s: Dictionary = _slicks[i]
		s["left"] = float(s["left"]) - delta
		if float(s["left"]) <= 0.0:
			_slicks.remove_at(i)
			continue
		if gm == null:
			continue
		var inside: Dictionary = s["inside"]
		for b: GuardBrain in gm.brains:
			var in_now: bool = not b.knocked_out and ElementDefs.in_puddle(b.pos, s["centre"], float(d["diameter"]))
			if in_now and not inside.has(b.id):
				inside[b.id] = true
				gm.apply_stagger(b.id, float(d["stagger"])) # once per entry
			elif not in_now:
				inside.erase(b.id)


func _gust(fwd: Vector3, d: Dictionary) -> void:
	var gm: GuardManager = _guards()
	var o: Vector3 = player.global_position
	rpc_burst.rpc(o + fwd * float(d["range"]) * 0.5, float(d["range"]) * 0.3, false)
	if gm == null:
		return
	gm.shot_noise(o, 10.0, 0.15)
	for b: GuardBrain in gm.brains:
		if b.knocked_out or not ElementDefs.in_cone(o, fwd, b.pos, float(d["range"]), float(d["half_angle"])):
			continue
		var away: Vector3 = _flat(b.pos - o)
		push_guard(b, away, float(d["shove"]))
		if ElementDefs.freeze_triggers(gm.soaked_left(b.id), ElementDefs.GALE, &"gust"):
			gm.clear_soaked(b.id)
			gm.apply_stagger(b.id, ElementDefs.FREEZE_STAGGER)
		else:
			gm.apply_stagger(b.id, float(d["stagger"]))


## Host: Tide R. Aim ray (range 15 m, walls stop it) finds a knocked-out teammate (revive) and shorts fuse boxes near the aim point.
func _lifeline(o: Vector3, dir: Vector3, d: Dictionary) -> void:
	var reach: float = float(d["range"])
	var wh: Dictionary = _wall_hit(o, o + dir * reach)
	var wall_d: float = o.distance_to(wh["position"]) if not wh.is_empty() else reach
	var best: float = wall_d
	var target: Player = null
	for n: Node in get_tree().get_nodes_in_group(&"players"):
		var q: Player = n as Player
		if q == null or q == player or not q.knocked_out:
			continue
		var t: float = ElementDefs.ray_near_point(o, dir, best, q.global_position + Vector3.UP * 0.4, ElementDefs.LIFELINE_PICK_RADIUS)
		if t >= 0.0 and t <= best:
			best = t
			target = q
	var point: Vector3 = o + dir * best
	if target != null:
		target.revive(_sender())
	ElementInteractable.try_hit(point, ElementDefs.TIDE, &"lifeline", float(d["radius"]))
	rpc_shot_fx.rpc(o, point, ElementDefs.TIDE)
	rpc_burst.rpc(point, 1.0, false)


## Host: Gale R. Launches the caster, or the nearest ally on the aim ray within ally_range, and starts their glide.
func _updraft(o: Vector3, dir: Vector3, d: Dictionary) -> void:
	var who: Player = player
	var best: float = INF
	for n: Node in get_tree().get_nodes_in_group(&"players"):
		var q: Player = n as Player
		if q == null or q == player or q.knocked_out or q.caged or q.global_position.distance_to(player.global_position) > float(d["ally_range"]):
			continue
		var t: float = ElementDefs.ray_near_point(o, dir, float(d["ally_range"]) + 2.0, q.global_position + Vector3.UP, 1.2)
		if t >= 0.0 and t < best:
			best = t
			who = q
	if who.powers != null:
		who.powers.rpc_launch.rpc_id(who.peer_id, Vector3.UP * float(d["launch_speed"]), float(d["launch_time"]))
	if who.combat != null:
		who.combat.rpc_glide.rpc_id(who.peer_id, float(d["glide"]))
	rpc_burst.rpc(who.global_position, 1.5, false)


func _flat(v: Vector3) -> Vector3:
	var f: Vector3 = Vector3(v.x, 0.0, v.z)
	return f.normalized() if f.length_squared() > 0.0001 else Vector3.FORWARD


# --- cosmetic broadcasts (host -> everyone) ------------------------------------------------------------------------

@rpc("any_peer", "call_local", "reliable")
func rpc_shot_fx(origin: Vector3, hit: Vector3, el: StringName) -> void:
	if _sender() != 1 or player == null:
		return
	if player.is_multiplayer_authority():
		return # the owner already drew this shot when firing
	CombatFx.tracer(get_tree(), origin + (hit - origin).normalized() * 0.4, hit, ElementDefs.tracer_color(el), el)


@rpc("any_peer", "call_local", "reliable")
func rpc_hit_confirm(down: bool) -> void:
	if _sender() != 1:
		return
	if hud != null:
		hud.flash_hit(down)
	hit_confirmed.emit(down)


## Host -> the launched player's owner: start a glide (Player.glide_left).
@rpc("any_peer", "call_local", "reliable")
func rpc_glide(seconds: float) -> void:
	if _sender() != 1 or player == null or not player.is_multiplayer_authority():
		return
	player.glide_left = seconds


@rpc("any_peer", "call_local", "reliable")
func rpc_puddle(centre: Vector3, diameter: float, seconds: float) -> void:
	if _sender() != 1:
		return
	CombatFx.puddle(get_tree(), centre, diameter, seconds)


@rpc("any_peer", "call_local", "reliable")
func rpc_wall(centre: Vector3, right: Vector3, seconds: float, length: float) -> void:
	if _sender() != 1:
		return
	CombatFx.flame_wall(get_tree(), centre, right, seconds, length)


@rpc("any_peer", "call_local", "reliable")
func rpc_burst(centre: Vector3, radius: float, fire: bool) -> void:
	if _sender() != 1:
		return
	CombatFx.burst(get_tree(), centre, radius, Color(1.0, 0.5, 0.1) if fire else ElementDefs.tracer_color(element()))


@rpc("any_peer", "call_local", "reliable")
func rpc_bulwark(seq: int, pos: Vector3, yaw: float) -> void:
	if _sender() != 1 or player == null:
		return
	var n: StaticBody3D = CombatFx.make_bulwark("Bulwark_%d_%d" % [player.peer_id, seq], pos, yaw)
	var parent: Node = get_tree().current_scene if get_tree().current_scene != null else player.get_parent()
	parent.add_child(n)
	ElementInteractable.on_bulwark_spawned(n) # flagstones: adds a 1 m step (game/stealth/)
	_bulwarks.append(n)
	while _bulwarks.size() > ElementDefs.MAX_BULWARKS:
		var old: Node = _bulwarks.pop_front()
		if is_instance_valid(old):
			old.queue_free()
	get_tree().create_timer(ElementDefs.BULWARK_LIFETIME).timeout.connect(func() -> void:
		_bulwarks.erase(n)
		if is_instance_valid(n):
			n.queue_free())
