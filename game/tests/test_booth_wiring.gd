extends SceneTree
## Phone Booth wiring (level 01): the marker exists in the JSON and the generated scene, sits off every patrol leg and inside
## the atrium nook, the prop builds, decor collision covers it, Juice rules, and every perk/level/curse effect the game reads
## (BoothLoadout pure rules + the live node lookups). Runs under -s (no autoloads); the 2-process replication check is scenario pb_*.

const SCENE: String = "res://levels/level_01/level_01_greybox.tscn"

var _failures: int = 0


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failures += 1
		print("  FAIL: ", what)


func _initialize() -> void:
	_test_juice()
	_test_loadout_rules()
	await _test_loadout_node()
	_test_json()
	await _test_scene_and_decor()
	_test_prop()
	print("PASS test_booth_wiring" if _failures == 0 else "FAIL test_booth_wiring (%d)" % _failures)
	quit(1 if _failures > 0 else 0)


func _test_juice() -> void:
	_check(JuiceRules.earned({}) == 40, "pocket money 40 with no stats")
	_check(JuiceRules.earned({"powers_used": 3.0, "revives_given": 1.0, "fusions_ok": 2.0}) == 40 + 15 + 15 + 40, "juice from stats")
	_check(JuiceRules.earned({"powers_used": 99.0}) == 40 + 50, "power use juice is capped")
	_check(BoothLoadout.start_juice({}, "juice_box") == 55, "juice_box adds 15")


func _entry(perk: String, levels: Dictionary, cursed: Array) -> Dictionary:
	return {"perk_id": perk, "power_levels": levels, "cursed": cursed, "juice_left": 0}


func _test_loadout_rules() -> void:
	_check(is_equal_approx(BoothLoadout.cooldown_mult_for({}, "phase"), 1.0), "no entry: cooldown x1")
	var e: Dictionary = _entry("", {"phase": 1, "grow": 2, "swap": 3}, [])
	_check(is_equal_approx(BoothLoadout.cooldown_mult_for(e, "phase"), 1.0), "L1 cooldown x1")
	_check(is_equal_approx(BoothLoadout.cooldown_mult_for(e, "grow"), 0.85), "L2 cooldown x0.85")
	_check(is_equal_approx(BoothLoadout.cooldown_mult_for(e, "swap"), 0.7), "L3 cooldown x0.7")
	_check(is_equal_approx(BoothLoadout.duration_mult_for(e, "swap"), 1.25), "L3 lasts 1.25x")
	_check(is_equal_approx(BoothLoadout.duration_mult_for(e, "grow"), 1.0), "L2 duration unchanged")
	var c: Dictionary = _entry("second_wind", {"phase": 1}, ["phase"])
	_check(is_equal_approx(BoothLoadout.cooldown_mult_for(c, "phase"), 0.6 * 0.9), "cursed x0.6 stacks with second_wind x0.9")
	_check(is_equal_approx(BoothLoadout.duration_mult_for(c, "phase"), 1.5), "cursed lasts 1.5x")


func _test_loadout_node() -> void:
	var l: BoothLoadout = BoothLoadout.new()
	root.add_child(l)
	await process_frame
	var results: Array = [
		{"peer_id": 1, "perk_id": "quirk_polish", "power_levels": {"phase": 2, "shrink": 1}, "cursed": ["shrink"], "juice_left": 5},
		{"peer_id": 2, "perk_id": "lucky_sock", "power_levels": {}, "cursed": [], "juice_left": 40},
		{"peer_id": 3, "perk_id": "fusion_flair", "power_levels": {}, "cursed": [], "juice_left": 0},
		{"peer_id": 4, "perk_id": "comfy_shoes", "power_levels": {}, "cursed": [], "juice_left": 0},
		{"peer_id": 5, "perk_id": "emergency_wig", "power_levels": {}, "cursed": [], "juice_left": 0},
		{"peer_id": 6, "perk_id": "plot_armor", "power_levels": {}, "cursed": [], "juice_left": 0},
		{"peer_id": 7, "perk_id": "cape_clip", "power_levels": {}, "cursed": [], "juice_left": 0},
	]
	l.apply_results(results)
	_check(l.level_of(1, "phase") == 2 and l.level_of(1, "grow") == 1 and l.level_of(9, "phase") == 1, "level lookups default to 1")
	_check(l.is_cursed(1, "shrink") and not l.is_cursed(1, "phase") and not l.is_cursed(2, "shrink"), "cursed lookups")
	_check(is_equal_approx(BoothLoadout.cooldown_mult(self, 1, &"phase"), 0.85), "live cooldown lookup")
	_check(is_equal_approx(BoothLoadout.interact_mult(self, 2), 1.2) and is_equal_approx(BoothLoadout.interact_mult(self, 1), 1.0), "lucky_sock only for its owner")
	_check(is_equal_approx(BoothLoadout.fusion_fail_mult(self, 3), 0.7) and is_equal_approx(BoothLoadout.fusion_fail_mult(self, 2), 1.0), "fusion_flair only for its owner")
	_check(BoothLoadout.cursed_noise(self, 1, &"shrink") == 6.0 and BoothLoadout.cursed_noise(self, 1, &"phase") == 0.0, "cursed uses are loud, others are not")
	_check(BoothLoadout.consume_quirk_skip(self, 1) and not BoothLoadout.consume_quirk_skip(self, 1), "quirk_polish: one skip per floor")
	_check(not BoothLoadout.consume_quirk_skip(self, 2), "no quirk_polish, no skip")
	_check(is_equal_approx(BoothLoadout.noise_mult(self, 4), 0.8) and is_equal_approx(BoothLoadout.noise_mult(self, 1), 1.0), "comfy_shoes: footstep radius x0.8, owner only")
	_check(is_equal_approx(BoothLoadout.disguise_vis_mult(self, 5), 0.7) and is_equal_approx(BoothLoadout.disguise_vis_mult(self, 4), 1.0), "emergency_wig: disguise suspicion x0.7, owner only")
	_check(BoothLoadout.consume_floor_charge(self, 6, "plot_armor") and not BoothLoadout.consume_floor_charge(self, 6, "plot_armor"), "plot_armor: once per floor")
	_check(BoothLoadout.consume_floor_charge(self, 7, "cape_clip") and not BoothLoadout.consume_floor_charge(self, 7, "cape_clip"), "cape_clip: once per floor")
	_check(not BoothLoadout.consume_floor_charge(self, 7, "plot_armor") and not BoothLoadout.consume_floor_charge(self, 1, "cape_clip"), "floor charges only for their own perk")
	var gt: GuardTarget = GuardTarget.make(4, Vector3.ZERO, 3.0, GuardTarget.DISGUISED)
	_check(is_equal_approx(gt.vis_mult * BoothLoadout.disguise_vis_mult(self, 5), 0.15 * 0.7), "wig stacks on the disguise multiplier")
	var snap: Array = l.snapshot()
	var l2: BoothLoadout = BoothLoadout.new()
	l2.apply_results(snap)
	_check(l2.entries == l.entries, "snapshot round trip (late joiner sync) gives the same entries")
	l.apply_results([])
	_check(l.entries.is_empty() and is_equal_approx(BoothLoadout.cooldown_mult(self, 1, &"phase"), 1.0), "a new floor clears the loadout")
	l.queue_free()
	l2.free()


