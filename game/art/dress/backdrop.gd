class_name Backdrop
extends RefCounted
## City skyline around the play area: MultiMesh of box buildings (one draw call) with the emissive window shader,
## varied heights growing with distance, plus a row of low shopfronts facing the street. Never inside `keep_out`.
## No collision, shadows off (far), visibility range as a safety net. Seeded, so identical every run.

const SHADER: String = "res://art/shaders/city_building.gdshader"
static var _mat: ShaderMaterial


static var _shop_mat: ShaderMaterial


static func material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load(SHADER)
	return _mat


## The shop-row buildings are near enough to read: real brick / stucco / brownstone walls (the brick texture tinted per
## building by the instance seed) instead of the flat navy of the far skyline.
static func shop_material() -> ShaderMaterial:
	if _shop_mat == null:
		_shop_mat = ShaderMaterial.new()
		_shop_mat.shader = load(SHADER)
		_shop_mat.set_shader_parameter("wall_tex", load("res://art/textures/brick_a.png"))
		_shop_mat.set_shader_parameter("tex_mix", 1.0)
	return _shop_mat


## keep_out: Rect2 on the xz plane that must stay free (play area + margin). reach: how far the city extends beyond it.
static func build_skyline(parent: Node3D, keep_out: Rect2, reach: float, seed_v: int = 7, cell_size: float = 22.0) -> MultiMeshInstance3D:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_v
	var outer: Rect2 = keep_out.grow(reach)
	var xforms: Array[Transform3D] = []
	var customs: Array[Color] = []
	var center: Vector2 = keep_out.get_center()
	var cx: float = outer.position.x
	while cx < outer.end.x:
		var cz: float = outer.position.y
		while cz < outer.end.y:
			var c: Vector2 = Vector2(cx + rng.randf_range(-3, 3), cz + rng.randf_range(-3, 3))
			var w: float = rng.randf_range(10.0, cell_size - 3.0)
			var d: float = rng.randf_range(10.0, cell_size - 3.0)
			var r: Rect2 = Rect2(c - Vector2(w, d) * 0.5, Vector2(w, d))
			if not keep_out.intersects(r) and rng.randf() < 0.82:
				var dist: float = maxf(absf(c.x - center.x) - keep_out.size.x * 0.5, absf(c.y - center.y) - keep_out.size.y * 0.5)
				var hgt: float = rng.randf_range(14.0, 34.0) + clampf(dist, 0.0, 200.0) * rng.randf_range(0.1, 0.35)
				if rng.randf() < 0.12:
					hgt *= 1.7
				var xf: Transform3D = Transform3D(Basis.from_scale(Vector3(w, hgt + 40.0, d)), Vector3(c.x, -40.0 + (hgt + 40.0) * 0.5, c.y))
				xforms.append(xf)
				var cust: Color = Color(rng.randf_range(1.0, 99.0), rng.randf_range(0.0, 1.0), 0, 0)
				customs.append(cust)
				# setbacks, crowns and spires so the skyline is not a field of prisms
				var tier: float = rng.randf()
				if tier < 0.6:
					var w2: float = w * rng.randf_range(0.55, 0.8)
					var d2: float = d * rng.randf_range(0.55, 0.8)
					var h2: float = rng.randf_range(4.0, 12.0)
					var c2: Vector3 = Vector3(c.x + rng.randf_range(-w * 0.12, w * 0.12), hgt + h2 * 0.5, c.y + rng.randf_range(-d * 0.12, d * 0.12))
					xforms.append(Transform3D(Basis.from_scale(Vector3(w2, h2, d2)), c2))
					customs.append(cust)
					if tier < 0.25:
						var h3: float = rng.randf_range(3.0, 8.0)
						xforms.append(Transform3D(Basis.from_scale(Vector3(w2 * 0.55, h3, d2 * 0.55)), Vector3(c2.x, hgt + h2 + h3 * 0.5, c2.z)))
						customs.append(cust)
						if tier < 0.12:
							xforms.append(Transform3D(Basis.from_scale(Vector3(0.5, 12.0, 0.5)), Vector3(c2.x, hgt + h2 + h3 + 6.0, c2.z)))
							customs.append(Color(cust.r, 0.05, 0, 0))
			cz += cell_size
		cx += cell_size
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var bm: BoxMesh = BoxMesh.new()
	bm.size = Vector3.ONE
	mm.mesh = bm
	mm.instance_count = xforms.size()
	for i: int in xforms.size():
		mm.set_instance_transform(i, xforms[i])
		mm.set_instance_custom_data(i, customs[i])
	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.name = "Skyline"
	mmi.multimesh = mm
	mmi.material_override = material()
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.extra_cull_margin = 200.0
	parent.add_child(mmi)
	return mmi


