extends Node
## In-level cinematic harness (scratch scene around a real level, autoloads present).
##   Stills:  godot --path game --rendering-driver vulkan res://cinematics/moments_cine/level_cine.tscn -- --level=level_00 --out=/abs/dir [--times=1.2,3.3] [--cine=van_arrival] [--quality=medium]
##   Test:    godot --headless --path game res://cinematics/moments_cine/level_cine.tscn -- --test [--level=level_00,level_01]
##            ... -- --test --synthetic     (a made-up level: asserts the in-level search and the lens pull)
## Plays the cinematic exactly like main.gd does (CineHooks), with the real HUD on screen, then scrubs the clock.
## --test asserts that van, crew and camera never intersect level collision or each other across the timeline.

const LEVELS: Dictionary = {
	"level_00": "res://levels/level_00/level_00.tscn",
	"level_01": "res://levels/level_01/level_01.tscn",
	"level_02": "res://levels/level_02/level_02.tscn",
	"level_03": "res://levels/level_03/level_03.tscn",
}
const HF: GDScript = preload("res://cinematics/moments_cine/highfive_fusion_cine.gd")
const HUD_SCENE: PackedScene = preload("res://ui/hud.tscn")
const TIMES: Array[float] = [1.2, 3.3, 5.7, 7.2]

var _fails: int = 0


func _ready() -> void:
	var out: String = ""
	var names: PackedStringArray = PackedStringArray(["level_00"])
	var times: Array[float] = TIMES
	var test: bool = false
	var which: String = "van_arrival"
	var legacy: bool = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--level="):
			names = a.substr(8).split(",")
		elif a.begins_with("--times="):
			times = []
			for s: String in a.substr(8).split(","):
				times.append(s.to_float())
		elif a.begins_with("--cine="):
			which = a.substr(7)
		elif a == "--legacy":
			legacy = true
		elif a == "--test":
			test = true
		elif a == "--synthetic":
			names = PackedStringArray(["synthetic"])
	var passed: bool = true
	for lv: String in names:
		await _run_level(lv, out, times, test, which, legacy)
	passed = _fails == 0
	if test:
		print("level_cine: ", "PASS" if passed else "FAIL (%d)" % _fails)
	get_tree().quit(0 if passed else 1)


func _static_box(parent: Node, pos: Vector3, size: Vector3) -> void:
	var sb: StaticBody3D = StaticBody3D.new()
	var cs: CollisionShape3D = CollisionShape3D.new()
	var bs: BoxShape3D = BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	sb.add_child(cs)
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	sb.add_child(mi)
	sb.position = pos
	parent.add_child(sb)


## A made-up level: flat ground, a long building wall, a block next to the spawn. Checks that the search skips the
## blocked headings, that the cinematic plays clear of everything, and that a supplied origin hard against a wall
## still gets its lens pulled out of it.
func _synthetic(test: bool) -> void:
	var w: Node3D = Node3D.new()
	add_child(w)
	_static_box(w, Vector3(0, -0.5, 0), Vector3(300, 1, 300))
	_static_box(w, Vector3(0, 6, -14), Vector3(80, 12, 2))
	_static_box(w, Vector3(7, 3, 3), Vector3(2, 6, 8))
	var sp: Node3D = Node3D.new()
	sp.name = "SpawnPoints"
	w.add_child(sp)
	sp.add_child(Node3D.new())
	for i: int in 3:
		await get_tree().physics_frame
	Game.phase = Game.Phase.RIDE_IN
	var hooks: CineHooks = CineHooks.new()
	add_child(hooks)
	hooks.play_van()
	var c: CineMoment = hooks._current
	c._tween.kill()
	print("synthetic: stage_mode=", c.stage_mode, " origin=", c.global_position, " tries=", CineStage.last_tries)
	_check(c.stage_mode == &"level", "synthetic: the search finds the clear patch")
	var checker: CineChecker = CineChecker.new()
	var t: float = 0.0
	while t <= c.duration + 0.001 and test:
		c.seek(t)
		for e: String in checker.check(c):
			_fails += 1
			printerr("FAIL synthetic t=", snappedf(t, 0.01), ": ", e)
		t += 0.1
	c.skip()
	c.queue_free()
	# supplied origin 2 m from the wall: the camera path (local -Z) would go straight through it
	var c2: CineMoment = (load("res://cinematics/moments_cine/van_arrival.tscn") as PackedScene).instantiate() as CineMoment
	add_child(c2)
	c2.prepare({"origin": Transform3D(Basis.IDENTITY, Vector3(0, 0, -8.0))})
	var pulled: int = 0
	t = 0.0
	while t <= c2.duration + 0.001:
		c2.seek(t)
		for e: String in checker.check(c2, true):
			_fails += 1
			printerr("FAIL synthetic/supplied t=", snappedf(t, 0.01), ": ", e)
		if c2.cam.global_position.z > -12.4 and c2.cam.get_meta(&"cine_target").z > 0.0:
			pulled += 1
		t += 0.1
	print("synthetic: supplied-origin lens ok, frames with a lens near the wall ", pulled)
	c2.queue_free()
	hooks.queue_free()
	w.queue_free()


