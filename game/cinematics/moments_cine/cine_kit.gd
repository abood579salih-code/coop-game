class_name CineKit
extends RefCounted
## Shared toolbox for the signature cinematics (res://cinematics/moments_cine).
##  - camera maths (look, orbit, shake, whip) and Tween wrappers of the same moves for use on any Camera3D
##  - TimeScale: Engine.time_scale with a guaranteed restore (release, exit tree, delete)
##  - Letterbox: CanvasLayer bars that slide in/out, optional film grain
##  - cheap set-dressing: additive light beams, soft billboards, Swarm (closed-form particles: no physics, no GPU sim,
##    fully a function of time so every shot can be scrubbed and re-shot deterministically)
##  - Actor: one of the four crew GLBs posed from its own clips by time

const CREW: Array[String] = [
	"res://assets/models/crew/showoff.glb", "res://assets/models/crew/heavy.glb",
	"res://assets/models/crew/menace.glb", "res://assets/models/crew/professional.glb",
]
const CREW_COLORS: Array[Color] = [Color("e63946"), Color("f5b800"), Color("3a86ff"), Color("52b788")]
const GOLD: Color = Color(1.0, 0.80, 0.42)
const SODIUM: Color = Color(1.0, 0.68, 0.32)
const MOON: Color = Color(0.60, 0.72, 1.0)
const RED: Color = Color(1.0, 0.14, 0.10)

# ------------------------------------------------------------------------------------------------ maths

## 0..1 progress of t inside [a, b].
static func seg(t: float, a: float, b: float) -> float:
	return clampf((t - a) / maxf(b - a, 0.0001), 0.0, 1.0)

static func smooth(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)

static func ease_out(x: float, power: float = 3.0) -> float:
	return 1.0 - pow(1.0 - clampf(x, 0.0, 1.0), power)

static func ease_in(x: float, power: float = 3.0) -> float:
	return pow(clampf(x, 0.0, 1.0), power)

