class_name JarSystem
extends Node
## The display jar and the villain's pet. Attach under the level root on EVERY peer (same path everywhere):
##   var jars := JarSystem.new(); jars.attach(self)        # or level_root.add_child(jars)
## Host-authoritative. When a hero is knocked out the host puts them in a JarStation and gives them a Pet; the downed
## player's input (move, camera yaw, jump and ability edges) goes to the host, the host simulates the pet and streams
## its position to everyone. Teammates smash the jar (hold interact 1.5 s) or use the old revive; either frees the hero.
## See game/jar/README.md for every hook the main thread must add.

signal jarred(peer_id: int, pet_id: StringName)
signal freed(peer_id: int, by_peer: int)

const SMASH_TIME: float = 1.5 ## seconds of held interact to break the glass
const HOLD_TIMEOUT: float = 0.3 ## a hold lapses if the client has not repeated it for this long
const SMASH_DECAY: float = 1.2 ## progress lost per second when nobody is hitting the jar
const MAX_JARS: int = 4
const STATE_HZ: float = 15.0
const SCAN_INTERVAL: float = 0.25
const FALLBACK_SPACING: float = 4.0
const FALLBACK_OFFSET: Vector3 = Vector3(4.0, 0.0, 0.0) ## from the centroid of the level's SpawnPoints

## Optional overrides. Leave empty to pick the pet from pets.json by Game.level_name.
@export var pet_id_override: StringName = &""
## Where fallback jars go when the level places none. Zero = centroid of $SpawnPoints + FALLBACK_OFFSET.
@export var fallback_point: Vector3 = Vector3.ZERO
## Show the local HUD text and take the camera. Tests and the lab turn this off or on as needed.
@export var local_presentation: bool = true

class Entry extends RefCounted:
	var peer: int = 0
	var station: int = 0
	var pet: Pet = null
	var color_index: int = 0
	var display_name: String = ""
	var smash: float = 0.0

class Inp extends RefCounted:
	var move: Vector2 = Vector2.ZERO
	var yaw: float = 0.0
	var jumps: int = 0
	var acts: int = 0
	var seen_jumps: int = 0
	var seen_acts: int = 0

var level_root: Node = null
var entries: Dictionary = {} ## peer_id -> Entry (currently jarred players)
var pets: Dictionary = {} ## peer_id -> Pet (kept after release: the pet naps in its bed)
var fallback_stations: Array[JarStation] = []

var _inputs: Dictionary = {} ## peer_id -> Inp (host side)
var _holds: Dictionary = {} ## peer_id -> {"station": int, "msec": int} (host side)
var _scan_left: float = 0.0
var _state_accum: float = 0.0
var _send_tick: int = 0
var _local_jumps: int = 0
var _local_acts: int = 0
var _cam: Camera3D = null
var _cam_pos: Vector3 = Vector3.ZERO
var _hud: CanvasLayer = null
var _hud_label: Label = null
var _log_accum: float = 0.0
var _hold_station_hint: int = -1


func _init() -> void:
	name = "JarSystem"
	process_physics_priority = 100 # after every Player has polled its InputSource this tick


## Main entry: add this system under the level root and start listening for players.
func attach(root: Node) -> void:
	level_root = root
	if get_parent() == null:
		root.add_child(self)


func _ready() -> void:
	if level_root == null:
		level_root = get_parent()
	Net.player_left.connect(_on_player_left)
	Net.player_joined.connect(_on_player_joined)
	Net.connected_to_host.connect(_request_snapshot)
	if not multiplayer.is_server():
		_request_snapshot.call_deferred()


func _exit_tree() -> void:
	if Net.player_left.is_connected(_on_player_left):
		Net.player_left.disconnect(_on_player_left)
	if Net.player_joined.is_connected(_on_player_joined):
		Net.player_joined.disconnect(_on_player_joined)
	if Net.connected_to_host.is_connected(_request_snapshot):
		Net.connected_to_host.disconnect(_request_snapshot)