## Row of shopfront buildings along a street side: `origin` = left end of the facade line, `along` unit vector along the
## street, `inward` unit vector pointing from the facade into the building (away from the street).
static func build_shop_row(parent: Node3D, origin: Vector3, along: Vector3, inward: Vector3, length: float, seed_v: int = 11) -> Node3D:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_v
	var row: Node3D = Node3D.new()
	row.name = "ShopRow"
	parent.add_child(row)
	var neon_i: int = 0
	var trim: MeshKit = MeshKit.new(4) # 0 painted iron, 3 limestone (slots shared with Level01Dresser._window)
	var s: float = 0.0
	var xforms: Array[Transform3D] = []
	var customs: Array[Color] = []
	var yaw_facade: float = atan2(-inward.x, -inward.z) # local +Z (the facade) must point back to the street
	while s < length - 6.0:
		var w: float = rng.randf_range(8.0, 13.0)
		w = minf(w, length - s)
		var h: float = rng.randf_range(9.0, 17.0)
		var depth: float = rng.randf_range(12.0, 18.0)
		var mid: Vector3 = origin + along * (s + w * 0.5) + inward * (depth * 0.5)
		var bsize: Vector3 = Vector3(w, h + 20.0, depth) if absf(along.x) > 0.5 else Vector3(depth, h + 20.0, w)
		xforms.append(Transform3D(Basis.from_scale(bsize), mid + Vector3(0, (h - 20.0) * 0.5, 0)))
		customs.append(Color(rng.randf_range(1.0, 99.0), rng.randf_range(0.2, 1.0), 0, 0))
		# shopfront: warm glazing band, awning, neon sign
		var face: Vector3 = origin + along * (s + w * 0.5)
		Level01Dresser.batch_ns.add("shopfront", int(w * 10.0), Transform3D(Basis(Vector3.UP, yaw_facade), face))
		var sign_pos: Vector3 = face - inward * 0.12 + Vector3(0, 4.6, 0)
		Level01Dresser.batch_ns.add("neon_frame", neon_i, Transform3D(Basis(Vector3.UP, yaw_facade).scaled(Vector3(minf(w / 3.2, 1.3), minf(w / 3.2, 1.3), 1.0)), sign_pos))
		var lbl: Label3D = Label3D.new()
		lbl.text = ["BAR", "DINER", "PIZZA", "HOTEL", "NOODLES", "CAFE", "VIDEO", "PAWN"][(neon_i + rng.randi() % 3) % 8]
		lbl.font_size = 96
		lbl.pixel_size = 0.008
		lbl.outline_size = 24
		var cols: Array[Color] = [Color(1.0, 0.25, 0.3), Color(0.35, 0.7, 1.0), Color(1.0, 0.35, 0.8), Color(0.4, 1.0, 0.6), Color(1.0, 0.8, 0.25)]
		lbl.modulate = cols[neon_i % cols.size()]
		lbl.outline_modulate = cols[neon_i % cols.size()].darkened(0.7)
		lbl.shaded = false
		lbl.double_sided = false
		lbl.no_depth_test = false
		lbl.position = sign_pos + (-inward) * 0.1
		lbl.rotation.y = yaw_facade
		lbl.visibility_range_end = 90.0
		row.add_child(lbl)
		var hint: Marker3D = Marker3D.new()
		hint.name = "LightHint_neon_%d" % neon_i
		hint.position = sign_pos + (-inward) * 0.8
		hint.set_meta("kind", "neon")
		hint.set_meta("color", cols[neon_i % cols.size()])
		hint.set_meta("energy", 1.5)
		hint.set_meta("range", 6.0)
		row.add_child(hint)
		_shop_trim(trim, face, yaw_facade, w, h, depth, inward, rng)
		neon_i += 1
		s += w + rng.randf_range(0.0, 0.5)
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var bm: BoxMesh = BoxMesh.new()
	bm.size = Vector3.ONE
	mm.mesh = bm
	mm.instance_count = xforms.size()
	for i: int in xforms.size():
		mm.set_instance_transform(i, xforms[i])
		mm.set_instance_custom_data(i, customs[i])
	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.name = "Shops"
	mmi.multimesh = mm
	mmi.material_override = shop_material()
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	row.add_child(mmi)
	var tm: MeshInstance3D = MeshInstance3D.new()
	tm.name = "ShopTrim"
	tm.mesh = trim.build([ArtMats.get_mat("painted_dark"), null, null, ArtMats.get_mat("limestone")])
	tm.visibility_range_end = 150.0
	row.add_child(tm)
	return row