## Whip-pan curve: slow, very fast through the middle, slow.
static func whip(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * x * x * (x * (x * 6.0 - 15.0) + 10.0)

## Overshoot-and-settle (landing squash, door clunk). 0 -> 1 with a damped wobble.
static func spring(x: float, wobbles: float = 2.5, damping: float = 5.0) -> float:
	x = clampf(x, 0.0, 1.0)
	return 1.0 - exp(-damping * x) * cos(x * wobbles * TAU) * (1.0 - x)

## A 0 -> 1 -> 0 bump centred on `at` with half-width `w`.
static func pulse(t: float, at: float, w: float) -> float:
	return smooth(1.0 - absf(t - at) / maxf(w, 0.0001))

static func orbit(center: Vector3, radius: float, height: float, angle: float) -> Vector3:
	return center + Vector3(sin(angle) * radius, height, cos(angle) * radius)

## Deterministic handheld / rumble offset (no RNG: the same t always gives the same frame).
static func shake(t: float, amp: float, freq: float = 17.0) -> Vector3:
	return Vector3(
		sin(t * freq * 1.00 + 0.3) + 0.5 * sin(t * freq * 2.31 + 1.7),
		sin(t * freq * 1.37 + 2.1) + 0.5 * sin(t * freq * 2.93 + 0.4),
		sin(t * freq * 0.83 + 4.2)) * amp * 0.6

static func look(cam: Camera3D, pos: Vector3, target: Vector3, roll_deg: float = 0.0, fov: float = -1.0) -> void:
	if pos.distance_squared_to(target) < 0.0001:
		target = pos + Vector3.FORWARD
	var up: Vector3 = Vector3.UP if absf((target - pos).normalized().dot(Vector3.UP)) < 0.995 else Vector3.BACK
	cam.set_meta(&"cine_target", target) # CineMoment pulls the lens along pos -> target when something solid is in the way
	cam.transform = Transform3D(Basis.IDENTITY, pos).looking_at(target, up)
	if roll_deg != 0.0:
		cam.rotate_object_local(Vector3.BACK, deg_to_rad(roll_deg))
	if fov > 0.0:
		cam.fov = fov

static func to_xform(v: Variant) -> Transform3D:
	if v is Node3D:
		return (v as Node3D).global_transform
	if v is Transform3D:
		return v
	if v is Vector3:
		return Transform3D(Basis.IDENTITY, v)
	return Transform3D.IDENTITY

# ------------------------------------------------------------------------------------------------ camera tweens
# For gameplay code that wants one move on its own camera. All positions are in the camera parent's space.

## Camera safety. Pulls `desired` back along the line target -> desired so the lens never ends up inside level collision
## (a ray plus three offset rays, `margin` metres of air) and never inside one of the `avoid` AABBs (world space: the van, the crew).
## `ignore` holds CollisionObject3D / RID to leave out of the queries. `world` null = no physics test (AABBs only).
## Everything is in world space. The camera ends at least `min_dist` from the target unless the target itself is boxed in.
static func safe_camera_pos(target: Vector3, desired: Vector3, ignore: Array = [], world: World3D = null, avoid: Array = [], margin: float = 0.4, min_dist: float = 0.35) -> Vector3:
	var dir: Vector3 = desired - target
	var dist: float = dir.length()
	if dist < 0.01:
		return desired
	dir /= dist
	var pos: Vector3 = desired
	for a: Variant in avoid:
		var box: AABB = (a as AABB).grow(0.3)
		if not box.has_point(pos):
			continue
		if box.has_point(target):
			pos = target + dir * (_aabb_exit(box, target, dir) + 0.05) # target inside the box: slide outwards instead
		else:
			var hit: Variant = box.intersects_ray(target, dir)
			if hit != null:
				pos = (hit as Vector3) - dir * 0.05
	if world == null:
		return pos
	var space: PhysicsDirectSpaceState3D = world.direct_space_state
	if space == null:
		return pos
	var ex: Array[RID] = []
	for n: Variant in ignore:
		if n is CollisionObject3D:
			ex.append((n as CollisionObject3D).get_rid())
		elif n is RID:
			ex.append(n as RID)
	var rq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(target, pos + dir * margin)
	rq.exclude = ex
	var rh: Dictionary = space.intersect_ray(rq)
	if not rh.is_empty():
		pos = target + dir * maxf(target.distance_to(rh["position"] as Vector3) - margin, minf(min_dist, dist))
	# three more rays offset sideways and up (not down: a lens a hand above the road must not be pushed off it)
	var side: Vector3 = dir.cross(Vector3.UP)
	side = side.normalized() * 0.3 if side.length() > 0.001 else Vector3.RIGHT * 0.3
	var shortest: float = target.distance_to(pos)
	for off: Vector3 in [side, -side, Vector3(0, 0.3, 0)]:
		var r2: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(target + off, pos + off + dir * margin)
		r2.exclude = ex
		var h2: Dictionary = space.intersect_ray(r2)
		if not h2.is_empty():
			shortest = minf(shortest, maxf(target.distance_to(h2["position"] as Vector3) - margin, minf(min_dist, dist)))
	pos = target + dir * shortest
	return pos


static func _aabb_exit(a: AABB, o: Vector3, d: Vector3) -> float:
	var tmax: float = INF
	for i: int in 3:
		if absf(d[i]) < 0.000001:
			continue
		tmax = minf(tmax, maxf((a.position[i] - o[i]) / d[i], (a.end[i] - o[i]) / d[i]))
	return 0.0 if tmax == INF else maxf(tmax, 0.0)


## World-space AABB of the given meshes (their own AABB pushed through their global transforms).
static func meshes_aabb(meshes: Array) -> AABB:
	var out: AABB
	var first: bool = true
	for m: Variant in meshes:
		var mi: MeshInstance3D = m as MeshInstance3D
		if mi == null or not mi.is_inside_tree():
			continue
		var b: AABB = mi.get_aabb()
		var xf: Transform3D = mi.global_transform
		for i: int in 8:
			var p: Vector3 = xf * b.get_endpoint(i)
			if first:
				out = AABB(p, Vector3.ZERO)
				first = false
			else:
				out = out.expand(p)
	return out


## Conservative world AABB of a crew actor (about 0.9 m wide, 1.9 m tall, follows its scale).
static func actor_aabb(a: Node3D, half: float = 0.45, tall: float = 1.9) -> AABB:
	var s: Vector3 = a.scale.abs()
	return AABB(a.global_position - Vector3(half * s.x, 0.0, half * s.z), Vector3(half * 2.0 * s.x, tall * s.y, half * 2.0 * s.z))


static func dolly(cam: Camera3D, to_pos: Vector3, look_target: Vector3, dur: float) -> Tween:
	var from: Vector3 = cam.position
	var tw: Tween = cam.create_tween()
	tw.tween_method(func(k: float) -> void: look(cam, from.lerp(to_pos, smooth(k)), look_target), 0.0, 1.0, dur)
	return tw

static func orbit_tween(cam: Camera3D, center: Vector3, radius: float, height: float, from_angle: float, to_angle: float, dur: float) -> Tween:
	var tw: Tween = cam.create_tween()
	tw.tween_method(func(k: float) -> void:
		look(cam, orbit(center, radius, height, lerpf(from_angle, to_angle, smooth(k))), center), 0.0, 1.0, dur)
	return tw

## Rumble on top of wherever the camera is (uses h/v offset, so it never fights position tweens).
static func shake_tween(cam: Camera3D, amp: float, dur: float) -> Tween:
	var tw: Tween = cam.create_tween()
	tw.tween_method(func(k: float) -> void:
		var o: Vector3 = shake(k * dur, amp * (1.0 - k))
		cam.h_offset = o.x
		cam.v_offset = o.y, 0.0, 1.0, dur)
	return tw

static func whip_tween(cam: Camera3D, yaw_delta: float, dur: float = 0.25) -> Tween:
	var from: float = cam.rotation.y
	var tw: Tween = cam.create_tween()
	tw.tween_method(func(k: float) -> void: cam.rotation.y = from + yaw_delta * whip(k), 0.0, 1.0, dur)
	return tw

# ------------------------------------------------------------------------------------------------ time scale

## Engine.time_scale that cannot leak: restores on release(), when it leaves the tree and when it is deleted.
## Several holders may overlap; the original value comes back when the last one lets go.
class TimeScale extends Node:
	static var _base: float = 1.0
	static var _holders: int = 0
	var held: bool = false

	func set_scale(v: float) -> void:
		if not held:
			if _holders == 0:
				_base = Engine.time_scale
			_holders += 1
			held = true
		Engine.time_scale = clampf(v, 0.02, 4.0)

	func release() -> void:
		if not held:
			return
		held = false
		_holders = maxi(_holders - 1, 0)
		if _holders == 0:
			Engine.time_scale = _base

	func _exit_tree() -> void:
		release()

	func _notification(what: int) -> void:
		if what == NOTIFICATION_PREDELETE:
			release()

# ------------------------------------------------------------------------------------------------ letterbox

const GRAIN_SHADER: String = "shader_type canvas_item;
uniform float strength = 0.05;
uniform float seed = 0.0;
float h(vec2 p){ return fract(sin(dot(p, vec2(12.9898, 78.233)) + seed) * 43758.5453); }
void fragment(){
	float n = h(floor(FRAGCOORD.xy * 0.75)) - 0.5;
	vec2 q = UV - 0.5;
	float vig = smoothstep(0.35, 0.95, dot(q, q) * 2.0);
	COLOR = vec4(vec3(0.5 + n) * (1.0 - vig), abs(n) * strength * 2.0 + vig * 0.55);
}"

## Cinema bars. `amount` 0 = hidden, 1 = fully in. Draws no text: captions are the cinematic's `caption` signal.
class Letterbox extends CanvasLayer:
	var amount: float = 0.0: set = set_amount
	var bar_ratio: float = 0.105 ## each bar's share of the screen height at amount 1 (about 2.39:1 on 16:9)
	var _top: ColorRect
	var _bottom: ColorRect
	var _grain: ColorRect
	var _flash: ColorRect
	## Full-screen white-out, 0..1 (lens flash on impacts). Sits under the bars.
	var flash: float = 0.0: set = set_flash
	var _tw: Tween

	func _init() -> void:
		layer = 40
		_top = ColorRect.new()
		_bottom = ColorRect.new()
		for r: ColorRect in [_top, _bottom]:
			r.color = Color.BLACK
			r.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(r)

	func _ready() -> void:
		get_viewport().size_changed.connect(_layout)
		_layout()

	func set_amount(v: float) -> void:
		amount = clampf(v, 0.0, 1.0)
		_layout()

	## Film grain + soft vignette over the picture (under the bars). Off by default.
	func set_grain(on: bool, strength: float = 0.05) -> void:
		if on and _grain == null:
			_grain = ColorRect.new()
			_grain.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_grain.set_anchors_preset(Control.PRESET_FULL_RECT)
			var sh: Shader = Shader.new()
			sh.code = CineKit.GRAIN_SHADER
			var m: ShaderMaterial = ShaderMaterial.new()
			m.shader = sh
			_grain.material = m
			add_child(_grain)
			move_child(_grain, 0)
		if _grain != null:
			_grain.visible = on
			(_grain.material as ShaderMaterial).set_shader_parameter("strength", strength)

	func set_grain_seed(s: float) -> void:
		if _grain != null:
			(_grain.material as ShaderMaterial).set_shader_parameter("seed", s)

	func set_flash(v: float) -> void:
		flash = clampf(v, 0.0, 1.0)
		if _flash == null and flash > 0.0:
			_flash = ColorRect.new()
			_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
			add_child(_flash)
			move_child(_flash, 0)
		if _flash != null:
			_flash.color = Color(1, 1, 1, flash)
			_flash.visible = flash > 0.001

	func slide_in(dur: float = 0.35) -> void:
		_slide(1.0, dur)

	func slide_out(dur: float = 0.35) -> void:
		_slide(0.0, dur)

	func _slide(to: float, dur: float) -> void:
		if _tw != null:
			_tw.kill()
		_tw = create_tween().set_ignore_time_scale(true)
		_tw.tween_property(self, "amount", to, dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	func _layout() -> void:
		if not is_inside_tree():
			return
		var s: Vector2 = get_viewport().get_visible_rect().size
		var h: float = ceilf(s.y * bar_ratio * amount)
		_top.position = Vector2.ZERO
		_top.size = Vector2(s.x, h)
		_bottom.position = Vector2(0.0, s.y - h)
		_bottom.size = Vector2(s.x, h)
		_top.visible = h > 0.0
		_bottom.visible = h > 0.0


## The cinematic's own title card (a big comic plate in the CAPERS theme: navy plate, gold border, Bangers title).
## The game's caption box is hidden during a cinematic, so this is the only text on screen. Driven by the clock.
class TitleCard extends CanvasLayer:
	var _plate: Control
	var _label: Label
	var y_frac: float = 0.77 ## vertical centre of the plate as a fraction of the viewport height

	func _init() -> void:
		layer = 42
		visible = false
		_plate = CineKit.PlatePanel.new()
		_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_plate)
		_label = Label.new()
		_label.theme_type_variation = &"TitleLabel"
		_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_label.add_theme_color_override("font_color", Color("fff3d6"))
		_label.add_theme_color_override("font_outline_color", Color("0f1a3a"))
		_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
		_label.add_theme_constant_override("outline_size", 14)
		_label.add_theme_constant_override("shadow_offset_x", 5)
		_label.add_theme_constant_override("shadow_offset_y", 6)
		add_child(_label)

	## age = seconds since the card was called, left = seconds until the cinematic ends.
	func update_card(text: String, age: float, left: float) -> void:
		var on: bool = age >= 0.0 and text != ""
		visible = on
		if not on:
			return
		var vp: Vector2 = get_viewport().get_visible_rect().size
		var pop: float = CineKit.spring(CineKit.seg(age, 0.0, 0.5), 1.4, 5.0)
		var fade: float = CineKit.smooth(CineKit.seg(left, 0.0, 0.3))
		var fs: int = int(vp.y * 0.14)
		_label.add_theme_font_size_override("font_size", fs)
		_label.text = text
		var sz: Vector2 = _label.get_minimum_size()
		var w: float = minf(sz.x + vp.y * 0.12, vp.x * 0.92)
		var h: float = vp.y * 0.2
		var c: Vector2 = Vector2(vp.x * 0.5, vp.y * y_frac) # lower third by default, clear of the cinema bars
		var k: float = lerpf(0.55, 1.0, pop)
		for n: Control in [_plate, _label]:
			n.size = Vector2(w, h)
			n.pivot_offset = n.size * 0.5
			n.position = c - n.size * 0.5
			n.scale = Vector2.ONE * k
			n.rotation = deg_to_rad(-2.5)
			n.modulate.a = clampf(pop * 1.5, 0.0, 1.0) * fade


## The slanted navy plate with a gold border and a red slash used by TitleCard.
class PlatePanel extends Control:
	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		var sk: float = h * 0.22
		var pts: PackedVector2Array = PackedVector2Array([Vector2(sk, 0), Vector2(w, 0), Vector2(w - sk, h), Vector2(0, h)])
		var shadow: PackedVector2Array = PackedVector2Array()
		for p: Vector2 in pts:
			shadow.append(p + Vector2(10, 12))
		draw_colored_polygon(shadow, Color(0, 0, 0, 0.55))
		draw_colored_polygon(pts, Color("0f1a3a"))
		draw_colored_polygon(PackedVector2Array([Vector2(sk, 0), Vector2(sk + w * 0.035, 0), Vector2(w * 0.035, h), Vector2(0, h)]), Color("e63946"))
		var closed: PackedVector2Array = pts.duplicate()
		closed.append(pts[0])
		draw_polyline(closed, Color("f5b800"), 7.0, true)


## Hides the in-game UI for the length of a cinematic and puts it back (also when freed or skipped): every CanvasLayer
## below the pause menu (layer < 35: HUD, prompts, caption box, waypoint and nameplates, level HUDs) except the
## cinematic's own layers, the fade and the front end. Restores each layer to the state it was found in.
class UiHider extends Node:
	var _layers: Array[CanvasLayer] = []

	func hide_ui(owner_node: Node) -> void:
		restore()
		for n: Node in owner_node.get_tree().root.find_children("*", "CanvasLayer", true, false):
			var l: CanvasLayer = n as CanvasLayer
			if l.layer >= 35 or not l.visible or owner_node.is_ancestor_of(l) or l is Fade or _in_front_end(l):
				continue
			l.visible = false
			_layers.append(l)

	func restore() -> void:
		for l: CanvasLayer in _layers:
			if is_instance_valid(l):
				l.visible = true
		_layers.clear()

	func _in_front_end(n: Node) -> bool:
		var p: Node = n.get_parent()
		while p != null:
			if p is FrontEndFlow:
				return true
			p = p.get_parent()
		return false

	func _exit_tree() -> void:
		restore()

# ------------------------------------------------------------------------------------------------ materials

static var _res: Dictionary = {}

static func soft_dot() -> Texture2D:
	if not _res.has("dot"):
		var g: Gradient = Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.45, Color(1, 1, 1, 0.45))
		var t: GradientTexture2D = GradientTexture2D.new()
		t.gradient = g
		t.width = 64
		t.height = 64
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(0.5, 0.0)
		_res["dot"] = t
	return _res["dot"]