# --- queries -------------------------------------------------------------------

func is_jarred(peer_id: int) -> bool:
	return entries.has(peer_id)


func jarred_count() -> int:
	return entries.size()


func pet_of(peer_id: int) -> Pet:
	return pets.get(peer_id) as Pet


func current_pet_id() -> StringName:
	if pet_id_override != &"":
		return pet_id_override
	return JarData.pet_for_level(Game.level_name)


## Stations the level placed, in a stable order (by node path) so every peer agrees on indices.
func placed_stations() -> Array[JarStation]:
	var out: Array[JarStation] = []
	for n: Node in get_tree().get_nodes_in_group(JarStation.JAR_GROUP):
		var s: JarStation = n as JarStation
		if s != null and not fallback_stations.has(s) and s.is_inside_tree():
			out.append(s)
	out.sort_custom(func(a: JarStation, b: JarStation) -> bool: return String(a.get_path()) < String(b.get_path()))
	for s: JarStation in out:
		s.system = self
	return out


func station_at(idx: int) -> JarStation:
	var placed: Array[JarStation] = placed_stations()
	if idx < placed.size():
		return placed[idx]
	var fb: int = idx - placed.size()
	while fallback_stations.size() <= fb:
		_spawn_fallback_station(fallback_stations.size())
	return fallback_stations[fb]


func _fallback_origin() -> Vector3:
	if fallback_point != Vector3.ZERO:
		return fallback_point
	var origin: Vector3 = Vector3.ZERO
	var sp: Node = level_root.get_node_or_null("SpawnPoints") if level_root != null else null
	if sp != null and sp.get_child_count() > 0:
		var sum: Vector3 = Vector3.ZERO
		var n: int = 0
		for c: Node in sp.get_children():
			var c3: Node3D = c as Node3D
			if c3 != null:
				sum += c3.global_position
				n += 1
		if n > 0:
			origin = sum / float(n)
	return origin + FALLBACK_OFFSET


func _spawn_fallback_station(i: int) -> void:
	var s: JarStation = JarStation.new()
	s.name = "FallbackJar%d" % i
	s.system = self
	add_child(s)
	var p: Vector3 = _fallback_origin() + Vector3(0, 0, FALLBACK_SPACING * i)
	if is_inside_tree():
		var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(p + Vector3.UP * 4.0, p + Vector3.DOWN * 8.0, 1)
		var hit: Dictionary = get_viewport().world_3d.direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			p = hit["position"]
	s.position = p
	s.rotation.y = PI * 0.5 # the plaque faces -X, towards the spawn
	fallback_stations.append(s)


# --- host: jarring -------------------------------------------------------------

func _physics_process(delta: float) -> void:
	var host: bool = multiplayer.is_server()
	if host:
		_scan_left -= delta
		if _scan_left <= 0.0:
			_scan_left = SCAN_INTERVAL
			_scan_players()
		_sample_local_input()
		_tick_pets(delta)
		_tick_smash(delta)
	else:
		_sample_local_input()
	_sample_local_hold()


func _scan_players() -> void:
	for n: Node in get_tree().get_nodes_in_group(&"players"):
		var p: Player = n as Player
		if p == null or p.has_meta(&"jar_hooked"):
			continue
		p.set_meta(&"jar_hooked", true)
		p.knocked_out_changed.connect(_on_knocked_out_changed.bind(p))
		if p.knocked_out:
			_on_knocked_out_changed(true, p)


func _on_knocked_out_changed(is_down: bool, p: Player) -> void:
	if not multiplayer.is_server() or not is_instance_valid(p):
		return
	if is_down:
		host_jar(p.peer_id, p.color_index, p.display_name)
	else:
		host_free(p.peer_id, 0, false)


