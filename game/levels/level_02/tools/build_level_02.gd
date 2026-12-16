extends SceneTree
## Generates res://levels/level_02/level_02_greybox.tscn from docs/levels/level_02_borrowed_time.json.
## Run from the repo root:  godot --headless --path game -s res://levels/level_02/tools/build_level_02.gd
## The output has no scripts at all; level_02.tscn inherits it and adds level_02.gd (extends World) for the game.
## Adapted from level 01's generator (same node layout, groups and metadata conventions). Re-running overwrites hand edits.

const OUT_PATH: String = "res://levels/level_02/level_02_greybox.tscn"
const JSON_REL: String = "../docs/levels/level_02_borrowed_time.json"

const C: float = 2.0 ## metres per cell
const COLS: int = 44
const BUILDING_ROWS: int = 24 ## rows 0..23 are the manor, 24..29 the street and tram yard
const ROWS: int = 30
const WALL_H: float = 6.0 ## tower walls
const WALL_TOP: float = 5.85 ## building walls stop inside the slab above (no coplanar tops)
const SLAB: float = 0.5
const ROOF_SLAB: float = 0.3
const DOOR_H: float = 3.0
const PARAPET_H: float = 1.2
const RAIL_H: float = 1.1
const FENCE_H: float = 3.0
const FLOOR_Y: Dictionary = {"ground": 0.0, "upper": 6.0, "roof": 12.0}

const PALETTE: Dictionary = {
	"navy": Color("0f1a3a"), "gold": Color("f5b800"), "red": Color("e63946"), "gray": Color("8d99ae"),
	"dark": Color("2b2d42"), "white": Color("edf2f4"), "blue": Color("3a86ff"), "green": Color("52b788"),
	"orange": Color("fb8500"), "purple": Color("9d4edd"), "wall": Color("27386b"), "street": Color("3a3d52"),
	# Time-zone floor tints: slow 0.5x blue, fast 2x orange, stopped 0x white.
	"slow": Color("5a86d6"), "fast": Color("e0873a"), "still": Color("f2f5f8"),
}
const POWER_COLORS: Dictionary = {
	"doodle": "orange", "shrink": "blue", "stretch": "green", "swap": "purple", "grow": "red", "phase": "white",
	"speed": "gold", "rewind": "slow",
}
## Closed things the game opens. start_open gates are built but open from the first frame (the level script does that).
const GATES: Dictionary = {
	"front_door": {"color": "red", "start_open": true, "opened_by": "open at start; the shutter drops when the collapse starts"},
	"lobby_window": {"color": "glass", "start_open": false, "opened_by": "collapse start (stand-in for break / open from inside)"},
	"d_lobby_cells": {"color": "white", "start_open": false, "opened_by": "nothing yet (lobby side interact, later)"},
	"vault_door": {"color": "gold", "start_open": false, "opened_by": "cradle_normal switch (stand-in for the vault clock)"},
	"inner_door": {"color": "gold", "start_open": false, "opened_by": "k_inner keypad (no code yet)"},
	"exit_door": {"color": "orange", "start_open": false, "opened_by": "collapse start"},
	"platform_gate": {"color": "orange", "start_open": false, "opened_by": "collapse start"},
	"yard_fence": {"color": "gray", "start_open": false, "opened_by": "collapse start"},
}

var _data: Dictionary
var _root: Node3D
var _mats: Dictionary = {}
var _meshes: Dictionary = {}
var _shapes: Dictionary = {}
var _ground: Dictionary = {} ## Vector2i cell -> room id
var _upper: Dictionary = {}
var _open_ground: Dictionary = {} ## door/opening cells: Vector2i -> connection dict
var _open_upper: Dictionary = {}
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
	_root.name = "Level02"
	root.add_child(_root)
	_build_grids()
	var nav: NavigationRegion3D = NavigationRegion3D.new()
	nav.name = "Nav"
	_add(_root, nav)
	var geo: Node3D = _group_node(nav, "Geometry")
	_build_floors(_group_node(geo, "Ground"), _group_node(geo, "Upper"), _group_node(geo, "Roof"))
	_build_walls(geo.get_node("Ground"), geo.get_node("Upper"), geo.get_node("Roof"))
	_build_stairs(geo.get_node("Ground"))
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
	print("level_02 build: ", "OK" if err == OK else "FAILED %d" % err, " ", _counts, " materials=", _mats.size())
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
		"glass":
			m.albedo_color = Color(0.6, 0.85, 1.0, 0.3)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.roughness = 0.2
		"screen":
			m.albedo_color = Color("16324f")
			m.emission_enabled = true
			m.emission = Color("3a86ff")
			m.emission_energy_multiplier = 1.5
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
		if r["floor"] == "roof":
			continue
		var grid: Dictionary = _ground if r["floor"] == "ground" else _upper
		for c: Vector2i in _rect_cells(_rect(r["rect"])):
			grid[c] = r["id"]
	# Openings: connection cells that sit in a wall (the hoist is a ladder on the outside, the fence is built separately).
	for con: Dictionary in _data["connections"]:
		if not con.has("cell") or con["floor"] == "roof" or con["type"] in ["hoist", "fence_gate"]:
			continue
		var c: Vector2i = _cell(con["cell"])
		var grid: Dictionary = _ground if con["floor"] == "ground" else _upper
		if not grid.has(c) and c.y < BUILDING_ROWS:
			(_open_ground if con["floor"] == "ground" else _open_upper)[c] = con
	# Stair wells: carve them out of the floor above (U stairs: whole rect; main stair: the hole its ramp climbs through).
	for id: String in ["stairs_back", "stairs_east", "stairs_main"]:
		var hole_rect: Rect2i = _rect(_connection(id)["rect"])
		for c: Vector2i in _rect_cells(hole_rect):
			_upper[c] = "stairwell"


