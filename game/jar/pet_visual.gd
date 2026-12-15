class_name PetVisual
extends Node3D
## Primitive-mesh bodies for the three pets, with small procedural animation. Forward is -Z, origin at the feet.
## `model_path` in pets.json replaces all of this with GPT's model (see README, "Art needs").
## Parts are kept by name in `parts` so the animation (and tests) can reach them.

var pet_id: StringName = &"cat"
var parts: Dictionary = {}
var speed: float = 0.0 ## horizontal m/s, set by the Pet each frame
var airborne: bool = false
var asleep: bool = false:
	set(v):
		asleep = v
		if _zzz != null:
			_zzz.visible = v
var carrying: bool = false

var _t: float = 0.0
var _act_t: float = 0.0 ## > 0 while the ability animation plays
var _bump_t: float = 0.0
var _zzz: Label3D
var _wheel_spin: float = 0.0


static func build(id: StringName, model_path: String = "") -> PetVisual:
	var v: PetVisual = PetVisual.new()
	v.name = "Visual"
	v.pet_id = id
	if not model_path.is_empty() and ResourceLoader.exists(model_path):
		var res: Resource = load(model_path)
		if res is PackedScene:
			v.add_child((res as PackedScene).instantiate())
			v._add_zzz(1.0)
			return v
	match id:
		&"goldfish":
			v._build_goldfish()
		&"robot_vacuum":
			v._build_vacuum()
		_:
			v._build_cat()
	return v


# --- builders ----------------------------------------------------------------

static func mat(c: Color, rough: float = 0.8, metal: float = 0.0) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m