## Soft vertical streak (bright in the middle, fading at both ends and to the sides) for rain.
static func streak_tex() -> Texture2D:
	if not _res.has("streak"):
		var img: Image = Image.create(8, 64, false, Image.FORMAT_RGBA8)
		for y: int in 64:
			for x: int in 8:
				var u: float = absf(x - 3.5) / 3.5
				var v: float = absf(y - 31.5) / 31.5
				var a: float = pow(maxf(1.0 - u, 0.0), 1.5) * pow(maxf(1.0 - v, 0.0), 0.9)
				img.set_pixel(x, y, Color(1, 1, 1, a))
		_res["streak"] = ImageTexture.create_from_image(img)
	return _res["streak"]

## Thin soft ring for rain splashes on wet ground.
static func splash_tex() -> Texture2D:
	if not _res.has("splash"):
		var img: Image = Image.create(64, 64, false, Image.FORMAT_RGBA8)
		for y: int in 64:
			for x: int in 64:
				var d: float = Vector2(x - 31.5, y - 31.5).length() / 31.5
				var a: float = exp(-pow((d - 0.82) / 0.1, 2.0)) * clampf((1.0 - d) * 6.0, 0.0, 1.0)
				img.set_pixel(x, y, Color(1, 1, 1, a))
		_res["splash"] = ImageTexture.create_from_image(img)
	return _res["splash"]

