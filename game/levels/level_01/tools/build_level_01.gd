extends SceneTree
## Generates res://levels/level_01/level_01_greybox.tscn from docs/levels/level_01_opening_night.json.
## Run from the repo root:  godot --headless --path game -s res://levels/level_01/tools/build_level_01.gd
## The output has no scripts at all; level_01.tscn inherits it and adds level_01.gd (extends World) for the game.
## The scene is plain nodes (boxes, markers, areas, lights, baked navmesh), so it can also be edited by hand.
## Re-running this script overwrites hand edits, so change the JSON or this script instead when you can.

const OUT_PATH: String = "res://levels/level_01/level_01_greybox.tscn"
const JSON_REL: String = "../docs/levels/level_01_opening_night.json"

const C: float = 2.0 ## metres per cell
const COLS: int = 40
const TURNSTILE_H: float = 2.6
const BUILDING_ROWS: int = 20 ## rows 0..19 are the lair, 20..27 the street
const ROWS: int = 28
const WALL_H: float = 6.0
const SLAB: float = 0.5
const DOOR_H: float = 3.0
const VENT_H: float = 0.5
const PARAPET_H: float = 1.2
const RAIL_H: float = 1.1
const FLOOR_Y: Dictionary = {"ground": 0.0, "upper": 6.0, "roof": 12.0}

const PALETTE: Dictionary = {
	"navy": Color("0f1a3a"), "gold": Color("f5b800"), "red": Color("e63946"), "gray": Color("8d99ae"),
	"dark": Color("2b2d42"), "white": Color("edf2f4"), "blue": Color("3a86ff"), "green": Color("52b788"),
	"orange": Color("fb8500"), "purple": Color("9d4edd"), "wall": Color("27386b"), "street": Color("3a3d52"),
}
const POWER_COLORS: Dictionary = {
	"doodle": "orange", "shrink": "blue", "stretch": "green", "swap": "purple", "grow": "red", "phase": "white",
}

var _data: Dictionary
var _root: Node3D
var _mats: Dictionary = {}
var _meshes: Dictionary = {}
var _shapes: Dictionary = {}
var _ground: Dictionary = {} ## Vector2i cell -> room id ("" = wall is simply absent)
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
	_root.name = "Level01"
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
	print("level_01 build: ", "OK" if err == OK else "FAILED %d" % err, " ", _counts)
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
		"laser":
			m.albedo_color = Color("e63946")
			m.emission_enabled = true
			m.emission = Color("ff2233")
			m.emission_energy_multiplier = 3.0
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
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


## Static box with collision. `min_c` is the low corner; nothing is rotated unless `basis` is given (then pos = centre).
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
		var grid: Dictionary = _ground if r["floor"] == "ground" else _upper
		if r["floor"] == "roof":
			continue
		for c: Vector2i in _rect_cells(_rect(r["rect"])):
			grid[c] = r["id"]
	# Openings: connection cells that sit in a wall.
	for con: Dictionary in _data["connections"]:
		if not con.has("cell") or con["floor"] == "roof":
			continue
		var c: Vector2i = _cell(con["cell"])
		var grid: Dictionary = _ground if con["floor"] == "ground" else _upper
		if not grid.has(c) and c.y < BUILDING_ROWS:
			(_open_ground if con["floor"] == "ground" else _open_upper)[c] = con
	# Gap filled by this greybox: the "long way" leaves by the gift shop window, which needs somewhere to go.
	_open_ground[Vector2i(30, 0)] = {"id": "giftshop_window", "type": "window", "floor": "ground", "cell": [30, 0],
		"a": "giftshop", "b": "back_alley"}
	# Back stair: carve its well out of the solid block above the gallery.
	for c: Vector2i in _rect_cells(_rect(_connection("stairs_sec")["rect"])):
		_upper[c] = "stairwell"


## The atrium stair only opens the west column of its rect upstairs (minus a landing cell at the south end).
## The east column stays a walkway, because the terrace door opens onto it.
func _atrium_stair_hole() -> Rect2i:
	var r: Rect2i = _rect(_connection("stairs_atr")["upper_rect"])
	return Rect2i(r.position.x, r.position.y, 1, r.size.y - 1)


func _is_wall(grid: Dictionary, opens: Dictionary, c: Vector2i) -> bool:
	return c.x >= 0 and c.x < COLS and c.y >= 0 and c.y < BUILDING_ROWS and not grid.has(c) and not opens.has(c)


