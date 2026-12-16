class_name Pet
extends CharacterBody3D
## The villain's pet. Host simulates (step / home_step); every peer renders. Pets are NOT heroes: they are not in
## the "players" group, sit on collision layer 0 (nothing collides with them, guards step through or over them),
## and guards look for heroes under World/Players only. Knocked-out players steer a pet through JarSystem.

enum State { ASLEEP, CONTROLLED, HOMING }

const GROUP_KNOCKABLE: StringName = &"jar_knockable" ## RigidBody3D (or anything with jar_knock(dir, pet)) the cat can swat
const GROUP_SPLASHABLE: StringName = &"jar_splashable" ## must expose splash_short_out(pet: Pet) -> void
const GROUP_CARRYABLE: StringName = &"jar_carryable" ## small loot the vacuum can carry (Node3D)
const WORLD_MASK: int = 1
const COYOTE: float = 0.1
const JUMP_BUFFER: float = 0.12

signal ability_used(kind: StringName, pos: Vector3)
signal bumped(impact_speed: float)

var pet_id: StringName = &"cat"
var cfg: Dictionary = {}
var state: State = State.ASLEEP:
	set(v):
		state = v
		if visual != null:
			visual.asleep = v == State.ASLEEP
var owner_peer: int = 0 ## the downed player steering it (0 = nobody)
var simulate: bool = true ## host only; clients follow net_pos
var bed_pos: Vector3 = Vector3.ZERO
var visual: PetVisual
var carried: Node3D = null
var face_yaw: float = 0.0 ## 0 = facing -Z, counter-clockwise positive, same as the players
var net_pos: Vector3 = Vector3.ZERO
var net_yaw: float = 0.0
var has_net: bool = false
var last_ability_hit: bool = false

var _cooldown: float = 0.0
var _coyote: float = 0.0
var _jump_buf: float = 0.0
var _stuck_t: float = 0.0
var _prev_pos: Vector3 = Vector3.ZERO
var _carry_was_frozen: bool = false
var _anim_prev: Vector3 = Vector3.ZERO


func setup(id: StringName) -> void:
	pet_id = id
	cfg = JarData.pet_config(id)
	collision_layer = 0
	collision_mask = WORLD_MASK
	floor_snap_length = 0.2
	floor_max_angle = deg_to_rad(50.0)
	var shape: CollisionShape3D = CollisionShape3D.new()
	var r: float = float(cfg.get("radius", 0.25))
	var h: float = float(cfg.get("height", 0.6))
	match String(cfg.get("shape", "capsule")):
		"sphere":
			var s: SphereShape3D = SphereShape3D.new()
			s.radius = r
			shape.shape = s
			shape.position.y = r
		"cylinder":
			var c: CylinderShape3D = CylinderShape3D.new()
			c.radius = r
			c.height = h
			shape.shape = c
			shape.position.y = h * 0.5
		_:
			var cap: CapsuleShape3D = CapsuleShape3D.new()
			cap.radius = r
			cap.height = maxf(h, r * 2.0 + 0.01)
			shape.shape = cap
			shape.position.y = cap.height * 0.5
	shape.name = "Shape"
	add_child(shape)
	visual = PetVisual.build(id, String(cfg.get("model_path", "")))
	add_child(visual)
	visual.asleep = state == State.ASLEEP


func stat(key: String, default: float = 0.0) -> float:
	return float(cfg.get(key, default))


func ability_ready() -> bool:
	return _cooldown <= 0.0


func is_flat_mover() -> bool:
	return stat("jump_velocity") <= 0.0