## Four-point glint for sparkle (a soft core with a thin cross flare).
static func star_tex() -> Texture2D:
	if not _res.has("star"):
		var img: Image = Image.create(64, 64, false, Image.FORMAT_RGBA8)
		for y: int in 64:
			for x: int in 64:
				var u: float = absf(x - 31.5) / 31.5
				var v: float = absf(y - 31.5) / 31.5
				var core: float = exp(-(u * u + v * v) * 60.0)
				var flare: float = exp(-v * 30.0) * pow(maxf(1.0 - u, 0.0), 2.5) + exp(-u * 30.0) * pow(maxf(1.0 - v, 0.0), 2.5)
				img.set_pixel(x, y, Color(1, 1, 1, clampf(core + flare * 0.8, 0.0, 1.0)))
		_res["star"] = ImageTexture.create_from_image(img)
	return _res["star"]

static func star_mat() -> StandardMaterial3D:
	if not _res.has("starmat"):
		var m: StandardMaterial3D = billboard_mat(true).duplicate() as StandardMaterial3D
		m.albedo_texture = star_tex()
		_res["starmat"] = m
	return _res["starmat"]

## Unshaded soft billboard. additive = light (sparkle, flash), otherwise alpha (dust, smoke).
static func billboard_mat(additive: bool, soft: bool = true) -> StandardMaterial3D:
	var key: String = "bb%d%d" % [int(additive), int(soft)]
	if not _res.has(key):
		var m: StandardMaterial3D = StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if additive else BaseMaterial3D.BLEND_MODE_MIX
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.billboard_keep_scale = true
		m.vertex_color_use_as_albedo = true
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.disable_receive_shadows = true
		if soft:
			m.albedo_texture = soft_dot()
		_res[key] = m
	return _res[key]

static func glow_mat(c: Color, energy: float = 2.0) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = energy
	return m

static func flat_mat(c: Color, rough: float = 0.8, metallic: float = 0.0) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metallic
	return m

## Environment material from the art library when it is available (it needs the Gfx autoload), else a flat stand-in.
static func art(mat_name: String, fallback: Color = Color(0.4, 0.4, 0.45)) -> Material:
	if Engine.get_main_loop() is SceneTree and (Engine.get_main_loop() as SceneTree).root.has_node("Gfx"):
		var m: Material = ArtMats.get_mat(mat_name)
		if m != null:
			return m
	return flat_mat(fallback)

static func box(parent: Node, size: Vector3, pos: Vector3, mat: Material, shadows: bool = false) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

static func prop(parent: Node, kind: String, variant: int, pos: Vector3, yaw: float = 0.0, shadows: bool = false) -> MeshInstance3D:
	var mi: MeshInstance3D = PropFactory.instance(kind, variant, 0.0, shadows)
	mi.position = pos
	mi.rotation.y = yaw
	parent.add_child(mi)
	return mi

## A soft pool of light lying on the ground: fake wet-road reflection / light spill (additive, no light cost).
static func ground_glow(parent: Node, pos: Vector3, size: Vector2, c: Color) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var q: PlaneMesh = PlaneMesh.new()
	q.size = size
	mi.mesh = q
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture = soft_dot()
	m.albedo_color = c
	mi.material_override = m
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

static func billboard(parent: Node, size: float, c: Color, pos: Vector3, additive: bool = true) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var q: QuadMesh = QuadMesh.new()
	q.size = Vector2.ONE * size
	mi.mesh = q
	var m: StandardMaterial3D = billboard_mat(additive).duplicate() as StandardMaterial3D
	m.vertex_color_use_as_albedo = false
	m.albedo_color = c
	mi.material_override = m
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

const RING_SHADER: String = "shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 tint : source_color = vec4(1.0);
uniform float radius = 0.5;
uniform float width = 0.08;
uniform float power = 1.0;
void fragment(){
	float d = length(UV - 0.5) * 2.0;
	float ring = smoothstep(width, 0.0, abs(d - radius)) + 0.25 * smoothstep(width * 4.0, 0.0, abs(d - radius));
	ALBEDO = tint.rgb;
	ALPHA = clamp(ring * power * tint.a, 0.0, 1.0);
}"

