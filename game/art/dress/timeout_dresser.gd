class_name TimeoutDresser
extends RefCounted
## Dresses the level_00 Time-Out Corner (SE corner of reception): a padded rubber mat with a worn yellow safety border
## replaces the flat tape slab, the bare red box rope post becomes a real padded column (plinth, tapered shaft, hazard
## band, brass capital) with a velvet rope, plus padded wall guards, notice board, clock, posters, a wall bench, a thinking
## mat, and a hanging acoustic ceiling canopy. Also fixes the floating signs so their text never reads mirrored.
## Visual only: the original nodes (TimeoutTape, TimeoutRope, signs) keep their names, groups and collision.
## One MeshInstance3D for all geometry, decals via DecalKit, three small Label3D for poster text.
## Slots: 0 rubber, 1 yellow paint, 2 wood, 3 blue vinyl, 4 red vinyl, 5 brass, 6 dark steel, 7 limestone, 8 vertex colour,
## 9 acoustic tile, 10 light panel, 11 velvet.

const YELLOW: Color = Color(0.93, 0.74, 0.1)

static var _rubber: StandardMaterial3D


static func apply(world: Node3D, root: Node3D) -> void:
	_fix_signs(world)
	for n: Node in world.find_children("SignTimeout", "Label3D", true, false):
		(n as Node3D).position.y = 3.25 # hangs under the canopy, clear of the posters
	var mk: Node = world.find_child("timeout", true, false)
	if not (mk is Node3D):
		return
	var c: Vector3 = (mk as Node3D).global_position
	var hx: float = 2.0
	var east: float = c.x + hx # wall inner faces of the corner
	var south: float = c.z + hx
	var k: MeshKit = MeshKit.new(12)
	_mat_and_floor(k, c, hx)
	_wall_pads(k, c, hx, east, south)
	_notice_board(k, root, east, c.z)
	_posters(k, root, south, c.x)
	_clock(k, Vector3(east - 0.03, 3.0, c.z - 1.55))
	_bench(k, east, c.z + 1.1)
	_thinking_mat(k, Vector3(c.x + 0.3, 0.0, c.z + 0.5))
	_canopy(k, c, hx)
	var rope: Node = world.find_child("TimeoutRope", true, false)
	var rp: Vector3 = (rope as Node3D).global_position if rope is Node3D else c + Vector3(-1.6, 0, -1.6)
	rp.y = c.y
	if rope != null:
		for ch: Node in rope.get_children():
			if ch is MeshInstance3D:
				(ch as MeshInstance3D).visible = false # the bare red box; the column below replaces it
	_column(k, rp)
	_velvet_rope(k, rp, Vector3(c.x + hx - 0.4, c.y, rp.z))
	var tape: Node = world.find_child("TimeoutTape", true, false)
	if tape is MeshInstance3D:
		(tape as MeshInstance3D).visible = false # the flat yellow slab
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "TimeoutDressing"
	mi.mesh = k.build([_rubber_mat(), ArtMats.paint(YELLOW, 0.0, 0.5), ArtMats.get_mat("wood"),
		ArtMats.paint(Color(0.13, 0.22, 0.46), 0.0, 0.55), ArtMats.paint(Color(0.62, 0.1, 0.15), 0.0, 0.5),
		ArtMats.get_mat("brass"), ArtMats.get_mat("steel_dark"), ArtMats.get_mat("limestone_dark"), ArtMats.get_mat("canvas"),
		ArtMats.paint(Color(0.8, 0.8, 0.76), 0.0, 0.9), ArtMats.get_mat("light_strip_cool"), ArtMats.get_mat("velvet")])
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 70.0
	root.add_child(mi)


## Floating signs are single-sided in the data (+Z reads right); players see them from either side, so pivot around Y.
static func _fix_signs(world: Node) -> void:
	for n: Node in world.find_children("Sign*", "Label3D", true, false):
		var l: Label3D = n as Label3D
		if l.name == &"SignTimeout" or l.name == &"SignRecipe":
			l.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		else:
			l.double_sided = false # wall signs: never show a mirrored back face
			l.billboard = BaseMaterial3D.BILLBOARD_DISABLED


static func _rubber_mat() -> StandardMaterial3D:
	if _rubber == null:
		var m: StandardMaterial3D = StandardMaterial3D.new()
		m.albedo_texture = load("res://art/textures/concrete_floor_a.jpg") as Texture2D
		m.albedo_color = Color(0.62, 0.72, 0.95)
		m.normal_enabled = true
		m.normal_texture = load("res://art/textures/concrete_floor_n.jpg") as Texture2D
		m.normal_scale = 1.4
		m.roughness = 0.78
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3.ONE / 0.5
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		m.resource_name = "timeout_rubber"
		_rubber = m
	return _rubber