func _is_parapet(c: Vector2i) -> bool:
	return (c.y == 19 and c.x >= 27) or (c.x == 39 and c.y >= 14 and c.y <= 18)


# --- floors ------------------------------------------------------------------

func _build_floors(ground: Node3D, upper: Node3D, roof: Node3D) -> void:
	# Ground: one slab per room so the collapse can drop pieces. The gallery is cut into north-south strips (t=70).
	var cells: Dictionary = {}
	for row: int in ROWS:
		for col: int in COLS:
			var c: Vector2i = Vector2i(col, row)
			var room: String = _ground.get(c, "base")
			cells[c] = "gallery_strip_%02d" % row if room == "gallery" else room
	# Back alley (north and east of the lair) so the gift shop window leads round to the street.
	for col: int in range(0, COLS + 2):
		for row: int in [-2, -1]:
			cells[Vector2i(col, row)] = "back_alley"
	for row: int in range(0, ROWS):
		for col: int in [COLS, COLS + 1]:
			cells[Vector2i(col, row)] = "back_alley"
	for m: Dictionary in _merge(cells):
		var key: String = m["key"]
		var color: String = "street" if key in ["street", "back_alley"] else ("dark" if key == "base" else "gray")
		var b: StaticBody3D = _box(ground, "Floor_" + key + "_%d" % ground.get_child_count(),
			_rect_min(m["rect"], -SLAB), _rect_size(m["rect"], SLAB), color)
		b.add_to_group("floor", true)
		if key.begins_with("gallery_strip_"):
			b.add_to_group("collapse_floor_t70", true)
			b.set_meta("strip_order", int(key.trim_prefix("gallery_strip_")))

	# Upper: slabs under every room cell and doorway, with holes for the atrium void and the two stairs.
	var void_rect: Rect2i = _rect(_room("mezzanine")["void"])
	var stairs_hole: Rect2i = _atrium_stair_hole()
	var fall_cells: Dictionary = {}
	for can: Dictionary in _data["canisters"]:
		if can["floor"] == "upper":
			var p: Vector2i = _cell(can["cell"])
			for c: Vector2i in _rect_cells(Rect2i(p - Vector2i.ONE, Vector2i(3, 3))):
				fall_cells[c] = true
	cells = {}
	for c: Vector2i in _upper:
		var room: String = _upper[c]
		if room == "stairwell" or void_rect.has_point(c) or stairs_hole.has_point(c):
			continue
		var key: String = room
		if room == "vault" and fall_cells.has(c):
			key = "vault_fall"
		elif room == "anteroom" and c.x in [21, 22]:
			key = "anteroom_gap"
		elif room == "mezzanine" and (c.x <= 15 or (c.y >= 17 and c.x <= 23)):
			key = "mezzanine_west"
		cells[c] = key
	for c: Vector2i in _open_upper:
		cells[c] = "threshold"
	var groups: Dictionary = {"vault_fall": "collapse_floor_t10", "anteroom_gap": "collapse_floor_t25",
		"mezzanine_west": "collapse_floor_t50"}
	for m: Dictionary in _merge(cells):
		var key: String = m["key"]
		var b: StaticBody3D = _box(upper, "Floor_" + key + "_%d" % upper.get_child_count(),
			_rect_min(m["rect"], 6.0 - SLAB), _rect_size(m["rect"], SLAB), "street" if key == "terrace" else "gray")
		b.add_to_group("floor", true)
		if groups.has(key):
			b.add_to_group(groups[key], true)

	# Roof: slabs over every upper room except the terrace (open sky), the skylight and the hatch.
	var skylight: Rect2i = _rect(_connection("skylight")["rect"])
	var hatch: Vector2i = _cell(_connection("roof_hatch")["cell"])
	cells = {}
	for c: Vector2i in _upper:
		if _upper[c] == "terrace" or skylight.has_point(c) or c == hatch:
			continue
		cells[c] = "roof_security" if _upper[c] == "security" else "roof"
	for c: Vector2i in _open_upper:
		cells[c] = "roof"
	for m: Dictionary in _merge(cells):
		var b: StaticBody3D = _box(roof, "Roof_%d" % roof.get_child_count(), _rect_min(m["rect"], 12.0 - 0.3),
			_rect_size(m["rect"], 0.3), "dark")
		b.add_to_group("floor", true)
		if m["key"] == "roof_security":
			b.add_to_group("collapse_floor_t40", true)


