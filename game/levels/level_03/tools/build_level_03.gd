extends SceneTree
## Generates res://levels/level_03/level_03_greybox.tscn from docs/levels/level_03_deep_sleeper.json.
## Run from the repo root:  godot --headless --path game -s res://levels/level_03/tools/build_level_03.gd
## The output has no scripts; level_03.tscn inherits it and adds level_03.gd (extends World) for the game.
## Re-running overwrites hand edits, so change the JSON or this script instead when you can.
##
## Layout (see README.md): four floors stacked on Gerald. Quay y=0 (rows 19..23, outside the creature), deck y=6,
## hull y=-3, gut y=-12. The lair footprint is cols 0..43, rows 0..18. Two solid "creature" slabs separate the
## floors: 5.5..6 (hull ceiling = deck floor) and -3.5..-3 (gut ceiling = hull floor). Holes in them are the
## ladders, shafts and chutes of the design.

const OUT_PATH: String = "res://levels/level_03/level_03_greybox.tscn"
const JSON_REL: String = "../docs/levels/level_03_deep_sleeper.json"

const C: float = 2.0 ## metres per cell
const COLS: int = 44
const LAIR_ROWS: int = 19 ## rows 0..18 are Gerald, 19..23 the quay, 24..27 the harbour
const ROWS: int = 28
const SLAB: float = 0.5
const DOOR_H: float = 3.0
const DECK_WALL_H: float = 6.0
const PARAPET_H: float = 1.2
const RAIL_H: float = 1.1
const HULL_TOP: float = 5.5 ## underside of the deck slab
const GUT_TOP: float = -3.5 ## underside of the hull slab
const POOL_FLOOR: float = -16.0
const POOL_SURFACE: float = -13.0 ## idle acid in the stomach pool
const WATER_Y: float = -0.8
const FLOOR_Y: Dictionary = {"quay": 0.0, "deck": 6.0, "hull": -3.0, "gut": -12.0}
const CEIL_Y: Dictionary = {"quay": 6.0, "deck": 12.0, "hull": HULL_TOP, "gut": GUT_TOP}

const PALETTE: Dictionary = {
	"navy": Color("0f1a3a"), "gold": Color("f5b800"), "red": Color("e63946"), "gray": Color("8d99ae"),
	"dark": Color("2b2d42"), "white": Color("edf2f4"), "blue": Color("3a86ff"), "green": Color("52b788"),
	"orange": Color("fb8500"), "purple": Color("9d4edd"), "wall": Color("27386b"), "street": Color("3a3d52"),
	"flesh": Color("7a4a5a"), "flesh_dark": Color("4a2a3a"), "deck": Color("6b5a48"), "rust": Color("9c5b3a"),
	"hivis": Color("d4ff3a"), "teal": Color("3d6b78"),
}
const POWER_COLORS: Dictionary = {
	"doodle": "orange", "shrink": "blue", "stretch": "green", "swap": "purple", "grow": "red", "phase": "white",
	"speed": "gold", "rewind": "teal", "gravity": "navy",
}
## Wall colour per floor: steel on the deck, Gerald's insides below.
const WALL_COLOR: Dictionary = {"deck": "wall", "hull": "flesh", "gut": "flesh_dark"}

var _data: Dictionary
var _root: Node3D
var _mats: Dictionary = {}
var _meshes: Dictionary = {}
var _shapes: Dictionary = {}
var _grid: Dictionary = {"deck": {}, "hull": {}, "gut": {}} ## floor -> {Vector2i: room id}
var _open: Dictionary = {"deck": {}, "hull": {}, "gut": {}} ## floor -> {Vector2i: connection} (openings in walls)
var _counts: Dictionary = {}
var _notes: Array[String] = []


func _initialize() -> void:
	var json_path: String = ProjectSettings.globalize_path("res://").path_join(JSON_REL)
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(json_path))
	if not parsed is Dictionary:
		push_error("Cannot read " + json_path)
		quit(1)
		return
	_data = parsed
	_root = Node3D.new()
	_root.name = "Level03"
	root.add_child(_root)
	_build_grids()
	var nav: NavigationRegion3D = NavigationRegion3D.new()
	nav.name = "Nav"
	_add(_root, nav)
	var geo: Node3D = _group_node(nav, "Geometry")
	for f: String in ["Quay", "Deck", "Hull", "Gut"]:
		_group_node(geo, f)
	_build_slabs(geo)
	_build_walls(geo)
	_build_ramps(geo)
	_build_props(_group_node(nav, "Props"))
	_build_gates(_group_node(_root, "Gates"))
	_build_hazards(_group_node(_root, "Hazards"))
	_build_world_base()
	_build_markers(_group_node(_root, "Markers"))
	_build_canisters(_group_node(_root, "Canisters"))
	_build_guards(_group_node(_root, "Guards"))
	_build_zones(_group_node(_root, "Zones"))
	_build_lighting(_group_node(_root, "Lighting"))
	await process_frame
	await physics_frame
	_bake_nav(nav)
	root.remove_child(_root)
	var packed: PackedScene = PackedScene.new()
	var err: int = packed.pack(_root)
	if err == OK:
		err = ResourceSaver.save(packed, OUT_PATH)
	print("level_03 build: ", "OK" if err == OK else "FAILED %d" % err, " ", _counts)
	for n: String in _notes:
		print("  note: ", n)
	_root.free()
	quit(0 if err == OK else 1)


# --- helpers -----------------------------------------------------------------

func _add(parent: Node, node: Node) -> Node:
	parent.add_child(node)
	node.owner = _root
	return node


func _group_node(parent: Node, node_name: String) -> Node3D:
	var n: Node3D = Node3D.new()
	n.name = node_name
	_add(parent, n)
	return n


func _count(key: String) -> void:
	_counts[key] = int(_counts.get(key, 0)) + 1


func _mat(color_name: String) -> StandardMaterial3D:
	if _mats.has(color_name):
		return _mats[color_name]
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.resource_name = color_name
	m.roughness = 0.85
	match color_name:
		"acid":
			m.albedo_color = Color(0.55, 1.0, 0.2, 0.75)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.emission_enabled = true
			m.emission = Color("7dff3a")
			m.emission_energy_multiplier = 0.8
			m.roughness = 0.15
		"water":
			m.albedo_color = Color(0.05, 0.16, 0.28, 0.85)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.roughness = 0.1
			m.metallic = 0.3
		"screen":
			m.albedo_color = Color("16324f")
			m.emission_enabled = true
			m.emission = Color("3a86ff")
			m.emission_energy_multiplier = 1.5
		"lights":
			m.albedo_color = Color("ffb3c6")
			m.emission_enabled = true
			m.emission = Color("ff5d8f")
			m.emission_energy_multiplier = 2.0
		"zone":
			m.albedo_color = Color(0.32, 0.72, 0.53, 0.35)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_:
			m.albedo_color = PALETTE.get(color_name, Color.MAGENTA)
	_mats[color_name] = m
	return m