## Host: put `peer_id` in a free jar and hand them a pet. Returns false if already jarred or the jars are full.
func host_jar(peer_id: int, color_index: int = 0, display_name: String = "") -> bool:
	if not multiplayer.is_server() or entries.has(peer_id) or entries.size() >= MAX_JARS:
		return false
	var used: Array[int] = []
	for e: Entry in entries.values():
		used.append(e.station)
	var idx: int = 0
	while used.has(idx):
		idx += 1
	var nm: String = display_name if not display_name.is_empty() else Net.get_player_name(peer_id)
	_apply_jarred.rpc(peer_id, String(current_pet_id()), idx, color_index, nm)
	return true


## Host: open the jar. `shattered` = a teammate broke the glass (plays the smash); otherwise it is the old revive.
## Also revives the Player body if it is still down.
func host_free(peer_id: int, by_peer: int, shattered: bool) -> bool:
	if not multiplayer.is_server() or not entries.has(peer_id):
		return false
	_apply_freed.rpc(peer_id, by_peer, shattered)
	var p: Player = _find_player(peer_id)
	if p != null and p.knocked_out:
		p.revive(by_peer)
	return true


@rpc("authority", "call_local", "reliable")
func _apply_jarred(peer_id: int, pet_id: String, idx: int, color_index: int, display_name: String) -> void:
	if entries.has(peer_id):
		return
	var e: Entry = Entry.new()
	e.peer = peer_id
	e.station = idx
	e.color_index = color_index
	e.display_name = display_name
	var station: JarStation = station_at(idx)
	station.set_occupant(peer_id, color_index, display_name)
	var pet: Pet = pets.get(peer_id) as Pet
	if pet == null or pet.pet_id != StringName(pet_id):
		if pet != null:
			pet.queue_free()
		pet = Pet.new()
		pet.name = "Pet_%d" % peer_id
		pet.simulate = multiplayer.is_server()
		add_child(pet)
		pet.setup(StringName(pet_id))
		pets[peer_id] = pet
		pet.ability_used.connect(_on_pet_ability.bind(peer_id))
	pet.owner_peer = peer_id
	pet.bed_pos = station.bed_point()
	pet.global_position = station.bed_point() + Vector3.UP * 0.05
	pet.velocity = Vector3.ZERO
	pet.has_net = false
	pet.face_yaw = station.rotation.y
	pet.state = Pet.State.CONTROLLED
	e.pet = pet
	entries[peer_id] = e
	if multiplayer.is_server():
		_inputs[peer_id] = Inp.new()
	if peer_id == multiplayer.get_unique_id():
		_begin_local(e)
	Log.event("jarred", {"id": peer_id, "pet": pet_id, "station": idx})
	jarred.emit(peer_id, StringName(pet_id))


@rpc("authority", "call_local", "reliable")
func _apply_freed(peer_id: int, by_peer: int, shattered: bool) -> void:
	var e: Entry = entries.get(peer_id) as Entry
	if e == null:
		return
	entries.erase(peer_id)
	_inputs.erase(peer_id)
	_holds.erase(peer_id)
	var station: JarStation = station_at(e.station)
	station.clear_occupant(shattered)
	if e.pet != null and is_instance_valid(e.pet):
		e.pet.owner_peer = 0
		e.pet.state = Pet.State.HOMING
		e.pet.velocity.x = 0.0
		e.pet.velocity.z = 0.0
	if peer_id == multiplayer.get_unique_id():
		_end_local()
	Log.event("freed", {"id": peer_id, "by": by_peer, "shattered": shattered})
	freed.emit(peer_id, by_peer)


func _on_player_left(peer_id: int) -> void:
	if multiplayer.is_server():
		host_free(peer_id, 0, false)
		_holds.erase(peer_id)
		var pet: Pet = pets.get(peer_id) as Pet
		if pet != null:
			pets.erase(peer_id)
			_drop_pet.rpc(peer_id)


@rpc("authority", "call_local", "reliable")
func _drop_pet(peer_id: int) -> void:
	var pet: Pet = pets.get(peer_id) as Pet
	pets.erase(peer_id)
	if pet != null and is_instance_valid(pet):
		pet.queue_free()