# --- walls -------------------------------------------------------------------

func _build_walls(ground: Node3D, upper: Node3D, roof: Node3D) -> void:
	var cells: Dictionary = {}
	for row: int in BUILDING_ROWS:
		for col: int in COLS:
			var c: Vector2i = Vector2i(col, row)
			if _is_wall(_ground, _open_ground, c):
				cells[c] = "wall"
	for m: Dictionary in _merge(cells):
		_box(ground, "Wall_%d" % ground.get_child_count(), _rect_min(m["rect"], 0), _rect_size(m["rect"], WALL_H), "wall")
	cells = {}
	for row: int in BUILDING_ROWS:
		for col: int in COLS:
			var c: Vector2i = Vector2i(col, row)
			if _is_wall(_upper, _open_upper, c):
				cells[c] = "parapet" if _is_parapet(c) else "wall"
	for m: Dictionary in _merge(cells):
		var h: float = PARAPET_H if m["key"] == "parapet" else WALL_H
		_box(upper, ("Parapet_%d" if m["key"] == "parapet" else "Wall_%d") % upper.get_child_count(),
			_rect_min(m["rect"], 6.0), _rect_size(m["rect"], h), "wall")
	# Lintels over doorways (and the wall above the 0.5 m vent, and around the gift shop window).
	for opens: Dictionary in [_open_ground, _open_upper]:
		var base: float = 0.0 if opens == _open_ground else 6.0
		var parent: Node3D = ground if opens == _open_ground else upper
		for c: Vector2i in opens:
			var con: Dictionary = opens[c]
			var low: float = DOOR_H
			if con["type"] == "vent":
				low = VENT_H
			elif con["type"] == "window":
				_box(parent, "Sill_" + String(con["id"]), _rect_min(Rect2i(c, Vector2i.ONE), base), Vector3(C, 1.0, C), "wall")
			_box(parent, "Lintel_" + String(con["id"]), _rect_min(Rect2i(c, Vector2i.ONE), base + low),
				Vector3(C, WALL_H - low, C), "wall")
	# Rails: around the atrium void, the open sides of both stairwells, and the roof edge.
	var v: Rect2i = _rect(_room("mezzanine")["void"])
	var x0: float = v.position.x * C
	var x1: float = v.end.x * C
	var z0: float = v.position.y * C
	var z1: float = v.end.y * C
	var t: float = 0.2
	_box(upper, "Rail_void_n", Vector3(x0, 6, z0 - t), Vector3(x1 - x0, RAIL_H, t), "gold")
	_box(upper, "Rail_void_s", Vector3(x0, 6, z1), Vector3(x1 - x0, RAIL_H, t), "gold")
	_box(upper, "Rail_void_w", Vector3(x0 - t, 6, z0 - t), Vector3(t, RAIL_H, z1 - z0 + 2 * t), "gold")
	_box(upper, "Rail_void_e", Vector3(x1, 6, z0 - t), Vector3(t, RAIL_H, z1 - z0 + 2 * t), "gold")
	var sa: Rect2i = _atrium_stair_hole()
	_box(upper, "Rail_stairs_atr_n", Vector3(sa.position.x * C, 6, sa.position.y * C - t), Vector3(C, RAIL_H, t), "gold")
	_box(upper, "Rail_stairs_atr_e", Vector3(sa.end.x * C, 6, sa.position.y * C - t), Vector3(t, RAIL_H, sa.size.y * C + t), "gold")
	if sa.end.y * C > z1 + t:
		_box(upper, "Rail_stairs_atr_w", Vector3(sa.position.x * C - t, 6, z1 + t), Vector3(t, RAIL_H, sa.end.y * C - z1 - t), "gold")
	var ss: Rect2i = _rect(_connection("stairs_sec")["rect"])
	_box(upper, "Rail_stairs_sec_n", Vector3((ss.position.x + 1) * C, 6, ss.position.y * C - t), Vector3(C, RAIL_H, t), "gold")
	var w: float = COLS * C
	var d: float = BUILDING_ROWS * C
	var ph: float = 0.6
	var pt: float = 0.3
	_box(roof, "RoofEdge_n", Vector3(0, 12, 0), Vector3(w, ph, pt), "wall")
	_box(roof, "RoofEdge_w", Vector3(0, 12, pt), Vector3(pt, ph, d - pt), "wall")
	_box(roof, "RoofEdge_e", Vector3(w - pt, 12, pt), Vector3(pt, ph, 14 * C - pt), "wall")
	_box(roof, "RoofEdge_s", Vector3(pt, 12, d - pt), Vector3(27 * C - pt, ph, pt), "wall")
	# Staff partition across the lobby with a gap for the turnstile.
	var ts: Vector2i = _cell(_connection("turnstile")["cell"])
	var lobby: Rect2i = _rect(_room("lobby")["rect"])
	var pz: float = ts.y * C + C * 0.5 - 0.1
	_box(ground, "Partition_w", Vector3(lobby.position.x * C, 0, pz), Vector3((ts.x - lobby.position.x) * C, 2.2, 0.2), "white")
	_box(ground, "Partition_e", Vector3((ts.x + 1) * C, 0, pz), Vector3((lobby.end.x - ts.x - 1) * C, 2.2, 0.2), "white")