## One physics step of player control. `move` is in player terms (x right, y back), `yaw` the camera yaw.
## Returns nothing; read `velocity` / `global_position` afterwards.
func step(move: Vector2, yaw: float, want_jump: bool, delta: float) -> void:
	_cooldown = maxf(_cooldown - delta, 0.0)
	var wish: Vector3 = Basis(Vector3.UP, yaw) * Vector3(move.x, 0.0, move.y)
	if wish.length() > 1.0:
		wish = wish.normalized()
	var top: float = stat("speed", 5.0)
	var horiz: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
	var rate: float = stat("decel", 20.0) if wish.is_zero_approx() else stat("accel", 20.0)
	horiz = horiz.move_toward(wish * top, rate * delta)
	velocity.x = horiz.x
	velocity.z = horiz.z
	var on_floor: bool = is_on_floor()
	_coyote = COYOTE if on_floor else maxf(_coyote - delta, 0.0)
	_jump_buf = JUMP_BUFFER if want_jump else maxf(_jump_buf - delta, 0.0)
	if _jump_buf > 0.0 and _coyote > 0.0 and stat("jump_velocity") > 0.0:
		velocity.y = stat("jump_velocity")
		_jump_buf = 0.0
		_coyote = 0.0
	if not on_floor:
		velocity.y -= stat("gravity", 18.0) * delta
	elif velocity.y < 0.0:
		velocity.y = 0.0
	if horiz.length() > 0.4:
		var want: float = atan2(-horiz.x, -horiz.z)
		face_yaw = lerp_angle(face_yaw, want, 1.0 - exp(-12.0 * delta))
	var pre: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
	move_and_slide()
	_after_slide(pre)
	_update_carry()
	_sync_visual(delta)


## Autopilot back to the bed after the player is freed. Returns true on arrival (and falls asleep).
func home_step(delta: float) -> bool:
	var to: Vector3 = bed_pos - global_position
	to.y = 0.0
	if to.length() < 0.35:
		velocity = Vector3.ZERO
		state = State.ASLEEP
		face_yaw = lerp_angle(face_yaw, 0.0, 0.5)
		_drop_carry()
		_sync_visual(delta)
		return true
	var d: Vector2 = Vector2(to.x, to.z).normalized() * 0.7
	step(d, 0.0, _stuck_t > 0.4, delta)
	_stuck_t = _stuck_t + delta if global_position.distance_to(_prev_pos) < 0.2 * delta else 0.0
	_prev_pos = global_position
	if _stuck_t > 5.0: # wedged behind something: curl up where we are instead of grinding forever
		global_position = bed_pos
		_stuck_t = 0.0
	return false


func _after_slide(pre: Vector3) -> void:
	var push: float = stat("push_force")
	var bump_speed: float = stat("bump_speed", 99.0)
	for i: int in get_slide_collision_count():
		var col: KinematicCollision3D = get_slide_collision(i)
		var body: RigidBody3D = col.get_collider() as RigidBody3D
		if body != null and push > 0.0:
			var dir: Vector3 = -col.get_normal()
			dir.y = 0.0
			body.apply_impulse(dir.normalized() * push * maxf(pre.length(), 1.0) * 0.5 * (body.mass if body.mass < 5.0 else 5.0) * 0.5, col.get_position() - body.global_position)
		elif absf(col.get_normal().y) < 0.3:
			var impact: float = -pre.dot(col.get_normal())
			if impact > bump_speed:
				bumped.emit(impact)
				if visual != null:
					visual.bump()
				velocity += col.get_normal() * minf(impact, 4.0) * 0.5 # the vacuum ricochets
				break


func _sync_visual(delta: float) -> void:
	if visual == null:
		return
	visual.rotation.y = face_yaw
	var flat: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
	if not simulate and delta > 0.0:
		flat = Vector3(global_position.x - _anim_prev.x, 0.0, global_position.z - _anim_prev.z) / delta
	_anim_prev = global_position
	visual.speed = flat.length()
	visual.airborne = not is_on_floor() and simulate and velocity.y > 0.5


# --- abilities (host) ----------------------------------------------------------

## Use the pet's one trick. Returns true if it fired. `Game.report_noise` is how the cat reaches the guards.
func use_ability() -> bool:
	if _cooldown > 0.0:
		return false
	_cooldown = stat("ability_cooldown", 1.0)
	var kind: String = String(cfg.get("ability", ""))
	var used: bool = false
	match kind:
		"swat":
			used = _swat()
		"splash":
			used = _splash()
		"carry":
			used = _toggle_carry()
	if used and visual != null:
		visual.play_act()
	if used:
		ability_used.emit(StringName(kind), global_position)
	return used