func _on_player_joined(peer_id: int, _info: Dictionary) -> void:
	if multiplayer.is_server() and peer_id != 1:
		_send_snapshot.rpc_id(peer_id, _snapshot())


# --- host: pet simulation --------------------------------------------------------

## Test hook and lab hook: feed one downed player's input as if it arrived from their client.
func feed_input(peer_id: int, move: Vector2, yaw: float, jumps: int, acts: int) -> void:
	var inp: Inp = _inputs.get(peer_id) as Inp
	if inp == null:
		return
	inp.move = move.limit_length(1.0)
	inp.yaw = yaw
	inp.jumps = jumps
	inp.acts = acts


func _tick_pets(delta: float) -> void:
	for peer: int in entries.keys():
		var e: Entry = entries.get(peer) as Entry
		if e == null:
			continue
		# A player that vanished or got revived behind our back (level reset) frees the jar.
		var pl: Player = _find_player(peer)
		if pl != null and not pl.knocked_out:
			host_free(peer, 0, false)
			continue
		var inp: Inp = _inputs.get(peer) as Inp
		if inp == null:
			continue
		var jump: bool = inp.jumps != inp.seen_jumps
		var act: bool = inp.acts != inp.seen_acts
		inp.seen_jumps = inp.jumps
		inp.seen_acts = inp.acts
		e.pet.step(inp.move, inp.yaw, jump, delta)
		if act:
			e.pet.use_ability()
	for peer: int in pets.keys():
		var pet: Pet = pets[peer] as Pet
		if pet != null and pet.state == Pet.State.HOMING:
			if pet.home_step(delta):
				_pet_rest.rpc(peer, pet.global_position, pet.face_yaw)
	_state_accum += delta
	if _state_accum >= 1.0 / STATE_HZ:
		_state_accum = 0.0
		for peer: int in pets.keys():
			var pet2: Pet = pets[peer] as Pet
			if pet2 != null and pet2.state != Pet.State.ASLEEP:
				_pet_state.rpc(peer, pet2.global_position, pet2.face_yaw, int(pet2.state))


@rpc("authority", "call_remote", "unreliable_ordered")
func _pet_state(peer_id: int, pos: Vector3, yaw: float, state: int) -> void:
	var pet: Pet = pets.get(peer_id) as Pet
	if pet == null:
		return
	pet.net_pos = pos
	pet.net_yaw = yaw
	pet.has_net = true
	pet.state = state as Pet.State


@rpc("authority", "call_local", "reliable")
func _pet_rest(peer_id: int, pos: Vector3, yaw: float) -> void:
	var pet: Pet = pets.get(peer_id) as Pet
	if pet == null:
		return
	pet.state = Pet.State.ASLEEP
	pet.net_pos = pos
	pet.net_yaw = yaw
	pet.has_net = true


func _on_pet_ability(kind: StringName, pos: Vector3, peer_id: int) -> void:
	var pet: Pet = pets.get(peer_id) as Pet
	var carrying: NodePath = NodePath()
	if pet != null and pet.carried != null and is_instance_valid(pet.carried):
		carrying = pet.carried.get_path()
	_pet_fx.rpc(peer_id, String(kind), pos, pet.last_ability_hit if pet != null else false, carrying)
	Log.event("pet_ability", {"id": peer_id, "kind": String(kind), "hit": pet.last_ability_hit if pet != null else false})


@rpc("authority", "call_local", "reliable")
func _pet_fx(peer_id: int, kind: String, pos: Vector3, hit: bool, carrying: NodePath) -> void:
	var pet: Pet = pets.get(peer_id) as Pet
	if pet == null:
		return
	if pet.visual != null:
		pet.visual.play_act()
	match kind:
		"swat":
			Sfx.play(&"guard_huh" if hit else &"ui_click", -2.0, 1.7)
		"splash":
			Sfx.play(&"power_shrink", -4.0, 1.4)
			_splash_burst(pos)
		"carry":
			Sfx.play(&"pickup" if not carrying.is_empty() else &"ui_back", -3.0, 1.2)
	if not multiplayer.is_server(): # the host already holds the real item; mirror the carry on clients
		var item: Node3D = get_node_or_null(carrying) as Node3D if not carrying.is_empty() else null
		if kind == "carry":
			pet.set_carried(item)