func _box_mesh(size: Vector3) -> BoxMesh:
	if not _meshes.has(size):
		var m: BoxMesh = BoxMesh.new()
		m.size = size
		_meshes[size] = m
	return _meshes[size]


func _box_shape(size: Vector3) -> BoxShape3D:
	if not _shapes.has(size):
		var s: BoxShape3D = BoxShape3D.new()
		s.size = size
		_shapes[size] = s
	return _shapes[size]


## Static box with collision. `min_c` is the low corner.
func _box(parent: Node, node_name: String, min_c: Vector3, size: Vector3, color_name: String) -> StaticBody3D:
	return _box_centered(parent, node_name, min_c + size * 0.5, size, color_name, Basis.IDENTITY)


func _box_centered(parent: Node, node_name: String, center: Vector3, size: Vector3, color_name: String,
		basis: Basis) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = node_name
	body.transform = Transform3D(basis, center)
	_add(parent, body)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "Mesh"
	mi.mesh = _box_mesh(size)
	mi.material_override = _mat(color_name)
	_add(body, mi)
	var cs: CollisionShape3D = CollisionShape3D.new()
	cs.name = "Shape"
	cs.shape = _box_shape(size)
	_add(body, cs)
	_count("boxes")
	return body


## Mesh only, no collision (proxies and decoration).
func _visual(parent: Node, node_name: String, center: Vector3, mesh: Mesh, color_name: String) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = _mat(color_name)
	mi.position = center
	_add(parent, mi)
	return mi


func _label(parent: Node, text: String, pos: Vector3, px: float = 0.008) -> Label3D:
	var l: Label3D = Label3D.new()
	l.name = "Label"
	l.text = text
	l.position = pos
	l.pixel_size = px
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.width = 400.0
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_add(parent, l)
	return l


func _area(parent: Node, node_name: String, min_c: Vector3, size: Vector3, group: String) -> Area3D:
	var a: Area3D = Area3D.new()
	a.name = node_name
	a.position = min_c + size * 0.5
	a.monitorable = false
	a.collision_layer = 0
	a.collision_mask = 1
	_add(parent, a)
	a.add_to_group(group, true)
	var cs: CollisionShape3D = CollisionShape3D.new()
	cs.name = "Shape"
	cs.shape = _box_shape(size)
	_add(a, cs)
	_count("areas")
	return a


func _marker(parent: Node, node_name: String, pos: Vector3, group: String, meta: Dictionary) -> Marker3D:
	var m: Marker3D = Marker3D.new()
	m.name = node_name
	m.position = pos
	m.gizmo_extents = 0.5
	_add(parent, m)
	m.add_to_group(group, true)
	for k: String in meta:
		m.set_meta(k, meta[k])
	_count("markers")
	return m


func _cell(v: Variant) -> Vector2i:
	var a: Array = v
	return Vector2i(int(a[0]), int(a[1]))


func _rect(v: Variant) -> Rect2i:
	var a: Array = v
	return Rect2i(int(a[0]), int(a[1]), int(a[2]) - int(a[0]) + 1, int(a[3]) - int(a[1]) + 1)


