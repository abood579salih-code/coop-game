extends Node
## Scratch/tool: godot --headless --path game res://cinematics/moments_cine/anchor_probe.tscn -- --level=level_01
## Dumps spawn markers, key nodes, decor roots and a coarse free-ground map so an anchor can be authored.
func _ready() -> void:
	var lv: String = "level_01"
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--level="):
			lv = a.substr(8)
	Game.level_name = lv
	var world: Node = (load("res://levels/%s/%s.tscn" % [lv, lv]) as PackedScene).instantiate()
	add_child(world)
	for i: int in 8:
		await get_tree().physics_frame
	var sp: Node = get_tree().root.find_child("SpawnPoints", true, false)
	if sp != null:
		for c: Node in sp.get_children():
			print("spawn ", c.name, " ", (c as Node3D).global_position)
	for nm: String in ["LaundryVan", "NewsBox", "ArtDressing", "Props"]:
		var n: Node = world.find_child(nm, true, false)
		print(nm, " -> ", n.get_path() if n else "none", " ", (n as Node3D).global_position if n is Node3D else "")
	var art: Node = world.find_child("ArtDressing", true, false)
	if art:
		for c: Node in art.get_children():
			print("  art child ", c.name, " ", c.get_class(), " kids=", c.get_child_count())
	for g: String in ["escape_plant", "exit_zone", "objective"]:
		for n: Node in get_tree().get_nodes_in_group(g):
			if n is Node3D:
				print(g, " ", n.name, " ", (n as Node3D).global_position)
	if "--big" in OS.get_cmdline_user_args():
		for n: Node in world.find_children("*", "VisualInstance3D", true, false):
			var vi: VisualInstance3D = n as VisualInstance3D
			var bb: AABB = vi.global_transform * vi.get_aabb()
			if vi.is_visible_in_tree() and bb.end.y > 2.0 and bb.end.z > 50.0 and bb.position.z < 70.0 and bb.position.x < 40 and bb.end.x > 0 and not vi is Light3D:
				print("BIG ", n.get_path(), " ", n.get_class(), " ", bb)
	if "--map" in OS.get_cmdline_user_args():
		var sp2: PhysicsDirectSpaceState3D = get_viewport().world_3d.direct_space_state
		for zi: int in range(20, 66, 2):
			var row: String = "%3d " % zi
			for xi: int in range(-10, 90, 2):
				var g: Variant = CineStage.ground(sp2, Vector3(xi, 0.5, zi))
				var q: bool = CineStage.sphere_blocked(sp2, Vector3(xi, 1.0, zi), 0.5)
				row += "#" if q else ("." if g != null else " ")
			print(row)
	if "--scan" in OS.get_cmdline_user_args():
		_scan(world)
	get_tree().quit(0)


## Scans a grid of anchors x headings with the van_arrival footprint and prints the spots that pass (decor included).
func _scan(world: Node) -> void:
	var van: CineMoment = (load("res://cinematics/moments_cine/van_arrival.tscn") as PackedScene).instantiate() as CineMoment
	var spec: Dictionary = van.stage_spec()
	spec.erase("backdrop")
	spec.erase("segs")
	spec.erase("cam_spheres")
	spec.erase("sky")
	var space: PhysicsDirectSpaceState3D = get_viewport().world_3d.direct_space_state
	var decor: Array[AABB] = CineStage.decor_aabbs(world)
	print("decor aabbs: ", decor.size())
	var xmin: float = 0.0
	var xmax: float = 80.0
	var zmin: float = 40.0
	var zmax: float = 56.0
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--box="):
			var v: PackedStringArray = a.substr(6).split(",")
			xmin = v[0].to_float(); xmax = v[1].to_float(); zmin = v[2].to_float(); zmax = v[3].to_float()
	var hits: int = 0
	var ranked: Array = []
	var hs: Array[float] = [0.0, 90.0, 180.0, 270.0]
	for a2: String in OS.get_cmdline_user_args():
		if a2.begins_with("--h="):
			hs = [a2.substr(4).to_float()]
	for h: float in hs:
		var x: float = xmin
		while x <= xmax:
			var z: float = zmin
			while z <= zmax:
				var g: Variant = CineStage.ground(space, Vector3(x, 0.5, z))
				if g != null:
					var xf: Transform3D = Transform3D(Basis(Vector3.UP, deg_to_rad(h)), g as Vector3)
					var rep: Array[String] = CineStage.footprint_report(space, xf, spec, decor)
					if rep.is_empty():
						print("CLEAR h=", h, " at ", g)
						hits += 1
					else:
						ranked.append([rep.size(), h, g, rep])
				z += 1.0
			x += 1.0
	ranked.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for r: Array in ranked.slice(0, 40):
		print("BEST fails=", r[0], " h=", r[1], " at ", r[2])
		for e: String in r[3]:
			print("      ", e)
	print("clear spots: ", hits)