static func _about(center: Vector3, basis: Basis) -> Transform3D:
	return Transform3D(basis, center - basis * center)


static func _mat_and_floor(k: MeshKit, c: Vector3, hx: float) -> void:
	var y: float = c.y
	k.box(0, Vector3(c.x, y + 0.02, c.z), Vector3(hx * 2.0 - 0.04, 0.04, hx * 2.0 - 0.04), 0.012, Color.WHITE, Transform3D.IDENTITY, true)
	var top: float = y + 0.035
	var o: Rect2 = Rect2(c.x - hx + 0.12, c.z - hx + 0.12, hx * 2.0 - 0.24, hx * 2.0 - 0.24)
	DecalKit.ring(o, o.grow(-0.14), top, Color(YELLOW.r, YELLOW.g, YELLOW.b, 0.92))
	DecalKit.ring(o.grow(-0.26), o.grow(-0.29), top, Color(YELLOW.r, YELLOW.g, YELLOW.b, 0.55)) # thin inner pin line
	# interlocking tile seams every metre
	for i: int in range(1, 4):
		var t: float = -hx + float(i)
		var sx: float = c.x + t
		var sz: float = c.z + t
		DecalKit.solid(Vector3(sx - 0.008, top, c.z - hx + 0.28), Vector3(sx + 0.008, top, c.z - hx + 0.28),
			Vector3(sx + 0.008, top, c.z + hx - 0.28), Vector3(sx - 0.008, top, c.z + hx - 0.28), Color(0, 0, 0, 0.4), 0.0)
		DecalKit.solid(Vector3(c.x - hx + 0.28, top, sz - 0.008), Vector3(c.x + hx - 0.28, top, sz - 0.008),
			Vector3(c.x + hx - 0.28, top, sz + 0.008), Vector3(c.x - hx + 0.28, top, sz + 0.008), Color(0, 0, 0, 0.4), 0.0)
	# worn edges: scuffs and grime over the border
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 4242
	for i: int in 9:
		var side: float = rng.randf() * 4.0
		var p: Vector3 = Vector3(c.x - hx + 0.2 + rng.randf() * (hx * 2.0 - 0.4), top, c.z - hx + 0.2 + rng.randf() * (hx * 2.0 - 0.4))
		if side < 1.0:
			p.z = c.z - hx + 0.2
		elif side < 2.0:
			p.z = c.z + hx - 0.2
		elif side < 3.0:
			p.x = c.x - hx + 0.2
		else:
			p.x = c.x + hx - 0.2
		DecalKit.stain(DecalKit.Tile.SCUFFS, p, Vector2(0.9, 0.9), rng.randf() * TAU, Color(1, 1, 1, 0.75), 0.004)
	DecalKit.stain(DecalKit.Tile.GRIME, Vector3(c.x + 0.8, top, c.z + 0.2), Vector2(1.6, 1.4), 0.6, Color(1, 1, 1, 0.45), 0.004)


## Padded vinyl wall guards (seamed panels, yellow top stripe, dark skirting) along both walls of the corner.
static func _wall_pads(k: MeshKit, c: Vector3, hx: float, east: float, south: float) -> void:
	var z0: float = c.z - hx + 0.05
	var z1: float = south - 0.04
	var x0: float = c.x - hx + 0.05
	var x1: float = east - 0.04
	# east wall (inner face at x = east)
	k.box(3, Vector3(east - 0.055, 0.75, (z0 + z1) * 0.5), Vector3(0.07, 1.1, z1 - z0), 0.015)
	k.box(1, Vector3(east - 0.055, 1.33, (z0 + z1) * 0.5), Vector3(0.08, 0.05, z1 - z0), 0.008)
	k.box(6, Vector3(east - 0.05, 0.1, (z0 + z1) * 0.5), Vector3(0.1, 0.2, z1 - z0 + 0.02), 0.01)
	# south wall (inner face at z = south), stops short of the east pad
	k.box(3, Vector3((x0 + x1) * 0.5, 0.75, south - 0.055), Vector3(x1 - x0 - 0.06, 1.1, 0.07), 0.015)
	k.box(1, Vector3((x0 + x1) * 0.5, 1.33, south - 0.055), Vector3(x1 - x0 - 0.06, 0.05, 0.08), 0.008)
	k.box(6, Vector3((x0 + x1) * 0.5, 0.1, south - 0.05), Vector3(x1 - x0, 0.2, 0.1), 0.01)
	# vertical seam lines + buttons every metre
	var z: float = z0 + 0.5
	while z < z1:
		k.box(6, Vector3(east - 0.018, 0.75, z), Vector3(0.012, 1.08, 0.014))
		k.box(5, Vector3(east - 0.024, 0.75, z + 0.5), Vector3(0.016, 0.03, 0.03), 0.004)
		z += 1.0
	var x: float = x0 + 0.5
	while x < x1 - 0.06:
		k.box(6, Vector3(x, 0.75, south - 0.018), Vector3(0.014, 1.08, 0.012))
		k.box(5, Vector3(x + 0.5, 0.75, south - 0.024), Vector3(0.03, 0.03, 0.016), 0.004)
		x += 1.0