func _is_wall(grid: Dictionary, opens: Dictionary, c: Vector2i) -> bool:
	return c.x >= 0 and c.x < COLS and c.y >= 0 and c.y < BUILDING_ROWS and not grid.has(c) and not opens.has(c)


## Ring of wall cells around the clock tower room on the roof (one cell outside its rect), minus its two doors.
func _tower_ring() -> Dictionary:
	var t: Rect2i = _rect(_room("tower")["rect"]).grow(1)
	var doors: Array[Vector2i] = [_cell(_connection("tower_door_w")["cell"]), _cell(_connection("tower_door_e")["cell"])]
	var cells: Dictionary = {}
	for c: Vector2i in _rect_cells(t):
		var on_ring: bool = c.x == t.position.x or c.x == t.end.x - 1 or c.y == t.position.y or c.y == t.end.y - 1
		if on_ring and not doors.has(c):
			cells[c] = "wall"
	return cells


# --- floors ------------------------------------------------------------------

func _floor_color(key: String) -> String:
	if key in ["street", "tram_yard"]:
		return "street"
	match key:
		"base": return "dark"
		"slow_parlour": return "slow"
		"ballroom": return "still"
		"sprint_hall": return "fast"
	return "gray"


func _build_floors(ground: Node3D, upper: Node3D, roof: Node3D) -> void:
	# Ground: one slab per room. The Mail Room is cut into north-south strips (they fall at t=50, twice as fast).
	var cells: Dictionary = {}
	for row: int in ROWS:
		for col: int in COLS:
			var c: Vector2i = Vector2i(col, row)
			var room: String = _ground.get(c, "base")
			cells[c] = "mail_strip_%02d" % row if room == "mail_room" else room
	for m: Dictionary in _merge(cells):
		var key: String = m["key"]
		var b: StaticBody3D = _box(ground, "Floor_" + key + "_%d" % ground.get_child_count(),
			_rect_min(m["rect"], -SLAB), _rect_size(m["rect"], SLAB), _floor_color(key))
		b.add_to_group("floor", true)
		if key.begins_with("mail_strip_"):
			b.add_to_group("collapse_floor_t50", true)
			b.set_meta("strip_order", int(key.trim_prefix("mail_strip_")))

	# Upper: slabs under every room cell and doorway, with holes for the Grand Hall void and the stairs.
	var void_rect: Rect2i = _rect(_room("mezzanine")["void"])
	var fall_cells: Dictionary = {}
	for can: Dictionary in _data["canisters"]:
		if can["floor"] == "upper" and _upper.get(_cell(can["cell"]), "") == "vault_hall":
			for c: Vector2i in _rect_cells(Rect2i(_cell(can["cell"]) - Vector2i.ONE, Vector2i(3, 3))):
				fall_cells[c] = true
	var gap_rect: Rect2i = Rect2i(33, 15, 10, 2) ## East Landing split, rows 15 to 16 (t=25)
	cells = {}
	for c: Vector2i in _upper:
		var room: String = _upper[c]
		if room == "stairwell" or void_rect.has_point(c):
			continue
		var key: String = room
		if room == "vault_hall" and fall_cells.has(c):
			key = "vault_fall"
		elif room == "east_landing" and gap_rect.has_point(c):
			key = "landing_gap"
		elif room == "wardrobe":
			key = "wardrobe_strip_%02d" % c.y
		cells[c] = key
	for c: Vector2i in _open_upper:
		cells[c] = "threshold"
	var groups: Dictionary = {"vault_fall": "collapse_floor_t10", "landing_gap": "collapse_floor_t25"}
	for m: Dictionary in _merge(cells):
		var key: String = m["key"]
		var b: StaticBody3D = _box(upper, "Floor_" + key + "_%d" % upper.get_child_count(),
			_rect_min(m["rect"], 6.0 - SLAB), _rect_size(m["rect"], SLAB), "gray")
		b.add_to_group("floor", true)
		if groups.has(key):
			b.add_to_group(groups[key], true)
		elif key.begins_with("wardrobe_strip_"):
			b.add_to_group("collapse_floor_t40", true)
			b.set_meta("strip_order", int(key.trim_prefix("wardrobe_strip_")) - _rect(_room("wardrobe")["rect"]).position.y)

	# Roof: one slab over the whole footprint, minus the clock tower shaft and the roof stair hole.
	var shaft: Rect2i = _rect(_room("tower")["void"])
	var roof_hole: Rect2i = _rect(_connection("stairs_roof")["roof_rect"])
	cells = {}
	for row: int in BUILDING_ROWS:
		for col: int in COLS:
			var c: Vector2i = Vector2i(col, row)
			if not shaft.has_point(c) and not roof_hole.has_point(c):
				cells[c] = "roof"
	for m: Dictionary in _merge(cells):
		var b: StaticBody3D = _box(roof, "Roof_%d" % roof.get_child_count(), _rect_min(m["rect"], 12.0 - ROOF_SLAB),
			_rect_size(m["rect"], ROOF_SLAB), "dark")
		b.add_to_group("floor", true)