# --- stairs ------------------------------------------------------------------

## Atrium stair: one straight ramp up the west column, starting one cell north of its rect so the slope stays at
## 36.9 degrees, ending on a landing cell at the south wall. Back stair: a U of two ramps with a half landing,
## also 36.9 degrees. The player's slope limit is 45, the navmesh's is 40.
func _build_stairs(parent: Node3D) -> void:
	var hole: Rect2i = _atrium_stair_hole()
	var x: float = hole.position.x * C + C * 0.5
	_ramp(parent, "Stairs_stairs_atr", Vector3(x, 0, (hole.position.y - 1) * C), Vector3(x, 6, hole.end.y * C))
	var r: Rect2i = _rect(_connection("stairs_sec")["rect"])
	var run: float = (r.size.y - 1) * C
	var zn: float = r.position.y * C
	var zs: float = zn + run
	var xe: float = (r.position.x + 1) * C + C * 0.5
	var xw: float = r.position.x * C + C * 0.5
	_ramp(parent, "Stairs_stairs_sec_a", Vector3(xe, 0, zn), Vector3(xe, 3, zs))
	_box(parent, "Stairs_stairs_sec_landing", Vector3(r.position.x * C, 3 - 0.3, zs), Vector3(2 * C, 0.3, C), "blue")
	_ramp(parent, "Stairs_stairs_sec_b", Vector3(xw, 3, zs), Vector3(xw, 6, zn))


func _ramp(parent: Node3D, node_name: String, from: Vector3, to: Vector3) -> void:
	var thick: float = 0.3
	var d: Vector3 = to - from
	var z_axis: Vector3 = d.normalized()
	if z_axis.z < 0:
		z_axis = -z_axis
	var x_axis: Vector3 = Vector3.RIGHT
	var y_axis: Vector3 = z_axis.cross(x_axis).normalized()
	var center: Vector3 = (from + to) * 0.5 - y_axis * thick * 0.5
	_box_centered(parent, node_name, center, Vector3(C, thick, d.length()), "blue", Basis(x_axis, y_axis, z_axis))


# --- props -------------------------------------------------------------------

func _find_marker(id: String) -> Dictionary:
	for m: Dictionary in _data["markers"]:
		if m["id"] == id:
			return m
	return {}