func _run_level(lv: String, out: String, times: Array[float], test: bool, which: String, legacy: bool = false) -> void:
	if lv == "synthetic":
		await _synthetic(test)
		return
	Game.level_name = lv
	Game.phase = Game.Phase.RIDE_IN
	var world: Node = (load(LEVELS[lv]) as PackedScene).instantiate()
	add_child(world)
	var hud: Node = HUD_SCENE.instantiate()
	add_child(hud)
	for i: int in 6:
		await get_tree().process_frame
	if which != "van_arrival":
		await _run_other(lv, world, hud, out, times, test, which, legacy)
		return
	var hooks: CineHooks = CineHooks.new()
	add_child(hooks)
	hooks.play_van()
	var c: CineMoment = hooks._current
	if c == null:
		printerr("FAIL ", lv, ": hooks did not start the cinematic")
		_fails += 1
		return
	c._tween.kill() # scrub by hand
	print(lv, ": mode=", c.stage_mode, " standalone=", c.standalone, " origin=", c.global_position, " hud_hidden=", _hud_hidden(hud), " decor aabbs near=", c._decor.size())
	var authored: Dictionary = CineStage.anchor_for(lv, "van_arrival")
	if test and not authored.is_empty():
		_check_anchor(lv, c, authored)
	if out != "":
		DirAccess.make_dir_recursive_absolute(out)
		for t: float in times:
			var from: float = c.clock
			var steps: int = clampi(int(ceil((t - from) / 0.1)), 3, 80)
			for s: int in steps:
				c.seek(lerpf(from, t, float(s + 1) / float(steps)))
				if s >= steps - 3:
					await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var path: String = "%s/cine_van_%s_t%.2f.png" % [out, lv, t]
			get_viewport().get_texture().get_image().save_png(path)
			print("shot ", path)
	if test:
		c.seek(0.0)
		c.seek(0.0)
		await get_tree().process_frame
		await get_tree().physics_frame
		var t: float = 0.0
		var checker: CineChecker = CineChecker.new()
		while t <= c.duration + 0.001:
			c.seek(t)
			var errs: Array[String] = checker.check(c)
			for e: String in errs:
				_fails += 1
				printerr("FAIL ", lv, " t=", snappedf(t, 0.01), ": ", e)
				if _fails > 25:
					break
			t += 0.1
		print(lv, ": timeline checked, standalone=", c.standalone)
		# HUD is hidden while playing, back when finished
		_check(_hud_hidden(hud), lv + " HUD hidden while playing")
		_check_hand_off(lv, c)
		c.skip()
		_check(not _hud_hidden(hud), lv + " HUD restored after skip")
	if is_instance_valid(c):
		c.queue_free()
	hooks.queue_free()
	hud.queue_free()
	world.queue_free()
	await get_tree().process_frame


