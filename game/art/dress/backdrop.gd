class_name Backdrop
extends RefCounted
## City skyline around the play area: MultiMesh of box buildings (one draw call) with the emissive window shader,
## varied heights growing with distance, plus a row of low shopfronts facing the street. Never inside `keep_out`.
## No collision, shadows off (far), visibility range as a safety net. Seeded, so identical every run.

const SHADER: String = "res://art/shaders/city_building.gdshader"
static var _mat: ShaderMaterial


static func material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load(SHADER)
	return _mat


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
				customs.append(Color(rng.randf_range(1.0, 99.0), rng.randf_range(0.0, 1.0), 0, 0))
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
	mmi.material_override = material()
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	row.add_child(mmi)
	return row