static func glass_mat(c: Color) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = c
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.08
	m.metallic = 0.1
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _mesh(parent: Node3D, key: String, mesh: Mesh, material: Material, pos: Vector3 = Vector3.ZERO, rot_deg: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = key
	mi.mesh = mesh
	mi.material_override = material
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.scale = scl
	parent.add_child(mi)
	if not key.is_empty():
		parts[key] = mi
	return mi


func _pivot(parent: Node3D, key: String, pos: Vector3) -> Node3D:
	var n: Node3D = Node3D.new()
	n.name = key
	n.position = pos
	parent.add_child(n)
	parts[key] = n
	return n


static func _sphere(r: float) -> SphereMesh:
	var s: SphereMesh = SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 20
	s.rings = 10
	return s


static func _capsule(r: float, h: float) -> CapsuleMesh:
	var c: CapsuleMesh = CapsuleMesh.new()
	c.radius = r
	c.height = h
	c.radial_segments = 16
	c.rings = 6
	return c


static func _cyl(rt: float, rb: float, h: float, seg: int = 20) -> CylinderMesh:
	var c: CylinderMesh = CylinderMesh.new()
	c.top_radius = rt
	c.bottom_radius = rb
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return c


static func _box(x: float, y: float, z: float) -> BoxMesh:
	var b: BoxMesh = BoxMesh.new()
	b.size = Vector3(x, y, z)
	return b


static func _prism(x: float, y: float, z: float) -> PrismMesh:
	var p: PrismMesh = PrismMesh.new()
	p.size = Vector3(x, y, z)
	return p


func _add_zzz(h: float) -> void:
	_zzz = Label3D.new()
	_zzz.text = "z z Z"
	_zzz.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_zzz.pixel_size = 0.006
	_zzz.position = Vector3(0, h, 0)
	_zzz.modulate = Color(0.9, 0.95, 1.0)
	_zzz.outline_size = 8
	_zzz.visible = false
	add_child(_zzz)


func _build_cat() -> void:
	var fur: StandardMaterial3D = mat(Color("f08a24"))
	var cream: StandardMaterial3D = mat(Color("fff1d6"))
	var stripe: StandardMaterial3D = mat(Color("b8561a"))
	var pink: StandardMaterial3D = mat(Color("ff9db1"))
	var dark: StandardMaterial3D = mat(Color("1b1b24"), 0.4)
	var green: StandardMaterial3D = mat(Color("8be04e"), 0.3)
	var body: Node3D = _pivot(self, "body", Vector3(0, 0.3, 0))
	_mesh(body, "torso", _capsule(0.2, 0.7), fur, Vector3(0, 0, 0), Vector3(90, 0, 0))
	_mesh(body, "belly", _sphere(0.17), cream, Vector3(0, -0.07, 0.02), Vector3.ZERO, Vector3(0.95, 0.75, 1.9))
	for i: int in 3: # tabby stripes across the back
		_mesh(body, "stripe%d" % i, _box(0.26, 0.03, 0.05), stripe, Vector3(0, 0.185 - absf(i - 1) * 0.02, -0.14 + i * 0.14))
	var head: Node3D = _pivot(body, "head", Vector3(0, 0.12, -0.42))
	_mesh(head, "skull", _sphere(0.17), fur, Vector3.ZERO, Vector3.ZERO, Vector3(1.08, 0.92, 0.95))
	_mesh(head, "muzzle", _sphere(0.075), cream, Vector3(0, -0.05, -0.13), Vector3.ZERO, Vector3(1.2, 0.8, 0.8))
	_mesh(head, "nose", _sphere(0.025), pink, Vector3(0, -0.02, -0.19))
	for s: int in [-1, 1]:
		var side: String = "l" if s < 0 else "r"
		_mesh(head, "ear_" + side, _prism(0.12, 0.15, 0.04), fur, Vector3(0.11 * s, 0.17, 0.0), Vector3(0, 0, -12.0 * s))
		_mesh(head, "ear_in_" + side, _prism(0.07, 0.09, 0.02), pink, Vector3(0.11 * s, 0.16, -0.025), Vector3(0, 0, -12.0 * s))
		_mesh(head, "eye_" + side, _sphere(0.04), green, Vector3(0.075 * s, 0.03, -0.14), Vector3.ZERO, Vector3(1, 1.2, 0.6))
		_mesh(head, "pupil_" + side, _box(0.012, 0.05, 0.01), dark, Vector3(0.075 * s, 0.03, -0.167))
		for k: int in 2:
			_mesh(head, "whisker_%s%d" % [side, k], _box(0.16, 0.004, 0.004), cream, Vector3(0.14 * s, -0.045 - k * 0.025, -0.15), Vector3(0, -8.0 * s, (k * 2 - 1) * 8.0))
	for i: int in 4:
		var px: float = 0.12 if i % 2 == 0 else -0.12
		var pz: float = -0.22 if i < 2 else 0.2
		var leg: Node3D = _pivot(self, "leg%d" % i, Vector3(px, 0.2, pz))
		_mesh(leg, "paw%d" % i, _capsule(0.055, 0.22), fur, Vector3(0, -0.09, 0))
		_mesh(leg, "sock%d" % i, _sphere(0.065), cream, Vector3(0, -0.18, -0.01), Vector3.ZERO, Vector3(1, 0.6, 1.3))
	var tail: Node3D = _pivot(body, "tail", Vector3(0, 0.03, 0.4))
	_mesh(tail, "tail_a", _capsule(0.045, 0.36), fur, Vector3(0, 0.17, 0))
	var tail_tip: Node3D = _pivot(tail, "tail_tip", Vector3(0, 0.34, 0))
	_mesh(tail_tip, "tail_b", _capsule(0.04, 0.3), stripe, Vector3(0, 0.14, 0))
	_mesh(tail_tip, "tail_end", _sphere(0.048), cream, Vector3(0, 0.3, 0))
	_add_zzz(0.9)


func _build_goldfish() -> void:
	var rubber: StandardMaterial3D = mat(Color("2b2d42"), 0.9)
	var chrome: StandardMaterial3D = mat(Color("c9ced6"), 0.3, 0.8)
	var red: StandardMaterial3D = mat(Color("e63946"))
	var orange: StandardMaterial3D = mat(Color("ff7a1a"), 0.35)
	var fin: StandardMaterial3D = mat(Color("ffb347"), 0.5)
	var white: StandardMaterial3D = mat(Color("ffffff"), 0.3)
	var dark: StandardMaterial3D = mat(Color("101018"), 0.3)
	# Cart: a tray on four wheels with a little axle bar.
	_mesh(self, "tray", _cyl(0.4, 0.42, 0.07), red, Vector3(0, 0.19, 0))
	for i: int in 4:
		var wx: float = 0.3 if i % 2 == 0 else -0.3
		var wz: float = -0.28 if i < 2 else 0.28
		var wheel: Node3D = _pivot(self, "wheel%d" % i, Vector3(wx, 0.12, wz))
		_mesh(wheel, "tyre%d" % i, _cyl(0.12, 0.12, 0.07), rubber, Vector3.ZERO, Vector3(0, 0, 90))
		_mesh(wheel, "hub%d" % i, _cyl(0.05, 0.05, 0.08), chrome, Vector3.ZERO, Vector3(0, 0, 90))
	var bowl: Node3D = _pivot(self, "bowl", Vector3(0, 0.62, 0))
	_mesh(bowl, "glass", _sphere(0.42), glass_mat(Color(0.75, 0.92, 1.0, 0.22)))
	_mesh(bowl, "water", _sphere(0.36), glass_mat(Color(0.25, 0.65, 1.0, 0.45)), Vector3(0, -0.04, 0), Vector3.ZERO, Vector3(1, 0.86, 1))
	_mesh(bowl, "rim", _cyl(0.3, 0.3, 0.025), glass_mat(Color(0.9, 0.97, 1.0, 0.5)), Vector3(0, 0.38, 0))
	_mesh(bowl, "pebbles", _sphere(0.12), mat(Color("6dd3c6")), Vector3(0.1, -0.33, 0.05), Vector3.ZERO, Vector3(1.5, 0.35, 1.3))
	var fish: Node3D = _pivot(bowl, "fish", Vector3(0, -0.02, 0))
	_mesh(fish, "fish_body", _sphere(0.11), orange, Vector3.ZERO, Vector3.ZERO, Vector3(0.75, 0.9, 1.35))
	_mesh(fish, "fish_belly", _sphere(0.08), fin, Vector3(0, -0.04, -0.02), Vector3.ZERO, Vector3(0.7, 0.6, 1.3))
	var tail: Node3D = _pivot(fish, "fish_tail", Vector3(0, 0, 0.14))
	_mesh(tail, "tail_fin", _prism(0.15, 0.17, 0.015), fin, Vector3(0, 0, 0.07), Vector3(90, 0, 0))
	_mesh(fish, "fin_top", _prism(0.08, 0.08, 0.012), fin, Vector3(0, 0.1, 0.0), Vector3(0, 90, 0))
	for s: int in [-1, 1]:
		var side: String = "l" if s < 0 else "r"
		_mesh(fish, "fish_eye_" + side, _sphere(0.032), white, Vector3(0.065 * s, 0.035, -0.12))
		_mesh(fish, "fish_pupil_" + side, _sphere(0.016), dark, Vector3(0.075 * s, 0.035, -0.145))
		_mesh(fish, "fish_fin_" + side, _prism(0.07, 0.06, 0.01), fin, Vector3(0.09 * s, -0.03, -0.02), Vector3(0, 0, 70 * s))
	_mesh(fish, "fish_lips", _sphere(0.02), red, Vector3(0, -0.01, -0.15), Vector3.ZERO, Vector3(1.4, 0.8, 0.8))
	var bubbles: Node3D = _pivot(bowl, "bubbles", Vector3(0, 0.1, -0.1))
	for i: int in 3:
		_mesh(bubbles, "bubble%d" % i, _sphere(0.02 + i * 0.008), glass_mat(Color(1, 1, 1, 0.55)), Vector3(i * 0.02, i * 0.1, 0))
	_add_zzz(1.4)


func _build_vacuum() -> void:
	var shell: StandardMaterial3D = mat(Color("3a3f4d"), 0.35, 0.3)
	var top: StandardMaterial3D = mat(Color("e7ecf2"), 0.25, 0.1)
	var bumper: StandardMaterial3D = mat(Color("ffb703"), 0.6)
	var dark: StandardMaterial3D = mat(Color("121217"), 0.4)
	var led: StandardMaterial3D = mat(Color("52ff8a"), 0.2)
	led.emission_enabled = true
	led.emission = Color("52ff8a")
	var body: Node3D = _pivot(self, "body", Vector3(0, 0.0, 0))
	_mesh(body, "disc", _cyl(0.33, 0.35, 0.14, 32), shell, Vector3(0, 0.12, 0))
	_mesh(body, "lid", _cyl(0.3, 0.32, 0.03, 32), top, Vector3(0, 0.2, 0))
	var ring: TorusMesh = TorusMesh.new()
	ring.inner_radius = 0.325
	ring.outer_radius = 0.37
	ring.rings = 32
	ring.ring_segments = 8
	_mesh(body, "bumper", ring, bumper, Vector3(0, 0.1, 0), Vector3.ZERO, Vector3(1, 1.7, 1))
	_mesh(body, "button", _cyl(0.07, 0.07, 0.02, 20), dark, Vector3(0, 0.222, 0.1))
	_mesh(body, "led", _sphere(0.016), led, Vector3(0.1, 0.236, 0.1))
	_mesh(body, "lidar", _cyl(0.05, 0.05, 0.05, 18), dark, Vector3(0, 0.24, 0.2))
	_mesh(body, "eye_l", _sphere(0.06), mat(Color("ffffff"), 0.2), Vector3(-0.11, 0.215, -0.14), Vector3.ZERO, Vector3(1, 0.5, 1))
	_mesh(body, "eye_r", _sphere(0.06), mat(Color("ffffff"), 0.2), Vector3(0.11, 0.215, -0.14), Vector3.ZERO, Vector3(1, 0.5, 1))
	_mesh(body, "pupil_l", _sphere(0.028), dark, Vector3(-0.11, 0.23, -0.16), Vector3.ZERO, Vector3(1, 0.5, 1))
	_mesh(body, "pupil_r", _sphere(0.028), dark, Vector3(0.11, 0.23, -0.16), Vector3.ZERO, Vector3(1, 0.5, 1))
	var brush: Node3D = _pivot(body, "brush", Vector3(0.0, 0.05, -0.3))
	_mesh(brush, "brush_hub", _cyl(0.025, 0.025, 0.06), dark, Vector3.ZERO)
	for i: int in 3:
		_mesh(brush, "bristle%d" % i, _box(0.15, 0.01, 0.015), bumper, Vector3.ZERO, Vector3(0, i * 60.0, 0))
	for s: int in [-1, 1]:
		_mesh(body, "wheel_" + ("l" if s < 0 else "r"), _cyl(0.07, 0.07, 0.05), dark, Vector3(0.3 * s, 0.07, 0.05), Vector3(0, 0, 90))
	var tray: Node3D = _pivot(body, "carry_tray", Vector3(0, 0.27, 0.0))
	_mesh(tray, "tray_pad", _cyl(0.2, 0.2, 0.012), top, Vector3.ZERO)
	_add_zzz(0.7)


# --- animation -----------------------------------------------------------------

## Ability animation: swat paw, splash flip, carry grab.
func play_act() -> void:
	_act_t = 0.45


func bump() -> void:
	_bump_t = 0.3


func _process(delta: float) -> void:
	_t += delta
	_act_t = maxf(_act_t - delta, 0.0)
	_bump_t = maxf(_bump_t - delta, 0.0)
	var moving: float = clampf(speed / 4.0, 0.0, 1.5)
	match pet_id:
		&"cat":
			_anim_cat(moving, delta)
		&"goldfish":
			_anim_fish(moving, delta)
		&"robot_vacuum":
			_anim_vacuum(moving, delta)
		_:
			pass


func _anim_cat(moving: float, delta: float) -> void:
	var body: Node3D = parts.get("body") as Node3D
	if body == null:
		return
	var curl: float = 1.0 if asleep else 0.0
	body.scale = body.scale.lerp(Vector3(1.0, 1.0 - 0.35 * curl, 1.0 - 0.15 * curl), 1.0 - exp(-8.0 * delta))
	body.position.y = lerpf(body.position.y, 0.3 - 0.09 * curl, 1.0 - exp(-8.0 * delta)) + sin(_t * 12.0) * 0.012 * moving * (0.0 if airborne else 1.0)
	var tail: Node3D = parts["tail"] as Node3D
	tail.rotation = Vector3((1.35 if asleep else 0.55 + moving * 0.35), 0.0, sin(_t * (2.5 + moving * 4.0)) * (0.3 + 0.12 * moving))
	(parts["tail_tip"] as Node3D).rotation.x = (0.5 if asleep else -0.7) + sin(_t * 4.0 + 1.0) * 0.2
	for i: int in 4:
		var leg: Node3D = parts["leg%d" % i] as Node3D
		var phase: float = _t * 14.0 + (0.0 if i == 0 or i == 3 else PI)
		leg.rotation.x = sin(phase) * 0.7 * moving if not airborne else (-0.6 if i < 2 else 0.6)
	var head: Node3D = parts["head"] as Node3D
	head.rotation.x = -0.25 if _act_t > 0.0 else sin(_t * 1.7) * 0.03
	head.rotation.z = sin(_t * 0.9) * 0.04
	if _act_t > 0.0: # swat: the front-left paw whips forward
		(parts["leg0"] as Node3D).rotation.x = -1.4 * sin(_act_t / 0.45 * PI)
	var puff: float = 1.4 if _bump_t > 0.0 else 1.0
	(parts["tail_a"] as Node3D).scale = Vector3(puff, 1.0, puff)


func _anim_fish(moving: float, delta: float) -> void:
	_wheel_spin += speed * delta / 0.12
	for i: int in 4:
		(parts["wheel%d" % i] as Node3D).rotation.x = _wheel_spin
	var bowl: Node3D = parts["bowl"] as Node3D
	var slosh: float = sin(_t * 3.0) * 0.02 * (1.0 + moving)
	bowl.rotation.z = lerpf(bowl.rotation.z, slosh, 1.0 - exp(-6.0 * delta))
	bowl.position.y = 0.62 + (0.07 * sin(_act_t / 0.45 * PI) if _act_t > 0.0 else 0.0)
	var water: Node3D = parts["water"] as Node3D
	water.rotation.z = -slosh * 2.5
	var fish: Node3D = parts["fish"] as Node3D
	fish.rotation.y = sin(_t * 1.4) * 0.5
	fish.rotation.z = (_act_t / 0.45) * 2.5 if _act_t > 0.0 else 0.0 # flips on a splash
	fish.position.y = -0.02 + (0.2 * sin(_act_t / 0.45 * PI) if _act_t > 0.0 else sin(_t * 2.0) * 0.012)
	(parts["fish_tail"] as Node3D).rotation.y = sin(_t * (6.0 + moving * 6.0)) * 0.6
	var bubbles: Node3D = parts["bubbles"] as Node3D
	for i: int in bubbles.get_child_count():
		var b: Node3D = bubbles.get_child(i) as Node3D
		b.position.y = fmod(_t * 0.25 + i * 0.13, 0.5)
		b.position.x = sin(_t * 2.0 + i) * 0.03


func _anim_vacuum(moving: float, delta: float) -> void:
	var body: Node3D = parts["body"] as Node3D
	var wob: float = 0.0
	if _bump_t > 0.0:
		wob = sin(_bump_t * 50.0) * 0.06 * (_bump_t / 0.3)
	body.rotation.z = wob
	body.rotation.x = -0.02 * moving
	body.position.y = (0.012 * sin(_t * 30.0) * moving)
	(parts["brush"] as Node3D).rotation.y += delta * (4.0 + moving * 14.0)
	var led_mat: StandardMaterial3D = (parts["led"] as MeshInstance3D).material_override as StandardMaterial3D
	var on: bool = fmod(_t, 1.2) < 0.6 or carrying
	led_mat.emission_energy_multiplier = 1.6 if on else 0.15
	(parts["lidar"] as Node3D).rotation.y += delta * 3.0
	var lid: Node3D = parts["lid"] as Node3D
	lid.position.y = 0.2 + (0.04 * sin(_act_t / 0.45 * PI) if _act_t > 0.0 else 0.0)