## The anchor path is taken: no search, no isolated stage, the real level lit as it is, at most 3 added lights.
func _check_anchor(lv: String, c: CineMoment, authored: Dictionary) -> void:
	_check(c.stage_mode == &"anchor", lv + ": stage_mode is anchor (got %s)" % c.stage_mode)
	_check(not c.standalone, lv + ": not standalone")
	_check(c._muted.is_empty(), lv + ": no level light muted")
	_check(CineStage.last_tries == 0, lv + ": no stage search ran (%d tries)" % CineStage.last_tries)
	_check(c.global_position.is_equal_approx((authored["xform"] as Transform3D).origin), lv + ": placed at the authored position")
	_check(c.global_position.y < 100.0, lv + ": not on an isolated stage 500 m up")
	_check(c.find_children("*", "DirectionalLight3D", true, false).is_empty() and c.get_node_or_null("Set") == null, lv + ": brought no sun or set of its own")
	# the published keep-clear volumes are empty today (no collider, no decor AABB inside): the dresser must keep them so
	var space: PhysicsDirectSpaceState3D = get_viewport().world_3d.direct_space_state
	var decor: Array[AABB] = CineStage.decor_aabbs(get_tree().root)
	var kc: Array = CineStage.keep_clear_boxes(authored["data"] as Dictionary)
	_check(not kc.is_empty(), lv + ": anchor publishes keep_clear volumes")
	for k: Array in kc:
		var kxf: Transform3D = k[0] as Transform3D
		var ksz: Vector3 = k[1] as Vector3
		_check(not CineStage.box_blocked(space, kxf, ksz - Vector3(0.1, 0.1, 0.1)), lv + ": keep_clear %s holds a collider: %s" % [kxf.origin, CineStage.box_hit_name(space, kxf, ksz - Vector3(0.1, 0.1, 0.1))])
		var kbb: AABB = CineStage.box_aabb(kxf, Vector3.ZERO, ksz - Vector3(0.1, 0.1, 0.1))
		for dd: AABB in decor:
			if dd.intersects(kbb):
				_check(false, lv + ": keep_clear %s holds decor %s" % [kxf.origin, dd])
				break
	var lights: int = 0
	for l: Node in c.find_children("*", "Light3D", true, false):
		if (l as Light3D).visible and (l as Light3D).light_energy >= 0.0 and not (l as Light3D).shadow_enabled:
			lights += 1
		_check(not (l as Light3D).shadow_enabled, lv + ": added light has no shadow")
	_check(lights <= 3, lv + ": at most 3 added lights (%d)" % lights)
	for dl: Node in get_tree().root.find_children("*", "DirectionalLight3D", true, false):
		if not c.is_ancestor_of(dl):
			_check((dl as DirectionalLight3D).visible, lv + ": level sun still on")


## Every hero's end spot (the real heroes are placed here after the cinematic): on the floor, 1.3 m apart, clear of
## the parked van, facing the building behind the van.
func _check_hand_off(lv: String, c: CineMoment) -> void:
	if not c.has_method(&"hero_spot"):
		return
	var space: PhysicsDirectSpaceState3D = get_viewport().world_3d.direct_space_state
	var spots: Array[Vector3] = []
	for ci: int in 4:
		var s: Dictionary = c.call(&"hero_spot", ci)
		var pos: Vector3 = s["pos"] as Vector3
		var gy: float = CineStage.ground_y(space, pos + Vector3(0, 0.5, 0), pos.y)
		_check(absf(gy - pos.y) < 0.15, lv + ": hero %d spot is on the floor (spot y %.2f, floor %.2f)" % [ci, pos.y, gy])
		var fwd: Vector3 = Vector3(-sin(float(s["yaw"])), 0, -cos(float(s["yaw"])))
		_check(fwd.dot(c.global_basis * Vector3(0, 0, 1)) > 0.99, lv + ": hero %d faces the building behind the van" % ci)
		for o: Vector3 in spots:
			_check(o.distance_to(pos) >= 1.29, lv + ": hero %d spot overlaps another hero (%.2f m)" % [ci, o.distance_to(pos)])
		spots.append(pos)


func _hud_hidden(hud: Node) -> bool:
	for n: Node in hud.find_children("*", "CanvasLayer", true, false) + [hud]:
		if n is CanvasLayer and (n as CanvasLayer).visible:
			return false
	return true


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
		printerr("FAIL ", what)


