class_name CineSets
extends RefCounted
## Tiny stand-alone stages so every cinematic previews (and shoots) without a level. Not used when the caller
## passes an `origin` target: then the real world is the set.

## The block in front of the museum. Street runs along X, the museum faces +Z from z = -10.
## Returns {"facade": Array[Node3D] (3 wall sections, pivot at their base), "sun": DirectionalLight3D, "env": Environment}.
static func street(parent: Node3D, dawn: bool) -> Dictionary:
	var root: Node3D = Node3D.new()
	root.name = "StreetSet"
	parent.add_child(root)
	CineKit.box(root, Vector3(140, 0.2, 16), Vector3(0, -0.1, 3), CineKit.art("asphalt", Color(0.07, 0.08, 0.1)))
	CineKit.box(root, Vector3(140, 0.3, 6), Vector3(0, 0.0, -8), CineKit.art("sidewalk", Color(0.3, 0.3, 0.33)))
	CineKit.box(root, Vector3(140, 0.3, 6), Vector3(0, 0.0, 14), CineKit.art("sidewalk", Color(0.3, 0.3, 0.33)))
	# lane dashes
	for i: int in 14:
		CineKit.box(root, Vector3(2.2, 0.02, 0.14), Vector3(-45.0 + i * 7.0, 0.012, 3.2), CineKit.flat_mat(Color(0.75, 0.72, 0.6), 0.6))
	# museum: three wall sections (pivot at the base so they can lean and drop), steps, portico, lit door and windows
	var stone: Material = CineKit.art("limestone" if dawn else "limestone_dark", Color(0.62, 0.58, 0.52))
	var warm: Material = CineKit.glow_mat(Color(1.0, 0.6, 0.26), 1.25 if not dawn else 0.9)
	var frame: Material = CineKit.flat_mat(Color(0.09, 0.07, 0.06), 0.5, 0.4)
	var facade: Array[Node3D] = []
	for i: int in 3:
		var sec: Node3D = Node3D.new()
		sec.position = Vector3((i - 1) * 9.0, 0.15, -11.0)
		root.add_child(sec)
		CineKit.box(sec, Vector3(9.0, 11.0, 1.2), Vector3(0, 5.5, 0), stone, true)
		CineKit.box(sec, Vector3(9.2, 0.7, 1.6), Vector3(0, 11.2, 0.1), stone)
		if i != 1:
			for wx: float in [-2.2, 2.2]:
				CineKit.box(sec, Vector3(1.5, 4.2, 0.1), Vector3(wx, 5.0, 0.62), warm)
				CineKit.box(sec, Vector3(1.9, 0.25, 0.3), Vector3(wx, 2.7, 0.7), stone)
				CineKit.box(sec, Vector3(0.1, 4.2, 0.14), Vector3(wx, 5.0, 0.64), frame)
				for wy: float in [3.9, 5.0, 6.1]:
					CineKit.box(sec, Vector3(1.5, 0.08, 0.14), Vector3(wx, wy, 0.64), frame)
		else:
			CineKit.box(sec, Vector3(3.9, 4.4, 0.1), Vector3(0, 2.3, 0.62), warm)
			CineKit.box(sec, Vector3(3.0, 2.0, 0.1), Vector3(0, 8.0, 0.62), warm)
			for dx: float in [-1.3, 0.0, 1.3]:
				CineKit.box(sec, Vector3(0.12, 4.4, 0.14), Vector3(dx, 2.3, 0.64), frame)
			CineKit.box(sec, Vector3(3.9, 0.12, 0.14), Vector3(0, 3.3, 0.64), frame)
			CineKit.box(sec, Vector3(0.1, 2.0, 0.14), Vector3(0, 8.0, 0.64), frame)
		facade.append(sec)
	CineKit.prop(root, "museum_front", 20, Vector3(0, 0.15, -10.4))
	CineKit.box(root, Vector3(12, 0.25, 1.4), Vector3(0, 0.27, -9.6), CineKit.art("marble_white", Color(0.8, 0.8, 0.8)))
	CineKit.box(root, Vector3(13, 0.14, 1.6), Vector3(0, 0.2, -8.9), CineKit.art("marble_white", Color(0.8, 0.8, 0.8)))
	# red carpet to the kerb
	CineKit.box(root, Vector3(2.6, 0.03, 4.6), Vector3(0, 0.17, -7.1), CineKit.art("carpet_red", Color(0.6, 0.08, 0.1)))
	# far side + ends of the street: dark blocks with a few lit windows (one MultiMesh)
	var dark: Material = CineKit.flat_mat(Color(0.03, 0.04, 0.085) if not dawn else Color(0.07, 0.065, 0.12), 0.9)
	var win: MultiMeshInstance3D = MultiMeshInstance3D.new()
	win.multimesh = MultiMesh.new()
	win.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	win.multimesh.use_colors = true
	var wm: BoxMesh = BoxMesh.new()
	wm.size = Vector3(0.6, 0.9, 0.08)
	win.multimesh.mesh = wm
	var wmat: StandardMaterial3D = StandardMaterial3D.new()
	wmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wmat.vertex_color_use_as_albedo = true
	wmat.albedo_color = Color(0.9, 0.9, 0.9) if not dawn else Color(0.45, 0.45, 0.45)
	win.material_override = wmat
	win.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(win)
	var xf: Array[Transform3D] = []
	var cols: Array[Color] = []
	var n: int = 0
	for b: int in 12:
		var w: float = 7.0 + CineKit.rnd(b, 11) * 5.0
		var h: float = 9.0 + CineKit.rnd(b, 12) * 14.0
		var x: float = -60.0 + b * 11.0
		CineKit.box(root, Vector3(w, h, 6.0), Vector3(x, h * 0.5, 20.0), dark)
		for r: int in int(h / 2.6):
			for c: int in int(w / 1.7):
				n += 1
				if CineKit.rnd(n, 13) > 0.24:
					continue
				xf.append(Transform3D(Basis.IDENTITY, Vector3(x - w * 0.5 + 1.0 + c * 1.7, 2.6 + r * 2.6, 16.96)))
				cols.append(Color(1.0, 0.66, 0.3) if CineKit.rnd(n, 14) > 0.3 else Color(0.4, 0.7, 1.0))
	# museum-side neighbours and the far ends
	for sx: float in [-1.0, 1.0]:
		for b: int in 3:
			var h2: float = 12.0 + CineKit.rnd(b, 15 + int(sx)) * 12.0
			CineKit.box(root, Vector3(10.0, h2, 6.0), Vector3(sx * (20.0 + b * 11.0), h2 * 0.5, -14.0), dark)
	win.multimesh.instance_count = xf.size()
	for i: int in xf.size():
		win.multimesh.set_instance_transform(i, xf[i])
		win.multimesh.set_instance_color(i, cols[i])
	# street lamps on the museum kerb
	for lx: float in [-10.0, 10.0]:
		CineKit.prop(root, "streetlamp", 0, Vector3(lx, 0.15, -5.4), 0.0)
		if not dawn:
			CineKit.spot(root, Vector3(lx, 6.0, -4.6), Vector3(lx, 0, -4.0), CineKit.SODIUM, 5.0, 13.0, 50.0)
			CineKit.billboard(root, 1.6, Color(1.0, 0.7, 0.35, 0.8), Vector3(lx, 5.6, -4.8))
			CineKit.ground_glow(root, Vector3(lx, 0.02, -1.5), Vector2(3.0, 9.0), Color(1.0, 0.62, 0.3, 0.22))
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 60.0
	root.add_child(sun)
	var env: Environment
	if dawn:
		sun.light_color = Color(1.0, 0.62, 0.38)
		sun.light_energy = 2.6
		CineKit.aim_at(sun, Vector3(40, 7.0, 6.0), Vector3.ZERO)
		env = CineKit.environment(Color(0.10, 0.16, 0.42), Color(1.0, 0.5, 0.3), Color(0.5, 0.48, 0.75), 0.6, Color(1.0, 0.6, 0.42), 0.0035, 1.05)
		(env.sky.sky_material as ProceduralSkyMaterial).sky_curve = 0.32
		env.fog_sky_affect = 0.0
		CineKit.omni(root, Vector3(0, 3.0, -7.5), CineKit.GOLD, 1.5, 9.0)
	else:
		sun.light_color = CineKit.MOON
		sun.light_energy = 0.7
		CineKit.aim_at(sun, Vector3(-12, 24, -15), Vector3.ZERO)
		env = CineKit.environment(Color(0.02, 0.03, 0.09), Color(0.10, 0.13, 0.28), Color(0.26, 0.34, 0.62), 0.5, Color(0.10, 0.14, 0.30), 0.008, 1.3)
		CineKit.omni(root, Vector3(0, 3.2, -7.6), CineKit.GOLD, 3.0, 11.0)
		# wet-road reflections of the lit door and windows
		CineKit.ground_glow(root, Vector3(0, 0.02, -1.0), Vector2(4.5, 13.0), Color(1.0, 0.62, 0.28, 0.17))
		for wx2: float in [-11.2, -6.8, 6.8, 11.2]:
			CineKit.ground_glow(root, Vector3(wx2, 0.02, -1.0), Vector2(1.8, 10.0), Color(1.0, 0.6, 0.28, 0.14))
	# opening-night searchlights on the roof (night only): two long additive beams, swept by the cinematic
	var search: Array[Node3D] = []
	if not dawn:
		for sx2: float in [-1.0, 1.0]:
			var sb: MeshInstance3D = CineKit.beam(root, 46.0, 0.35, 3.2, Color(0.75, 0.86, 1.0, 0.16), 0.0)
			CineKit.beam_pivot(sb).position = Vector3(sx2 * 11.0, 11.6, -12.0)
			search.append(CineKit.beam_pivot(sb))
		for ux: float in [-3.1, 3.1]:
			CineKit.omni(root, Vector3(ux, 1.3, -9.2), Color(1.0, 0.7, 0.4), 2.2, 6.5)
	return {"facade": facade, "sun": sun, "env": env, "root": root, "search": search}
