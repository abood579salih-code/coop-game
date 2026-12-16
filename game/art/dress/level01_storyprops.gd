class_name Level01StoryProps
extends RefCounted
## Story set dressing for Level 01 "Opening Night": every room gets believable, comedic props at true human scale, all of it
## "borrowed" from heroes and labelled with the Collector's name. Visual only: own meshes carry no collision (they stay out of
## walkways via the avoidance map built here); the few pieces that do collide reuse the shared kinds (plinth, display_case,
## museum_bench, potted_plant, trash_bin, bench) through DecorCollision's own table, so every peer agrees on the physics.
## Hooked from Level01Dresser._museum / _street / _roof with one call each. Per-room code lives in level01_storyprops_*.gd,
## procedural meshes in game/art/props/story_*.gd. A delivered glb with the same id wins (EnvAssets, see StoryProps.mesh()).

const H_ROUTE: int = 1 ## placement must stay clear of doors, patrol legs, markers and gameplay boxes
const H_FREE: int = 4 ## sits on or in something that is already there (desk top, shelf top, a floor mat): no clearance check
const H_WALL: int = 2 ## mounted on a wall: only the route check applies, not the box check against the wall itself

static var batch: PropBatcher
static var labels: Node3D
static var dropped: Array[String] = []
static var placed: int = 0
static var label_count: int = 0
static var _clear: Array[Dictionary] = [] ## {a: Vector2, b: Vector2, r: float, y: float}
static var _boxes: Array[Dictionary] = [] ## {c: Vector2, h: Vector2, yaw: float, y0: float, y1: float}
static var _fixed: Array[Vector4] = [] ## x, z, r, y of props the other dressers already put in
static var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
static var _world: Node3D

## Walkways the bots and players use that no guard patrols: x0, z0, x1, z1, floor y, half width. Props keep out of them.
const LANES: Array[Array] = [
	[13.0, 26.0, 13.0, 38.5, 0.0, 1.7], [5.0, 35.0, 13.0, 35.0, 0.0, 1.3], [21.0, 38.5, 21.0, 34.0, 0.0, 1.3], # dock: aisle, lever L2, vent crawl exit
	[13.0, 12.0, 27.0, 13.0, 0.0, 1.5], # gallery to the atrium door
	[29.0, 13.0, 53.0, 21.0, 0.0, 1.5], # atrium: door to door
	[67.0, 38.5, 65.0, 28.0, 0.0, 2.2], [65.0, 27.0, 63.0, 22.0, 0.0, 1.8], [53.0, 21.0, 63.0, 21.0, 0.0, 1.5], [73.0, 12.0, 73.0, 16.0, 0.0, 1.6], # lobby
	[61.0, 11.0, 61.0, 2.0, 0.0, 1.4], # gift shop door to window
	[4.0, 17.0, 4.5, 8.0, 6.0, 1.5], [4.5, 7.0, 27.0, 7.0, 6.0, 1.5], # security: stair top to the ante door
	[73.0, 10.0, 73.0, 5.0, 0.0, 1.6], # holding cell: door to the middle
	[53.0, 7.0, 73.0, 7.0, 6.0, 1.5], [65.0, 7.0, 65.0, 26.0, 6.0, 1.8], # vault: door to pedestals, centerpiece to the big door spot
	[53.0, 33.0, 75.0, 37.0, 6.0, 1.7], # terrace: door to the zipline plant
]


## Called from Level01Dresser._museum with the shared small-prop batcher; `m` is the MuseumProps node.
static func apply_interior(world: Node3D, m: Node3D, batch_ns: PropBatcher) -> void:
	_begin(world, batch_ns)
	var holder: Node3D = null
	if DecorCollision.visuals:
		holder = Node3D.new()
		holder.name = "StoryProps"
		m.add_child(holder)
		labels = Node3D.new()
		labels.name = "StoryLabels"
		holder.add_child(labels)
	Level01StoryGallery.build(holder)
	Level01StoryDock.build(holder)
	Level01StoryAtrium.build(holder)
	Level01StoryShop.build(holder)
	Level01StoryCells.build(holder)
	Level01StoryLobby.build(holder)
	Level01StorySecurity.build(holder)
	Level01StoryAnteroom.build(holder)
	Level01StoryMezzanine.build(holder)
	Level01StoryVault.build(holder)
	Level01StoryTerrace.build(holder)
	Level01StoryText.build_interior(holder)
	if DecorCollision.visuals:
		print("[art] story props (interior): %d placed, %d labels, %d skipped for clearance" % [placed, label_count, dropped.size()])
		if Cli.has("story-verbose"):
			print("[art] skipped: ", ", ".join(dropped))