static func _label(root: Node3D, text: String, pos: Vector3, yaw_deg: float, size: int, px: float) -> void:
	var l: Label3D = Label3D.new()
	l.name = "TimeoutText"
	l.text = text
	l.font_size = size
	l.pixel_size = px
	l.outline_size = 4
	l.modulate = Color(0.12, 0.1, 0.08)
	l.outline_modulate = Color(0.95, 0.92, 0.8, 0.0)
	l.double_sided = false
	l.position = pos
	l.rotation_degrees.y = yaw_deg
	l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(l)


static func _notice_board(k: MeshKit, root: Node3D, east: float, cz: float) -> void:
	var p: Vector3 = Vector3(east - 0.05, 2.15, cz - 0.1)
	var w: float = 1.6
	var h: float = 1.0
	k.box(2, p + Vector3(-0.0, h * 0.5, 0), Vector3(0.06, 0.07, w + 0.1), 0.01)
	k.box(2, p + Vector3(0, -h * 0.5, 0), Vector3(0.06, 0.07, w + 0.1), 0.01)
	k.box(2, p + Vector3(0, 0, w * 0.5), Vector3(0.06, h, 0.07), 0.01)
	k.box(2, p + Vector3(0, 0, -w * 0.5), Vector3(0.06, h, 0.07), 0.01)
	k.box(8, p, Vector3(0.04, h - 0.04, w - 0.04), 0.0, Color(0.66, 0.5, 0.33))
	var papers: Array = [[-0.55, 0.15, 0.32, 0.42, Color(0.95, 0.94, 0.88)], [-0.1, 0.2, 0.3, 0.38, Color(0.98, 0.86, 0.5)],
		[0.38, 0.12, 0.36, 0.46, Color(0.9, 0.93, 0.97)], [-0.3, -0.25, 0.4, 0.22, Color(0.96, 0.75, 0.78)],
		[0.35, -0.28, 0.3, 0.26, Color(0.95, 0.94, 0.88)]]
	for pp: Array in papers:
		var pc: Vector3 = p + Vector3(-0.025, pp[1] as float, pp[0] as float)
		k.box(8, pc, Vector3(0.01, pp[3] as float, pp[2] as float), 0.0, pp[4] as Color, _about(pc, Basis(Vector3.RIGHT, 0.04 * pp[0] as float)))
		k.box(4, pc + Vector3(-0.008, (pp[3] as float) * 0.42, 0), Vector3(0.012, 0.025, 0.025), 0.004)
	_label(root, "CONDUCT REMINDERS", p + Vector3(-0.036, 0.4, 0.0), -90.0, 28, 0.004)


static func _posters(k: MeshKit, root: Node3D, south: float, cx: float) -> void:
	var defs: Array = [[cx - 1.1, "THINK.\nREFLECT.\nHENCHMAN.", Color(0.95, 0.83, 0.35)],
		[cx + 1.3, "THERE IS NO\n'I' IN\nHENCHMAN", Color(0.62, 0.8, 0.88)]]
	for d: Array in defs:
		var x: float = d[0] as float
		var pc: Vector3 = Vector3(x, 2.1, south - 0.04)
		k.box(2, pc, Vector3(0.9, 1.2, 0.04), 0.008)
		k.box(8, pc + Vector3(0, 0, -0.022), Vector3(0.78, 1.08, 0.01), 0.0, d[2] as Color)
		_label(root, d[1] as String, pc + Vector3(0, 0.1, -0.03), 180.0, 22, 0.0045)