func _build_props(props: Node3D) -> void:
	# Statue of The Collector: 10.5 m, crown on top (Swap sits in it). All parts are in group "statue" (topples at t=60).
	var s: Dictionary = _find_marker("statue")
	var sc: Vector3 = _rect_center(_rect(s["rect"]), 0)
	var statue: Node3D = _group_node(props, "Statue")
	var parts: Array = [
		["Plinth", Vector3(6, 1.5, 6), 0.0, Vector3.ZERO, "dark"],
		["Body", Vector3(3, 6, 3), 1.5, Vector3.ZERO, "gray"],
		["Head", Vector3(2.4, 2, 2.4), 7.5, Vector3.ZERO, "gray"],
		["Crown", Vector3(3, 1, 3), 9.5, Vector3.ZERO, "gold"],
		["ArmL", Vector3(0.8, 4, 0.8), 6.0, Vector3(-2.2, 0, 0), "gray"],
		["ArmR", Vector3(0.8, 4, 0.8), 6.0, Vector3(2.2, 0, 0), "gray"],
	]
	for p: Array in parts:
		var size: Vector3 = p[1]
		var b: StaticBody3D = _box(statue, p[0], sc + p[3] + Vector3(-size.x * 0.5, p[2], -size.z * 0.5), size, p[4])
		b.add_to_group("statue", true)
	# Pedestals for every canister that is not on the statue or in the news box.
	for can: Dictionary in _data["canisters"]:
		var power: String = can["power"]
		if power in ["swap", "doodle"]:
			continue
		var p: Vector3 = _cell_center(_cell(can["cell"]), FLOOR_Y[can["floor"]])
		_box(props, "Pedestal_" + power, p + Vector3(-0.6, 0, -0.6), Vector3(1.2, 1.0, 1.2), "dark")
	var prize: Vector3 = _cell_center(_cell(_data["prize"]["cell"]), 6.0)
	_box(props, "Pedestal_centerpiece", prize + Vector3(-1.2, 0, -1.2), Vector3(2.4, 0.4, 2.4), "dark")
	var nb: Vector3 = _cell_center(_cell(_find_marker("news_box")["cell"]), 0)
	_box(props, "NewsBox", nb + Vector3(-0.4, 0, -0.4), Vector3(0.8, 1.2, 0.8), "blue")
	var van: Vector3 = _cell_center(_cell(_find_marker("van")["cell"]), 0)
	_box(props, "LaundryVan", van + Vector3(-2.5, 0, -1.2), Vector3(5, 2.6, 2.4), "white")
	var desk: Vector3 = _cell_center(_cell(_find_marker("card_desk")["cell"]), 0)
	_box(props, "LobbyDesk", desk + Vector3(-2.5, 0, -0.5), Vector3(5, 1.1, 1.0), "dark")
	var mon: Rect2i = _rect(_find_marker("monitors")["rect"])
	var mb: StaticBody3D = _box(props, "Monitors", _rect_min(mon, 7.0), Vector3(mon.size.x * C, 2.0, 0.4), "screen")
	mb.add_to_group("code_display", true)
	# Gift shop shelves (they fall over at t=80).
	for i: int in 3:
		var shelf: StaticBody3D = _box(props, "GiftShelf_%d" % i, Vector3(56 + i * 3.5, 0, 3.0), Vector3(1.0, 2.0, 4.0), "purple")
		shelf.add_to_group("giftshop_shelf", true)
	# Fire escape: landing level with the terrace, ladder rail whose bottom rung is 3 m up.
	var fe: Vector3 = _cell_center(_cell(_connection("fire_escape")["cell"]), 0)
	_box(props, "FireEscape_platform", fe + Vector3(-1, 6 - 0.2, -1), Vector3(2, 0.2, 2), "orange")
	_box(props, "FireEscape_post_w", fe + Vector3(-1, 3, 0.8), Vector3(0.2, 2.8, 0.2), "orange")
	_box(props, "FireEscape_post_e", fe + Vector3(0.8, 3, 0.8), Vector3(0.2, 2.8, 0.2), "orange")


# --- gates (closed things the core game opens) -------------------------------

func _build_gates(gates: Node3D) -> void:
	var closed: Dictionary = {"shutter": "red", "vault_door": "gold", "cell_door": "white", "window": "glass", "front_door": "red"}
	for opens: Dictionary in [_open_ground, _open_upper]:
		var grid: Dictionary = _ground if opens == _open_ground else _upper
		var base: float = 0.0 if opens == _open_ground else 6.0
		for c: Vector2i in opens:
			var con: Dictionary = opens[c]
			if not closed.has(con["type"]):
				continue
			# A wall running east-west has wall cells to the west and east of the opening.
			var ew: bool = _is_wall(grid, opens, c + Vector2i.LEFT) or _is_wall(grid, opens, c + Vector2i.RIGHT)
			var is_window: bool = con["type"] == "window"
			var h: float = 2.0 if is_window else DOOR_H
			var size: Vector3 = Vector3(C, h, 0.3) if ew else Vector3(0.3, h, C)
			var g: StaticBody3D = _box_centered(gates, "Gate_" + String(con["id"]),
				_cell_center(c, base + (1.0 if is_window else 0.0) + h * 0.5), size, closed[con["type"]], Basis.IDENTITY)
			_tag_gate(g, con["id"], con["type"])
	var ts: Dictionary = _connection("turnstile")
	# Full height (2.6 m is above jump + mantle reach): the old 1.2 m bar could be hopped, so the keycard was optional.
	var tg: StaticBody3D = _box_centered(gates, "Gate_turnstile", _cell_center(_cell(ts["cell"]), TURNSTILE_H * 0.5),
		Vector3(C, TURNSTILE_H, 0.3), "orange", Basis.IDENTITY)
	_tag_gate(tg, "turnstile", "turnstile")
	for can: Dictionary in _data["canisters"]:
		if String(can["gate"]).begins_with("case"):
			var p: Vector3 = _cell_center(_cell(can["cell"]), 0)
			var g: StaticBody3D = _box(gates, "Gate_case_" + String(can["power"]), p + Vector3(-0.7, 1.0, -0.7),
				Vector3(1.4, 1.4, 1.4), "glass")
			_tag_gate(g, "gallery_cases", "display_case")
	var sk: Rect2i = _rect(_connection("skylight")["rect"])
	var sg: StaticBody3D = _box(gates, "Gate_skylight", _rect_min(sk, 12.0 - 0.1), _rect_size(sk, 0.1), "glass")
	_tag_gate(sg, "skylight", "skylight")


