class_name ElementInteractable
extends StaticBody3D
## Host-authoritative world objects that answer to one element (docs/design/STEALTH_HEIST_V2.md, Interactables).
##   barricade  3 x 2 x 0.3 m timber, layer 1. Ember Bolt/Flare: burns at once (noise + one alarm pip). Flame Wall: smoulders 8 s, smoke draws guards within 6 m.
##   fuse_box   wall box. Any bolt or Flare: sparks, lights out, guards within 8 m blinded 4 s.
##   flagstones 4 x 4 m marked floor patch (no collision). A Stone Bulwark spawned on it gets a 1 m step on its player side.
##   breaker    wall panel (inside-man seal, see InsideManSeal). Any shot or Flare, or a Tide jet / lifeline, pulls it once; the host then emits `triggered`.
## Hits come from the host paths of CombatController through ElementInteractable.try_hit(). Cosmetics go to every peer through this node's own RPCs,
## so the node must have the same name/path on every peer (Level01Stealth.install does that). Late joiners are not synced (slice).

const GROUP: StringName = &"element_interactable"
const LIGHTS_GROUP: StringName = &"room_lights"
const SMOULDER_TIME: float = 8.0
const SMOKE_RADIUS: float = 6.0
const SMOKE_PULSE: float = 2.0
const BLIND_RADIUS: float = 8.0
const BLIND_TIME: float = 4.0
const BLACKOUT_TIME: float = 20.0
const BLACKOUT_RADIUS: float = 14.0
const HIT_MARGIN: float = 0.35
const LABEL_RANGE: float = 7.0
const STEP_HEIGHT: float = 1.0
const STEP_DEPTH: float = 1.0

enum State { INTACT, SMOULDER, GONE }

signal triggered(kind: StringName) ## host only: a hit changed this object (the breaker uses it to release the inside man)

const SIZES: Dictionary = {
	&"barricade": Vector3(3.0, 2.0, 0.3),
	&"fuse_box": Vector3(0.6, 0.8, 0.25),
	&"flagstones": Vector3(4.0, 0.05, 4.0),
	&"breaker": Vector3(0.3, 1.2, 0.9),
}
const NEEDS: Dictionary = {&"barricade": &"ember", &"fuse_box": &"tide", &"flagstones": &"stone", &"breaker": &"tide"}
const LABELS: Dictionary = {
	&"barricade": "Timber barricade. Fire would clear it.",
	&"fuse_box": "Fuse box. Water would short it.",
	&"flagstones": "Loose flagstones. Stone can build here.",
	&"breaker": "Main breaker. Any hit pulls it.",
}

@export var kind: StringName = &"barricade"
@export var needs_element: StringName = &"ember"

var size: Vector3 = Vector3(3.0, 2.0, 0.3)
var state: int = State.INTACT
var smoulder_left: float = 0.0

var _mesh: MeshInstance3D
var _mat: StandardMaterial3D
var _shape: CollisionShape3D
var _pulse: float = 0.0
var _label_t: float = 0.0
var _labelled: bool = false


## A configured, not yet added object. Place with position / rotation.y, then add_child.
static func make(p_kind: StringName, p_name: String) -> ElementInteractable:
	var n: ElementInteractable = ElementInteractable.new()
	n.kind = p_kind
	n.name = p_name
	n.needs_element = NEEDS.get(p_kind, &"ember")
	n.size = SIZES.get(p_kind, Vector3.ONE)
	return n


static func element_color(el: StringName) -> Color:
	match el:
		&"ember": return Color(1.0, 0.5, 0.1)
		&"stone": return Color(0.55, 0.38, 0.22)
		&"tide": return Color(0.25, 0.55, 1.0)
	return Color(0.8, 0.8, 0.8)


# --- pure logic (no tree needed: tests drive these) ---------------------------------------------------------------

## True when `p` lies within `margin` of the oriented box (`xform` is the box centre, `half` its half extents).
static func point_near_box(xform: Transform3D, half: Vector3, p: Vector3, margin: float = 0.0) -> bool:
	var l: Vector3 = xform.affine_inverse() * p
	return absf(l.x) <= half.x + margin and absf(l.y) <= half.y + margin and absf(l.z) <= half.z + margin


## Flat containment: is `p` over a patch of `patch_size` (x, z) centred on `centre`?
static func contains_xz(centre: Vector3, patch_size: Vector3, p: Vector3) -> bool:
	return absf(p.x - centre.x) <= patch_size.x * 0.5 and absf(p.z - centre.z) <= patch_size.z * 0.5