## Shockwave ring on a quad (size = diameter at radius 1). Drive it with ring_set(radius 0..1, power).
static func ring(parent: Node, size: float, c: Color, billboard_it: bool = false) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var q: QuadMesh = QuadMesh.new()
	q.size = Vector2.ONE * size
	mi.mesh = q
	if not _res.has("ring"):
		var sh: Shader = Shader.new()
		sh.code = RING_SHADER
		_res["ring"] = sh
		var shb: Shader = Shader.new()
		shb.code = RING_SHADER.replace("void fragment(){", "void vertex(){ MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]); }\nvoid fragment(){")
		_res["ring_bb"] = shb
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = _res["ring_bb"] if billboard_it else _res["ring"]
	m.set_shader_parameter("tint", c)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

static func ring_set(r: MeshInstance3D, radius: float, power: float, width: float = 0.08) -> void:
	var m: ShaderMaterial = r.material_override as ShaderMaterial
	m.set_shader_parameter("radius", radius)
	m.set_shader_parameter("power", power)
	m.set_shader_parameter("width", width)
	r.visible = power > 0.002

const BEAM_SHADER: String = "shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 tint : source_color = vec4(1.0);
uniform float power = 1.0;
uniform float streaks = 0.0;
uniform float drift = 0.0;
void fragment(){
	float along = pow(1.0 - UV.y, 1.6);
	float facing = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 1.5);
	float s = 1.0 - streaks * (0.5 + 0.5 * sin(UV.x * 37.0 + drift) * sin(UV.x * 11.0 - drift * 0.6));
	ALBEDO = tint.rgb;
	ALPHA = tint.a * power * along * facing * s;
}"

## A volumetric-looking light shaft without volumetric fog: an additive cone, bright at the source (local origin),
## pointing along local -Z and fading over `length`. Animate `set_instance_shader_parameter`-free: use beam_power().
static func beam(parent: Node, length: float, r0: float, r1: float, c: Color, streaks: float = 0.0) -> MeshInstance3D:
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = r0
	cm.bottom_radius = r1
	cm.height = length
	cm.radial_segments = 20
	cm.rings = 1
	cm.cap_top = false
	cm.cap_bottom = false
	var holder: MeshInstance3D = MeshInstance3D.new()
	holder.mesh = cm
	if not _res.has("beam"):
		var sh: Shader = Shader.new()
		sh.code = BEAM_SHADER
		_res["beam"] = sh
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = _res["beam"]
	m.set_shader_parameter("tint", c)
	m.set_shader_parameter("streaks", streaks)
	holder.material_override = m
	holder.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# cylinder axis is Y with its top at +Y: put the top at the origin and aim +Y down -Z.
	var pivot: Node3D = Node3D.new()
	parent.add_child(pivot)
	holder.rotation.x = PI * 0.5
	holder.position = Vector3(0, 0, -length * 0.5)
	pivot.add_child(holder)
	pivot.set_meta("beam", holder)
	return holder

static func beam_power(b: MeshInstance3D, power: float, drift: float = 0.0) -> void:
	var m: ShaderMaterial = b.material_override as ShaderMaterial
	m.set_shader_parameter("power", power)
	m.set_shader_parameter("drift", drift)

## The pivot Node3D of a beam (position / aim this one).
static func beam_pivot(b: MeshInstance3D) -> Node3D:
	return b.get_parent() as Node3D

static func spot(parent: Node, pos: Vector3, aim: Vector3, c: Color, energy: float, range_m: float, angle: float, shadow: bool = false) -> SpotLight3D:
	var l: SpotLight3D = SpotLight3D.new()
	l.light_color = c
	l.light_energy = energy
	l.spot_range = range_m
	l.spot_angle = angle
	l.spot_attenuation = 0.8
	l.shadow_enabled = shadow
	parent.add_child(l)
	aim_at(l, pos, aim)
	return l

## Local-space look-at (works before the node is in the tree and under moved parents).
static func aim_at(n: Node3D, pos: Vector3, aim: Vector3) -> void:
	n.position = pos
	if not pos.is_equal_approx(aim):
		n.transform = Transform3D(Basis.IDENTITY, pos).looking_at(aim, Vector3.UP if absf((aim - pos).normalized().y) < 0.99 else Vector3.BACK)

static func omni(parent: Node, pos: Vector3, c: Color, energy: float, range_m: float) -> OmniLight3D:
	var l: OmniLight3D = OmniLight3D.new()
	l.light_color = c
	l.light_energy = energy
	l.omni_range = range_m
	l.position = pos
	parent.add_child(l)
	return l

## A small self-contained look for the stand-alone stages (AgX, glow, depth fog; no volumetrics, no SSAO).
static func environment(top: Color, horizon: Color, ambient: Color, ambient_energy: float, fog: Color, fog_density: float, exposure: float = 1.15) -> Environment:
	var sky_mat: ProceduralSkyMaterial = ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = top
	sky_mat.sky_horizon_color = horizon
	sky_mat.ground_bottom_color = top.darkened(0.5)
	sky_mat.ground_horizon_color = horizon
	sky_mat.sky_curve = 0.12
	sky_mat.sun_angle_max = 6.0
	sky_mat.sun_curve = 0.08
	var sky: Sky = Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	var e: Environment = Environment.new()
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = ambient
	e.ambient_light_energy = ambient_energy
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.tonemap_exposure = exposure
	e.tonemap_white = 7.0
	e.glow_enabled = true
	e.glow_intensity = 0.9
	e.glow_bloom = 0.08
	e.glow_hdr_threshold = 1.1
	e.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	e.fog_enabled = true
	e.fog_light_color = fog
	e.fog_density = fog_density
	e.fog_sky_affect = 0.25
	return e

# ------------------------------------------------------------------------------------------------ swarm