# --- walls -------------------------------------------------------------------

func _build_walls(ground: Node3D, upper: Node3D, roof: Node3D) -> void:
	var cells: Dictionary = {}
	for row: int in BUILDING_ROWS:
		for col: int in COLS:
			var c: Vector2i = Vector2i(col, row)
			if _is_wall(_ground, _open_ground, c):
				cells[c] = "wall"
	for m: Dictionary in _merge(cells):
		_box(ground, "Wall_%d" % ground.get_child_count(), _rect_min(m["rect"], 0), _rect_size(m["rect"], WALL_TOP), "wall")
	cells = {}
	for row: int in BUILDING_ROWS:
		for col: int in COLS:
			var c: Vector2i = Vector2i(col, row)
			if _is_wall(_upper, _open_upper, c):
				cells[c] = "wall"
	for m: Dictionary in _merge(cells):
		_box(upper, "Wall_%d" % upper.get_child_count(), _rect_min(m["rect"], 6.0), _rect_size(m["rect"], WALL_TOP), "wall")

	# Clock tower walls on the roof (6 m, no ceiling) with lintels over its two doors.
	for m: Dictionary in _merge(_tower_ring()):
		_box(roof, "TowerWall_%d" % roof.get_child_count(), _rect_min(m["rect"], 12.0), _rect_size(m["rect"], WALL_H), "wall")
	for id: String in ["tower_door_w", "tower_door_e"]:
		var c: Vector2i = _cell(_connection(id)["cell"])
		_box(roof, "TowerLintel_" + id, _rect_min(Rect2i(c, Vector2i.ONE), 12.0 + DOOR_H), Vector3(C, WALL_H - DOOR_H, C), "wall")

	# Lintels over doorways (and sills under windows).
	for opens: Dictionary in [_open_ground, _open_upper]:
		var base: float = 0.0 if opens == _open_ground else 6.0
		var parent: Node3D = ground if opens == _open_ground else upper
		for c: Vector2i in opens:
			var con: Dictionary = opens[c]
			if con["type"] == "window":
				_box(parent, "Sill_" + String(con["id"]), _rect_min(Rect2i(c, Vector2i.ONE), base), Vector3(C, 1.0, C), "wall")
			_box(parent, "Lintel_" + String(con["id"]), _rect_min(Rect2i(c, Vector2i.ONE), base + DOOR_H),
				Vector3(C, WALL_TOP - DOOR_H, C), "wall")

	# Yard fence: 3 m bars along column 33 between the street and the tram yard, with a gap for the gate.
	var gate_cell: Vector2i = _cell(_connection("yard_fence")["cell"])
	var fx: float = gate_cell.x * C + C * 0.5 - 0.2
	var run_start: int = BUILDING_ROWS
	for row: int in range(BUILDING_ROWS, ROWS + 1):
		if row == ROWS or row == gate_cell.y:
			if row > run_start:
				_box(ground, "Fence_%d" % ground.get_child_count(), Vector3(fx, 0, run_start * C),
					Vector3(0.4, FENCE_H, (row - run_start) * C), "gray")
			run_start = row + 1

	# Rails: Grand Hall void, the three stair holes, the tower shaft; roof parapets.
	var v: Rect2i = _rect(_room("mezzanine")["void"])
	_rail_loop(upper, "Rail_void", v, 6.0, true)
	_rail_loop(roof, "Rail_shaft", _rect(_room("tower")["void"]), 12.0, true)
	# stairs_main: hole 29..30 x 11..12; the ramp arrives at its south edge, so rail north, west and east.
	var sm: Rect2i = _rect(_connection("stairs_main")["rect"])
	_rail(upper, "Rail_stairs_main_n", Vector3(sm.position.x * C, 6, sm.position.y * C - 0.2), Vector3(sm.size.x * C, RAIL_H, 0.2))
	_rail(upper, "Rail_stairs_main_w", Vector3(sm.position.x * C - 0.2, 6, sm.position.y * C - 0.2), Vector3(0.2, RAIL_H, sm.size.y * C + 0.2))
	_rail(upper, "Rail_stairs_main_e", Vector3(sm.end.x * C, 6, sm.position.y * C - 0.2), Vector3(0.2, RAIL_H, sm.size.y * C + 0.2))
	# U stairs: rail the north edge of the climbing (east) column and the open east side.
	for id: String in ["stairs_back", "stairs_east"]:
		var r: Rect2i = _rect(_connection(id)["rect"])
		var zn: float = r.position.y * C
		_rail(upper, "Rail_%s_n" % id, Vector3((r.position.x + 1) * C, 6, zn - 0.2), Vector3(C, RAIL_H, 0.2))
		_rail(upper, "Rail_%s_e" % id, Vector3(r.end.x * C, 6, zn - 0.2), Vector3(0.2, RAIL_H, r.size.y * C + 0.2))
	var w: float = COLS * C
	var d: float = BUILDING_ROWS * C
	var pt: float = 0.3
	var hoist_x: float = _cell(_connection("hoist")["cell"]).x * C
	_box(roof, "Parapet_n", Vector3(0, 12, 0), Vector3(w, PARAPET_H, pt), "wall")
	_box(roof, "Parapet_w", Vector3(0, 12, pt), Vector3(pt, PARAPET_H, d - pt), "wall")
	_box(roof, "Parapet_e", Vector3(w - pt, 12, pt), Vector3(pt, PARAPET_H, d - pt), "wall")
	# South parapet has a gap where the bakery hoist arrives.
	_box(roof, "Parapet_s_w", Vector3(pt, 12, d - pt), Vector3(hoist_x - pt, PARAPET_H, pt), "wall")
	_box(roof, "Parapet_s_e", Vector3(hoist_x + C, 12, d - pt), Vector3(w - pt - hoist_x - C, PARAPET_H, pt), "wall")