## Facade depth for one shop building (local frame: +Z toward the street, origin at the facade foot centre): bracketed cornice,
## parapet with coping, sign band, corner quoins, limestone window surrounds with sills (aligned to the shader's window grid,
## cell 3.4 x 3.8 m), juliet balconies on some bays, and rooftop clutter (units, a water tower now and then).
static func _shop_trim(k: MeshKit, face: Vector3, yaw: float, w: float, h: float, depth: float, inward: Vector3, rng: RandomNumberGenerator) -> void:
	var xf: Transform3D = Transform3D(Basis(Vector3.UP, yaw), face)
	var hw: float = w * 0.5
	k.box(3, Vector3(0, h - 0.25, 0.22), Vector3(w + 0.5, 0.5, 0.44), 0.03, Color.WHITE, xf)
	k.box(3, Vector3(0, h - 0.04, 0.34), Vector3(w + 0.6, 0.12, 0.6), 0.03, Color.WHITE, xf)
	k.box(3, Vector3(0, h + 0.4, -0.15), Vector3(w + 0.2, 0.8, 0.3), 0.02, Color.WHITE, xf)
	k.box(3, Vector3(0, h + 0.86, -0.12), Vector3(w + 0.34, 0.12, 0.46), 0.03, Color.WHITE, xf)
	k.box(3, Vector3(0, 4.35, 0.08), Vector3(w, 0.34, 0.18), 0.02, Color.WHITE, xf)
	for sx: float in [-1.0, 1.0]:
		var y: float = 0.3
		var i: int = 0
		while y < h - 0.6:
			var qw: float = 0.7 if i % 2 == 0 else 0.45
			k.box(3, Vector3(sx * (hw - qw * 0.5), y + 0.2, 0.06), Vector3(qw, 0.4, 0.12), 0.012, Color.WHITE, xf)
			y += 0.44
			i += 1
	# windows on the shader's world grid
	var cell: Vector2 = Vector2(3.4, 3.8)
	var x0: float = face.x - hw
	var x1: float = face.x + hw
	var ci: int = int(ceil((x0 + 0.5 - 0.612) / cell.x))
	while ci * cell.x + 2.652 < x1 - 0.5:
		var wx: float = ci * cell.x + 1.632 # window centre (world)
		var lx: float = -(wx - face.x)
		var j: int = 1
		while j * cell.y + 3.04 < h - 0.55:
			var wy0: float = j * cell.y + 0.836
			var wy1: float = j * cell.y + 3.04
			# keep clear of the neon sign band
			if absf(wx - face.x) > 1.6 or wy1 < 4.0 or wy0 > 5.6:
				Level01Dresser._window(k, lx, wy0, wy1, 0.0, true, int(wx * 7.0 + j * 11), xf, false)
			j += 1
		ci += 1
	# roof clutter
	var roof_in: Vector3 = face + inward * (depth * 0.5)
	for n: int in 2:
		var off: Vector3 = Vector3(rng.randf_range(-hw + 1.6, hw - 1.6), 0, 0) + inward * rng.randf_range(-depth * 0.25, depth * 0.25)
		Level01Dresser.batch_ns.add("rooftop_unit", rng.randi() % 2, Transform3D(Basis(Vector3.UP, rng.randf() * 0.5), Vector3(roof_in.x + off.x, h, roof_in.z + off.z)))
	if rng.randf() < 0.3 and w > 9.0:
		Level01Dresser.batch_ns.add("water_tower", 0, Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(roof_in.x + rng.randf_range(-hw * 0.4, hw * 0.4), h, roof_in.z + depth * 0.15)))