func _splash_burst(pos: Vector3) -> void:
	var p: CPUParticles3D = CPUParticles3D.new()
	p.one_shot = true
	p.amount = 24
	p.lifetime = 0.7
	p.explosiveness = 1.0
	var m: SphereMesh = SphereMesh.new()
	m.radius = 0.04
	m.height = 0.08
	p.mesh = m
	p.material_override = PetVisual.glass_mat(Color(0.4, 0.75, 1.0, 0.8))
	p.direction = Vector3.UP
	p.spread = 50.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 4.0
	p.gravity = Vector3(0, -10, 0)
	add_child(p)
	p.global_position = pos + Vector3.UP * 0.8
	p.emitting = true
	get_tree().create_timer(1.2).timeout.connect(p.queue_free)


# --- smashing the jar --------------------------------------------------------------

## Host: `peer_id` is hitting `station` right now (called by JarStation.interact and by the hold RPC).
func register_hold(peer_id: int, station: JarStation) -> void:
	if not multiplayer.is_server() or station == null or not station.occupied:
		return
	var idx: int = _station_index(station)
	if idx < 0:
		return
	var pl: Player = _find_player(peer_id)
	if pl != null and (pl.knocked_out or peer_id == station.occupant_peer):
		return
	if pl != null and not station.in_range(pl, Interactable.RANGE_SLACK):
		return
	_holds[peer_id] = {"station": idx, "msec": Time.get_ticks_msec()}


func _station_index(station: JarStation) -> int:
	var placed: Array[JarStation] = placed_stations()
	var i: int = placed.find(station)
	if i >= 0:
		return i
	var f: int = fallback_stations.find(station)
	return placed.size() + f if f >= 0 else -1


## Advance smash progress by delta (public so tests can drive it with exact numbers).
func _tick_smash(delta: float) -> void:
	var now: int = Time.get_ticks_msec()
	var hit_idx: Dictionary = {}
	for peer: int in _holds.keys():
		var h: Dictionary = _holds[peer]
		if float(now - int(h["msec"])) / 1000.0 > HOLD_TIMEOUT:
			_holds.erase(peer)
			continue
		hit_idx[int(h["station"])] = peer
	_advance_smash(hit_idx, delta)


## hit_idx: station index -> smashing peer. Exposed for tests (no wall clock involved).
func _advance_smash(hit_idx: Dictionary, delta: float) -> void:
	for e: Entry in entries.values():
		var was: float = e.smash
		if hit_idx.has(e.station):
			e.smash = minf(e.smash + delta / SMASH_TIME, 1.0)
		else:
			e.smash = maxf(e.smash - SMASH_DECAY * delta / SMASH_TIME, 0.0)
		if e.smash >= 1.0:
			host_free(e.peer, int(hit_idx[e.station]), true)
			return
		if not is_equal_approx(was, e.smash):
			_smash_progress.rpc(e.station, e.smash)


@rpc("authority", "call_local", "unreliable_ordered")
func _smash_progress(idx: int, p: float) -> void:
	station_at(idx).set_smash_progress(p)
	for e: Entry in entries.values():
		if e.station == idx:
			e.smash = p


@rpc("any_peer", "call_remote", "unreliable")
func _hold_request(idx: int) -> void:
	if not multiplayer.is_server():
		return
	var sender: int = multiplayer.get_remote_sender_id()
	register_hold(sender, station_at(idx))


# --- local client: input out, camera, HUD --------------------------------------------