func _rail(parent: Node3D, node_name: String, min_c: Vector3, size: Vector3) -> void:
	_box(parent, node_name, min_c, size, "gold")


func _rail_loop(parent: Node3D, prefix: String, r: Rect2i, y: float, _all: bool) -> void:
	var x0: float = r.position.x * C
	var x1: float = r.end.x * C
	var z0: float = r.position.y * C
	var z1: float = r.end.y * C
	var t: float = 0.2
	_rail(parent, prefix + "_n", Vector3(x0, y, z0 - t), Vector3(x1 - x0, RAIL_H, t))
	_rail(parent, prefix + "_s", Vector3(x0, y, z1), Vector3(x1 - x0, RAIL_H, t))
	_rail(parent, prefix + "_w", Vector3(x0 - t, y, z0 - t), Vector3(t, RAIL_H, z1 - z0 + 2 * t))
	_rail(parent, prefix + "_e", Vector3(x1, y, z0 - t), Vector3(t, RAIL_H, z1 - z0 + 2 * t))


# --- stairs ------------------------------------------------------------------

## stairs_main: one straight ramp (36.9 degrees) that climbs south through its 2x2 hole, starting 4 m before the hole.
## stairs_back / stairs_east: a U of two ramps with a half landing, like level 01's back stair. stairs_roof: one 4 m wide
## ramp from the mezzanine up through the roof hole. The player's slope limit is 45 degrees, the navmesh's is 40.
func _build_stairs(parent: Node3D) -> void:
	var sm: Rect2i = _rect(_connection("stairs_main")["rect"])
	var x: float = (sm.position.x + sm.size.x * 0.5) * C
	var z_top: float = sm.end.y * C
	_ramp(parent, "Stairs_stairs_main", Vector3(x, 0, z_top - 8.0), Vector3(x, 6, z_top), sm.size.x * C)
	for id: String in ["stairs_back", "stairs_east"]:
		var r: Rect2i = _rect(_connection(id)["rect"])
		var run: float = (r.size.y - 1) * C
		var zn: float = r.position.y * C
		var zs: float = zn + run
		var xe: float = (r.position.x + 1) * C + C * 0.5
		var xw: float = r.position.x * C + C * 0.5
		_ramp(parent, "Stairs_%s_a" % id, Vector3(xe, 0, zn), Vector3(xe, 3, zs), C)
		_box(parent, "Stairs_%s_landing" % id, Vector3(r.position.x * C, 3 - 0.3, zs), Vector3(2 * C, 0.3, C), "blue")
		_ramp(parent, "Stairs_%s_b" % id, Vector3(xw, 3, zs), Vector3(xw, 6, zn), C)
	# Roof stair: bottom 8 m south of the roof hole's north edge, so it tops out flush with the roof at the hole.
	var rr: Rect2i = _rect(_connection("stairs_roof")["roof_rect"])
	var rx: float = (rr.position.x + rr.size.x * 0.5) * C
	var rz: float = rr.position.y * C
	_ramp(parent, "Stairs_stairs_roof", Vector3(rx, 6, rz + 8.0), Vector3(rx, 12, rz), rr.size.x * C)


func _ramp(parent: Node3D, node_name: String, from: Vector3, to: Vector3, width: float) -> void:
	var thick: float = 0.3
	var d: Vector3 = to - from
	var z_axis: Vector3 = d.normalized()
	if z_axis.z < 0:
		z_axis = -z_axis
	var x_axis: Vector3 = Vector3.RIGHT
	var y_axis: Vector3 = z_axis.cross(x_axis).normalized()
	var center: Vector3 = (from + to) * 0.5 - y_axis * thick * 0.5
	_box_centered(parent, node_name, center, Vector3(width, thick, d.length()), "blue", Basis(x_axis, y_axis, z_axis))


# --- props -------------------------------------------------------------------