## Changes the state for a hit and returns what happened: &"" (nothing), &"smoulder", &"burn_instant", &"blackout" or &"breaker".
func apply_hit(element: StringName, hit_kind: StringName) -> StringName:
	match kind:
		&"barricade":
			if element != &"ember" or state == State.GONE:
				return &""
			if hit_kind == &"bolt" or hit_kind == &"flare":
				state = State.GONE
				smoulder_left = 0.0
				return &"burn_instant"
			if hit_kind == &"wall" and state == State.INTACT:
				state = State.SMOULDER
				smoulder_left = SMOULDER_TIME
				return &"smoulder"
		&"fuse_box":
			var shorts: bool = element == &"tide" and (hit_kind == &"jet" or hit_kind == &"lifeline")
			if state == State.INTACT and (hit_kind == &"bolt" or hit_kind == &"flare" or shorts):
				state = State.GONE
				return &"blackout"
		&"breaker": # any element: a bolt, a flare, or Tide water pulls it
			var any_hit: bool = hit_kind == &"bolt" or hit_kind == &"flare" or (element == &"tide" and (hit_kind == &"jet" or hit_kind == &"lifeline"))
			if state == State.INTACT and any_hit:
				state = State.GONE
				return &"breaker"
	return &""


## Burn timer. Returns true on the step the smouldering barricade finishes (state is GONE then).
func advance(delta: float) -> bool:
	if kind != &"barricade" or state != State.SMOULDER:
		return false
	smoulder_left -= delta
	if smoulder_left <= 0.0:
		smoulder_left = 0.0
		state = State.GONE
		return true
	return false


# --- hits (host) ----------------------------------------------------------------------------------------------------

## Host: tell every interactable near `world_pos` about a hit. hit_kind: &"bolt", &"flare" (radius = blast radius), &"wall" (flame wall sample).
## Returns how many reacted.
static func try_hit(world_pos: Vector3, element: StringName, hit_kind: StringName, radius: float = 0.0) -> int:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null:
		return 0
	var count: int = 0
	for n: Node in tree.get_nodes_in_group(GROUP):
		var e: ElementInteractable = n as ElementInteractable
		if e != null and e.hit(world_pos, element, hit_kind, radius):
			count += 1
	return count


func hit(world_pos: Vector3, element: StringName, hit_kind: StringName, radius: float = 0.0) -> bool:
	if not is_inside_tree() or not multiplayer.is_server() or kind == &"flagstones":
		return false
	if not point_near_box(global_transform, size * 0.5, world_pos, HIT_MARGIN + radius):
		return false
	var what: StringName = apply_hit(element, hit_kind)
	if what == &"":
		return false
	match what:
		&"smoulder":
			_smoke_noise()
			rpc_smoulder.rpc()
			StealthEvents.say(get_tree(), "Barricade smouldering.")
		&"burn_instant":
			_loud_burn()
			rpc_burned.rpc()
			StealthEvents.say(get_tree(), "Barricade burned. Guards heard.")
		&"blackout":
			_blind_nearby()
			rpc_blackout.rpc()
			StealthEvents.say(get_tree(), "Fuse box blown. Lights out.")
		&"breaker":
			rpc_breaker.rpc()
			StealthEvents.say(get_tree(), "Breaker pulled.")
	triggered.emit(kind)
	return true


func _guards() -> GuardManager:
	return get_tree().get_first_node_in_group(&"guard_manager") as GuardManager


func _smoke_noise() -> void:
	var gm: GuardManager = _guards()
	if gm != null:
		gm.shot_noise(global_position, SMOKE_RADIUS, 0.4)


func _loud_burn() -> void:
	var gm: GuardManager = _guards()
	if gm != null:
		gm.shot_noise(global_position) # the normal gunshot radius
	var g: Node = get_tree().root.get_node_or_null("Game") # autoload, looked up by name so this script compiles without it
	if g != null and g.has_method("set_alarm_level"):
		g.call("set_alarm_level", mini(int(g.get("alarm_level")) + 1, 2))


func _blind_nearby() -> void:
	var gm: GuardManager = _guards()
	if gm == null:
		return
	for b: GuardBrain in gm.brains:
		if not b.knocked_out and b.pos.distance_to(global_position) <= BLIND_RADIUS:
			gm.apply_blind(b.id, BLIND_TIME)


func _physics_process(delta: float) -> void:
	if not multiplayer.is_server() or state != State.SMOULDER:
		return
	var before: float = smoulder_left
	if advance(delta):
		rpc_burned.rpc()
		StealthEvents.say(get_tree(), "Barricade burned through.")
	elif floorf(before / SMOKE_PULSE) != floorf(smoulder_left / SMOKE_PULSE):
		_smoke_noise()


# --- cosmetic RPCs (host -> everyone) -------------------------------------------------------------------------------

@rpc("authority", "call_local", "reliable")
func rpc_smoulder() -> void:
	state = State.SMOULDER
	_set_glow(Color(1.0, 0.35, 0.05), 1.2)
	CombatFx.spark(get_tree(), global_position + Vector3.UP * (size.y * 0.5), Color(1.0, 0.5, 0.1))


@rpc("authority", "call_local", "reliable")
func rpc_burned() -> void:
	state = State.GONE
	var at: Vector3 = global_position
	CombatFx.burst(get_tree(), at, 1.4, Color(1.0, 0.5, 0.1))
	for i: int in 3:
		CombatFx.spark(get_tree(), at + Vector3(float(i - 1) * 0.8, 0.5 + float(i) * 0.4, 0.0), Color(1.0, 0.6, 0.15))
	_vanish()


