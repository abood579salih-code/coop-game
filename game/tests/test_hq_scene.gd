extends SceneTree
## HQ "The Daily Caper": the generated shell loads (script-free greybox + HqBuilder, because World needs the autoloads that
## do not exist under -s), has 4 spawn points on the Loading Dock standing on solid floor, every zone with collision, the
## five stations with the exact prompt wording, six tubes, the vault door, walls with real door openings.

const SCENE: String = "res://hq/hq_greybox.tscn"

var _failures: int = 0
var _root: Node3D
var _refs: Dictionary


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failures += 1
		print("  FAIL: ", what)


func _initialize() -> void:
	var packed: PackedScene = load(SCENE) as PackedScene
	if packed == null:
		print("FAIL test_hq_scene (greybox scene missing)")
		quit(1)
		return
	_root = packed.instantiate() as Node3D
	root.add_child(_root)
	Meta.save_path = "user://test_hq_scene_profile.json"
	Meta.set_profile(MetaProfile.fresh(1700000000))
	_refs = HqBuilder.build(_root)
	for i: int in 4:
		await physics_frame

	# hq.tscn exists and wires hq.gd over the greybox
	var tscn: String = FileAccess.get_file_as_string("res://hq/hq.tscn")
	_check(tscn.contains("res://hq/hq.gd") and tscn.contains("res://hq/hq_greybox.tscn"), "hq.tscn uses hq.gd over the greybox")
	_check(FileAccess.get_file_as_string("res://hq/hq.gd").contains("extends World"), "hq.gd extends World")

	# spawn points: 4, in the Loading Dock, on solid floor
	var sp: Node3D = _root.get_node("SpawnPoints")
	_check(sp.get_child_count() == 4, "4 spawn points (got %d)" % sp.get_child_count())
	var space: PhysicsDirectSpaceState3D = _root.get_world_3d().direct_space_state
	for m: Node3D in sp.get_children():
		_check(HqLayout.zone_at(m.position) == "dock", "%s is on the Loading Dock" % m.name)
		var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(m.global_position + Vector3(0, 1, 0), m.global_position + Vector3(0, -2, 0))
		_check(not space.intersect_ray(q).is_empty(), "floor under %s" % m.name)

	# every zone has collision (floors and walls)
	var surf: HqSurf = _refs["surf"]
	for z: String in ["hall", "dock", "vault", "morgue", "wardrobe", "break", "roof"]:
		var body: Node = surf.root.get_node_or_null("Col_" + z)
		_check(body != null and body.get_child_count() > 0, "zone %s has collision" % z)
	# zone sizes match the brief
	_check(HqLayout.zone_size("hall") == Vector3(14, 6, 10), "Press Hall 14x10, ceiling 6")
	_check(HqLayout.zone_size("dock") == Vector3(8, 4, 6), "Loading Dock 8x6, ceiling 4")
	_check(HqLayout.zone_size("vault").x == 10.0 and HqLayout.zone_size("vault").z == 8.0, "Trophy Vault 10x8")
	_check(HqLayout.zone_size("morgue").x == 6.0 and HqLayout.zone_size("morgue").z == 5.0, "Morgue 6x5")
	_check(HqLayout.zone_size("wardrobe").x == 5.0 and HqLayout.zone_size("wardrobe").z == 5.0, "Wardrobe 5x5")
	_check(HqLayout.zone_size("break").x == 8.0 and HqLayout.zone_size("break").z == 4.0 and HqLayout.zone_pos("break").y == 3.0, "Break Room 8x4 at +3 m")
	_check(HqLayout.zone_size("roof").x == 6.0 and HqLayout.zone_size("roof").z == 6.0, "Roof 6x6")

	# stations and the exact prompt wording from the brief
	var want: Dictionary = {
		"van": "E: Pick a job", "editor_desk": "E: Spend Fame", "wardrobe": "E: Change your look",
		"chalkboard": "E: Check crew records", "lectern": "E: Read the back issues",
	}
	var stations: Dictionary = _refs["stations"]
	for id: String in want:
		var st: HqStation = stations.get(id) as HqStation
		_check(st != null, "station %s exists" % id)
		if st != null:
			_check(st.prompt == want[id], "station %s prompt is '%s' (got '%s')" % [id, want[id], st.prompt])
			_check(st.is_in_group(Interactable.GROUP) and st.is_inside_tree(), "station %s is an Interactable in the tree" % id)
	_check(HqStation.PROMPTS["crate"] == "E: Crack it open", "crate prompt")
	_check(_root.get_tree().get_nodes_in_group(&"hq_station").size() == 5, "5 stations before any crate (got %d)" % _root.get_tree().get_nodes_in_group(&"hq_station").size())

	# six pneumatic tubes, one per upgrade branch; drying line; vault door; trophy room; ledger; delighters
	_check((_refs["tubes"] as Dictionary).size() == 6, "six tubes")
	for b: String in HqLayout.BRANCH_ORDER:
		_check(_root.get_node_or_null("Tube_" + b) != null, "tube for branch %s" % b)
	_check(_refs.has("drying_line") and _refs.has("vault_door") and _refs.has("trophy_room") and _refs.has("scrapbook") and _refs.has("delight"), "drying line, vault door, trophy room, scrapbook, delighters")
	_check((_refs["press_rollers"] as Array).size() == 12, "rotary press has 12 rollers")

	# lights at the brief's colour temperatures (2700 to 3000 K = warm: red channel at full, blue lowest)
	var lights: Array = _refs["lights"]
	_check(lights.size() >= 15, "at least 15 practical lights (got %d)" % lights.size())
	var warm: bool = true
	for l: Light3D in lights:
		if l.name == "NeonGlow":
			continue
		warm = warm and l.light_color.r >= 0.99 and l.light_color.b < l.light_color.g
	_check(warm, "all practicals are warm (2700-3000K)")
	_check(HqLayout.kelvin(2700.0).b < HqLayout.kelvin(3000.0).b, "3000K is bluer than 2700K")

	# walls have real thickness with door openings: hall<->dock doorway (x=0) is open, the wall beside it is solid
	var open_hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(0, 1.0, 4.4), Vector3(0, 1.0, 6.2)))
	_check(open_hit.is_empty(), "the hall-to-dock doorway at x=0 is open")
	var wall_hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(-2.5, 1.0, 4.4), Vector3(-2.5, 1.0, 6.2)))
	_check(not wall_hit.is_empty(), "the wall beside the doorway is solid")
	var thick: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(-2.5, 1.0, 6.2), Vector3(-2.5, 1.0, 4.4)))
	if not wall_hit.is_empty() and not thick.is_empty():
		var t: float = absf(float(thick["position"].z) - float(wall_hit["position"].z))
		_check(absf(t - HqLayout.WALL) < 0.02, "wall is 0.3 m thick (measured %.3f)" % t)
	var vault_closed: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(6.0, 1.0, 2.5), Vector3(8.0, 1.0, 2.5)))
	_check(not vault_closed.is_empty(), "the vault door panel blocks the vault doorway while closed")
	var man_door: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(-5.0, 1.0, 2.8), Vector3(-9.0, 1.0, 2.8)))
	_check(not man_door.is_empty(), "hall west wall is solid beside the morgue door")
	var morgue_door: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(-6.0, 1.0, 1.4), Vector3(-8.5, 1.0, 1.4)))
	_check(morgue_door.is_empty(), "the morgue doorway is open")

	# the mezzanine is reachable: ramp collision from the hall floor up to y=3
	var up: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(-1.5, 4.0, -4.2), Vector3(-1.5, 0.0, -4.2)))
	_check(not up.is_empty() and absf(float(up["position"].y) - 3.0) < 0.4, "stair ramp reaches the break room floor (y=%s)" % (str(up["position"].y) if not up.is_empty() else "none"))

	_root.queue_free()
	DirAccess.remove_absolute("user://test_hq_scene_profile.json")
	print("PASS test_hq_scene" if _failures == 0 else "FAIL test_hq_scene (%d)" % _failures)
	quit(1 if _failures > 0 else 0)