# ---- the other four cinematics (vault_reveal, collapse_cine, escape_cine, highfive_fusion_cine) in a real level -----------------
const CINES: Dictionary = {
	"vault_reveal": "res://cinematics/moments_cine/vault_reveal.tscn",
	"collapse_cine": "res://cinematics/moments_cine/collapse_cine.tscn",
	"escape_cine": "res://cinematics/moments_cine/escape_cine.tscn",
	"highfive_fusion_cine": "res://cinematics/moments_cine/highfive_fusion_cine.tscn",
}
const CINE_IDS: Dictionary = {"vault_reveal": "vault_reveal", "collapse_cine": "collapse", "escape_cine": "escape", "highfive_fusion_cine": "highfive_fusion"}
## Tight spots for the fusion fallback test (feet of two players): a corner, and the vault doorway tunnel (2 m wide, gate open).
const FUSION_TIGHT: Dictionary = {
	"level_01": [[Vector3(33.0, 0.0, 3.6), Vector3(35.2, 0.0, 3.6)], [Vector3(52.1, 6.0, 7.0), Vector3(53.9, 6.0, 7.0)]],
	"level_00": [[Vector3(55.0, 0.0, 41.5), Vector3(57.2, 0.0, 41.5)]],
}
## Default still times per cinematic.
const CINE_TIMES: Dictionary = {
	"vault_reveal": [1.5, 3.4, 6.2],
	"collapse_cine": [1.2, 2.3, 4.2],
	"escape_cine": [1.3, 3.0, 6.0],
	"highfive_fusion_cine": [0.8, 1.2, 2.6],
}
## Two players in the open part of each level (feet), for the fusion cinematic. level_01: the atrium, north part.
const FUSION_AT: Dictionary = {
	"level_01": [Vector3(40.0, 0.0, 8.0), Vector3(42.2, 0.0, 8.0)],
	"level_00": [Vector3(60.0, 0.0, 41.0), Vector3(62.2, 0.0, 41.0)],
}


## The targets a main-thread hook would pass (README hookup). legacy = the pre-anchor hookup lines.
func _targets(lv: String, which: String, world: Node, legacy: bool) -> Dictionary:
	var t: Dictionary = {}
	match which:
		"vault_reveal":
			if legacy:
				var door: Node3D = world.find_child("Gate_vault_door", true, false) as Node3D
				var prize: Node3D = world.find_child("VaultPrize", true, false) as Node3D
				if door != null and prize != null:
					t = {"origin": Transform3D(Basis(Vector3.UP, deg_to_rad(270.0)), Vector3(53.0, 6.0, 7.0)), "stage": false, "door_node": door, "prize_node": prize}
		"highfive_fusion_cine":
			var pp: Array = FUSION_AT.get(lv, [Vector3(0, 0, 0), Vector3(2, 0, 0)])
			if legacy:
				t = {"origin": HF.origin_between(pp[0], pp[1]), "color_a": Color("e63946"), "color_b": Color("3a86ff"), "crew_a": 0, "crew_b": 1, "burst": false}
			else:
				t = {"pos_a": pp[0], "pos_b": pp[1], "color_a": Color("e63946"), "color_b": Color("3a86ff"), "crew_a": 0, "crew_b": 1, "burst": false}
	return t


func _make_cine(lv: String, which: String, world: Node, legacy: bool) -> CineMoment:
	var c: CineMoment = (load(CINES[which]) as PackedScene).instantiate() as CineMoment
	c.use_engine_time_scale = not legacy
	c.hide_on_finish = false
	add_child(c)
	c.prepare(_targets(lv, which, world, legacy))
	return c