@rpc("authority", "call_local", "reliable")
func rpc_blackout() -> void:
	state = State.GONE
	CombatFx.spark(get_tree(), global_position, Color(0.7, 0.85, 1.0))
	_set_glow(Color(0.1, 0.1, 0.1), 0.0)
	for n: Node in get_tree().get_nodes_in_group(LIGHTS_GROUP):
		var l: Light3D = n as Light3D
		if l == null or l.global_position.distance_to(global_position) > BLACKOUT_RADIUS:
			continue
		if not l.has_meta(&"energy_on"):
			l.set_meta(&"energy_on", l.light_energy)
		l.light_energy = float(l.get_meta(&"energy_on")) * 0.04
		get_tree().create_timer(BLACKOUT_TIME).timeout.connect(func() -> void:
			if is_instance_valid(l):
				l.light_energy = float(l.get_meta(&"energy_on")))


@rpc("authority", "call_local", "reliable")
func rpc_breaker() -> void:
	state = State.GONE
	CombatFx.spark(get_tree(), global_position, Color(0.7, 0.85, 1.0))
	_set_glow(Color(0.1, 0.1, 0.1), 0.0)


func _vanish() -> void:
	collision_layer = 0
	if _shape != null:
		_shape.set_deferred("disabled", true)
	if _mesh != null:
		_mesh.visible = false


# --- stone step ---------------------------------------------------------------------------------------------------

## Every peer, after a Bulwark is added to the tree: if it stands on a flagstones patch, give it a 1 m step on the player's side
## (local +Z of the Bulwark). The step is a child of the Bulwark, so both despawn together. Returns true when a step was added.
static func on_bulwark_spawned(bulwark: StaticBody3D) -> bool:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null or bulwark == null:
		return false
	for n: Node in tree.get_nodes_in_group(GROUP):
		var e: ElementInteractable = n as ElementInteractable
		if e != null and e.kind == &"flagstones" and contains_xz(e.global_position, e.size, bulwark.global_position):
			bulwark.add_child(make_step(ElementDefs.BULWARK_SIZE))
			return true
	return false


static func make_step(bulwark_size: Vector3) -> StaticBody3D:
	var s: StaticBody3D = StaticBody3D.new()
	s.name = "FlagstoneStep"
	s.collision_layer = 1
	s.collision_mask = 0
	var dims: Vector3 = Vector3(bulwark_size.x, STEP_HEIGHT, STEP_DEPTH)
	var cs: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = dims
	cs.shape = box
	s.add_child(cs)
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = dims
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = Color(0.45, 0.38, 0.3)
	m.roughness = 0.95
	bm.material = m
	mi.mesh = bm
	s.add_child(mi)
	# Bulwark origin is its centre, floor at -size.y/2: the step sits on the floor, against the player-side face.
	s.position = Vector3(0.0, STEP_HEIGHT * 0.5 - bulwark_size.y * 0.5, bulwark_size.z * 0.5 + STEP_DEPTH * 0.5)
	return s


# --- visuals, tell, label (every peer) ----------------------------------------------------------------------------

func _ready() -> void:
	add_to_group(GROUP)
	collision_layer = 0 if kind == &"flagstones" else 1
	collision_mask = 0
	_mat = StandardMaterial3D.new()
	match kind:
		&"barricade":
			_mat.albedo_color = Color(0.42, 0.28, 0.15)
		&"fuse_box", &"breaker":
			_mat.albedo_color = Color(0.3, 0.32, 0.34)
		_:
			_mat.albedo_color = Color(0.4, 0.37, 0.33)
	_mat.roughness = 0.9
	_set_glow(element_color(needs_element), 0.35)
	_mesh = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = size
	bm.material = _mat
	_mesh.mesh = bm
	add_child(_mesh)
	if kind != &"flagstones":
		_shape = CollisionShape3D.new()
		var box: BoxShape3D = BoxShape3D.new()
		box.size = size
		_shape.shape = box
		add_child(_shape)


func _set_glow(c: Color, energy: float) -> void:
	if _mat == null:
		return
	_mat.emission_enabled = energy > 0.0
	_mat.emission = c
	_mat.emission_energy_multiplier = energy
	_mat.rim_enabled = energy > 0.0
	_mat.rim = 0.8
	_mat.rim_tint = 0.5


func _process(delta: float) -> void:
	_label_t -= delta
	if _label_t > 0.0:
		return
	_label_t = 0.5
	if _labelled or state != State.INTACT:
		return
	for n: Node in get_tree().get_nodes_in_group(&"players"):
		var p: Node3D = n as Node3D
		if p == null or not p.is_multiplayer_authority():
			continue
		if StringName(str(p.get("element"))) == needs_element and p.global_position.distance_to(global_position) <= LABEL_RANGE:
			_labelled = true
			EventBanner.post(String(LABELS.get(kind, "")))
			return