func _sample_local_input() -> void:
	var me: int = multiplayer.get_unique_id()
	var e: Entry = entries.get(me) as Entry
	if e == null:
		return
	var pl: Player = _find_player(me)
	if pl == null or pl.input_source == null:
		return
	var src: InputSource = pl.input_source
	if src.just_pressed(&"jump"):
		_local_jumps += 1
	if src.just_pressed(&"interact"):
		_local_acts += 1
	var move: Vector2 = src.get_move()
	if multiplayer.is_server():
		feed_input(me, move, pl.look_yaw, _local_jumps, _local_acts)
	else:
		_send_tick += 1
		if _send_tick % 2 == 0 or src.just_pressed(&"jump") or src.just_pressed(&"interact"):
			_input_packet.rpc_id(1, move, pl.look_yaw, _local_jumps, _local_acts)


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _input_packet(move: Vector2, yaw: float, jumps: int, acts: int) -> void:
	if not multiplayer.is_server():
		return
	var sender: int = multiplayer.get_remote_sender_id()
	if not _inputs.has(sender):
		return
	feed_input(sender, move, yaw, jumps, acts)


## A standing hero holding interact next to an occupied jar keeps hitting it (the tap itself arrives through Interactable).
func _sample_local_hold() -> void:
	var me: int = multiplayer.get_unique_id()
	var pl: Player = _find_player(me)
	if pl == null or pl.knocked_out or pl.input_source == null:
		_hold_station_hint = -1
		return
	var best: JarStation = null
	var best_d: float = INF
	for n: Node in get_tree().get_nodes_in_group(JarStation.JAR_GROUP):
		var s: JarStation = n as JarStation
		if s == null or not s.occupied or not s.in_range(pl):
			continue
		var d: float = s.global_position.distance_squared_to(pl.global_position)
		if d < best_d:
			best_d = d
			best = s
	_hold_station_hint = _station_index(best) if best != null else -1
	if best == null or not pl.input_source.is_pressed(&"interact"):
		return
	if multiplayer.is_server():
		register_hold(me, best)
	else:
		_hold_request.rpc_id(1, _hold_station_hint)


func _begin_local(e: Entry) -> void:
	if not local_presentation or DisplayServer.get_name() == "headless":
		return
	if _cam == null:
		_cam = Camera3D.new()
		_cam.name = "PetCam"
		_cam.top_level = true
		_cam.fov = 78.0
		_cam.near = 0.05
		add_child(_cam)
	_cam_pos = e.pet.global_position + Vector3.UP * 1.5
	_cam.global_position = _cam_pos
	_cam.make_current()
	_ensure_hud()
	_hud.visible = true


func _end_local() -> void:
	var me: int = multiplayer.get_unique_id()
	var pl: Player = _find_player(me)
	var rig: Camera3D = pl.get_node_or_null("CameraRig/Arm/Camera") as Camera3D if pl != null else null
	if rig != null:
		rig.make_current()
	elif _cam != null:
		_cam.clear_current()
	if _hud != null:
		_hud.visible = false


func _ensure_hud() -> void:
	if _hud != null:
		return
	_hud = CanvasLayer.new()
	_hud.layer = 20
	add_child(_hud)
	_hud_label = Label.new()
	_hud_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_hud_label.offset_top = -120.0
	_hud_label.offset_bottom = -20.0
	_hud_label.add_theme_font_size_override("font_size", 26)
	_hud_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_hud_label.add_theme_constant_override("outline_size", 8)
	_hud.add_child(_hud_label)


func _process(delta: float) -> void:
	_log_accum += delta
	if Log.enabled and _log_accum >= 0.5:
		_log_accum = 0.0
		for peer: int in pets.keys():
			var lp: Pet = pets[peer] as Pet
			if lp != null:
				Log.event("pet_pos", {"id": peer, "x": snappedf(lp.global_position.x, 0.01), "y": snappedf(lp.global_position.y, 0.01), "z": snappedf(lp.global_position.z, 0.01), "state": int(lp.state)})
	for peer: int in pets.keys():
		var pet: Pet = pets[peer] as Pet
		if pet != null and is_instance_valid(pet) and not multiplayer.is_server():
			pet.follow_net(delta)
	if not local_presentation or DisplayServer.get_name() == "headless":
		return
	var me: int = multiplayer.get_unique_id()
	var e: Entry = entries.get(me) as Entry
	if e != null and _cam != null and e.pet != null:
		_follow_cam(e, delta)
		_hud_label.text = _jarred_text(e)
	elif _hud != null:
		var near: JarStation = null
		if _hold_station_hint >= 0:
			near = station_at(_hold_station_hint)
		_hud.visible = near != null and near.occupied
		if _hud.visible:
			var pct: int = int(round(near.smash_progress * 10.0))
			_hud_label.text = "Hold [E] to smash the jar and free %s\n[%s%s]" % [Net.get_player_name(near.occupant_peer), "#".repeat(pct), "-".repeat(10 - pct)]
	elif _hold_station_hint >= 0:
		_ensure_hud()