## Closed-form particles in one MultiMesh draw call: each grain has an origin, a velocity, a birth time and a life,
## and evaluate(t) places all of them. No simulation state, so scrubbing backwards works and stills are deterministic.
class Swarm extends MultiMeshInstance3D:
	var gravity: Vector3 = Vector3.ZERO
	var drag: float = 0.0
	var floor_y: float = -1e9 ## grains never sink below this (debris comes to rest)
	var solid: bool = false ## true = opaque tumbling chunks (no fade), false = billboards that fade in and out
	var _o: PackedVector3Array = PackedVector3Array()
	var _v: PackedVector3Array = PackedVector3Array()
	var _time: PackedVector2Array = PackedVector2Array() # born, life
	var _size: PackedVector2Array = PackedVector2Array() # start, end
	var _col: PackedColorArray = PackedColorArray()
	var _spin: PackedVector3Array = PackedVector3Array()

	static func make(parent: Node, mesh: Mesh, mat: Material) -> Swarm:
		var s: Swarm = Swarm.new()
		s.multimesh = MultiMesh.new()
		s.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		s.multimesh.use_colors = true
		s.multimesh.mesh = mesh
		s.material_override = mat
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		s.custom_aabb = AABB(Vector3(-80, -10, -80), Vector3(160, 60, 160))
		RenderingServer.multimesh_set_physics_interpolated(s.multimesh.get_rid(), false)
		parent.add_child(s)
		return s

	## Soft billboards (dust, smoke, sparkle).
	static func puffs(parent: Node, additive: bool) -> Swarm:
		var q: QuadMesh = QuadMesh.new()
		return make(parent, q, CineKit.billboard_mat(additive))

	## Additive four-point glints (sparkle on gold, puddles, energy).
	static func stars(parent: Node) -> Swarm:
		var q: QuadMesh = QuadMesh.new()
		return make(parent, q, CineKit.star_mat())

	## Opaque chunks (rubble). `mat` should have vertex_color_use_as_albedo for per-chunk tint.
	static func chunks(parent: Node, mat: Material) -> Swarm:
		var b: BoxMesh = BoxMesh.new()
		var s: Swarm = make(parent, b, mat)
		s.solid = true
		return s

	func add(origin: Vector3, velocity: Vector3, born: float, life: float, size0: float, size1: float, col: Color, spin: Vector3 = Vector3.ZERO) -> void:
		_o.append(origin)
		_v.append(velocity)
		_time.append(Vector2(born, life))
		_size.append(Vector2(size0, size1))
		_col.append(col)
		_spin.append(spin)

	func evaluate(t: float) -> void:
		var mm: MultiMesh = multimesh
		var n: int = _o.size()
		if mm.instance_count != n:
			mm.instance_count = n
		for i: int in n:
			var a: float = t - _time[i].x
			var life: float = _time[i].y
			if a < 0.0 or (a > life and not solid):
				mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3(0, -1000, 0)))
				continue
			var k: float = clampf(a / life, 0.0, 1.0)
			var travel: float = a if drag <= 0.0 else (1.0 - exp(-drag * a)) / drag
			var p: Vector3 = _o[i] + _v[i] * travel + gravity * (0.5 * a * a)
			var rest: bool = p.y < floor_y
			if rest:
				p.y = floor_y
			var sz: float = lerpf(_size[i].x, _size[i].y, k)
			var basis: Basis = Basis.from_scale(Vector3.ONE * sz)
			var col: Color = _col[i]
			if solid:
				var sp: Vector3 = _spin[i] * (a if not rest else life * 0.5)
				basis = Basis.from_euler(sp) * Basis.from_scale(Vector3(sz, sz * 0.6, sz * 0.8))
			else:
				col.a *= CineKit.smooth(k / 0.15) * (1.0 - k) * (1.0 - k * 0.3)
			mm.set_instance_transform(i, Transform3D(basis, p))
			mm.set_instance_color(i, col)

## Hash in 0..1 from an integer seed (deterministic scatter without touching the global RNG).
static func rnd(i: int, salt: int = 0) -> float:
	var x: int = (i * 374761393 + salt * 668265263) & 0x7fffffff
	x = ((x ^ (x >> 13)) * 1274126177) & 0x7fffffff
	return float((x ^ (x >> 16)) & 0xffff) / 65535.0

static func rnd_dir(i: int, salt: int = 0) -> Vector3:
	var a: float = rnd(i, salt) * TAU
	var y: float = rnd(i, salt + 7) * 2.0 - 1.0
	var r: float = sqrt(maxf(1.0 - y * y, 0.0))
	return Vector3(cos(a) * r, y, sin(a) * r)