static func _clock(k: MeshKit, p: Vector3) -> void:
	# local frame: face looks toward -Z; the whole clock is yawed 90 degrees so it faces -X (east wall)
	var base: Transform3D = Transform3D(Basis(Vector3.UP, PI * 0.5), p)
	var tilt: Basis = Basis(Vector3.RIGHT, -PI * 0.5)
	k.cyl(6, 0.4, 0.05, 20, Color.WHITE, base * Transform3D(tilt, Vector3.ZERO))
	k.cyl(8, 0.35, 0.02, 20, Color(0.96, 0.95, 0.9), base * Transform3D(tilt, Vector3(0, 0, -0.04)))
	var z: float = -0.07
	for i: int in 4:
		var a: float = i * PI * 0.5
		var tp: Vector3 = Vector3(sin(a) * 0.3, cos(a) * 0.3, z)
		k.box(6, tp, Vector3(0.03 if i % 2 == 0 else 0.07, 0.07 if i % 2 == 0 else 0.03, 0.008), 0.0, Color.WHITE, base)
	var rm: Basis = Basis(Vector3.BACK, 0.0)
	k.box(6, Vector3(0, 0.12, z - 0.008), Vector3(0.022, 0.26, 0.008), 0.0, Color.WHITE, base * _about(Vector3(0, 0.12, z), rm))
	var rh: Basis = Basis(Vector3.BACK, -2.2)
	k.box(6, Vector3(0, 0.08, z - 0.016), Vector3(0.03, 0.2, 0.008), 0.0, Color.WHITE, base * _about(Vector3(0, 0.08, z), rh))


## Fold-down wooden wall bench on two steel brackets.
static func _bench(k: MeshKit, east: float, z: float) -> void:
	k.box(2, Vector3(east - 0.27, 0.46, z), Vector3(0.5, 0.05, 1.3), 0.012)
	for dz: float in [-0.5, 0.5]:
		k.box(6, Vector3(east - 0.17, 0.4, z + dz), Vector3(0.3, 0.03, 0.04), 0.006)
		var br: Vector3 = Vector3(east - 0.09, 0.28, z + dz)
		k.box(6, br, Vector3(0.025, 0.4, 0.04), 0.005, Color.WHITE, _about(br, Basis(Vector3.BACK, 0.0)))
		k.box(6, Vector3(east - 0.15, 0.22, z + dz), Vector3(0.2, 0.025, 0.04), 0.005, Color.WHITE, _about(Vector3(east - 0.15, 0.22, z + dz), Basis(Vector3.BACK, 0.7)))


static func _thinking_mat(k: MeshKit, p: Vector3) -> void:
	var xf: Transform3D = _about(p + Vector3(0, 0.03, 0), Basis(Vector3.UP, 0.18))
	k.box(3, p + Vector3(0, 0.07, 0), Vector3(1.3, 0.07, 0.85), 0.03, Color.WHITE, xf)
	for dx: float in [-0.65, 0.65]:
		k.box(1, p + Vector3(dx * 0.97, 0.082, 0), Vector3(0.02, 0.07, 0.8), 0.004, Color.WHITE, xf)
	for dz: float in [-0.42, 0.42]:
		k.box(1, p + Vector3(0, 0.082, dz * 0.97), Vector3(1.28, 0.07, 0.02), 0.004, Color.WHITE, xf)
	for dx: float in [-0.32, 0.0, 0.32]:
		k.box(6, p + Vector3(dx, 0.107, 0), Vector3(0.012, 0.01, 0.78), 0.0, Color.WHITE, xf)
	# footprints: where to stand
	for fx: float in [-0.12, 0.12]:
		k.box(8, p + Vector3(fx, 0.108, 0.02), Vector3(0.14, 0.006, 0.3), 0.003, Color(0.93, 0.74, 0.1), xf)
	# small stool beside it
	var sc: Vector3 = p + Vector3(-1.0, 0.0, 0.1)
	k.cyl(2, 0.2, 0.05, 14, Color.WHITE, Transform3D(Basis(), sc + Vector3(0, 0.4, 0)), 0.01)
	for a: float in [0.0, TAU / 3.0, TAU * 2.0 / 3.0]:
		var top: Vector3 = sc + Vector3(cos(a) * 0.11, 0.4, sin(a) * 0.11)
		var bot: Vector3 = sc + Vector3(cos(a) * 0.2, 0.0, sin(a) * 0.2)
		k.limb(6, bot, top, 0.014, 0.014, 5)