static func apply_street(world: Node3D, root: Node3D, batch_ns: PropBatcher) -> void:
	if not DecorCollision.visuals:
		return
	_begin(world, batch_ns)
	var holder: Node3D = Node3D.new()
	holder.name = "StoryPropsStreet"
	root.add_child(holder)
	labels = Node3D.new()
	labels.name = "StoryLabelsStreet"
	holder.add_child(labels)
	Level01StoryStreet.build(holder)
	Level01StoryRoof.build(holder)
	Level01StoryText.build_outdoor()
	print("[art] story props (street + roof): %d placed in total, %d labels, %d skipped" % [placed, label_count, dropped.size()])
	if Cli.has("story-verbose"):
		print("[art] skipped: ", ", ".join(dropped))


static func _begin(world: Node3D, batch_ns: PropBatcher) -> void:
	batch = batch_ns
	_world = world
	placed = 0
	label_count = 0
	dropped.clear()
	_rng.seed = 5150
	_collect(world)


# --- avoidance map ------------------------------------------------------------------------------------------------------

static func _collect(world: Node3D) -> void:
	_clear.clear()
	_boxes.clear()
	_fixed.clear()
	var tree: SceneTree = world.get_tree()
	var pt: Callable = func(p: Vector3, r: float) -> void:
		_clear.append({"a": Vector2(p.x, p.z), "b": Vector2(p.x, p.z), "r": r, "y": p.y})
	for g: String in ["connection", "spawn_point", "escape_plant", "canister", "objective", "lever", "keypad", "card_reader", "keycard", "fusion_spot"]:
		var rad: float = 2.0 if g == "connection" else 1.5
		for n: Node in tree.get_nodes_in_group(g):
			if n is Node3D and world.is_ancestor_of(n):
				pt.call((n as Node3D).global_position, rad)
	# patrol legs: consecutive patrol_point children of one parent form that guard's route
	var by_parent: Dictionary = {}
	for n: Node in tree.get_nodes_in_group("patrol_point"):
		if n is Node3D and world.is_ancestor_of(n):
			var key: int = n.get_parent().get_instance_id()
			if not by_parent.has(key):
				by_parent[key] = []
			(by_parent[key] as Array).append((n as Node3D).global_position)
	for key: int in by_parent:
		var pts: Array = by_parent[key]
		for i: int in pts.size():
			var a: Vector3 = pts[i]
			pt.call(a, 1.0)
			if i + 1 < pts.size():
				var b: Vector3 = pts[i + 1]
				_clear.append({"a": Vector2(a.x, a.z), "b": Vector2(b.x, b.z), "r": 1.0, "y": a.y})
	var av: Dictionary = Level01Dresser.collect_avoid(world)
	for r: Rect2 in av["rects"]:
		var c: Vector2 = r.get_center()
		_clear.append({"a": c, "b": c, "r": maxf(r.size.x, r.size.y) * 0.5 + 0.5, "y": 0.0})
	for ln: Array in LANES: # walkways between doors and objectives that carry no patrol leg
		_clear.append({"a": Vector2(float(ln[0]), float(ln[1])), "b": Vector2(float(ln[2]), float(ln[3])), "r": float(ln[5]), "y": float(ln[4])})
	_scan_boxes(world)
	# what the other dressers already placed (Level01Dresser._museum)
	for f: Array in [[3.6, 22.4, 1.6, 0.0], [24.4, 22.4, 1.6, 0.0], [24.7, 16.5, 1.4, 0.0], [3.3, 16.5, 1.4, 0.0], [3.2, 3.2, 0.8, 0.0], [24.8, 3.2, 0.8, 0.0],
			[58.5, 36.9, 1.3, 0.0], [75.0, 36.9, 1.3, 0.0], [63.0, 37.0, 0.9, 0.0], [71.0, 37.0, 0.9, 0.0], [76.2, 33.0, 1.1, 0.0],
			[28.8, 2.8, 0.9, 0.0], [51.2, 2.8, 0.9, 0.0], [28.8, 37.2, 0.9, 0.0], [51.2, 37.2, 0.9, 0.0],
			[30.0, 36.2, 0.9, 6.0], [47.2, 36.2, 0.9, 6.0]]:
		_fixed.append(Vector4(f[0], f[1], f[2], f[3]))
	for i: int in 8: # the rope ring round the colossus' plinth
		var a: float = float(i) / 8.0 * TAU
		var rr: float = 4.0 / maxf(absf(cos(a)), absf(sin(a)))
		_fixed.append(Vector4(40.0 + cos(a) * rr, 24.0 + sin(a) * rr, 0.6, 0.0))


