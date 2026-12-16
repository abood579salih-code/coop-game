extends SceneTree
## Decor collision (art/dress/decor_collision.gd) on Level 01: exists without the art, sits on layer 5 only, is the same with and
## without the visual dressing, never covers a spawn point, plant spot, exit, canister, lever, door, or guard patrol point, leaves
## the navmesh paths between them walkable, and the floors carry footstep surface tags. Runs under -s (no autoloads).

const SCENE: String = "res://levels/level_01/level_01_greybox.tscn"
const PLAYER_R: float = 0.4

var _failures: int = 0
var _level: Node3D
var _map: RID


func _initialize() -> void:
	_level = (load(SCENE) as PackedScene).instantiate() as Node3D
	root.add_child(_level)
	_map = root.get_world_3d().navigation_map
	for i: int in 30:
		await physics_frame
		await process_frame
		if NavigationServer3D.map_get_iteration_id(_map) >= 2:
			break
	var profile: RefCounted = DressProfiles.make("level_01", _level)
	SurfaceTags.apply(_level, profile)
	DecorCollision.begin(false) # the headless pipeline: placement only
	Level01Dresser.apply(_level)
	var node: Node3D = DecorCollision.build(_level)
	var sig_headless: String = _signature(node)
	_check(node.get_child_count() > 3, "decor bodies exist without art (%d)" % node.get_child_count())
	var boxes: Array[Dictionary] = _boxes(node)
	_check(boxes.size() > 40, "enough decor boxes (%d)" % boxes.size())
	for b: Node in node.get_children():
		var sb: StaticBody3D = b as StaticBody3D
		_check(sb.collision_layer == DecorCollision.LAYER_DECOR and sb.collision_mask == 0, "%s on layer 5 only" % sb.name)
		_check(sb.has_meta(&"surface"), "%s has a surface" % sb.name)

	# Same boxes with the visuals on (windowed pipeline) so every peer agrees.
	node.free()
	var old_art: Node = _level.get_node_or_null("ArtDressing")
	if old_art != null:
		old_art.free()
	DecorCollision.begin(true)
	Level01Dresser.apply(_level)
	var node2: Node3D = DecorCollision.build(_level)
	_check(_signature(node2) == sig_headless, "decor collision identical with and without visuals")
	node2.free()
	var art: Node = _level.get_node_or_null("ArtDressing")
	if art != null:
		art.free()
	DecorCollision.visuals = true
	DecorCollision.begin(false)
	Level01Dresser.apply(_level)
	node = DecorCollision.build(_level)
	boxes = _boxes(node)

	# Keep-clear points: markers, exits, doors, patrol points.
	var keep: Array[Dictionary] = []
	for g: String in ["spawn_point", "escape_plant", "canister", "objective", "prize", "lever", "keypad", "card_reader", "keycard", "fusion_spot", "connection", "patrol_point", "guard_spawn", "gate"]:
		for n: Node in get_nodes_in_group(g):
			if n is Node3D:
				keep.append({"what": "%s %s" % [g, n.name], "p": (n as Node3D).global_position})
	for n: Node in get_nodes_in_group("exit_zone"):
		for c: Node in n.get_children():
			if c is CollisionShape3D and (c as CollisionShape3D).shape is BoxShape3D:
				var sz: Vector3 = ((c as CollisionShape3D).shape as BoxShape3D).size
				var cp: Vector3 = (c as CollisionShape3D).global_position
				for fx: float in [-0.5, 0.0, 0.5]:
					for fz: float in [-0.5, 0.0, 0.5]:
						keep.append({"what": "exit %s" % n.name, "p": cp + Vector3(sz.x * fx, -sz.y * 0.5, sz.z * fz)})
	for path: Path3D in get_nodes_in_group("patrol_path"):
		for i: int in path.curve.point_count:
			var a: Vector3 = path.global_transform * path.curve.get_point_position(i)
			var b: Vector3 = path.global_transform * path.curve.get_point_position((i + 1) % path.curve.point_count)
			for s: int in 8:
				keep.append({"what": "patrol %s leg %d" % [path.get_parent().name, i], "p": a.lerp(b, float(s) / 8.0)})
	for k: Dictionary in keep:
		_clear(boxes, k["p"], PLAYER_R, k["what"])

	# Walkable navmesh routes between the important points stay clear of decor.
	var spawn: Vector3 = (_level.get_node("SpawnPoints/S0") as Node3D).global_position
	var targets: Array[Vector3] = [(get_first_node_in_group("prize") as Node3D).global_position]
	for ex: Node in get_nodes_in_group("exit_zone"):
		targets.append((ex as Node3D).global_position + Vector3.DOWN * 1.5)
	for c: Node in get_nodes_in_group("canister"):
		var cp: Vector3 = (c as Node3D).global_position
		cp.y = 6.0 if String(c.get_meta("floor", "")) == "upper" else 0.0
		targets.append(cp)
	for bm: Node in get_nodes_in_group("phone_booth"): # the Phone Booth is used from its door side (2 m in front of the marker)
		var front: Vector3 = (bm as Node3D).global_position + (bm as Node3D).global_transform.basis * Vector3(0, 0, 1.6)
		_check(NavigationServer3D.map_get_closest_point(_map, front).distance_to(front) < 0.6, "navmesh reaches the Phone Booth door at %s" % front)
		targets.append(NavigationServer3D.map_get_closest_point(_map, front))
	for t: Vector3 in targets:
		var path: PackedVector3Array = NavigationServer3D.map_get_path(_map, spawn, t, true)
		for i: int in range(path.size() - 1):
			var len: float = path[i].distance_to(path[i + 1])
			var steps: int = maxi(int(len / 0.5), 1)
			for s: int in steps + 1:
				_clear(boxes, path[i].lerp(path[i + 1], float(s) / steps), 0.25, "route spawn to %s" % t)

	# Door tunnels (#39 snags at cells 26,10 and 13,6): the 2 m wide, 2 m long doorways carry navmesh on BOTH sides of the centre line
	# (the 0.25 m bake left only -0.3..+0.5 m, so bots and guards cut the +side jamb).
	for door: Vector2 in [Vector2(53.0, 21.0), Vector2(27.0, 13.0)]:
		for side: float in [-0.45, 0.45]:
			for dx: float in [-0.8, 0.0, 0.8]:
				var q: Vector3 = Vector3(door.x + dx, 0.0, door.y + side)
				var c: Vector3 = NavigationServer3D.map_get_closest_point(_map, q)
				_check(Vector2(c.x - q.x, c.z - q.z).length() < 0.1, "navmesh inside the door tunnel at %s" % q)

	# Footstep surfaces on the floors the player stands on.
	_surface("Floor_security_0", &"soft")
	_surface("Floor_mezzanine_16", &"soft")
	_surface("Floor_vault_7", &"metal")
	_surface("Floor_anteroom_1", &"metal")
	_check(not _level.find_child("Floor_atrium_6", true, false).has_meta(&"surface"), "atrium marble keeps the default surface")

	_level.queue_free()
	print("PASS test_decor_collision" if _failures == 0 else "FAIL test_decor_collision (%d)" % _failures)
	quit(1 if _failures > 0 else 0)