func _build_props(props: Node3D) -> void:
	# Pedestals for every canister (the Doodle one is the bus shelter chalk box).
	for can: Dictionary in _data["canisters"]:
		var power: String = can["power"]
		var p: Vector3 = _cell_center(_cell(can["cell"]), FLOOR_Y[can["floor"]])
		_box(props, "ChalkBox" if power == "doodle" else "Pedestal_" + power, p + Vector3(-0.6, 0, -0.6),
			Vector3(1.2, 1.0, 1.2), "blue" if power == "doodle" else "dark")
	var prize: Vector3 = _cell_center(_cell(_data["prize"]["cell"]), 6.0)
	_box(props, "Pedestal_spare_minute", prize + Vector3(-1.2, 0, -1.2), Vector3(2.4, 0.4, 2.4), "dark")
	# Bus shelter around the chalk box: back panel, roof and two posts.
	var bus: Vector3 = _cell_center(_cell(_data["canisters"][0]["cell"]), 0)
	_box(props, "BusShelter_back", bus + Vector3(-2.5, 0, 1.3), Vector3(5, 2.4, 0.2), "glass")
	_box(props, "BusShelter_roof", bus + Vector3(-2.7, 2.4, -1.0), Vector3(5.4, 0.2, 2.8), "dark")
	_box(props, "BusShelter_post_w", bus + Vector3(-2.5, 0, -0.9), Vector3(0.2, 2.4, 0.2), "dark")
	_box(props, "BusShelter_post_e", bus + Vector3(2.3, 0, -0.9), Vector3(0.2, 2.4, 0.2), "dark")
	var van: Vector3 = _cell_center(_cell(_find_marker("van")["cell"]), 0)
	_box(props, "CleanersVan", van + Vector3(-2.5, 0, -1.2), Vector3(5, 2.6, 2.4), "white")
	# The Minute Hand: one mesh on a pivot in the middle of the Hall of Hours (rotates once per 20 clock-seconds).
	var sw: Dictionary = _find_marker("sweeper")
	var sr: Rect2i = _rect(sw["rect"])
	var arm_len: float = minf(sr.size.x, sr.size.y) * C * 0.5 - 0.4
	var pivot: Node3D = _group_node(props, "MinuteHand")
	pivot.position = _rect_center(sr, 6.0) + Vector3(0, 0.55, 0)
	pivot.rotation_degrees = Vector3(0, 35, 0)
	pivot.add_to_group("sweeper", true)
	pivot.set_meta("arm_length_m", arm_len)
	pivot.set_meta("period_clock_s", 20.0)
	pivot.set_meta("notes", sw["notes"])
	_visual(pivot, "Arm", Vector3(arm_len * 0.5, 0, 0), _box_mesh(Vector3(arm_len, 0.5, 0.45)), "red")
	# Clock tower: a beam across the shaft near the top and the great bell hanging from it (falls at t=65).
	var tw: Rect2i = _rect(_room("tower")["rect"])
	var shaft: Rect2i = _rect(_room("tower")["void"])
	var cx: float = (shaft.position.x + shaft.size.x * 0.5) * C
	var cz: float = (shaft.position.y + shaft.size.y * 0.5) * C
	var beam: MeshInstance3D = _visual(props, "BellBeam", Vector3(tw.position.x * C + tw.size.x * C * 0.5, 17.6, cz),
		_box_mesh(Vector3(tw.size.x * C + 1.0, 0.5, 0.5)), "dark")
	beam.add_to_group("bell", true)
	var bell: MeshInstance3D = _visual(props, "GreatBell", Vector3(cx, 15.6, cz), _box_mesh(Vector3(2.4, 3.0, 2.4)), "gold")
	bell.add_to_group("bell", true)
	# Night tram (visual only, it arrives when planted) and the balloon over the West Roof.
	var ts: Vector3 = _cell_center(_cell(_find_marker("tram_stop")["cell"]), 0)
	var tram: MeshInstance3D = _visual(props, "NightTram", ts + Vector3(0, 1.4, -2.0), _box_mesh(Vector3(8, 2.8, 2.4)), "orange")
	tram.add_to_group("tram", true)
	var pb: Vector3 = _cell_center(_cell(_find_marker("plant_balloon")["cell"]), 12.0)
	var sphere: SphereMesh = SphereMesh.new()
	sphere.radius = 2.2
	sphere.height = 4.4
	var balloon: MeshInstance3D = _visual(props, "GalaBalloon", pb + Vector3(0, 6.5, 0), sphere, "red")
	balloon.add_to_group("balloon", true)
	_visual(props, "BalloonBasket", pb + Vector3(0, 1.0, 0), _box_mesh(Vector3(1.6, 1.0, 1.6)), "dark")


# --- gates (closed things the core game opens) -------------------------------

func _build_gates(gates: Node3D) -> void:
	for id: String in GATES:
		var spec: Dictionary = GATES[id]
		var con: Dictionary = _connection(id)
		var c: Vector2i = _cell(con["cell"])
		var base: float = FLOOR_Y[con["floor"]]
		var grid: Dictionary = _ground if con["floor"] == "ground" else _upper
		var opens: Dictionary = _open_ground if con["floor"] == "ground" else _open_upper
		var is_window: bool = con["type"] == "window"
		var h: float = 2.0 if is_window else (FENCE_H if con["type"] == "fence_gate" else DOOR_H)
		# A wall running east-west has wall cells to the west and east of the opening (the fence runs north-south).
		var ew: bool = con["type"] != "fence_gate" and (_is_wall(grid, opens, c + Vector2i.LEFT) or _is_wall(grid, opens, c + Vector2i.RIGHT))
		var size: Vector3 = Vector3(C, h, 0.3) if ew else Vector3(0.3, h, C)
		var g: StaticBody3D = _box_centered(gates, "Gate_" + id, _cell_center(c, base + (1.0 if is_window else 0.0) + h * 0.5),
			size, spec["color"], Basis.IDENTITY)
		_tag_gate(g, id, con["type"], spec)