func _tag_gate(g: StaticBody3D, id: String, type: String) -> void:
	g.add_to_group("gate", true)
	g.set_meta("gate_id", id)
	g.set_meta("gate_type", type)
	_count("gates")


# --- hazards -----------------------------------------------------------------

func _build_hazards(hazards: Node3D) -> void:
	var l: Dictionary = _find_marker("lasers")
	var r: Rect2i = _rect(l["rect"])
	var len_z: float = r.size.y * C
	var x: float = r.position.x * C + C * 0.5
	var heights: Array = l["beam_heights_m"]
	var lo: float = float(heights[0])
	var hi: float = float(heights[heights.size() - 1])
	var a: Area3D = _area(hazards, "LaserGrid", Vector3(x - 0.15, 6 + lo - 0.05, r.position.y * C),
		Vector3(0.3, hi - lo + 0.1, len_z), "laser_grid")
	a.set_meta("beam_heights_m", heights)
	a.set_meta("alarm_delta", 1)
	var beam: BoxMesh = BoxMesh.new()
	beam.size = Vector3(0.06, 0.06, len_z)
	for h: Variant in heights:
		_visual(a, "Beam_%d" % int(float(h) * 100), Vector3(0, 6 + float(h) - a.position.y, 0), beam, "laser")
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
	var prize_mesh: BoxMesh = _box_mesh(Vector3(1.2, 1.8, 1.2))
	var truck_mesh: BoxMesh = _box_mesh(Vector3(4.5, 2.4, 2.2))
	for m: Dictionary in _data["markers"]:
		var type: String = m["type"]
		if type in ["spawn", "prop", "laser_grid"]:
			continue
		var y: float = FLOOR_Y[m["floor"]]
		var pos: Vector3 = _rect_center(_rect(m["rect"]), y) if m.has("rect") else _cell_center(_cell(m["cell"]), y)
		match type:
			"keycard":
				pos.y += 1.2
			"keypad", "card_reader":
				pos.y += 1.3
			"code_display":
				pos += Vector3(0, 1.5, -0.4)
		var node: Marker3D = _marker(markers, String(m["id"]), pos, type, m)
		match type:
			"lever":
				_visual(node, "Proxy", Vector3(0, 0.5, 0), cyl, "red")
			"keypad", "card_reader", "keycard":
				_visual(node, "Proxy", Vector3.ZERO, _box_mesh(Vector3(0.3, 0.3, 0.3)), "green")
			"escape_plant":
				if m["escape"] == "getaway_car":
					_visual(node, "Proxy", Vector3(0, 1.2, 0), truck_mesh, "white")
				else:
					_visual(node, "Proxy", Vector3(0, 0.5, 0), cyl, "green")
			"fusion_spot":
				_visual(node, "Proxy", Vector3(0, 0.03, 0), _box_mesh(Vector3(1.6, 0.05, 1.6)), "purple")
			"phone_booth": # greybox stand-in (no collision); the art dresser swaps in the real prop, Level01 adds the Interactable
				_visual(node, "Proxy", Vector3(0, 1.2, 0), _box_mesh(Vector3(1.1, 2.4, 1.1)), "navy")
				node.rotation.y = deg_to_rad(float(m.get("yaw_deg", 0.0)))
	var p: Dictionary = _data["prize"]
	var prize: Marker3D = _marker(markers, "centerpiece", _cell_center(_cell(p["cell"]), 6.4), "prize", p)
	prize.add_to_group("objective", true)
	_visual(prize, "Proxy", Vector3(0, 0.9, 0), prize_mesh, "gold")
	# One marker per connection so doors, shutters and ladders can be wired up by id.
	var conns: Node3D = _group_node(markers, "Connections")
	for con: Dictionary in _data["connections"]:
		var y: float = FLOOR_Y[con["floor"]]
		var pos: Vector3 = _rect_center(_rect(con["rect"]), y) if con.has("rect") else _cell_center(_cell(con["cell"]), y)
		_marker(conns, String(con["id"]), pos, "connection", con)
	_marker(conns, "giftshop_window", _cell_center(Vector2i(30, 0), 1.0), "connection", _open_ground[Vector2i(30, 0)])
	# Ladders: climb volumes with a thin visible rail. bottom_y / top_y are world heights.
	var ladders: Node3D = _group_node(markers, "Ladders")
	var fe: Vector3 = _cell_center(_cell(_connection("fire_escape")["cell"]), 0)
	_ladder(ladders, "Ladder_fire_escape", Vector3(fe.x, 0, fe.z + 0.9), 3.0, 6.0, "Bottom rung is 3 m up.")
	_ladder(ladders, "Ladder_terrace_roof", Vector3(57, 0, 28.15), 6.0, 12.0, "Terrace up to the roof, on the vault's south wall.")
	var hatch: Vector3 = _cell_center(_cell(_connection("roof_hatch")["cell"]), 0)
	_ladder(ladders, "Ladder_roof_hatch", Vector3(hatch.x - 0.85, 0, hatch.z), 6.0, 12.0, "Mezzanine up through the roof hatch.")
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
		var y: float = FLOOR_Y[can["floor"]] + 1.4
		if power == "swap":
			y = float(_find_marker("statue")["height_m"]) + 0.4
		elif power == "doodle":
			y = 1.6
		var m: Marker3D = _marker(parent, "Canister_" + power, _cell_center(_cell(can["cell"]), y), "canister", can)
		_visual(m, "Proxy", Vector3.ZERO, cyl, POWER_COLORS.get(power, "gold"))