static func _scan_boxes(n: Node) -> void:
	if n is CollisionShape3D and (n as CollisionShape3D).shape is BoxShape3D:
		var body: Node = n.get_parent()
		var nm: String = String(body.name) if body != null else ""
		for skip: String in ["Floor", "Room_", "Roof", "Collapse", "LairBounds", "KillPlane", "Lintel", "Gate_", "Decor", "Wall", "Parapet", "Rail", "Sill"]:
			if nm.begins_with(skip):
				return
		var cs: CollisionShape3D = n as CollisionShape3D
		var sz: Vector3 = (cs.shape as BoxShape3D).size
		var t: Transform3D = cs.global_transform
		var sc: Vector3 = t.basis.get_scale()
		if sz.y * sc.y < 0.35 and not nm.begins_with("Stairs"):
			return
		_boxes.append({"c": Vector2(t.origin.x, t.origin.z), "h": Vector2(sz.x * sc.x, sz.z * sc.z) * 0.5, "yaw": atan2(t.basis.x.z, t.basis.x.x),
				"y0": t.origin.y - sz.y * sc.y * 0.5, "y1": t.origin.y + sz.y * sc.y * 0.5})
	for c: Node in n.get_children():
		if String(c.name) == "ArtDressing":
			continue
		_scan_boxes(c)


## True when a prop footprint (circle of radius r at p) stays out of the walkways and gameplay boxes.
static func free_at(p: Vector3, r: float, flags: int = H_ROUTE) -> bool:
	if flags & H_FREE != 0:
		return true
	var q: Vector2 = Vector2(p.x, p.z)
	for c: Dictionary in _clear:
		if absf(float(c["y"]) - p.y) > 3.0:
			continue
		var a: Vector2 = c["a"]
		var b: Vector2 = c["b"]
		var ab: Vector2 = b - a
		var t: float = 0.0 if ab.length_squared() < 0.0001 else clampf((q - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		if q.distance_to(a + ab * t) < float(c["r"]) + r:
			return false
	for f: Vector4 in _fixed:
		if absf(f.w - p.y) < 3.0 and q.distance_to(Vector2(f.x, f.y)) < f.z + r:
			return false
	if flags & H_WALL == 0:
		for bx: Dictionary in _boxes:
			if float(bx["y1"]) < p.y + 0.15 or float(bx["y0"]) > p.y + 1.6:
				continue
			var d: Vector2 = q - (bx["c"] as Vector2)
			var yaw: float = float(bx["yaw"])
			var lx: float = d.x * cos(yaw) + d.y * sin(yaw)
			var lz: float = -d.x * sin(yaw) + d.y * cos(yaw)
			var h: Vector2 = bx["h"]
			if absf(lx) < h.x + r and absf(lz) < h.y + r:
				return false
	return true


# --- placement -----------------------------------------------------------------------------------------------------------

## Own procedural (or glb) prop baked into the shared batch. Returns false when it was skipped for clearance.
static func put(kind: String, variant: int, pos: Vector3, yaw: float = 0.0, scale: float = 1.0, r: float = 0.4, flags: int = H_ROUTE) -> bool:
	if not DecorCollision.visuals:
		return true
	if not free_at(pos, r, flags):
		dropped.append("%s_%d@%.1f,%.1f" % [kind, variant, pos.x, pos.z])
		return false
	var basis: Basis = Basis(Vector3.UP, yaw).scaled(Vector3.ONE * scale)
	batch.add_mesh(StoryProps.mesh(kind, variant), Transform3D(basis, pos))
	placed += 1
	return true


## A shared prop kind that brings its own decor collision (plinth, display_case, museum_bench, potted_plant, trash_bin, bench).
## Recorded in headless mode too, so every peer builds the same collision. Skipped identically everywhere when it would be in
## a walkway (the check does not depend on the art being on).
static func put_solid(kind: String, variant: int, pos: Vector3, yaw: float = 0.0, scale: float = 1.0, r: float = 0.7) -> bool:
	if not free_at(pos, r, H_ROUTE):
		dropped.append("%s_%d@%.1f,%.1f" % [kind, variant, pos.x, pos.z])
		return false
	batch.add(kind, variant, Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * scale), pos))
	if DecorCollision.visuals:
		placed += 1
	return true