func _tag_gate(g: StaticBody3D, id: String, type: String, spec: Dictionary) -> void:
	g.add_to_group("gate", true)
	g.set_meta("gate_id", id)
	g.set_meta("gate_type", type)
	g.set_meta("start_open", bool(spec["start_open"]))
	g.set_meta("opened_by", spec["opened_by"])
	_count("gates")


# --- hazards -----------------------------------------------------------------

func _build_hazards(hazards: Node3D) -> void:
	var sr: Rect2i = _rect(_find_marker("sweeper")["rect"])
	var a: Area3D = _area(hazards, "MinuteHandZone", _rect_min(sr, 6.0), _rect_size(sr, 2.0), "sweeper_zone")
	a.set_meta("notes", "Where the Minute Hand can reach. The mesh itself is Props/MinuteHand (group sweeper).")
	var kill: Area3D = _area(hazards, "KillPlane", Vector3(-40, -30, -40), Vector3(COLS * C + 80, 2, ROWS * C + 80), "kill_plane")
	kill.set_meta("notes", "Anything that falls through a collapsed floor ends up here.")


# --- World base nodes (what world/world.gd expects) ---------------------------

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
	cyl.top_radius = 0.12
	cyl.bottom_radius = 0.12
	cyl.height = 1.0
	var cone: CylinderMesh = CylinderMesh.new()
	cone.top_radius = 0.05
	cone.bottom_radius = 0.25
	cone.height = 0.6
	var post: BoxMesh = _box_mesh(Vector3(0.12, 1.4, 0.12))
	var tv: BoxMesh = _box_mesh(Vector3(1.4, 0.8, 0.12))
	for m: Dictionary in _data["markers"]:
		var type: String = m["type"]
		if type == "spawn":
			continue
		var y: float = FLOOR_Y[m["floor"]]
		var pos: Vector3 = _rect_center(_rect(m["rect"]), y) if m.has("rect") else _cell_center(_cell(m["cell"]), y)
		if type == "keypad":
			pos.y += 1.3
		var node: Marker3D = _marker(markers, String(m["id"]), pos, type, m)
		match type:
			"lever":
				_visual(node, "Proxy", Vector3(0, 0.5, 0), cyl, "red")
			"keypad":
				_visual(node, "Proxy", Vector3.ZERO, _box_mesh(Vector3(0.3, 0.3, 0.3)), "green")
			"escape_plant":
				_visual(node, "Proxy", Vector3(0, 0.5, 0), cyl, "green")
			"fusion_spot":
				_visual(node, "Proxy", Vector3(0, 0.03, 0), _box_mesh(Vector3(1.6, 0.05, 1.6)), "purple")
			"eta_tv":
				_visual(node, "Post", Vector3(0, 0.7, 0), post, "dark")
				_visual(node, "Proxy", Vector3(0, 1.8, 0), tv, "screen")
			"regulator_cradle":
				_visual(node, "Proxy", Vector3(0, 0.15, 0), _box_mesh(Vector3(1.4, 0.3, 1.4)), "gold")
			"regulator_bob":
				_visual(node, "Proxy", Vector3(0, 1.1, 0), _box_mesh(Vector3(0.9, 1.6, 0.9)), "gold")
			"mantle_clock":
				_visual(node, "Proxy", Vector3(0, 1.3, 0), _box_mesh(Vector3(0.6, 0.5, 0.3)), "gold")
			"vault_clock":
				_visual(node, "Proxy", Vector3(0, 2.4, 0), _box_mesh(Vector3(1.6, 1.6, 0.2)), "white")
			"gear_brake":
				_visual(node, "Proxy", Vector3(0, 0.6, 0), cyl, "red")
			"stall", "stall_item":
				_visual(node, "Proxy", Vector3(0, 0.3, 0), cone, "orange")
			"big_guy_suit":
				_visual(node, "Proxy", Vector3(0, 2.9, 0), _box_mesh(Vector3(0.8, 0.5, 0.1)), "gold")
	var p: Dictionary = _data["prize"]
	var prize: Marker3D = _marker(markers, String(p["id"]), _cell_center(_cell(p["cell"]), 6.4), "prize", p)
	prize.add_to_group("objective", true)
	_visual(prize, "Proxy", Vector3(0, 0.9, 0), _box_mesh(Vector3(1.0, 1.8, 1.0)), "gold")
	# One marker per connection so doors, shutters and ladders can be wired up by id.
	var conns: Node3D = _group_node(markers, "Connections")
	for con: Dictionary in _data["connections"]:
		var y: float = FLOOR_Y[con["floor"]]
		var pos: Vector3 = _rect_center(_rect(con["rect"]), y) if con.has("rect") else _cell_center(_cell(con["cell"]), y)
		_marker(conns, String(con["id"]), pos, "connection", con)
	# Ladders: climb volumes with a thin visible rail. The bakery hoist runs up the south wall of the manor to the West Roof.
	var ladders: Node3D = _group_node(markers, "Ladders")
	var hoist: Vector3 = _cell_center(_cell(_connection("hoist")["cell"]), 0)
	_ladder(ladders, "Ladder_hoist", Vector3(hoist.x, 0, BUILDING_ROWS * C + 0.5), 0.0, 12.0,
		"Bakery flour hoist: street up to the West Roof (counterweight rides, later). Climb volume only for now.")
	# Where captured heroes are put.
	_marker(markers, "holding_cell", _rect_center(_rect(_room("cells")["rect"]), 0.0), "holding_cell", {"id": "holding_cell"})