func _follow_cam(e: Entry, delta: float) -> void:
	var pl: Player = _find_player(e.peer)
	var yaw: float = pl.look_yaw if pl != null else e.pet.face_yaw
	var pitch: float = clampf(pl.look_pitch if pl != null else -0.25, -1.1, 0.5)
	var dist: float = e.pet.stat("camera_distance", 3.2)
	var height: float = e.pet.stat("camera_height", 1.0)
	var pivot: Vector3 = e.pet.global_position + Vector3.UP * height
	_cam_pos = _cam_pos.lerp(pivot, 1.0 - exp(-16.0 * delta))
	var back: Vector3 = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch) * Vector3(0, 0, dist)
	var want: Vector3 = _cam_pos + back
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(_cam_pos, want, Pet.WORLD_MASK)
	var hit: Dictionary = get_viewport().world_3d.direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		want = (hit["position"] as Vector3) + (_cam_pos - want).normalized() * 0.2
	_cam.global_position = want
	_cam.look_at(_cam_pos, Vector3.UP)


func _jarred_text(e: Entry) -> String:
	var p: Pet = e.pet
	var smashing: String = ""
	if e.smash > 0.0:
		smashing = "\nYour friends are smashing the jar!"
	return "You are %s.  WASD move, SPACE jump, E %s.\nTeammates will smash your jar to get you out.%s" % [String(p.cfg.get("name", "the pet")), String(p.cfg.get("ability_label", "act")).to_lower(), smashing]


# --- late joiners --------------------------------------------------------------------

func _request_snapshot() -> void:
	if multiplayer.is_server() or multiplayer.multiplayer_peer == null:
		return
	_ask_snapshot.rpc_id(1) # idempotent: entries we already have are skipped


@rpc("any_peer", "call_remote", "reliable")
func _ask_snapshot() -> void:
	if multiplayer.is_server():
		_send_snapshot.rpc_id(multiplayer.get_remote_sender_id(), _snapshot())


func _snapshot() -> Array:
	var out: Array = []
	for e: Entry in entries.values():
		out.append({"peer": e.peer, "pet": String(e.pet.pet_id), "station": e.station, "color": e.color_index, "name": e.display_name, "smash": e.smash, "pos": e.pet.global_position, "yaw": e.pet.face_yaw})
	return out


@rpc("authority", "call_remote", "reliable")
func _send_snapshot(data: Array) -> void:
	for d: Dictionary in data:
		var peer: int = int(d["peer"])
		if entries.has(peer):
			continue
		_apply_jarred(peer, String(d["pet"]), int(d["station"]), int(d["color"]), String(d["name"]))
		var e: Entry = entries[peer] as Entry
		e.pet.global_position = d["pos"]
		e.pet.net_pos = d["pos"]
		e.pet.net_yaw = float(d["yaw"])
		e.pet.has_net = true
		_smash_progress(int(d["station"]), float(d["smash"]))


# --- helpers ---------------------------------------------------------------------------

func _find_player(peer_id: int) -> Player:
	if not is_inside_tree():
		return null
	for n: Node in get_tree().get_nodes_in_group(&"players"):
		var p: Player = n as Player
		if p != null and p.peer_id == peer_id:
			return p
	return null