## Adds a walkway for props to keep out of (x0, z0, x1, z1, floor y, half width).
static func add_lane(x0: float, z0: float, x1: float, z1: float, y: float, r: float) -> void:
	_clear.append({"a": Vector2(x0, z0), "b": Vector2(x1, z1), "r": r, "y": y})


## Reserve a disc so later rooms and rows leave it alone (props that were added by hand with batch.add).
static func reserve(pos: Vector3, r: float) -> void:
	_fixed.append(Vector4(pos.x, pos.z, r, pos.y))


## Shared PropFactory mesh (cone, bench...) without collision, baked into the small-prop batch.
static func put_pf(kind: String, variant: int, pos: Vector3, yaw: float = 0.0, scale: float = 1.0, r: float = 0.4, flags: int = H_ROUTE) -> bool:
	if not DecorCollision.visuals:
		return true
	if not free_at(pos, r, flags):
		dropped.append("%s_%d@%.1f,%.1f" % [kind, variant, pos.x, pos.z])
		return false
	batch.add_mesh(PropFactory.mesh(kind, variant), Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * scale), pos))
	placed += 1
	return true


## A velvet rope between two post positions (shared rope mesh, no collision). Sag follows the length.
static func rope(a: Vector3, b: Vector3, h: float = 0.92) -> void:
	if not DecorCollision.visuals:
		return
	var dv: Vector3 = b - a
	dv.y = 0.0
	batch.add_mesh(PropFactory.mesh("rope", int(dv.length() * 10.0)), Transform3D(Basis(Vector3.UP, atan2(-dv.z, dv.x)), a + Vector3(0, h, 0)))


## Label3D on a sign. `yaw` faces +Z at 0 (same convention as props). Text colour defaults to dark ink.
static func label(text: String, pos: Vector3, yaw: float, line_h: float, color: Color = Color("2a2118"), vis_end: float = 18.0, outline: float = 0.0, pitch: float = 0.0) -> void:
	if not DecorCollision.visuals or labels == null:
		return
	var l: Label3D = Label3D.new()
	l.text = text
	l.font_size = 64
	l.pixel_size = line_h / 64.0
	l.modulate = color
	l.shaded = false
	l.double_sided = false
	l.outline_size = int(outline)
	l.outline_modulate = Color(0.03, 0.02, 0.02, 0.9)
	l.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	l.position = pos
	l.basis = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
	l.visibility_range_end = vis_end
	l.visibility_range_end_margin = 2.0
	l.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	labels.add_child(l)
	label_count += 1


## Sign plate (StoryProps kind "plate") with its text. `size` 0 small 0.5x0.3, 1 medium 1.0x0.5, 2 large 1.6x0.8, 3 board
## 0.7x1.0; `tone` 0 cream, 1 hazard yellow, 2 red, 3 navy and gold, 4 chalkboard, 5 white, 6 green.
static func sign(text: String, pos: Vector3, yaw: float, size: int, tone: int, line_h: float, ink: Color = Color("2a2118"), vis_end: float = 16.0) -> void:
	if not DecorCollision.visuals:
		return
	if not free_at(pos, 0.2, H_WALL | H_ROUTE):
		dropped.append("sign@%.1f,%.1f" % [pos.x, pos.z])
		return
	put("plate", size * 10 + tone, pos, yaw, 1.0, 0.0, H_WALL)
	var fwd: Vector3 = Vector3(sin(yaw), 0, cos(yaw))
	label(text, pos + fwd * 0.026, yaw, line_h, ink, vis_end)


static func facing(from: Vector3, to: Vector3) -> float:
	return atan2(to.x - from.x, to.z - from.z)


static func jitter(amount: float) -> float:
	return _rng.randf_range(-amount, amount)


static func rand() -> float:
	return _rng.randf()