func _ladder(parent: Node3D, node_name: String, base: Vector3, bottom_y: float, top_y: float, notes: String) -> void:
	var h: float = top_y - bottom_y
	var a: Area3D = _area(parent, node_name, Vector3(base.x - 0.5, bottom_y, base.z - 0.5), Vector3(1.0, h + 1.0, 1.0), "ladder")
	a.set_meta("bottom_y", bottom_y)
	a.set_meta("top_y", top_y)
	a.set_meta("notes", notes)
	_visual(a, "Rail", Vector3(0, -0.5, 0), _box_mesh(Vector3(0.6, h, 0.1)), "orange")


func _build_canisters(parent: Node3D) -> void:
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = 0.22
	cyl.bottom_radius = 0.22
	cyl.height = 0.6
	for can: Dictionary in _data["canisters"]:
		var power: String = can["power"]
		var m: Marker3D = _marker(parent, "Canister_" + power, _cell_center(_cell(can["cell"]), FLOOR_Y[can["floor"]] + 1.4),
			"canister", can)
		_visual(m, "Proxy", Vector3.ZERO, cyl, POWER_COLORS.get(power, "gold"))


# --- guards ------------------------------------------------------------------

func _floor_cell_ok(floor_name: String, c: Vector2i) -> bool:
	if floor_name == "ground":
		return c.y >= BUILDING_ROWS or _ground.has(c) or _open_ground.has(c)
	if floor_name == "roof":
		return _rect(_room("tower")["rect"]).has_point(c) and not _rect(_room("tower")["void"]).has_point(c)
	if not _upper.has(c) or _upper[c] == "stairwell":
		return false
	return not _rect(_room("mezzanine")["void"]).has_point(c)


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
		_visual(start, "Proxy", Vector3(0, 0.9, 0), cap, "red")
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
			if i > 0 and i == route.size() - 1 and raw == _cell(route[0]):
				continue # route already loops, skip the repeated first cell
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
		path.set_meta("behavior", String(g.get("behavior", "patrol")))
		_count("patrols")


# --- zones -------------------------------------------------------------------

func _build_zones(zones: Node3D) -> void:
	var rooms: Node3D = _group_node(zones, "Rooms")
	var times: Node3D = _group_node(zones, "TimeZones")
	for r: Dictionary in _data["rooms"]:
		var rect: Rect2i = _rect(r["rect"])
		var y: float = FLOOR_Y[r["floor"]]
		var a: Area3D = _area(rooms, "Room_" + String(r["id"]), _rect_min(rect, y), _rect_size(rect, 5.4), "room_zone")
		a.set_meta("id", r["id"])
		a.set_meta("display_name", r["name"])
		a.set_meta("outdoor", bool(r.get("outdoor", false)))
		# Time zone: same footprint, taller where the room is open above (Grand Hall shaft, tower, outdoors).
		var h: float = 5.4
		if r.has("open_above"):
			h = 11.4
		elif r["id"] == "tower":
			h = 6.4
		elif bool(r.get("outdoor", false)):
			h = 8.0
		var tz: Area3D = _area(times, "Time_" + String(r["id"]), _rect_min(rect, y), _rect_size(rect, h), "time_zone")
		tz.set_meta("room_id", r["id"])
		tz.set_meta("time_scale", float(r.get("time_scale", 1.0)))
		tz.set_meta("display_name", r["name"])

	var exits: Node3D = _group_node(zones, "Exits")
	var tram: Vector3 = _cell_center(_cell(_find_marker("tram_stop")["cell"]), 0)
	_exit(exits, "Exit_night_tram", tram + Vector3(-4, 0, -3), Vector3(8, 3, 6), "night_tram", true)
	var balloon: Vector3 = _cell_center(_cell(_find_marker("plant_balloon")["cell"]), 12)
	_exit(exits, "Exit_gala_balloon", balloon + Vector3(-3, 0, -3), Vector3(6, 3, 6), "gala_balloon", true)
	var ex: Rect2i = _rect(_find_marker("extraction")["rect"])
	_exit(exits, "Exit_long_way", _rect_min(ex, 0), _rect_size(ex, 3), "long_way", false)

	var col: Node3D = _group_node(zones, "Collapse")
	# Rects are [col0,row0,col1,row1] on the named floor; where the design names only a room, its rect is used.
	var special: Dictionary = {
		10: [{"floor": "upper", "rect": [34, 7, 36, 9]}, {"floor": "upper", "rect": [39, 7, 41, 9]}],
		25: [{"floor": "upper", "rect": [33, 15, 42, 16]}],
	}
	for ev: Dictionary in _data["collapse"]:
		var t: int = int(ev["t"])
		var rects: Array = []
		if special.has(t):
			rects = special[t]
		else:
			for room_id: String in ev.get("rooms", []):
				var r: Dictionary = _room(room_id)
				rects.append({"floor": r["floor"], "rect": r["rect"]})
		if rects.is_empty():
			var lair: Area3D = _marker_area(col, "Collapse_t%02d" % t, Vector3(0, 0, 0), Vector3(COLS * C, 20, BUILDING_ROWS * C), ev)
			lair.set_meta("whole_lair", true)
			continue
		for i: int in rects.size():
			var rect: Rect2i = _rect(rects[i]["rect"])
			var suffix: String = "" if rects.size() == 1 else "_%d" % i
			_marker_area(col, "Collapse_t%02d%s" % [t, suffix], _rect_min(rect, FLOOR_Y[rects[i]["floor"]]),
				_rect_size(rect, 5.4), ev)

	var bounds: Area3D = _area(zones, "LairBounds", Vector3(0, -1, 0), Vector3(COLS * C, 20, BUILDING_ROWS * C), "lair_bounds")
	bounds.set_meta("notes", "Heroes inside this box when the collapse hits 0 are captured. The roof counts as inside.")