static func _canopy(k: MeshKit, c: Vector3, hx: float) -> void:
	var y: float = 3.75
	var n: int = 4
	var s: float = hx * 2.0 / n
	for i: int in n:
		for j: int in n:
			var pc: Vector3 = Vector3(c.x - hx + (i + 0.5) * s, y, c.z - hx + (j + 0.5) * s)
			if i == 1 and j == 1 or i == 2 and j == 2:
				k.box(10, pc + Vector3(0, -0.01, 0), Vector3(s - 0.12, 0.02, s - 0.12))
			else:
				k.box(9, pc, Vector3(s - 0.03, 0.03, s - 0.03))
	for i: int in n + 1:
		var t: float = -hx + i * s
		k.box(6, Vector3(c.x + t, y - 0.012, c.z), Vector3(0.03, 0.03, hx * 2.0 + 0.03))
		k.box(6, Vector3(c.x, y - 0.012, c.z + t), Vector3(hx * 2.0 + 0.03, 0.03, 0.03))
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			k.box(6, Vector3(c.x + sx * (hx - 0.05), (y + 5.7) * 0.5, c.z + sz * (hx - 0.05)), Vector3(0.02, 5.7 - y, 0.02))


## Padded column: plinth, tapered red vinyl shaft, seam lines, hazard band, brass capital. Base at `p` (floor).
static func _column(k: MeshKit, p: Vector3) -> void:
	var y: float = p.y + 0.035
	k.box(7, p + Vector3(0, y + 0.06, 0), Vector3(0.42, 0.12, 0.42), 0.02)
	k.box(7, p + Vector3(0, y + 0.14, 0), Vector3(0.34, 0.05, 0.34), 0.012)
	var base: float = y + 0.16
	k.lathe(4, [Vector2(0.0, base), Vector2(0.17, base), Vector2(0.15, base + 0.06), Vector2(0.135, base + 0.3), Vector2(0.125, base + 1.0),
		Vector2(0.13, base + 1.3), Vector2(0.16, base + 1.38), Vector2(0.0, base + 1.38)], 18, Color.WHITE, Transform3D(Basis(), Vector3(p.x, 0, p.z)))
	# hazard band: alternating yellow / black rings
	for i: int in 6:
		var by: float = base + 0.42 + i * 0.05
		var r: float = 0.131 - i * 0.0007
		k.cyl(1 if i % 2 == 0 else 6, r + 0.004, 0.05, 18, Color.WHITE, Transform3D(Basis(), Vector3(p.x, by, p.z)))
	# vertical vinyl seams
	for a: int in 4:
		var ang: float = a * PI * 0.5 + PI * 0.25
		k.box(6, Vector3(p.x + cos(ang) * 0.128, base + 0.75, p.z + sin(ang) * 0.128), Vector3(0.012, 0.8, 0.012), 0.0, Color.WHITE,
			_about(Vector3(p.x, base + 0.75, p.z), Basis(Vector3.UP, -ang)))
	k.cyl(5, 0.175, 0.035, 18, Color.WHITE, Transform3D(Basis(), Vector3(p.x, base + 1.38, p.z)), 0.008)
	k.box(7, Vector3(p.x, base + 1.43, p.z), Vector3(0.38, 0.07, 0.38), 0.015)
	k.box(5, Vector3(p.x, base + 1.48, p.z), Vector3(0.1, 0.05, 0.1), 0.01)


static func _velvet_rope(k: MeshKit, a: Vector3, b_xz: Vector3) -> void:
	var y: float = a.y + 0.035
	var post: Vector3 = Vector3(b_xz.x, y, b_xz.z)
	k.cyl(5, 0.16, 0.03, 14, Color.WHITE, Transform3D(Basis(), post), 0.008)
	k.cyl(5, 0.03, 0.9, 8, Color.WHITE, Transform3D(Basis(), post + Vector3(0, 0.03, 0)))
	k.box(5, post + Vector3(0, 0.95, 0), Vector3(0.09, 0.09, 0.09), 0.02)
	var p0: Vector3 = Vector3(a.x + 0.14, y + 0.88, a.z)
	var p1: Vector3 = post + Vector3(-0.045, 0.88, 0)
	var pts: Array = []
	for i: int in 9:
		var t: float = i / 8.0
		pts.append(p0.lerp(p1, t) + Vector3(0, -0.2 * sin(t * PI), 0))
	k.tube(11, pts, 0.03, 6)