## Falling rain streaks around a point: one MultiMesh, wraps forever, a function of time.
class Rain extends MultiMeshInstance3D:
	var area: Vector3 = Vector3(26, 11, 20)
	var speed: float = 17.0
	var count: int = 260
	var ground_y: float = 0.03 ## local height of the ground the splash rings sit on
	var _splash: MultiMeshInstance3D
	var _splashes: int = 0

	## Soft streaks with depth (near drops long and bright, far ones short and faint, all fading at both ends)
	## and splash rings where the drops land on the ground.
	static func make(parent: Node, count_: int = 260) -> Rain:
		var r: Rain = Rain.new()
		r.count = count_
		var q: QuadMesh = QuadMesh.new()
		q.size = Vector2(0.03, 0.5)
		var m: StandardMaterial3D = StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
		m.vertex_color_use_as_albedo = true
		m.albedo_texture = CineKit.streak_tex()
		m.disable_receive_shadows = true
		r.multimesh = MultiMesh.new()
		r.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		r.multimesh.use_colors = true
		r.multimesh.mesh = q
		RenderingServer.multimesh_set_physics_interpolated(r.multimesh.get_rid(), false)
		r.multimesh.instance_count = count_
		r.material_override = m
		r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		r.custom_aabb = AABB(Vector3(-60, -5, -60), Vector3(120, 40, 120))
		parent.add_child(r)
		# splash rings on the ground (flat quads, scale and fade with a per-drop phase)
		r._splashes = maxi(count_ / 3, 8)
		r._splash = MultiMeshInstance3D.new()
		var pm: PlaneMesh = PlaneMesh.new()
		pm.size = Vector2.ONE
		var sm: StandardMaterial3D = StandardMaterial3D.new()
		sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		sm.vertex_color_use_as_albedo = true
		sm.albedo_texture = CineKit.splash_tex()
		sm.cull_mode = BaseMaterial3D.CULL_DISABLED
		r._splash.multimesh = MultiMesh.new()
		r._splash.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		r._splash.multimesh.use_colors = true
		r._splash.multimesh.mesh = pm
		RenderingServer.multimesh_set_physics_interpolated(r._splash.multimesh.get_rid(), false)
		r._splash.multimesh.instance_count = r._splashes
		r._splash.material_override = sm
		r._splash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		r._splash.custom_aabb = r.custom_aabb
		parent.add_child(r._splash)
		return r

	func evaluate(t: float, centre: Vector3) -> void:
		for i: int in count:
			var depth: float = CineKit.rnd(i, 5) # 0 near .. 1 far
			var x: float = (CineKit.rnd(i, 1) - 0.5) * area.x
			var z: float = (CineKit.rnd(i, 2) - 0.5) * area.z
			var y: float = area.y - fposmod(CineKit.rnd(i, 3) * area.y + t * speed * (0.8 + 0.4 * CineKit.rnd(i, 4)), area.y)
			var sc: float = lerpf(1.5, 0.55, depth)
			var b: Basis = Basis.IDENTITY.scaled(Vector3(sc * (0.7 + 0.6 * CineKit.rnd(i, 6)), sc * (0.8 + 0.8 * CineKit.rnd(i, 7)), 1.0))
			multimesh.set_instance_transform(i, Transform3D(b, Vector3(centre.x + x + y * 0.06, ground_y + y, centre.z + z)))
			multimesh.set_instance_color(i, Color(0.78, 0.88, 1.0, lerpf(0.55, 0.14, depth)))
		for i: int in _splashes:
			var ph: float = fposmod(t * (1.5 + 1.2 * CineKit.rnd(i, 11)) + CineKit.rnd(i, 12), 1.0)
			var sx: float = (CineKit.rnd(i, 13) - 0.5) * area.x * 0.8
			var sz: float = (CineKit.rnd(i, 14) - 0.5) * area.z * 0.9
			var rad: float = 0.06 + 0.34 * ph
			_splash.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3(rad, 1.0, rad)), Vector3(centre.x + sx, ground_y + 0.012, centre.z + sz)))
			_splash.multimesh.set_instance_color(i, Color(0.8, 0.9, 1.0, 0.65 * (1.0 - ph) * (1.0 - ph)))

# ------------------------------------------------------------------------------------------------ actors