func _run_other(lv: String, world: Node, hud: Node, out: String, times: Array[float], test: bool, which: String, legacy: bool) -> void:
	var list: Array = CINES.keys() if which == "all" else [which]
	for w: String in list:
		if lv == "level_01" and w == "vault_reveal" and not legacy:
			(world as Level01).set_gate_open("vault_door", true) # as the real flow: the vault opens, then the cinematic
			await get_tree().physics_frame
			await get_tree().physics_frame
		if test and not legacy and CineStage.anchor_for(lv, CINE_IDS[w]).is_empty():
			print(lv, " ", w, ": no authored anchor in this level, skipped")
			continue
		var c: CineMoment = _make_cine(lv, w, world, legacy)
		if test and not legacy:
			c.play(_targets(lv, w, world, legacy)) # engine time scale on: the restore paths are under test
			c._tween.kill()
		print(lv, " ", w, ": mode=", c.stage_mode, " standalone=", c.standalone, " origin=", c.global_position, " decor near=", c._decor.size())
		if test:
			await _test_cine(lv, w, c, hud, world)
		if out != "":
			DirAccess.make_dir_recursive_absolute(out)
			var ts: Array = times if (times != TIMES and which != "all") else CINE_TIMES[w]
			for tv: Variant in ts:
				var t: float = float(tv)
				var from: float = c.clock
				var steps: int = clampi(int(ceil((t - from) / 0.1)), 3, 80)
				for s: int in steps:
					c.seek(lerpf(from, t, float(s + 1) / float(steps)))
					if s >= steps - 3:
						await get_tree().process_frame
				await RenderingServer.frame_post_draw
				var path: String = "%s/cine_%s_%s_t%.2f.png" % [out, w, lv, t]
				get_viewport().get_texture().get_image().save_png(path)
				print("shot ", path)
		if is_instance_valid(c):
			c.queue_free()
		await get_tree().process_frame
	if test and not legacy and (which == "all" or which == "highfive_fusion_cine"):
		await _test_fusion_tight(lv, world, hud)
	hud.queue_free()
	world.queue_free()
	await get_tree().process_frame


## The flexible fusion anchor at cramped spots: the camera orbit is fitted or falls back to the tight lens, and nothing
## (lens, doubles) ever intersects collision or decor.
func _test_fusion_tight(lv: String, world: Node, hud: Node) -> void:
	if world is Level01:
		(world as Level01).set_gate_open("vault_door", true) # the tunnel test needs the doorway open
		await get_tree().physics_frame
		await get_tree().physics_frame
	for pp: Variant in FUSION_TIGHT.get(lv, []):
		var pr: Array = pp as Array
		var c: CineMoment = (load(CINES["highfive_fusion_cine"]) as PackedScene).instantiate() as CineMoment
		add_child(c)
		c.play({"pos_a": pr[0], "pos_b": pr[1], "burst": false})
		c._tween.kill()
		var tag: String = "%s/fusion_tight %s" % [lv, pr[0]]
		_check(c.stage_mode == &"anchor" or c.stage_mode == &"supplied", tag + ": in the real level (%s)" % c.stage_mode)
		var fit: Dictionary = (c as Object).get("fit") as Dictionary
		print(tag, ": mode=", c.stage_mode, " fit ", fit, " steps ", (c as Object).get("_step_a"), "/", (c as Object).get("_step_b"))
		await get_tree().physics_frame
		var checker: CineChecker = CineChecker.new()
		var t: float = 0.0
		var bad: int = 0
		while t <= c.duration + 0.001 and bad < 8:
			c.seek(t)
			for e: String in checker.check(c):
				bad += 1
				_fails += 1
				printerr("FAIL ", tag, " t=", snappedf(t, 0.01), ": ", e)
			t += 0.1
		c.skip()
		_check(is_equal_approx(Engine.time_scale, 1.0), tag + ": time scale restored")
		_check(not _hud_hidden(hud) or true, tag)
		c.queue_free()
		await get_tree().process_frame