func _surface(body_name: String, want: StringName) -> void:
	var b: Node = _level.find_child(body_name, true, false)
	_check(b != null and b.has_meta(&"surface") and b.get_meta(&"surface") == want, "%s surface is %s" % [body_name, want])


func _boxes(node: Node3D) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for b: Node in node.get_children():
		for c: Node in b.get_children():
			var cs: CollisionShape3D = c as CollisionShape3D
			out.append({"xf": cs.transform, "size": (cs.shape as BoxShape3D).size})
	return out


func _signature(node: Node3D) -> String:
	var rows: Array[String] = []
	for b: Dictionary in _boxes(node):
		var xf: Transform3D = b["xf"]
		rows.append("%s|%s|%s" % [str(xf.origin.snapped(Vector3.ONE * 0.001)), str(xf.basis.get_euler().snapped(Vector3.ONE * 0.001)), str((b["size"] as Vector3).snapped(Vector3.ONE * 0.001))])
	rows.sort()
	return str(rows.size()) + ":" + str("\n".join(rows).hash())


## `p` (a point on the floor) with a margin `r` must not touch a box that reaches the walking height (y 0.1 to 1.8 above p).
func _clear(boxes: Array[Dictionary], p: Vector3, r: float, what: String) -> void:
	for b: Dictionary in boxes:
		var xf: Transform3D = b["xf"]
		var sz: Vector3 = b["size"]
		var local: Vector3 = xf.affine_inverse() * (p + Vector3(0, 0.9, 0))
		var h: Vector3 = sz * 0.5
		if absf(local.x) < h.x + r and absf(local.z) < h.z + r and absf(local.y) < h.y + 0.9:
			_check(false, "%s blocked by decor at %s" % [what, str(xf.origin)])
			return


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failures += 1
		print("  FAIL: ", what)