# --- guards ------------------------------------------------------------------

func _floor_cell_ok(floor_name: String, c: Vector2i) -> bool:
	if floor_name == "ground":
		return c.y >= BUILDING_ROWS or _ground.has(c) or _open_ground.has(c)
	if not _upper.has(c) or _upper[c] == "stairwell":
		return false
	return not _rect(_room("mezzanine")["void"]).has_point(c) and not _atrium_stair_hole().has_point(c)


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
		_count("patrols")


# --- zones -------------------------------------------------------------------

func _build_zones(zones: Node3D) -> void:
	var rooms: Node3D = _group_node(zones, "Rooms")
	for r: Dictionary in _data["rooms"]:
		var rect: Rect2i = _rect(r["rect"])
		var y: float = FLOOR_Y[r["floor"]]
		var a: Area3D = _area(rooms, "Room_" + String(r["id"]), _rect_min(rect, y), _rect_size(rect, 5.4), "room_zone")
		a.set_meta("id", r["id"])
		a.set_meta("display_name", r["name"])
		a.set_meta("outdoor", bool(r.get("outdoor", false)))

	var exits: Node3D = _group_node(zones, "Exits")
	var car: Vector3 = _cell_center(_cell(_find_marker("plant_car")["cell"]), 0)
	_exit(exits, "Exit_getaway_car", car + Vector3(-4, 0, -2), Vector3(8, 3, 4), "getaway_car", true)
	var zip: Vector3 = _cell_center(_cell(_find_marker("plant_zip")["cell"]), 6)
	_exit(exits, "Exit_zipline", zip + Vector3(-2, 0, -2), Vector3(4, 3, 4), "zipline", true)
	# The long way ends at the crew's van, the west end of the street (difficulty.long_way_exit_cells = [col0,row0,col1,row1]).
	var lw: Rect2i = _rect(_data["difficulty"]["long_way_exit_cells"])
	_exit(exits, "Exit_long_way", _rect_min(lw, 0.0), _rect_size(lw, 3.0), "long_way", false)

	var col: Node3D = _group_node(zones, "Collapse")
	# Rects are [col0,row0,col1,row1] on the named floor; where the design names only a room, its rect is used.
	var special: Dictionary = {
		10: {"floor": "upper", "rect": [28, 2, 37, 4]},
		25: {"floor": "upper", "rect": [21, 1, 22, 4]},
		50: {"floor": "upper", "rect": [14, 6, 15, 18]},
		60: {"floor": "ground", "rect": [18, 10, 26, 17]},
	}
	for ev: Dictionary in _data["collapse"]:
		var t: int = int(ev["t"])
		var rects: Array = []
		if special.has(t):
			rects.append(special[t])
		else:
			for room_id: String in ev.get("rooms", []):
				var r: Dictionary = _room(room_id)
				rects.append({"floor": r["floor"], "rect": r["rect"]})
		if rects.is_empty():
			var lair: Area3D = _marker_area(col, "Collapse_t%02d" % t, Vector3(0, 0, 0), Vector3(COLS * C, 13, BUILDING_ROWS * C), ev)
			lair.set_meta("whole_lair", true)
			continue
		for i: int in rects.size():
			var rect: Rect2i = _rect(rects[i]["rect"])
			var suffix: String = "" if rects.size() == 1 else "_%d" % i
			_marker_area(col, "Collapse_t%02d%s" % [t, suffix], _rect_min(rect, FLOOR_Y[rects[i]["floor"]]),
				_rect_size(rect, 5.4), ev)

	var bounds: Area3D = _area(zones, "LairBounds", Vector3(0, -1, 0), Vector3(COLS * C, 14, BUILDING_ROWS * C), "lair_bounds")
	bounds.set_meta("notes", "Heroes inside this box when the collapse hits 0 are captured. The terrace counts as inside.")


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
	return a


