class_name SliceDresser
extends RefCounted
## Set dressing for the vertical-slice level: the street (z 0..60, x -20..20) with the Collector's lair at its north end.


static func apply(world: Node3D) -> void:
	Level01Dresser.begin_batch()
	var root: Node3D = Node3D.new()
	root.name = "ArtDressing"
	world.add_child(root)
	var st: StreetDresser = StreetDresser.new()
	st.center = Vector3(0, 0, 0)
	st.d = Vector3.BACK
	st.side = Vector3.RIGHT
	st.length = 60.0
	st.road_half = 12.5
	st.walk_a = 7.5
	st.walk_b = 7.5
	st.seed_v = 5
	var av: Dictionary = Level01Dresser.collect_avoid(world)
	st.avoid = av["pts"]
	st.avoid_rects = av["rects"]
	for sp: String in ["SpotCar", "SpotZipline"]:
		var n: Node = world.get_node_or_null(sp)
		if n is Node3D:
			var p: Vector3 = (n as Node3D).global_position
			st.avoid.append(Vector4(p.x, p.y, p.z, 5.0))
	st.avoid.append(Vector4(-6, 0, 42, 5.0)) # extraction
	st.avoid.append(Vector4(-13, 0, 29, 3.0))
	st.avoid.append(Vector4(4, 0, 37, 3.0))
	st.avoid.append(Vector4(0, 0, 3, 5.0)) # lair door
	st.avoid_rects.append(Rect2(4.0, 6.0, 17.0, 20.0)) # building opposite + its ramp
	st.batch = Level01Dresser.batch
	st.batch_ns = Level01Dresser.batch_ns
	st.build(root)
	# lair front
	if DecorCollision.visuals:
		var front: MeshInstance3D = PropFactory.instance("museum_front", 15, 0.0)
		front.position = Vector3(0, 0, 0.0)
		root.add_child(front)
		var title: Label3D = Label3D.new()
		title.text = "THE COLLECTOR"
		title.font_size = 160
		title.pixel_size = 0.0075
		title.modulate = Color("f5b800")
		title.outline_modulate = Color("5a3a00")
		title.outline_size = 26
		title.shaded = false
		title.position = Vector3(0, 6.9, 0.05)
		title.visibility_range_end = 120.0
		root.add_child(title)
	if DecorCollision.visuals:
		_windows(root)
	_interior(root)
	if DecorCollision.visuals:
		Backdrop.build_skyline(root, Rect2(-62, -80, 124, 190), 190.0, 33)
		Backdrop.build_shop_row(root, Vector3(-22, 0, 2), Vector3.BACK, Vector3.LEFT, 58.0, 8)
		Backdrop.build_shop_row(root, Vector3(22, 0, 2), Vector3.BACK, Vector3.RIGHT, 58.0, 12)
	Level01Dresser.end_batch(root)


static func _windows(root: Node3D) -> void:
	var k: MeshKit = MeshKit.new(3)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5
	for x: float in [-13.0, -9.0, 9.0, 13.0]:
		for row: Array in [[1.2, 3.4], [6.3, 8.9]]:
			var y0: float = row[0]
			var y1: float = row[1]
			k.pane(1, Vector3(x, (y0 + y1) * 0.5, 0.05), Vector3.RIGHT, Vector3.BACK, 1.8, y1 - y0, rng.randf_range(0.5, 9.0))
			k.box(0, Vector3(x, y1 + 0.08, 0.06), Vector3(2.2, 0.16, 0.14), 0.02)
			k.box(0, Vector3(x, (y0 + y1) * 0.5, 0.06), Vector3(0.07, y1 - y0, 0.1), 0.01)
			k.box(0, Vector3(x - 0.92, (y0 + y1) * 0.5, 0.06), Vector3(0.12, y1 - y0, 0.12), 0.02)
			k.box(0, Vector3(x + 0.92, (y0 + y1) * 0.5, 0.06), Vector3(0.12, y1 - y0, 0.12), 0.02)
			k.box(0, Vector3(x, y0 - 0.07, 0.12), Vector3(2.4, 0.14, 0.32), 0.03)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "FacadeWindows"
	mi.mesh = k.build([ArtMats.get_mat("painted_dark"), ArtMats.get_mat("window_pane"), ArtMats.get_mat("window_dark")])
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)


static func _interior(root: Node3D) -> void:
	var m: Node3D = Node3D.new()
	m.name = "LairProps"
	root.add_child(m)
	var up: float = PI * 0.5
	var v: int = 0
	for z: float in [-8.0, -5.0, -2.5]:
		Level01Dresser._place(m, "frame", v, Vector3(-15.33, 2.6, z), up, 45.0)
		Level01Dresser._place(m, "frame", v + 2, Vector3(15.33, 2.6, z), -up, 45.0)
		v += 1
	Level01Dresser._place(m, "statue", 0, Vector3(-13.0, 0, -8.0), PI * 0.25, 60.0)
	Level01Dresser._place(m, "statue", 0, Vector3(13.0, 0, -8.0), -PI * 0.25, 60.0)
	Level01Dresser._place(m, "potted_plant", 0, Vector3(-14.4, 0, -1.4), 0.0, 50.0)
	Level01Dresser._place(m, "potted_plant", 1, Vector3(14.4, 0, -1.4), 0.0, 50.0)
	Level01Dresser._chandelier(m, Vector3(0, 4.5, -5.0), 1.2, 4.0)