func _test_json() -> void:
	var a: String = FileAccess.get_file_as_string("res://levels/level_01/level_01.json")
	var d: Dictionary = JSON.parse_string(a) as Dictionary
	var found: Dictionary = {}
	for m: Variant in d["markers"]:
		if (m as Dictionary)["id"] == "phone_booth":
			found = m
	_check(not found.is_empty() and found["type"] == "phone_booth" and found["floor"] == "ground", "phone_booth marker in level_01.json")
	_check(found.get("cell", []) == [25.0, 17.0], "booth sits in the atrium stair nook [25,17]")


func _test_scene_and_decor() -> void:
	var level: Node3D = (load(SCENE) as PackedScene).instantiate() as Node3D
	root.add_child(level)
	for i: int in 3:
		await physics_frame
	var marks: Array[Node] = get_nodes_in_group("phone_booth")
	_check(marks.size() == 1, "one phone_booth marker in the scene")
	if marks.is_empty():
		return
	var p: Vector3 = (marks[0] as Node3D).global_position
	_check(is_equal_approx(p.x, 51.0) and is_equal_approx(p.z, 35.0) and is_equal_approx(p.y, 0.0), "booth at (51, 0, 35): %s" % p)
	# Off every guard patrol leg by at least 3 m (decor_collision test also checks the player-width clearance).
	var worst: float = 1e9
	for path: Path3D in get_nodes_in_group("patrol_path"):
		for i: int in path.curve.point_count:
			var a: Vector3 = path.global_transform * path.curve.get_point_position(i)
			var b: Vector3 = path.global_transform * path.curve.get_point_position((i + 1) % path.curve.point_count)
			if absf(a.y - p.y) > 2.0:
				continue
			var q: Vector3 = Vector3(p.x, a.y, p.z)
			var ab: Vector3 = b - a
			var t: float = clampf((q - a).dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
			worst = minf(worst, q.distance_to(a + ab * t))
	_check(worst >= 3.0, "booth is %.1f m from the nearest ground patrol leg (>= 3)" % worst)
	# Decor collision: a box on layer 5 appears for the booth, headless and with visuals.
	var profile: RefCounted = DressProfiles.make("level_01", level)
	SurfaceTags.apply(level, profile)
	DecorCollision.begin(false)
	Level01Dresser.apply(level)
	var node: Node3D = DecorCollision.build(level)
	var hit: bool = false
	for b: Node in node.get_children():
		for c: Node in b.get_children():
			var cs: CollisionShape3D = c as CollisionShape3D
			if cs != null and cs.global_position.distance_to(p + Vector3(0, 1.3, 0)) < 0.05 and (cs.shape as BoxShape3D).size.is_equal_approx(Vector3(1.1, 2.6, 1.1)):
				hit = true
	_check(hit, "decor collision box for the booth exists (headless placement)")
	level.queue_free()


func _test_prop() -> void:
	var m: ArrayMesh = PropFactory.mesh("phone_booth", 0)
	_check(m.get_surface_count() == 4, "booth mesh has 4 surfaces (%d)" % m.get_surface_count())
	var tris: int = 0
	for s: int in m.get_surface_count():
		tris += (m.surface_get_arrays(s)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	_check(tris > 100 and tris < 1500, "booth is cheap: %d triangles" % tris)
	var bb: AABB = m.get_aabb()
	_check(bb.size.y > 2.4 and bb.size.y < 2.9 and bb.size.x < 1.4 and bb.position.y > -0.01, "booth ~2.6 m tall, origin at the feet: %s" % bb)