func _exit(parent: Node3D, node_name: String, min_c: Vector3, size: Vector3, escape: String, needs_plant: bool) -> void:
	var a: Area3D = _area(parent, node_name, min_c, size, "exit_zone")
	a.set_meta("escape", escape)
	a.set_meta("needs_plant", needs_plant)
	_visual(a, "Proxy", Vector3(0, -size.y * 0.5 + 0.03, 0), _box_mesh(Vector3(size.x, 0.05, size.z)), "zone")


func _marker_area(parent: Node3D, node_name: String, min_c: Vector3, size: Vector3, ev: Dictionary) -> Area3D:
	var a: Area3D = _area(parent, node_name, min_c, size, "collapse_zone")
	a.set_meta("t", int(ev["t"]))
	a.set_meta("event", ev["event"])
	a.set_meta("floor_group", "collapse_floor_t%d" % int(ev["t"]))
	if ev.has("time_scales"):
		a.set_meta("time_scales", ev["time_scales"])
	return a


# --- lighting ----------------------------------------------------------------

## Budget: one shadowed moon (2 cascades), one shadowed spot on the Spare Minute, everything else shadowless omnis
## with tight ranges (23 of them). No SDFGI, SSAO, SSR, volumetric fog or glow. Zone-tinted: slow blue, fast orange.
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
	moon.directional_shadow_max_distance = 110.0
	moon.light_bake_mode = Light3D.BAKE_STATIC
	_add(lighting, moon)

	var warm: Color = Color("ffe2b0")
	var tint: Dictionary = {"slow_parlour": Color("b5ccff"), "ballroom": Color("f4f8ff"), "sprint_hall": Color("ffc27a"),
		"vault_hall": Color("ffd27a"), "inner_safe": Color("ffd27a"), "tower": Color("cfe0ff")}
	for r: Dictionary in _data["rooms"]:
		if bool(r.get("outdoor", false)):
			continue
		var rect: Rect2i = _rect(r["rect"])
		var y: float = FLOOR_Y[r["floor"]]
		var id: String = r["id"]
		var span: float = maxf(rect.size.x, rect.size.y) * C
		var color: Color = tint.get(id, warm)
		if id == "grand_hall":
			# 12 m tall shaft: one light low in the hall, one high under the tower.
			_omni(lighting, "Light_hall_low", _rect_center(rect, 4.6), 22.0, 2.0, color)
			_omni(lighting, "Light_hall_top", _rect_center(rect, 10.0), 18.0, 1.6, Color("cfe0ff"))
		elif id in ["wardrobe", "mezzanine"]:
			for i: int in 2:
				var off: float = (-0.25 + 0.5 * i) * rect.size.x * C
				_omni(lighting, "Light_%s_%d" % [id, i], _rect_center(rect, y + 4.6) + Vector3(off, 0, 0), 16.0, 1.7, color)
		else:
			_omni(lighting, "Light_" + id, _rect_center(rect, y + (5.0 if id == "tower" else 4.6)),
				clampf(span * 0.85, 9.0, 22.0), 2.0 if span > 14 else 1.5, color)
	for i: int in 4:
		_omni(lighting, "Light_street_%d" % i, Vector3(10 + i * 18, 5.0, 54), 16.0, 1.6, Color("ffcf8a"))
	_omni(lighting, "Light_tram_yard", Vector3(78, 5.0, 54), 14.0, 1.4, Color("ffcf8a"))

	var spot: SpotLight3D = SpotLight3D.new()
	spot.name = "Spot_spare_minute"
	spot.position = _cell_center(_cell(_data["prize"]["cell"]), 10.4)
	spot.rotation_degrees = Vector3(-90, 0, 0)
	spot.spot_range = 7.0
	spot.spot_angle = 30.0
	spot.light_energy = 6.0
	spot.light_color = Color("fff1c2")
	spot.shadow_enabled = true
	spot.light_bake_mode = Light3D.BAKE_STATIC
	_add(lighting, spot)
	_count("lights")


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
## through closed doors, so the guard code decides what is passable (see README).
func _bake_nav(region: NavigationRegion3D) -> void:
	var nm: NavigationMesh = NavigationMesh.new()
	nm.cell_size = 0.25
	nm.cell_height = 0.25
	nm.agent_radius = 0.5
	nm.agent_height = 2.0
	nm.agent_max_climb = 0.25
	nm.agent_max_slope = 40.0
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_ROOT_NODE_CHILDREN
	var src: NavigationMeshSourceGeometryData3D = NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nm, src, region)
	NavigationServer3D.bake_from_source_geometry_data(nm, src)
	region.navigation_mesh = nm
	_counts["nav_polygons"] = nm.get_polygon_count()