func _rect_cells(r: Rect2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for row: int in range(r.position.y, r.end.y):
		for col: int in range(r.position.x, r.end.x):
			out.append(Vector2i(col, row))
	return out


func _cell_center(c: Vector2i, y: float) -> Vector3:
	return Vector3(c.x * C + C * 0.5, y, c.y * C + C * 0.5)


func _rect_min(r: Rect2i, y: float) -> Vector3:
	return Vector3(r.position.x * C, y, r.position.y * C)


func _rect_size(r: Rect2i, h: float) -> Vector3:
	return Vector3(r.size.x * C, h, r.size.y * C)


func _rect_center(r: Rect2i, y: float) -> Vector3:
	return _rect_min(r, y) + Vector3(r.size.x * C * 0.5, 0, r.size.y * C * 0.5)


func _room(id: String) -> Dictionary:
	for r: Dictionary in _data["rooms"]:
		if r["id"] == id:
			return r
	return {}


func _connection(id: String) -> Dictionary:
	for c: Dictionary in _data["connections"]:
		if c["id"] == id:
			return c
	return {}


func _find_marker(id: String) -> Dictionary:
	for m: Dictionary in _data["markers"]:
		if m["id"] == id:
			return m
	return {}


func _pos_of(entry: Dictionary, y_off: float = 0.0) -> Vector3:
	var y: float = FLOOR_Y[entry["floor"]] + y_off
	return _rect_center(_rect(entry["rect"]), y) if entry.has("rect") else _cell_center(_cell(entry["cell"]), y)


## Greedy-merge cells that share a key into rectangles: fewer boxes, fewer draw calls.
func _merge(cells: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var done: Dictionary = {}
	var keys: Array = cells.keys()
	keys.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	for start: Vector2i in keys:
		if done.has(start):
			continue
		var key: String = cells[start]
		var w: int = 1
		while cells.get(start + Vector2i(w, 0), null) == key and not done.has(start + Vector2i(w, 0)):
			w += 1
		var h: int = 1
		var grow: bool = true
		while grow:
			for dx: int in w:
				var c: Vector2i = start + Vector2i(dx, h)
				if cells.get(c, null) != key or done.has(c):
					grow = false
					break
			if grow:
				h += 1
		for dy: int in h:
			for dx: int in w:
				done[start + Vector2i(dx, dy)] = true
		out.append({"key": key, "rect": Rect2i(start, Vector2i(w, h))})
	return out


# --- grids -------------------------------------------------------------------

func _build_grids() -> void:
	for r: Dictionary in _data["rooms"]:
		if not _grid.has(r["floor"]):
			continue
		for c: Vector2i in _rect_cells(_rect(r["rect"])):
			_grid[r["floor"]][c] = r["id"]
	# Openings: connection cells that sit in a wall (doors, gates, the bulkhead).
	for con: Dictionary in _data["connections"]:
		if not con.has("cell") or not _open.has(con["floor"]):
			continue
		var c: Vector2i = _cell(con["cell"])
		if not _grid[con["floor"]].has(c) and c.y < LAIR_ROWS:
			_open[con["floor"]][c] = con
	# The gill slit is a quay connection, but it is a hole in the hull's south wall (row 18).
	var gill: Dictionary = _connection("gill")
	_open["hull"][_cell(gill["cell"])] = gill
	# Gangway landing: the deck's south parapet opens where the gangway arrives.
	for c: Vector2i in _gangway_landing_cells():
		_open["deck"][c] = _connection("gangway")


func _gangway_landing_cells() -> Array[Vector2i]:
	var r: Rect2i = _rect(_connection("gangway")["rect"])
	return [Vector2i(r.position.x, LAIR_ROWS - 1), Vector2i(r.position.x + 1, LAIR_ROWS - 1)]


## Holes in the creature slab between `floor_name` and the floor above it.
func _holes_above(floor_name: String) -> Dictionary:
	var out: Dictionary = {}
	for con: Dictionary in _data["connections"]:
		if con["floor"] != floor_name or not con.has("floor_b"):
			continue
		if FLOOR_Y[con["floor_b"]] <= FLOOR_Y[floor_name]:
			continue
		if con["type"] in ["ladder", "lift", "shaft"]:
			if con.has("rect"):
				for c: Vector2i in _rect_cells(_rect(con["rect"])):
					out[c] = con["id"]
			else:
				out[_cell(con["cell"])] = con["id"]
		elif con["type"] == "stairs" and con.has("upper_rect") and floor_name == "hull":
			for c: Vector2i in _rect_cells(_rect(con["upper_rect"])):
				out[c] = con["id"]
	return out


## Holes in the hull floor: ladder, chute and winch down to the gut (the feeder chute is a hopper, not a hole).
func _holes_below_hull() -> Dictionary:
	var out: Dictionary = {}
	for con: Dictionary in _data["connections"]:
		if con["floor"] == "hull" and con.get("floor_b", "") == "gut" and con["type"] in ["ladder", "chute", "winch"]:
			out[_cell(con["cell"])] = con["id"]
	return out


# --- slabs -------------------------------------------------------------------

func _build_slabs(geo: Node3D) -> void:
	var quay: Node3D = geo.get_node("Quay")
	var deck: Node3D = geo.get_node("Deck")
	var hull: Node3D = geo.get_node("Hull")
	var gut: Node3D = geo.get_node("Gut")
	# Quay: the pier (rows 19..23).
	var q: Rect2i = _rect(_room("quay")["rect"])
	_box(quay, "Pier", _rect_min(q, -SLAB), _rect_size(q, SLAB), "street")
	# Deck floor = top of the creature slab over the whole footprint, minus the hull's ladders and shafts.
	var holes: Dictionary = _holes_above("hull")
	var cells: Dictionary = {}
	for row: int in LAIR_ROWS:
		for col: int in COLS:
			var c: Vector2i = Vector2i(col, row)
			if holes.has(c):
				continue
			var room: String = _grid["deck"].get(c, "")
			cells[c] = "deck" if room in ["funnel", "yard", "court"] else "steel"
	for m: Dictionary in _merge(cells):
		var b: StaticBody3D = _box(deck, "Floor_%d" % deck.get_child_count(), _rect_min(m["rect"], HULL_TOP),
			_rect_size(m["rect"], FLOOR_Y["deck"] - HULL_TOP), "deck" if m["key"] == "deck" else "gray")
		b.add_to_group("floor", true)
	# Hull floor = top of the gut ceiling slab, minus the ladder, chute and winch holes.
	holes = _holes_below_hull()
	cells = {}
	for row: int in LAIR_ROWS:
		for col: int in COLS:
			var c: Vector2i = Vector2i(col, row)
			if not holes.has(c):
				cells[c] = "slick" if _grid["hull"].get(c, "") in ["hold", "ribhall"] else "flesh"
	for m: Dictionary in _merge(cells):
		var b: StaticBody3D = _box(hull, "Floor_%d" % hull.get_child_count(), _rect_min(m["rect"], GUT_TOP),
			_rect_size(m["rect"], FLOOR_Y["hull"] - GUT_TOP), "teal" if m["key"] == "slick" else "rust")
		b.add_to_group("floor", true)
		if m["key"] == "slick":
			b.add_to_group("slick_floor", true)
	# Gut floor, minus the acid pool, which is a 4 m deep basin.
	var pool: Rect2i = _rect(_room("stomach")["void"])
	cells = {}
	for row: int in LAIR_ROWS:
		for col: int in COLS:
			var c: Vector2i = Vector2i(col, row)
			if not pool.has_point(c):
				cells[c] = "gut"
	for m: Dictionary in _merge(cells):
		var b: StaticBody3D = _box(gut, "Floor_%d" % gut.get_child_count(), _rect_min(m["rect"], FLOOR_Y["gut"] - SLAB),
			_rect_size(m["rect"], SLAB), "flesh")
		b.add_to_group("floor", true)
	var p0: Vector3 = _rect_min(pool, POOL_FLOOR - SLAB)
	var ps: Vector3 = _rect_size(pool, SLAB)
	_box(gut, "Pool_bottom", p0, ps, "flesh_dark")
	var depth: float = FLOOR_Y["gut"] - SLAB - POOL_FLOOR
	_box(gut, "Pool_wall_n", Vector3(p0.x, POOL_FLOOR, p0.z - 0.3), Vector3(ps.x, depth, 0.3), "flesh_dark")
	_box(gut, "Pool_wall_s", Vector3(p0.x, POOL_FLOOR, p0.z + ps.z), Vector3(ps.x, depth, 0.3), "flesh_dark")
	_box(gut, "Pool_wall_w", Vector3(p0.x - 0.3, POOL_FLOOR, p0.z), Vector3(0.3, depth, ps.z), "flesh_dark")
	_box(gut, "Pool_wall_e", Vector3(p0.x + ps.x, POOL_FLOOR, p0.z), Vector3(0.3, depth, ps.z), "flesh_dark")
	# Roof over the two indoor deck rooms.
	for id: String in ["mess", "bridge"]:
		var r: Rect2i = _rect(_room(id)["rect"]).grow(1)
		_box(deck, "Roof_" + id, _rect_min(r, FLOOR_Y["deck"] + DECK_WALL_H - 0.3), _rect_size(r, 0.3), "dark")


# --- walls -------------------------------------------------------------------

func _is_wall(floor_name: String, c: Vector2i) -> bool:
	return not _grid[floor_name].has(c) and not _open[floor_name].has(c)


## Deck walls on the outer edge next to open-air rooms are ship's rails (parapets), the rest are full height.
func _deck_wall_kind(c: Vector2i) -> String:
	var edge: bool = c.x == 0 or c.x == COLS - 1 or c.y == 0 or c.y == LAIR_ROWS - 1
	if not edge:
		return "wall"
	for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if _grid["deck"].get(c + d, "") in ["mess", "bridge"]:
			return "wall"
	return "parapet"


func _build_walls(geo: Node3D) -> void:
	# Hull and gut: everything that is not a room or an opening is solid creature, floor to slab.
	for floor_name: String in ["hull", "gut"]:
		var parent: Node3D = geo.get_node(floor_name.capitalize())
		var y0: float = FLOOR_Y[floor_name]
		var h: float = CEIL_Y[floor_name] - y0
		var cells: Dictionary = {}
		for row: int in LAIR_ROWS:
			for col: int in COLS:
				var c: Vector2i = Vector2i(col, row)
				if _is_wall(floor_name, c):
					cells[c] = "wall"
		for m: Dictionary in _merge(cells):
			_box(parent, "Wall_%d" % parent.get_child_count(), _rect_min(m["rect"], y0), _rect_size(m["rect"], h),
				WALL_COLOR[floor_name])
		for c: Vector2i in _open[floor_name]:
			var con: Dictionary = _open[floor_name][c]
			var low: float = y0 + DOOR_H
			if con["id"] == "gill":
				# Slit in the flank, at pier height: the ramp inside runs down to the hold floor.
				low = FLOOR_Y["quay"] + 2.5
			_box(parent, "Lintel_" + String(con["id"]), _rect_min(Rect2i(c, Vector2i.ONE), low),
				Vector3(C, CEIL_Y[floor_name] - low, C), WALL_COLOR[floor_name])
	# Deck.
	var deck: Node3D = geo.get_node("Deck")
	var y: float = FLOOR_Y["deck"]
	var cells: Dictionary = {}
	for row: int in LAIR_ROWS:
		for col: int in COLS:
			var c: Vector2i = Vector2i(col, row)
			if _is_wall("deck", c):
				cells[c] = _deck_wall_kind(c)
	for m: Dictionary in _merge(cells):
		var parapet: bool = m["key"] == "parapet"
		_box(deck, ("Rail_%d" if parapet else "Wall_%d") % deck.get_child_count(), _rect_min(m["rect"], y),
			_rect_size(m["rect"], PARAPET_H if parapet else DECK_WALL_H), "rust" if parapet else "wall")
	for c: Vector2i in _open["deck"]:
		var con: Dictionary = _open["deck"][c]
		if con["type"] == "stairs":
			continue # gangway landing: no wall at all
		_box(deck, "Lintel_" + String(con["id"]), _rect_min(Rect2i(c, Vector2i.ONE), y + DOOR_H),
			Vector3(C, DECK_WALL_H - DOOR_H, C), "wall")
	# Rail round the blowhole so nobody walks into it by accident (the crane hook goes down it).
	var bh: Rect2i = _rect(_connection("blowhole")["rect"])
	var t: float = 0.2
	var x0: float = bh.position.x * C
	var z0: float = bh.position.y * C
	var w: float = bh.size.x * C
	_box(deck, "Rail_blowhole_n", Vector3(x0, y, z0 - t), Vector3(w, RAIL_H, t), "gold")
	_box(deck, "Rail_blowhole_w", Vector3(x0 - t, y, z0 - t), Vector3(t, RAIL_H, w + t), "gold")
	_box(deck, "Rail_blowhole_e", Vector3(x0 + w, y, z0 - t), Vector3(t, RAIL_H, w + t), "gold")


# --- ramps -------------------------------------------------------------------

## Gangway: a straight ramp along pier row 19 from the west end up to a landing at the gangway columns, which meets
## the deck at its south edge (26.6 degrees, under the player's 45 and the navmesh's 40). Gill: a short ramp from the
## slit in the flank down to the Cargo Hold floor (36.9 degrees).
func _build_ramps(geo: Node3D) -> void:
	var quay: Node3D = geo.get_node("Quay")
	var g: Rect2i = _rect(_connection("gangway")["rect"])
	var zc: float = g.position.y * C + C * 0.5
	var land_x0: float = g.position.x * C
	_ramp(quay, "Gangway_ramp", Vector3(land_x0 - 12.0, 0.0, zc), Vector3(land_x0, FLOOR_Y["deck"], zc))
	_box(quay, "Gangway_landing", Vector3(land_x0, FLOOR_Y["deck"] - 0.3, g.position.y * C), Vector3(2 * C, 0.3, C), "rust")
	_box(quay, "Gangway_post_w", Vector3(land_x0 - 0.2, 0, g.position.y * C + 0.8), Vector3(0.3, FLOOR_Y["deck"] - 0.3, 0.3), "rust")
	_box(quay, "Gangway_post_e", Vector3(land_x0 + 2 * C - 0.3, 0, g.position.y * C + 0.8), Vector3(0.3, FLOOR_Y["deck"] - 0.3, 0.3), "rust")
	var gill: Vector2i = _cell(_connection("gill")["cell"])
	var gx: float = gill.x * C + C * 0.5
	_ramp(geo.get_node("Hull"), "Gill_ramp", Vector3(gx, FLOOR_Y["quay"], (gill.y + 1) * C), Vector3(gx, FLOOR_Y["hull"], (gill.y - 1) * C))


func _ramp(parent: Node3D, node_name: String, from: Vector3, to: Vector3) -> void:
	var thick: float = 0.3
	var d: Vector3 = to - from
	var z_axis: Vector3 = d.normalized()
	var x_axis: Vector3 = Vector3.UP.cross(z_axis).normalized()
	var y_axis: Vector3 = z_axis.cross(x_axis).normalized()
	if y_axis.y < 0.0:
		x_axis = -x_axis
		y_axis = -y_axis
	var center: Vector3 = (from + to) * 0.5 - y_axis * thick * 0.5
	_box_centered(parent, node_name, center, Vector3(C, thick, d.length()), "blue", Basis(x_axis, y_axis, z_axis))


# --- props -------------------------------------------------------------------

func _build_props(props: Node3D) -> void:
	# Smokestack on the Funnel Deck (the funnel ladder comes up beside it).
	_box(props, "Smokestack", Vector3(18, 6, 8), Vector3(4, 9, 4), "dark")
	# Night Mess tables and Boris's bunk; Bridge desk and radio.
	_box(props, "Mess_table_a", Vector3(34, 6, 12), Vector3(6, 0.9, 2), "rust")
	_box(props, "Mess_table_b", Vector3(30, 6, 4), Vector3(4, 0.9, 2), "rust")
	_box(props, "Boris_bunk", Vector3(42.5, 6, 7.8), Vector3(3, 1.0, 1.6), "navy")
	_box(props, "Betty_desk", Vector3(57, 6, 4.6), Vector3(3, 1.0, 1.2), "dark")
	_box(props, "Radio", Vector3(65.5, 6, 13.2), Vector3(1.2, 1.4, 1.2), "screen")
	# Crane on the court: cab + boom (the plant spot is the crane controls).
	_box(props, "Crane_base", Vector3(83, 6, 2), Vector3(3, 3, 3), "gold")
	_box(props, "Crane_mast", Vector3(84, 9, 3), Vector3(1, 8, 1), "gold")
	_box(props, "Crane_boom", Vector3(72, 16.5, 3), Vector3(14, 0.8, 1), "gold")
	# Boiler and its gallery pipes.
	_box(props, "Boiler", Vector3(12, -3, 10.5), Vector3(5, 4, 3), "rust")
	_box(props, "Pipe_w", Vector3(2.0, -3, 9.0), Vector3(0.6, 8.5, 0.6), "rust")
	# Dental chair and Clive's strap post.
	_box(props, "Dental_chair", Vector3(59.2, -3, 4.2), Vector3(1.6, 1.0, 2.4), "white")
	# Kennel bars (holding cell) are a gate. Ballast tank drums.
	_box(props, "Ballast_drum_a", Vector3(74, -3, 30), Vector3(2, 3, 2), "navy")
	_box(props, "Ballast_drum_b", Vector3(80, -3, 22), Vector3(2, 3, 2), "navy")
	# Throat: winch post and feeder hopper.
	var winch: Vector3 = _cell_center(_cell(_connection("winch")["cell"]), FLOOR_Y["hull"])
	_box(props, "Winch_post", winch + Vector3(1.1, 0, -1.0), Vector3(0.5, 2.5, 0.5), "gold")
	var feeder: Vector3 = _cell_center(_cell(_connection("feeder_chute")["cell"]), FLOOR_Y["hull"])
	_box(props, "Feeder_hopper", feeder + Vector3(-0.9, 0, -0.9), Vector3(1.8, 1.0, 1.8), "gold")
	# Vault pedestals for the Pearl and the two canisters.
	var prize: Vector3 = _cell_center(_cell(_data["prize"]["cell"]), FLOOR_Y["gut"])
	_box(props, "Pedestal_pearl", prize + Vector3(-1.2, 0, -1.2), Vector3(2.4, 0.4, 2.4), "dark")
	for can: Dictionary in _data["canisters"]:
		if can["floor"] == "gut":
			_box(props, "Pedestal_" + String(can["power"]), _pos_of(can) + Vector3(-0.6, 0, -0.6), Vector3(1.2, 1.0, 1.2), "dark")
	# Tug Mildred, the barge and the ferry steps sit on the harbour.
	var tug: Vector3 = _cell_center(_cell(_find_marker("plant_tug")["cell"]), 0)
	_box(props, "Tug_hull", Vector3(tug.x - 5, -1.5, 49), Vector3(9, 2.0, 4), "white")
	_box(props, "Tug_cabin", Vector3(tug.x - 2, 0.5, 49.5), Vector3(3, 2.2, 3), "red")
	var barge: Vector3 = _cell_center(_cell(_find_marker("goal_barge")["cell"]), 0)
	_box(props, "Barge", Vector3(barge.x - 5, -1.2, 48), Vector3(10, 1.4, 6), "street")
	_box(props, "Ferry_steps", Vector3(86, -1.0, 38), Vector3(2, 0.6, 8), "street")


# --- gates (closed things the game opens) ------------------------------------

func _build_gates(gates: Node3D) -> void:
	# Doors that start closed: the vault, the tilt gate, the gill slit, the dental side door (bolted from inside),
	# the cargo lift cage (until lever P1) and the holding cell bars. The B2 bulkhead starts open.
	var spec: Array = [
		["vault_door", "gut", "gold", DOOR_H, 0.0],
		["d_rib_dental", "hull", "orange", DOOR_H, 0.0],
		["d_dental_corr", "hull", "white", DOOR_H, 0.0],
	]
	for s: Array in spec:
		var con: Dictionary = _connection(s[0])
		var c: Vector2i = _cell(con["cell"])
		var y: float = FLOOR_Y[s[1]]
		var g: StaticBody3D = _box(gates, "Gate_" + String(s[0]), _rect_min(Rect2i(c, Vector2i.ONE), y), Vector3(C, s[3], C), s[2])
		_tag_gate(g, s[0], con["type"])
	# Gill: a flap on the outside of the slit.
	var gc: Vector2i = _cell(_connection("gill")["cell"])
	var gill: StaticBody3D = _box(gates, "Gate_gill", Vector3(gc.x * C, 0, (gc.y + 1) * C - 0.3), Vector3(C, 2.5, 0.3), "flesh")
	_tag_gate(gill, "gill", "gill")
	# Cargo lift cage: blocks the lift shaft on the hull side until P1 is pulled.
	var lc: Vector3 = _cell_center(_cell(_connection("lift_cargo")["cell"]), FLOOR_Y["hull"])
	var cage: StaticBody3D = _box(gates, "Gate_lift_cargo", lc + Vector3(-0.9, 0, -0.9), Vector3(1.8, 3.0, 1.8), "rust")
	_tag_gate(cage, "lift_cargo", "lift")
	# Holding cell bars across the kennel's west third.
	var k: Rect2i = _rect(_room("kennel")["rect"])
	var bars: StaticBody3D = _box(gates, "Gate_holding_cell", Vector3((k.position.x + 2) * C, FLOOR_Y["hull"], k.position.y * C),
		Vector3(0.2, 3.0, k.size.y * C), "white")
	_tag_gate(bars, "holding_cell", "cell_door")
	# B2 bulkhead (Last Stand LS1): open, with a slab the game can drop.
	var b2: Dictionary = _connection("b2_bulkhead")
	var b2g: StaticBody3D = _box(gates, "Gate_b2_bulkhead", _rect_min(Rect2i(_cell(b2["cell"]), Vector2i.ONE), FLOOR_Y["hull"]),
		Vector3(C, DOOR_H, C), "red")
	_tag_gate(b2g, "b2_bulkhead", "bulkhead")
	b2g.set_meta("starts_open", true)


func _tag_gate(g: StaticBody3D, id: String, type: String) -> void:
	g.add_to_group("gate", true)
	g.set_meta("gate_id", id)
	g.set_meta("gate_type", type)
	_count("gates")


# --- hazards -----------------------------------------------------------------

func _build_hazards(hazards: Node3D) -> void:
	# The stomach's acid pool: lethal to touch.
	var pool: Rect2i = _rect(_room("stomach")["void"])
	var a: Area3D = _area(hazards, "AcidPool", _rect_min(pool, POOL_FLOOR), _rect_size(pool, POOL_SURFACE - POOL_FLOOR + 0.2), "acid_pool")
	a.set_meta("surface_y", POOL_SURFACE)
	_visual(hazards, "AcidPool_surface", _rect_center(pool, POOL_SURFACE), _box_mesh(Vector3(pool.size.x * C, 0.05, pool.size.y * C)), "acid")
	# Rising acid (getaway): one sheet over the whole footprint, moved by the game. Starts at the JSON idle level.
	var sheet: MeshInstance3D = _visual(hazards, "RisingAcid", Vector3(COLS * C * 0.5, float(_data["acid"]["idle_y"]), LAIR_ROWS * C * 0.5),
		_box_mesh(Vector3(COLS * C, 0.05, LAIR_ROWS * C)), "acid")
	sheet.add_to_group("rising_acid", true)
	# Harbour water: falling in puts you back on the pier.
	var h: Rect2i = _rect(_room("harbour")["rect"])
	_visual(hazards, "Harbour", _rect_center(h, WATER_Y) + Vector3(0, 0, 4), _box_mesh(Vector3(COLS * C + 40, 0.05, h.size.y * C + 8)), "water")
	_area(hazards, "HarbourWater", Vector3(-20, -6, h.position.y * C), Vector3(COLS * C + 40, 5.5, h.size.y * C + 8), "harbour_water")


# --- world base ----------------------------------------------------------------

func _build_world_base() -> void:
	var players: Node3D = _group_node(_root, "Players")
	var spawner: MultiplayerSpawner = MultiplayerSpawner.new()
	spawner.name = "Spawner"
	_add(_root, spawner)
	spawner.spawn_path = spawner.get_path_to(players)
	var sp: Node3D = _group_node(_root, "SpawnPoints")
	var cells: Array = _find_marker("spawn")["cells"]
	for i: int in cells.size():
		_marker(sp, "S%d" % i, _cell_center(_cell(cells[i]), 1.0), "spawn_point", {"index": i})


# --- markers -----------------------------------------------------------------

func _build_markers(markers: Node3D) -> void:
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = 0.2
	cyl.bottom_radius = 0.2
	cyl.height = 1.0
	var cap: CapsuleMesh = CapsuleMesh.new()
	cap.radius = 0.35
	cap.height = 1.7
	var heights: Dictionary = {"notice": 1.6, "eta_tv": 2.4, "trait_tell": 0.0, "code_display": 1.5, "prop": 5.0}
	for m: Dictionary in _data["markers"]:
		var type: String = m["type"]
		if type == "spawn":
			continue
		var pos: Vector3 = _pos_of(m, float(heights.get(type, 0.0)))
		var node: Marker3D = _marker(markers, String(m["id"]), pos, type, m)
		match type:
			"noise_prop":
				_visual(node, "Proxy", Vector3(0, 1.4, 0), _box_mesh(Vector3(0.8, 0.8, 0.8)), "gold")
			"lullaby_valve":
				_visual(node, "Proxy", Vector3(0, 1.0, 0), _box_mesh(Vector3(0.7, 0.7, 0.2)), "green")
			"lever":
				_visual(node, "Proxy", Vector3(0, 0.5, 0), cyl, "red")
			"stash":
				_visual(node, "Proxy", Vector3(0, 1.0, 0), _box_mesh(Vector3(1.0, 2.0, 0.8)), "gray")
			"package":
				_visual(node, "Proxy", Vector3(0, 0.85, 0), cap, "hivis")
			"trait_tell":
				_visual(node, "Proxy", Vector3(0, 0.6, 0), _box_mesh(Vector3(1.0, 1.2, 1.0)), "purple")
			"notice":
				_visual(node, "Proxy", Vector3.ZERO, _box_mesh(Vector3(0.9, 0.6, 0.05)), "white")
				_label(node, str(m["text"]).get_slice(":", 0), Vector3(0, 0.55, 0), 0.006)
			"eta_tv":
				_visual(node, "Proxy", Vector3.ZERO, _box_mesh(Vector3(1.6, 0.9, 0.1)), "screen")
			"code_display":
				_visual(node, "Proxy", Vector3.ZERO, _box_mesh(Vector3(2.0 if m.has("rect") else 1.2, 1.0, 0.1)), "lights" if m["id"] == "belly_lights" else "screen")
			"informant", "stall", "big_guy_suit":
				_visual(node, "Proxy", Vector3(0, 0.6, 0), _box_mesh(Vector3(1.4, 1.2, 1.0)), "orange" if type == "informant" else "blue")
			"last_stand":
				_visual(node, "Proxy", Vector3(0, 1.2, 0), _box_mesh(Vector3(1.0, 1.0, 0.15)), "red")
			"escape_plant":
				_visual(node, "Proxy", Vector3(0, 0.5, 0), cyl, "green")
			"escape_goal":
				_visual(node, "Proxy", Vector3(0, 0.03, 0), _box_mesh(Vector3(2.0, 0.05, 2.0)), "zone")
			"fusion_spot":
				_visual(node, "Proxy", Vector3(0, 0.03, 0), _box_mesh(Vector3(1.6, 0.05, 1.6)), "purple")
			"prop":
				if m["id"] == "trolley":
					_visual(node, "Proxy", Vector3.ZERO, _box_mesh(Vector3(1.2, 0.6, 1.2)), "gold")
	# The Pearl.
	var p: Dictionary = _data["prize"]
	var prize: Marker3D = _marker(markers, "pearl", _pos_of(p, 0.4), "prize", p)
	prize.add_to_group("objective", true)
	var sm: SphereMesh = SphereMesh.new()
	sm.radius = 0.7
	sm.height = 1.4
	_visual(prize, "Proxy", Vector3(0, 0.7, 0), sm, "gold")
	# Loose objects (the tilt slides them): food crates, the lifeboat, the sandwich cart, the trolley.
	var loose: Node3D = _group_node(markers, "Loose")
	for o: Dictionary in _data["tilt"]["loose_objects"]:
		var y: float = FLOOR_Y[o["floor"]] + (5.0 if o["id"] == "trolley" else 0.0)
		var lm: Marker3D = _marker(loose, String(o["id"]), _cell_center(_cell(o["cell"]), y), "loose_object", o)
		if o["id"] != "trolley":
			_visual(lm, "Proxy", Vector3(0, 0.5, 0), _box_mesh(Vector3(1.0, 1.0, 1.0)), "orange")
	# One marker per connection so doors, ladders, chutes and the feeder can be wired up by id.
	var conns: Node3D = _group_node(markers, "Connections")
	for con: Dictionary in _data["connections"]:
		_marker(conns, String(con["id"]), _pos_of(con), "connection", con)
	var feeder: Dictionary = _connection("feeder_chute")
	_marker(markers, "feeder", _pos_of(feeder, 1.0), "feeder", feeder)
	_marker(markers, "food_outlet", _cell_center(_cell(feeder["cell_b"]), FLOOR_Y["gut"] + 0.5), "food_outlet", {"id": "food_outlet"})
	# Climb volumes (group "ladder"): ladders, the mess stairs, the cargo lift shaft, the blowhole hook line.
	var ladders: Node3D = _group_node(markers, "Ladders")
	for con: Dictionary in _data["connections"]:
		var y_a: float = FLOOR_Y[con["floor"]]
		var y_b: float = FLOOR_Y.get(con.get("floor_b", ""), y_a)
		var top: float = maxf(y_a, y_b)
		var bottom: float = minf(y_a, y_b)
		match con["type"]:
			"ladder", "lift":
				_ladder(ladders, "Ladder_" + String(con["id"]), _cell_center(_cell(con["cell"]), 0), bottom, top, con)
			"stairs":
				if con["floor"] == "hull":
					var r: Rect2i = _rect(con["rect"])
					_ladder(ladders, "Ladder_" + String(con["id"]), _rect_center(r, 0), bottom, top, con, Vector3(r.size.x * C - 0.2, 0, r.size.y * C - 0.2))
	# Where captured heroes are put.
	var k: Rect2i = _rect(_room("kennel")["rect"])
	_marker(markers, "holding_cell", _cell_center(Vector2i(k.position.x, k.position.y + 2), FLOOR_Y["hull"]), "holding_cell", {"id": "holding_cell"})


func _ladder(parent: Node3D, node_name: String, base: Vector3, bottom_y: float, top_y: float, con: Dictionary,
		size: Vector3 = Vector3(1.4, 0, 1.4)) -> void:
	var h: float = top_y - bottom_y
	var a: Area3D = _area(parent, node_name, Vector3(base.x - size.x * 0.5, bottom_y, base.z - size.z * 0.5), Vector3(size.x, h + 1.0, size.z), "ladder")
	a.set_meta("id", con["id"])
	a.set_meta("type", con["type"])
	a.set_meta("bottom_y", bottom_y)
	a.set_meta("top_y", top_y)
	_visual(a, "Rail", Vector3(0, -0.5, -size.z * 0.5 + 0.05), _box_mesh(Vector3(0.6, h, 0.1)), "orange")


func _build_canisters(parent: Node3D) -> void:
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = 0.22
	cyl.bottom_radius = 0.22
	cyl.height = 0.6
	for can: Dictionary in _data["canisters"]:
		var power: String = can["power"]
		var y: float = FLOOR_Y[can["floor"]] + 1.4
		if power == "swap":
			y = FLOOR_Y["hull"] + 5.0 # on the ceiling trolley
		elif power == "gravity":
			y = HULL_TOP - 0.4 # stuck to the ballast tank ceiling (loot falls up)
		elif can["floor"] == "gut":
			y = FLOOR_Y["gut"] + 1.0 + 1.15 # on a 1 m vault pedestal
		var m: Marker3D = _marker(parent, "Canister_" + power, _cell_center(_cell(can["cell"]), y), "canister", can)
		_visual(m, "Proxy", Vector3.ZERO, cyl, POWER_COLORS.get(power, "gold"))


# --- guards ------------------------------------------------------------------

func _floor_cell_ok(floor_name: String, c: Vector2i) -> bool:
	if floor_name == "quay":
		return _rect(_room("quay")["rect"]).has_point(c)
	if floor_name == "gut" and _rect(_room("stomach")["void"]).has_point(c):
		return false
	return _grid[floor_name].has(c)


func _snap_cell(floor_name: String, c: Vector2i, who: String) -> Vector2i:
	if _floor_cell_ok(floor_name, c):
		return c
	for radius: int in range(1, 4):
		for dy: int in range(-radius, radius + 1):
			for dx: int in range(-radius, radius + 1):
				var n: Vector2i = c + Vector2i(dx, dy)
				if _floor_cell_ok(floor_name, n):
					_notes.append("%s waypoint %s has no floor, moved to %s" % [who, c, n])
					return n
	return c


func _build_guards(parent: Node3D) -> void:
	var cap: CapsuleMesh = CapsuleMesh.new()
	cap.radius = 0.4
	cap.height = 1.8
	for g: Dictionary in _data["guards"]:
		var id: String = g["id"]
		var floor_name: String = g["floor"]
		var y: float = FLOOR_Y[floor_name]
		var node: Node3D = _group_node(parent, id)
		node.add_to_group("guard_spawn", true)
		for k: String in g:
			node.set_meta(k, g[k])
		var start: Marker3D = _marker(node, "Start", _cell_center(_snap_cell(floor_name, _cell(g["start"]), id), y), "guard_start", {"id": id})
		_visual(start, "Proxy", Vector3(0, 0.9, 0), cap, "purple" if g["type"] == "listener" else "red")
		var route: Array = g["route"]
		if route.is_empty():
			continue
		var path: Path3D = Path3D.new()
		path.name = "Patrol"
		_add(node, path)
		path.add_to_group("patrol_path", true)
		var curve: Curve3D = Curve3D.new()
		var waits: Dictionary = g.get("wait_s", {})
		var wait_by_index: Dictionary = {}
		for i: int in route.size():
			var raw: Vector2i = _cell(route[i])
			var c: Vector2i = _snap_cell(floor_name, raw, id)
			var idx: int = curve.point_count
			curve.add_point(_cell_center(c, y))
			var key: String = "%d,%d" % [raw.x, raw.y]
			if waits.has(key):
				wait_by_index[idx] = float(waits[key])
			var wp: Marker3D = _marker(path, "WP%d" % idx, _cell_center(c, y), "patrol_point",
				{"guard": id, "index": idx, "wait_s": float(waits.get(key, 0.0))})
			wp.gizmo_extents = 0.3
		path.curve = curve
		path.set_meta("loop", true)
		path.set_meta("wait_s_by_index", wait_by_index)
		path.set_meta("speed_mps", float(g.get("speed_mps", 2.0)))
		_count("patrols")


# --- zones -------------------------------------------------------------------

func _build_zones(zones: Node3D) -> void:
	var rooms: Node3D = _group_node(zones, "Rooms")
	for r: Dictionary in _data["rooms"]:
		if r.get("water", false):
			continue
		var rect: Rect2i = _rect(r["rect"])
		var y: float = FLOOR_Y[r["floor"]]
		var a: Area3D = _area(rooms, "Room_" + String(r["id"]), _rect_min(rect, y), _rect_size(rect, CEIL_Y[r["floor"]] - y), "room_zone")
		a.set_meta("id", r["id"])
		a.set_meta("display_name", r["name"])
		a.set_meta("floor", r["floor"])
		a.set_meta("outdoor", bool(r.get("outdoor", false)))
		a.set_meta("surface", str(r.get("surface", "grip")))
	var exits: Node3D = _group_node(zones, "Exits")
	for m: Dictionary in _data["markers"]:
		if m["type"] != "escape_goal":
			continue
		var p: Vector3 = _pos_of(m)
		var size: Vector3 = Vector3(6, 3, 6) if m["escape"] != "long_way" else Vector3(4, 3, 8)
		var a: Area3D = _area(exits, "Exit_" + String(m["escape"]), p - Vector3(size.x * 0.5, 0.5, size.z * 0.5), size, "exit_zone")
		a.set_meta("escape", m["escape"])
		a.set_meta("needs_plant", m["escape"] != "long_way")
		_visual(a, "Proxy", Vector3(0, -size.y * 0.5 + 0.53, 0), _box_mesh(Vector3(size.x, 0.05, size.z)), "zone")
	var bounds: Area3D = _area(zones, "LairBounds", Vector3(0, FLOOR_Y["gut"] - 1.0, 0), Vector3(COLS * C, 26, LAIR_ROWS * C), "lair_bounds")
	bounds.set_meta("notes", "Gerald: everything under the deck rails. Heroes inside when the acid reaches the deck are captured.")


# --- lighting ----------------------------------------------------------------

## Budget: one shadowed moon (2 cascades), everything else shadowless omnis with tight ranges. No SDFGI, SSAO, SSR,
## volumetric fog or glow. In the game LevelLighting replaces this node with its rig; this is for the greybox views.
func _build_lighting(lighting: Node3D) -> void:
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("0b1026")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("8fa3d9")
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we: WorldEnvironment = WorldEnvironment.new()
	we.name = "Env"
	we.environment = env
	_add(lighting, we)
	var moon: DirectionalLight3D = DirectionalLight3D.new()
	moon.name = "Moon"
	moon.rotation_degrees = Vector3(-52, 35, 0)
	moon.light_color = Color("b9c8ff")
	moon.light_energy = 0.7
	moon.shadow_enabled = true
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	moon.directional_shadow_max_distance = 90.0
	moon.light_bake_mode = Light3D.BAKE_STATIC
	_add(lighting, moon)
	var warm: Color = Color("ffe2b0")
	var gut_c: Color = Color("ff9db5")
	for r: Dictionary in _data["rooms"]:
		if bool(r.get("outdoor", false)):
			continue
		var rect: Rect2i = _rect(r["rect"])
		var f: String = r["floor"]
		var y: float = FLOOR_Y[f] + (4.6 if f == "deck" else 5.5)
		var span: float = maxf(rect.size.x, rect.size.y) * C
		var color: Color = warm if f != "gut" else gut_c
		if r["id"] == "dental":
			color = Color("cfe9ff")
		_omni(lighting, "Light_" + String(r["id"]), _rect_center(rect, y), clampf(span * 0.85, 9.0, 24.0), 2.0 if span > 14 else 1.5, color)
	var pool: Rect2i = _rect(_room("stomach")["void"])
	_omni(lighting, "Light_acid_glow", _rect_center(pool, POOL_SURFACE + 2.0), 22.0, 2.5, Color("8dff5a"))
	for i: int in 4:
		_omni(lighting, "Light_quay_%d" % i, Vector3(10 + i * 22, 5.0, 44), 16.0, 1.6, Color("ffcf8a"))
	for p: Vector3 in [Vector3(14, 10, 26), Vector3(46, 10, 28), Vector3(78, 10, 18), Vector3(12, 10, 8)]:
		_omni(lighting, "Light_deck_%d" % int(p.x), p, 18.0, 1.4, Color("cfe0ff"))


func _omni(parent: Node3D, node_name: String, pos: Vector3, light_range: float, energy: float, color: Color) -> void:
	var l: OmniLight3D = OmniLight3D.new()
	l.name = node_name
	l.position = pos
	l.omni_range = light_range
	l.omni_attenuation = 1.2
	l.light_energy = energy
	l.light_color = color
	l.shadow_enabled = false
	l.light_bake_mode = Light3D.BAKE_STATIC
	_add(parent, l)
	_count("lights")


# --- navmesh -----------------------------------------------------------------

## Baked from the static colliders under Nav (Geometry + Props). Gates are outside Nav on purpose: the mesh runs
## through closed doors, so the guard code decides what is passable (same as level 01).
func _bake_nav(region: NavigationRegion3D) -> void:
	var nm: NavigationMesh = NavigationMesh.new()
	nm.cell_size = 0.25
	nm.cell_height = 0.25
	nm.agent_radius = 0.5
	nm.agent_height = 2.0
	nm.agent_max_climb = 0.25
	nm.agent_max_slope = 40.0
	nm.filter_baking_aabb = AABB(Vector3(-24, -17, -2), Vector3(COLS * C + 48, 36, ROWS * C + 4))
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_ROOT_NODE_CHILDREN
	var src: NavigationMeshSourceGeometryData3D = NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nm, src, region)
	NavigationServer3D.bake_from_source_geometry_data(nm, src)
	region.navigation_mesh = nm
	_counts["nav_polygons"] = nm.get_polygon_count()