# --- lighting ----------------------------------------------------------------

## Budget: one shadowed moon (2 cascades), one shadowed spot on the Centerpiece, everything else shadowless omnis
## with tight ranges. No SDFGI, SSAO, SSR, volumetric fog or glow.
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
	for r: Dictionary in _data["rooms"]:
		if bool(r.get("outdoor", false)):
			continue
		var rect: Rect2i = _rect(r["rect"])
		var y: float = FLOOR_Y[r["floor"]]
		var id: String = r["id"]
		var span: float = maxf(rect.size.x, rect.size.y) * C
		if id == "atrium":
			# Tall room: one light low on each side of the statue, one high under the skylight ring.
			_omni(lighting, "Light_atrium_n", _rect_center(rect, 4.5) + Vector3(0, 0, -11), 18.0, 2.2, warm)
			_omni(lighting, "Light_atrium_s", _rect_center(rect, 4.5) + Vector3(0, 0, 13), 18.0, 2.2, warm)
			_omni(lighting, "Light_atrium_top", _rect_center(rect, 11.0) + Vector3(-7, 0, 4), 20.0, 2.0, Color("cfe0ff"))
			continue
		var color: Color = Color("ffd27a") if id == "vault" else (Color("9fc4ff") if id == "security" else warm)
		_omni(lighting, "Light_" + id, _rect_center(rect, y + 4.6), clampf(span * 0.85, 9.0, 22.0), 2.0 if span > 14 else 1.5, color)
	_omni(lighting, "Light_mezz_e", Vector3(50, 10.5, 20), 14.0, 1.4, warm)
	for i: int in 4:
		_omni(lighting, "Light_street_%d" % i, Vector3(10 + i * 20, 5.0, 46), 16.0, 1.6, Color("ffcf8a"))
	_omni(lighting, "Light_terrace", Vector3(66, 9.5, 33), 14.0, 1.2, Color("cfe0ff"))

	var spot: SpotLight3D = SpotLight3D.new()
	spot.name = "Spot_centerpiece"
	spot.position = _cell_center(_cell(_data["prize"]["cell"]), 11.2)
	spot.rotation_degrees = Vector3(-90, 0, 0)
	spot.spot_range = 8.0
	spot.spot_angle = 28.0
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
	# 0.125 m voxels (project navigation/3d/default_cell_size matches): at 0.25 the 2 m door tunnels baked 0.1 m off centre
	# (corridor -0.3..+0.5 m instead of +-0.5), so bots and guards cut the +side jamb and stuck; see tests/l1_doors.
	nm.cell_size = 0.125
	nm.cell_height = 0.125
	nm.agent_radius = 0.5
	nm.agent_height = 2.0
	nm.agent_max_climb = 0.375 # = the player step_height (0.35) rounded up to voxels
	nm.agent_max_slope = 40.0
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_ROOT_NODE_CHILDREN
	var src: NavigationMeshSourceGeometryData3D = NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nm, src, region)
	NavigationServer3D.bake_from_source_geometry_data(nm, src)
	region.navigation_mesh = nm
	_counts["nav_polygons"] = nm.get_polygon_count()