func _near(group: StringName, radius: float) -> Array[Node3D]:
	var out: Array[Node3D] = []
	if not is_inside_tree():
		return out
	for n: Node in get_tree().get_nodes_in_group(group):
		var n3: Node3D = n as Node3D
		if n3 == null or not n3.is_inside_tree():
			continue
		var d: Vector3 = n3.global_position - global_position
		if Vector2(d.x, d.z).length() <= radius and absf(d.y) <= 1.6:
			out.append(n3)
	out.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.global_position.distance_squared_to(global_position) < b.global_position.distance_squared_to(global_position))
	return out


func _facing() -> Vector3:
	return Basis(Vector3.UP, face_yaw) * Vector3(0, 0, -1)


func _swat() -> bool:
	var hit: bool = false
	var fwd: Vector3 = _facing()
	for n: Node3D in _near(GROUP_KNOCKABLE, stat("ability_radius", 1.5)):
		var rel: Vector3 = n.global_position - global_position
		if Vector2(rel.x, rel.z).length() > 0.45 and fwd.dot(rel.normalized()) < 0.0:
			continue # behind the cat
		var dir: Vector3 = (fwd * 0.6 + Vector3(rel.x, 0, rel.z).normalized() * 0.4).normalized()
		var rb: RigidBody3D = n as RigidBody3D
		if rb != null:
			rb.apply_impulse((dir + Vector3.UP * 0.55) * stat("knock_impulse", 3.0) * maxf(rb.mass, 0.2))
			rb.apply_torque_impulse(Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 0.3 * rb.mass)
		elif n.has_method("jar_knock"):
			n.call("jar_knock", dir, self)
		hit = true
		break # one object per swat: comedy timing
	last_ability_hit = hit
	var radius: float = stat("noise_radius_hit") if hit else stat("noise_radius_miss")
	if radius > 0.0:
		Game.report_noise(global_position, radius)
	return true


func _splash() -> bool:
	var hit: bool = false
	for n: Node3D in _near(GROUP_SPLASHABLE, stat("ability_radius", 2.4)):
		if n.has_method("splash_short_out"):
			n.call("splash_short_out", self)
			hit = true
	last_ability_hit = hit
	return true


func _toggle_carry() -> bool:
	if carried != null:
		_drop_carry()
		return true
	var items: Array[Node3D] = _near(GROUP_CARRYABLE, stat("ability_radius", 1.4))
	if items.is_empty():
		last_ability_hit = false
		return true # beeps sadly
	last_ability_hit = true
	set_carried(items[0])
	return true


func set_carried(item: Node3D) -> void:
	if carried == item:
		return
	_drop_carry()
	carried = item
	if item == null:
		return
	var rb: RigidBody3D = item as RigidBody3D
	if rb != null:
		_carry_was_frozen = rb.freeze
		rb.freeze = true
		rb.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	if item.has_method("jar_carry_started"):
		item.call("jar_carry_started", self)
	if visual != null:
		visual.carrying = true
	_update_carry()


func _drop_carry() -> void:
	if carried == null or not is_instance_valid(carried):
		carried = null
		return
	var item: Node3D = carried
	carried = null
	if visual != null:
		visual.carrying = false
	var rb: RigidBody3D = item as RigidBody3D
	if rb != null:
		rb.freeze = _carry_was_frozen
		rb.linear_velocity = Vector3.ZERO
	if item.has_method("jar_carry_dropped"):
		item.call("jar_carry_dropped", self)


func _update_carry() -> void:
	if carried == null:
		return
	if not is_instance_valid(carried):
		carried = null
		return
	carried.global_position = global_position + Vector3.UP * stat("carry_height", 0.3) + _facing() * 0.02


## Non-host peers: glide to the last synced position.
func follow_net(delta: float) -> void:
	if not has_net:
		return
	if global_position.distance_to(net_pos) > 5.0:
		global_position = net_pos
	else:
		global_position = global_position.lerp(net_pos, 1.0 - exp(-20.0 * delta))
	face_yaw = lerp_angle(face_yaw, net_yaw, 1.0 - exp(-20.0 * delta))
	_update_carry()
	_sync_visual(delta)