## One crew hero (0 showoff, 1 heavy, 2 menace, 3 professional) as a stand-in "cinematic double". Clips: idle, run,
## jump, high_five, power_up. Posed by time, never by the engine clock, so a shot is a pure function of the timeline.
class Actor extends Node3D:
	var index: int = 0
	var model: Node3D
	var anim: AnimationPlayer
	var skeleton: Skeleton3D
	var color: Color = Color.WHITE
	var _tracks: Dictionary = {}

	static func make(parent: Node, crew_index: int) -> Actor:
		var a: Actor = Actor.new()
		a.index = posmod(crew_index, CineKit.CREW.size())
		a.color = CineKit.CREW_COLORS[a.index]
		a.name = "Crew%d" % a.index
		parent.add_child(a)
		var ps: PackedScene = load(CineKit.CREW[a.index]) as PackedScene
		if ps != null:
			a.model = ps.instantiate() as Node3D
			a.add_child(a.model)
			a.anim = a.model.find_child("AnimationPlayer", true, false) as AnimationPlayer
			var sk: Array[Node] = a.model.find_children("*", "Skeleton3D", true, false)
			if not sk.is_empty():
				a.skeleton = sk[0] as Skeleton3D
			if a.anim != null:
				a.anim.active = false
		return a

	func clip_length(clip: StringName) -> float:
		return anim.get_animation(clip).length if anim != null and anim.has_animation(clip) else 1.0

	## Pose from `clip` at `time` seconds (loop = wrap, else clamp to the last frame). `weight` < 1 blends the clip
	## over the pose already on the skeleton (call act() for the base clip first, then act() again with a weight).
	## Samples the Animation's tracks straight onto the skeleton: no AnimationPlayer state, so it scrubs both ways.
	func act(clip: StringName, time: float, loop: bool = false, weight: float = 1.0) -> void:
		if anim == null or skeleton == null or not anim.has_animation(clip) or weight <= 0.0:
			return
		var an: Animation = anim.get_animation(clip)
		var t: float = fposmod(time, an.length) if loop else clampf(time, 0.0, an.length - 0.001)
		if not _tracks.has(clip):
			var map: PackedInt32Array = PackedInt32Array()
			for i: int in an.get_track_count():
				var p: NodePath = an.track_get_path(i)
				map.append(skeleton.find_bone(p.get_concatenated_subnames()) if p.get_subname_count() > 0 else -1)
			_tracks[clip] = map
		var bones: PackedInt32Array = _tracks[clip]
		for i: int in bones.size():
			var b: int = bones[i]
			if b < 0:
				continue
			match an.track_get_type(i):
				Animation.TYPE_ROTATION_3D:
					var q: Quaternion = an.rotation_track_interpolate(i, t)
					skeleton.set_bone_pose_rotation(b, q if weight >= 1.0 else skeleton.get_bone_pose_rotation(b).slerp(q, weight))
				Animation.TYPE_POSITION_3D:
					var v: Vector3 = an.position_track_interpolate(i, t)
					skeleton.set_bone_pose_position(b, v if weight >= 1.0 else skeleton.get_bone_pose_position(b).lerp(v, weight))
				Animation.TYPE_SCALE_3D:
					skeleton.set_bone_pose_scale(b, an.scale_track_interpolate(i, t))

	## Extra local rotation (degrees, bone space) on top of the current pose: hand-posed hero stances.
	func bend(bone: StringName, euler_deg: Vector3) -> void:
		if skeleton == null:
			return
		var b: int = skeleton.find_bone(bone)
		if b >= 0:
			var e: Vector3 = euler_deg * (PI / 180.0)
			skeleton.set_bone_pose_rotation(b, skeleton.get_bone_pose_rotation(b) * Quaternion.from_euler(e))

	## Point a bone (its length axis) along `dir`, given in the model's own space: +Y up, -Z forward, +X the hero's
	## right. Shortest-arc from where the clip left it, so it layers on top of act(). weight blends in.
	func aim(bone: StringName, dir: Vector3, weight: float = 1.0) -> void:
		if skeleton == null or weight <= 0.0:
			return
		var b: int = skeleton.find_bone(bone)
		if b < 0:
			return
		var g: Basis = skeleton.get_bone_global_pose(b).basis.orthonormalized()
		var q: Quaternion = Quaternion(g.y, dir.normalized())
		if weight < 1.0:
			q = Quaternion.IDENTITY.slerp(q, weight)
		var parent: int = skeleton.get_bone_parent(b)
		var pg: Basis = skeleton.get_bone_global_pose(parent).basis.orthonormalized() if parent >= 0 else Basis.IDENTITY
		skeleton.set_bone_pose_rotation(b, (pg.inverse() * (Basis(q) * g)).get_rotation_quaternion())

	## Hand-posed stances layered over the current clip pose (the shipped clips are A-pose based).
	## relaxed, hips, crossed, fist_up, ready, dive, cheer, reach
	func stance(pose: StringName, weight: float = 1.0) -> void:
		var p: Dictionary = STANCES.get(pose, {})
		for bone: StringName in p:
			aim(bone, p[bone], weight)

	const STANCES: Dictionary = {
		&"relaxed": {&"RightUpperArm": Vector3(0.16, -1, 0.04), &"RightLowerArm": Vector3(0.1, -1, -0.2),
			&"LeftUpperArm": Vector3(-0.16, -1, 0.04), &"LeftLowerArm": Vector3(-0.1, -1, -0.2)},
		&"hips": {&"RightUpperArm": Vector3(0.62, -0.75, 0.25), &"RightLowerArm": Vector3(-0.62, -0.5, -0.38),
			&"LeftUpperArm": Vector3(-0.62, -0.75, 0.25), &"LeftLowerArm": Vector3(0.62, -0.5, -0.38),
			&"RightUpperLeg": Vector3(0.2, -1, 0), &"LeftUpperLeg": Vector3(-0.2, -1, 0)},
		&"crossed": {&"RightUpperArm": Vector3(0.3, -0.9, -0.3), &"RightLowerArm": Vector3(-1.0, 0.12, -0.42),
			&"LeftUpperArm": Vector3(-0.3, -0.9, -0.3), &"LeftLowerArm": Vector3(1.0, 0.3, -0.5),
			&"RightUpperLeg": Vector3(0.16, -1, 0), &"LeftUpperLeg": Vector3(-0.16, -1, 0)},
		&"fist_up": {&"RightUpperArm": Vector3(0.55, 0.8, -0.05), &"RightLowerArm": Vector3(-0.1, 1, -0.12),
			&"LeftUpperArm": Vector3(-0.6, -0.75, 0.2), &"LeftLowerArm": Vector3(0.6, -0.5, -0.4),
			&"RightUpperLeg": Vector3(0.18, -1, 0), &"LeftUpperLeg": Vector3(-0.18, -1, 0)},
		&"ready": {&"RightUpperArm": Vector3(0.4, -0.85, 0.2), &"RightLowerArm": Vector3(0.1, -0.2, -1),
			&"LeftUpperArm": Vector3(-0.4, -0.85, 0.2), &"LeftLowerArm": Vector3(-0.1, -0.2, -1),
			&"RightUpperLeg": Vector3(0.2, -1, -0.12), &"LeftUpperLeg": Vector3(-0.2, -1, 0.1)},
		&"dive": {&"RightUpperArm": Vector3(0.18, 0.95, -0.3), &"RightLowerArm": Vector3(0.05, 1, -0.2),
			&"LeftUpperArm": Vector3(-0.18, 0.95, -0.3), &"LeftLowerArm": Vector3(-0.05, 1, -0.2),
			&"RightUpperLeg": Vector3(0.1, -1, 0.25), &"LeftUpperLeg": Vector3(-0.12, -1, 0.05),
			&"RightLowerLeg": Vector3(0.1, -0.8, 0.6), &"LeftLowerLeg": Vector3(-0.1, -1, 0.2)},
		&"cheer": {&"RightUpperArm": Vector3(0.5, 0.85, 0), &"RightLowerArm": Vector3(0.25, 1, -0.1),
			&"LeftUpperArm": Vector3(-0.5, 0.85, 0), &"LeftLowerArm": Vector3(-0.25, 1, -0.1)},
		&"reach": {&"RightUpperArm": Vector3(0.12, 0.35, -1), &"RightLowerArm": Vector3(-0.05, 0.55, -1),
			&"LeftUpperArm": Vector3(-0.3, -0.85, 0.35), &"LeftLowerArm": Vector3(-0.2, -0.6, -0.6)},
	}

	## Face a horizontal direction (the crew models look down their local -Z).
	func face(dir: Vector3, extra_yaw: float = 0.0) -> void:
		rotation.y = atan2(-dir.x, -dir.z) + extra_yaw

	## World position of a bone right now (after act()).
	func bone_pos(bone: StringName) -> Vector3:
		if skeleton == null:
			return global_position + Vector3(0, 1.2, 0)
		var i: int = skeleton.find_bone(bone)
		if i < 0:
			return global_position + Vector3(0, 1.2, 0)
		return skeleton.global_transform * skeleton.get_bone_global_pose(i).origin

	## Two-bone reach: point the arm so the hand heads for a world position (hand = &"Right" / &"Left").
	func reach_to(point: Vector3, weight: float = 1.0, hand: String = "Right") -> void:
		if skeleton == null or not is_inside_tree():
			return
		var inv: Basis = skeleton.global_transform.basis.orthonormalized().inverse()
		var upper: StringName = StringName(hand + "UpperArm")
		var lower: StringName = StringName(hand + "LowerArm")
		var d: Vector3 = inv * (point - bone_pos(upper))
		d.y -= 0.22 * d.length()
		aim(upper, d, weight)
		aim(lower, inv * (point - bone_pos(lower)), weight)

	func set_shadows(on: bool) -> void:
		for m: Node in find_children("*", "GeometryInstance3D", true, false):
			(m as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