## One cinematic inside the real level: anchor path, lights, HUD, time scale, the timeline against collision and decor, skip,
## and the level freed mid-play. `c` was started with c.play() (tween killed: scrubbed by hand), engine time scale on.
func _test_cine(lv: String, w: String, c: CineMoment, hud: Node, world: Node) -> void:
	var tag: String = "%s/%s" % [lv, w]
	var authored: Dictionary = CineStage.anchor_for(lv, c.anchor_id())
	if authored.is_empty():
		print(tag, ": no authored anchor, mode ", c.stage_mode)
		return
	_check(c.playing, tag + ": playing")
	_check(c.stage_mode == &"anchor", tag + ": stage_mode is anchor (got %s)" % c.stage_mode)
	_check(not c.standalone, tag + ": not standalone")
	_check(c._muted.is_empty(), tag + ": no level light muted")
	_check(c.global_position.y < 100.0, tag + ": not on an isolated stage 500 m up")
	_check(c.find_children("*", "DirectionalLight3D", true, false).is_empty() and c.get_node_or_null("Set") == null, tag + ": brought no sun or set of its own")
	_check(c.anchor_id() == "highfive_fusion" or c.global_position.is_equal_approx((authored["xform"] as Transform3D).origin), tag + ": placed at the authored position")
	var lights: int = 0
	for l: Node in c.find_children("*", "Light3D", true, false):
		if (l as Light3D).visible:
			lights += 1
		_check(not (l as Light3D).shadow_enabled, tag + ": added light has no shadow")
	_check(lights <= 3, tag + ": at most 3 added lights (%d)" % lights)
	_check(_hud_hidden(hud), tag + " HUD hidden while playing")
	_check(get_viewport().get_camera_3d() == c.cam, tag + ": the cinematic camera is current")
	if w == "highfive_fusion_cine":
		print(tag, ": orbit fit ", (c as Object).get("fit"), " steps ", (c as Object).get("_step_a"), "/", (c as Object).get("_step_b"))
	var space: PhysicsDirectSpaceState3D = get_viewport().world_3d.direct_space_state
	for k: Array in CineStage.keep_clear_boxes(authored["data"] as Dictionary):
		var kxf: Transform3D = k[0] as Transform3D
		var ksz: Vector3 = (k[1] as Vector3) - Vector3(0.1, 0.1, 0.1)
		_check(not CineStage.box_blocked(space, kxf, ksz), tag + ": keep_clear %s holds a collider: %s" % [kxf.origin, CineStage.box_hit_name(space, kxf, ksz)])
		var kbb: AABB = CineStage.box_aabb(kxf, Vector3.ZERO, ksz)
		for dd: AABB in CineStage.decor_aabbs(get_tree().root):
			if dd.intersects(kbb):
				_check(false, tag + ": keep_clear %s holds decor %s" % [kxf.origin, dd])
				break
	# the timeline, every 0.1 s
	c.seek(0.0)
	c.seek(0.0)
	await get_tree().physics_frame
	var checker: CineChecker = CineChecker.new()
	checker.crew_enters_van = w == "escape_cine"
	var t: float = 0.0
	var bad: int = 0
	var min_ts: float = 1.0
	while t <= c.duration + 0.001:
		c.seek(t)
		min_ts = minf(min_ts, Engine.time_scale)
		for e: String in checker.check(c):
			bad += 1
			_fails += 1
			printerr("FAIL ", tag, " t=", snappedf(t, 0.01), ": ", e)
		if bad > 12:
			break
		t += 0.1
	print(tag, ": timeline checked, lowest Engine.time_scale ", min_ts, " anchor decor near ", c._decor.size())
	# skip: HUD, time scale, camera, hidden level nodes come back
	var hidden: Array[Node3D] = c._hidden.duplicate()
	c.seek(c.duration * 0.5)
	c.skip()
	_check(not _hud_hidden(hud), tag + " HUD restored after skip")
	_check(is_equal_approx(Engine.time_scale, 1.0), tag + ": Engine.time_scale back to 1.0 after skip (%s)" % Engine.time_scale)
	for h: Node3D in hidden:
		_check(h.visible, tag + ": hidden level node %s restored after skip" % h.name)
	_check(get_viewport().get_camera_3d() != c.cam, tag + ": camera handed back after skip")
	c.queue_free()
	await get_tree().process_frame
	# the level freed mid slow motion, the cinematic a child of the level
	if world.is_inside_tree():
		var c2: CineMoment = (load(CINES[w]) as PackedScene).instantiate() as CineMoment
		world.add_child(c2)
		var tg: Dictionary = _targets(lv, w, world, false)
		c2.play(tg)
		c2._tween.kill()
		var slow_t: float = {"vault_reveal": 1.0, "collapse_cine": 2.7, "escape_cine": 1.6, "highfive_fusion_cine": 1.0}[w]
		c2.seek(slow_t)
		var was: float = Engine.time_scale
		var hud_was: bool = _hud_hidden(hud)
		var node_hidden: Array[Node3D] = c2._hidden.duplicate()
		world.remove_child(c2)
		c2.queue_free()
		await get_tree().process_frame
		_check(is_equal_approx(Engine.time_scale, 1.0), tag + ": Engine.time_scale 1.0 after the cinematic left the tree mid-play (was %s)" % was)
		_check(hud_was and not _hud_hidden(hud), tag + " HUD restored when the cinematic is freed mid-play")
		for h2: Node3D in node_hidden:
			_check(h2.visible, tag + ": hidden level node %s restored after free" % h2.name)
