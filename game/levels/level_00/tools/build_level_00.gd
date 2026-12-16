extends SceneTree
## Generates res://levels/level_00/level_00_greybox.tscn from docs/levels/level_00_orientation_day.json.
## Run from the repo root:  godot --headless --path game -s res://levels/level_00/tools/build_level_00.gd
## Same contract as level 01's generator: plain nodes only (boxes, markers, areas, lights, baked navmesh), no scripts.
## level_00.tscn inherits the result and adds level_00.gd. Re-running overwrites hand edits in the greybox.

const OUT_PATH: String = "res://levels/level_00/level_00_greybox.tscn"
const JSON_REL: String = "../docs/levels/level_00_orientation_day.json"

const C: float = 2.0 ## metres per cell
const COLS: int = 36
const BUILDING_ROWS: int = 18 ## rows 0..17 are the annex, 18..21 the car park
const ROWS: int = 22
const WALL_H: float = 6.0
const GYM_H: float = 12.0
const SLAB: float = 0.5
const DOOR_H: float = 3.0
const FENCE_H: float = 3.0
const RAIL_H: float = 1.1
const FLOOR_Y: Dictionary = {"ground": 0.0, "upper": 6.0}

const PALETTE: Dictionary = {
	"navy": Color("0f1a3a"), "gold": Color("f5b800"), "red": Color("e63946"), "gray": Color("8d99ae"),
	"dark": Color("2b2d42"), "white": Color("edf2f4"), "blue": Color("3a86ff"), "green": Color("52b788"),
	"orange": Color("fb8500"), "purple": Color("9d4edd"), "wall": Color("5b6b8c"), "street": Color("3a3d52"),
	"tape": Color("ffd60a"), "carpet": Color("7a6a92"), "lino": Color("b8c4a8"), "court": Color("c98b4f"),
	"cardboard": Color("c8a26b"),
}

var _data: Dictionary
var _root: Node3D
var _mats: Dictionary = {}
var _meshes: Dictionary = {}
var _shapes: Dictionary = {}
var _ground: Dictionary = {} ## Vector2i -> room id
var _upper: Dictionary = {} ## Vector2i -> room id (office only)
var _gym_void: Rect2i
var _open: Dictionary = {} ## ground door cells: Vector2i -> connection dict
var _counts: Dictionary = {}


func _initialize() -> void:
	var json_path: String = ProjectSettings.globalize_path("res://").path_join(JSON_REL)
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(json_path))
	if not parsed is Dictionary:
		push_error("Cannot read " + json_path)
		quit(1)
		return
	_data = parsed
	_root = Node3D.new()
	_root.name = "Level00"
	root.add_child(_root)
	_build_grids()
	var nav: NavigationRegion3D = NavigationRegion3D.new()
	nav.name = "Nav"
	_add(_root, nav)
	var geo: Node3D = _group_node(nav, "Geometry")
	_build_floors(_group_node(geo, "Ground"), _group_node(geo, "Upper"))
	_build_walls(geo.get_node("Ground"), _group_node(geo, "UpperWalls"))
	_build_ceilings(_group_node(geo, "Ceilings"))
	_build_stairs(geo.get_node("Ground"))
	var gates: Node3D = _group_node(_root, "Gates")
	_build_props(_group_node(nav, "Props"))
	_build_gates(gates)
	_build_world_base()
	_build_markers(_group_node(_root, "Markers"))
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
	print("level_00 build: ", "OK" if err == OK else "FAILED %d" % err, " ", _counts)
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
			m.albedo_color = Color(0.6, 0.85, 1.0, 0.25)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.roughness = 0.2
		"screen":
			m.albedo_color = Color("16324f")
			m.emission_enabled = true
			m.emission = Color("3a86ff")
			m.emission_energy_multiplier = 1.5
		"buzzer":
			m.albedo_color = Color("e63946")
			m.emission_enabled = true
			m.emission = Color("ff3344")
			m.emission_energy_multiplier = 1.2
		"zone":
			m.albedo_color = Color(0.32, 0.72, 0.53, 0.35)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		"target":
			m.albedo_color = Color("e63946")
			m.emission_enabled = true
			m.emission = Color("e63946")
			m.emission_energy_multiplier = 0.4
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


func _label(parent: Node, node_name: String, pos: Vector3, text: String, size: int = 48) -> Label3D:
	var l: Label3D = Label3D.new()
	l.name = node_name
	l.text = text
	l.position = pos
	l.font_size = size
	l.pixel_size = 0.01
	l.outline_size = 8
	l.modulate = Color("fff4d6")
	_add(parent, l)
	return l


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


func _marker_pos(id: String, y_extra: float = 0.0) -> Vector3:
	var m: Dictionary = _find_marker(id)
	var y: float = FLOOR_Y[m["floor"]] + y_extra
	if m.has("cells"):
		var sum: Vector3 = Vector3.ZERO
		for c: Variant in m["cells"]:
			sum += _cell_center(_cell(c), y)
		return sum / float((m["cells"] as Array).size())
	return _rect_center(_rect(m["rect"]), y) if m.has("rect") else _cell_center(_cell(m["cell"]), y)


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
		for c: Vector2i in _rect_cells(_rect(r["rect"])):
			grid[c] = r["id"]
	_gym_void = _rect(_room("gym")["open_above"])
	for con: Dictionary in _data["connections"]:
		if not con.has("cell") or con["floor"] != "ground":
			continue
		var c: Vector2i = _cell(con["cell"])
		if not _ground.has(c):
			_open[c] = con


func _is_wall(c: Vector2i) -> bool:
	return c.x >= 0 and c.x < COLS and c.y >= 0 and c.y < BUILDING_ROWS and not _ground.has(c) and not _open.has(c)


## Cells on the upper level that are open air or office floor (the gym void counts as open).
func _upper_open(c: Vector2i) -> bool:
	return _upper.has(c) or _gym_void.has_point(c)


# --- floors ------------------------------------------------------------------

func _build_floors(ground: Node3D, upper: Node3D) -> void:
	var colors: Dictionary = {"carpark": "street", "reception": "carpet", "sneak": "lino", "trust": "carpet",
		"lab": "lino", "gym": "court", "crafts": "lino", "heavy": "gray", "stairwell": "gray"}
	var cells: Dictionary = {}
	for row: int in ROWS:
		for col: int in COLS:
			var c: Vector2i = Vector2i(col, row)
			cells[c] = _ground.get(c, "base")
	for m: Dictionary in _merge(cells):
		var key: String = m["key"]
		var b: StaticBody3D = _box(ground, "Floor_%s_%d" % [key, ground.get_child_count()], _rect_min(m["rect"], -SLAB),
			_rect_size(m["rect"], SLAB), colors.get(key, "dark"))
		b.add_to_group("floor", true)
	# Office floor (upper), with the stair hole cut out.
	var hole: Rect2i = _rect(_connection("stairs_office")["upper_rect"])
	cells = {}
	for c: Vector2i in _upper:
		if not hole.has_point(c):
			cells[c] = "office_floor_" + ("a" if c.y <= 12 else "b")
	for m: Dictionary in _merge(cells):
		var b: StaticBody3D = _box(upper, "Floor_office_%d" % upper.get_child_count(), _rect_min(m["rect"], 6.0 - SLAB),
			_rect_size(m["rect"], SLAB), "carpet")
		b.add_to_group("floor", true)
	# Painted floor markings: Trevor's lap, the Time-Out square, the rocket target.
	var to: Rect2i = _rect(_find_marker("timeout")["rect"])
	_visual(ground, "TimeoutTape", _rect_center(to, 0.02), _box_mesh(_rect_size(to, 0.03)), "tape")
	_visual(ground, "RocketTarget", _marker_pos("rocket_pad", 0.03), _box_mesh(Vector3(1.8, 0.04, 1.8)), "target")


# --- walls -------------------------------------------------------------------

func _build_walls(ground: Node3D, upper_walls: Node3D) -> void:
	var cells: Dictionary = {}
	for row: int in BUILDING_ROWS:
		for col: int in COLS:
			var c: Vector2i = Vector2i(col, row)
			if not _is_wall(c):
				continue
			if c == _cell(_find_marker("vent_button")["cell"]):
				continue # built by hand below
			cells[c] = "wall"
	# The bay's south wall at the Big Door spot is a DoodleWall in level_00.gd; leave the three cells out.
	var bd: Vector2i = _cell(_find_marker("bigdoor_spot")["cell"])
	for dx: int in [-1, 0, 1]:
		cells.erase(bd + Vector2i(dx, 0))
	for m: Dictionary in _merge(cells):
		_box(ground, "Wall_%d" % ground.get_child_count(), _rect_min(m["rect"], 0), _rect_size(m["rect"], WALL_H), "wall")
	# Lintels over doorways.
	for c: Vector2i in _open:
		var con: Dictionary = _open[c]
		_box(ground, "Lintel_" + String(con["id"]), _rect_min(Rect2i(c, Vector2i.ONE), DOOR_H), Vector3(C, WALL_H - DOOR_H, C), "wall")
	# Shrink vent: a dead-end slot 0.5 m high and 1 m wide, 1.6 m into the wall from the lab side, button at the end.
	var v: Vector3 = _rect_min(Rect2i(_cell(_find_marker("vent_button")["cell"]), Vector2i.ONE), 0)
	_box(ground, "Vent_w", v, Vector3(0.5, WALL_H, C), "wall")
	_box(ground, "Vent_e", v + Vector3(1.5, 0, 0), Vector3(0.5, WALL_H, C), "wall")
	_box(ground, "Vent_top", v + Vector3(0.5, 0.5, 0), Vector3(1.0, WALL_H - 0.5, C), "wall")
	_box(ground, "Vent_back", v + Vector3(0.5, 0, 1.6), Vector3(1.0, 0.5, 0.4), "wall")
	_visual(ground, "VentGrille", v + Vector3(1.0, 0.25, 0.02), _box_mesh(Vector3(1.0, 0.5, 0.04)), "dark")

	# Upper shell: walls from 6 m to 12 m around the gym void and the office.
	var window: Rect2i = _rect(_find_marker("office_window")["rect"])
	cells = {}
	for row: int in range(-1, BUILDING_ROWS + 1):
		for col: int in range(-1, COLS + 1):
			var c: Vector2i = Vector2i(col, row)
			if _upper_open(c) or c.x < 0 or c.y < 0 or c.x >= COLS or c.y >= BUILDING_ROWS:
				continue
			var near: bool = false
			for dy: int in [-1, 0, 1]:
				for dx: int in [-1, 0, 1]:
					if _upper_open(c + Vector2i(dx, dy)):
						near = true
			if near:
				cells[c] = "window" if window.has_point(c) else "wall"
	for m: Dictionary in _merge(cells):
		if m["key"] == "window":
			_box(upper_walls, "OfficeWindow_%d" % upper_walls.get_child_count(), _rect_min(m["rect"], 6.0),
				_rect_size(m["rect"], 6.0), "glass")
		else:
			_box(upper_walls, "Wall_%d" % upper_walls.get_child_count(), _rect_min(m["rect"], 6.0), _rect_size(m["rect"], 6.0), "wall")
	# Rails round the stair hole on the office floor (open on its south side, where the stairs arrive).
	var hole: Rect2i = _rect(_connection("stairs_office")["upper_rect"])
	var t: float = 0.2
	_box(upper_walls, "Rail_hole_w", Vector3(hole.position.x * C - t, 6, hole.position.y * C), Vector3(t, RAIL_H, hole.size.y * C - C), "gold")

	# Car park fence (the annex's south wall closes the north side).
	var w: float = COLS * C
	var z0: float = BUILDING_ROWS * C
	var z1: float = ROWS * C
	_box(ground, "Fence_s", Vector3(-0.3, 0, z1), Vector3(w + 0.6, FENCE_H, 0.3), "gray")
	_box(ground, "Fence_w", Vector3(-0.3, 0, z0), Vector3(0.3, FENCE_H, z1 - z0), "gray")
	_box(ground, "Fence_e", Vector3(w, 0, z0), Vector3(0.3, FENCE_H, z1 - z0), "gray")


## Roof slabs: 6 m over the single-storey rooms, 12 m over the gym and the office. Nothing over the car park.
func _build_ceilings(parent: Node3D) -> void:
	for r: Dictionary in _data["rooms"]:
		var id: String = r["id"]
		if id in ["carpark", "gym", "heavy", "stairwell", "office"]:
			continue
		var rect: Rect2i = _rect(r["rect"]).grow(1)
		var ceil: StaticBody3D = _box(parent, "Ceiling_" + id, _rect_min(rect, WALL_H - 0.3), _rect_size(rect, 0.3), "dark")
		if id == "reception":
			ceil.add_to_group("collapse_t22", true) # "Reception ceiling sags"
	var top: Rect2i = Rect2i(7, 6, 29, 12) # gym void + office + their walls
	_box(parent, "Ceiling_top", _rect_min(top, GYM_H), _rect_size(top, 0.3), "dark")


# --- stairs ------------------------------------------------------------------

## Stairwell B: a U of two ramps with a half landing at 3 m. Ramp A climbs north up the east column from row 15
## (20.6 degrees), the landing spans the north end of the stair rect, ramp B climbs south up the middle column and
## arrives on the office floor at row 14 (26.6 degrees). The west column stays a ground-level walkway from the shutter.
func _build_stairs(ground: Node3D) -> void:
	var r: Rect2i = _rect(_connection("stairs_office")["rect"]) # cols 33..34, rows 10..13
	var xa: float = (r.end.x - 1) * C + C * 0.5
	var xb: float = r.position.x * C + C * 0.5
	var z_land: float = r.position.y * C + C # south edge of the landing row
	_ramp(ground, "Stairs_a", Vector3(xa, 0, z_land + 8.0), Vector3(xa, 3, z_land), C)
	_box(ground, "Stairs_landing", Vector3(r.position.x * C, 3 - 0.3, r.position.y * C), Vector3(r.size.x * C, 0.3, C), "blue").add_to_group("stairs", true)
	_ramp(ground, "Stairs_b", Vector3(xb, 3, z_land), Vector3(xb, 6, r.end.y * C), C)


func _ramp(parent: Node3D, node_name: String, from: Vector3, to: Vector3, width: float) -> void:
	var thick: float = 0.3
	var d: Vector3 = to - from
	var z_axis: Vector3 = d.normalized()
	var x_axis: Vector3 = Vector3.UP.cross(z_axis).normalized()
	var y_axis: Vector3 = z_axis.cross(x_axis).normalized()
	var center: Vector3 = (from + to) * 0.5 - y_axis * thick * 0.5
	var b: StaticBody3D = _box_centered(parent, node_name, center, Vector3(width, thick, d.length()), "blue", Basis(x_axis, y_axis, z_axis))
	b.add_to_group("stairs", true)


# --- props -------------------------------------------------------------------

func _build_props(props: Node3D) -> void:
	# Car park: the jump barrier, a few parked cars.
	var bar: Dictionary = _find_marker("barrier")
	var br: Rect2i = _rect(bar["rect"])
	for i: int in br.size.y:
		_box(props, "Barrier_%d" % i, Vector3(br.position.x * C + 0.4, 0, (br.position.y + i) * C + 0.1), Vector3(1.2, float(bar["height_m"]), 1.8), "gray")
	for i: int in 3:
		_box(props, "ParkedCar_%d" % i, Vector3(4 + i * 7.0, 0, 40.4), Vector3(4.2, 1.5, 2.0), ["blue", "white", "red"][i])
	# Hallway of Sneaking: the crate island and two cardboard heroes.
	var cr: Dictionary = _find_marker("crates")
	for c: Variant in cr["cells"]:
		var cell: Vector2i = _cell(c)
		_box(props, "Crate_%d_%d" % [cell.x, cell.y], _rect_min(Rect2i(cell, Vector2i.ONE), 0) + Vector3(0.1, 0, 0.1),
			Vector3(1.8, float(cr["height_m"]), 1.8), "cardboard")
	for id: String in ["cutout_a", "cutout_b"]:
		var p: Vector3 = _marker_pos(id)
		_box(props, "Cutout_" + id, p + Vector3(-0.4, 0, -0.05), Vector3(0.8, 1.8, 0.1), "cardboard")
	# Trust room: the monitor stand.
	_box(props, "MonitorStand", _marker_pos("trust_monitor") + Vector3(-0.6, 0, -0.3), Vector3(1.2, 1.0, 0.6), "dark")
	# Gym: vaulting horses, water cooler, scoreboard.
	for c: Variant in _find_marker("vault_horses")["cells"]:
		var cell: Vector2i = _cell(c)
		_box(props, "Horse_%d" % cell.x, _cell_center(cell, 0) + Vector3(-0.9, 0, -0.4), Vector3(1.8, 1.4, 0.8), "orange")
	_box(props, "WaterCooler", Vector3(16.3, 0, 32.6), Vector3(0.6, 1.4, 0.6), "blue")
	var sb: Vector3 = _marker_pos("buzzer")
	# The scoreboard falls at t=15 of the getaway (group collapse_t15), so it sits outside Nav.
	_box(_root.get_node("Gates"), "Scoreboard", Vector3(sb.x - 3.0, 11.0, 14.0), Vector3(6.0, 2.4, 0.4), "screen").add_to_group("collapse_t15", true)
	_box(_root.get_node("Gates"), "BuzzerPlate", Vector3(sb.x - 0.8, sb.y - 0.8, 14.0), Vector3(1.6, 1.6, 0.3), "dark").add_to_group("collapse_t15", true)
	# Office: motivational posters of The Collector (fall at t=5).
	for i: int in 4:
		var poster: StaticBody3D = _box(_root.get_node("Gates"), "Poster_%d" % i, Vector3(52 + i * 4.0, 7.5, 34.0 - 0.25), Vector3(1.6, 2.2, 0.1), ["gold", "purple", "blue", "red"][i])
		poster.add_to_group("collapse_t5", true)
	# Office: the boss's desk, posters.
	var mug: Vector3 = _cell_center(_cell(_data["prize"]["cell"]), 6.0)
	_box(props, "BossDesk", mug + Vector3(-1.6, 0, -0.8), Vector3(3.2, 0.8, 1.6), "dark")
	# Car park sign by the front door.
	_label(props, "SignAnnex", Vector3(14, 4.8, 35.9), "HENCHMAN ORIENTATION ANNEX\nStaff entrance ->", 64)
	_label(props, "SignTimeout", _rect_center(_rect(_find_marker("timeout")["rect"]), 2.6), "TIME-OUT CORNER\n(honour system)", 36)
	_label(props, "SignLab", Vector3(40, 4.2, 2.3), "SAMPLE LAB\nTwo per henchman", 40)
	_label(props, "SignCrafts", Vector3(60, 4.2, 2.3), "ARTS & CRAFTS", 40)
	_label(props, "SignBay", Vector3(56, 4.2, 20.3), "HEAVY LIFTING BAY\nBigger doors on order", 40)
	_label(props, "SignRecipe", _marker_pos("rocket_pad", 2.6) + Vector3(2.5, 0, 0), "SHRINK + STRETCH + [F]\n= DO NOT DO THIS", 32)


# --- gates (closed things level_00.gd opens) ---------------------------------

func _build_gates(gates: Node3D) -> void:
	var colors: Dictionary = {"front_door": "navy", "door": "navy", "shutter": "red", "fire_exit": "green"}
	for c: Vector2i in _open:
		var con: Dictionary = _open[c]
		var type: String = con["type"]
		if not colors.has(type) or (type == "door" and not con.has("locked_by") and not con.has("one_way_from")):
			continue
		var ew: bool = _is_wall(c + Vector2i.LEFT) or _is_wall(c + Vector2i.RIGHT)
		var size: Vector3 = Vector3(C, DOOR_H, 0.3) if ew else Vector3(0.3, DOOR_H, C)
		var g: StaticBody3D = _box_centered(gates, "Gate_" + String(con["id"]), _cell_center(c, DOOR_H * 0.5), size,
			colors[type], Basis.IDENTITY)
		_tag_gate(g, con["id"], type)
	# Boom gate across the car park: a 2.5 m skirt (too tall to jump), opened by the button for 2.5 s.
	var bg: Rect2i = _rect(_find_marker("boom_gate")["rect"])
	var g2: StaticBody3D = _box(gates, "Gate_boom_gate", _rect_min(bg, 0) + Vector3(0.7, 0, 0), Vector3(0.6, 2.5, bg.size.y * C), "red")
	_visual(g2, "Stripe", Vector3(0, 0.6, 0), _box_mesh(Vector3(0.62, 0.3, bg.size.y * C)), "white")
	_tag_gate(g2, "boom_gate", "timed_gate")
	# Cage bars: west and south sides (the building walls close the other two). No door.
	var cage: Rect2i = _rect(_find_marker("cage")["rect"])
	var x0: float = cage.position.x * C
	var z1: float = cage.end.y * C
	var cg: StaticBody3D = _box(gates, "Gate_cage_w", Vector3(x0 - 0.15, 0, cage.position.y * C), Vector3(0.3, WALL_H, cage.size.y * C), "glass")
	_tag_gate(cg, "cage", "cage")
	var cg2: StaticBody3D = _box(gates, "Gate_cage_s", Vector3(x0 - 0.15, 0, z1 - 0.15), Vector3(cage.size.x * C + 0.15, WALL_H, 0.3), "glass")
	_tag_gate(cg2, "cage", "cage")
	var bar: BoxMesh = _box_mesh(Vector3(0.08, WALL_H, 0.08))
	var i: int = 0
	var z: float = cage.position.y * C + 0.4
	while z < z1:
		_visual(cg, "Bar_%d" % i, Vector3(0, 0, z - (cage.position.y * C + cage.size.y * C * 0.5)), bar, "gray")
		z += 0.5
		i += 1
	var x: float = x0 + 0.4
	while x < cage.end.x * C:
		_visual(cg2, "Bar_%d" % i, Vector3(x - (x0 + cage.size.x * C * 0.5), 0, 0), bar, "gray")
		x += 0.5
		i += 1


func _tag_gate(g: StaticBody3D, id: String, type: String) -> void:
	g.add_to_group("gate", true)
	g.set_meta("gate_id", id)
	g.set_meta("gate_type", type)
	_count("gates")


# --- World base nodes ---------------------------------------------------------

func _build_world_base() -> void:
	var players: Node3D = _group_node(_root, "Players")
	var spawner: MultiplayerSpawner = MultiplayerSpawner.new()
	spawner.name = "Spawner"
	_add(_root, spawner)
	spawner.spawn_path = spawner.get_path_to(players)
	var sp: Node3D = _group_node(_root, "SpawnPoints")
	var cells: Array = _find_marker("spawn")["cells"]
	# Heroes face the first waypoint (the jump barrier): without this they spawn looking north at the car park's wall.
	var br: Rect2i = _rect(_find_marker("barrier")["rect"])
	var bar_xz: Vector2 = Vector2(br.position.x * C + 0.4, br.position.y * C + 0.1)
	for i: int in cells.size():
		var at: Vector3 = _cell_center(_cell(cells[i]), 1.0)
		var m: Marker3D = _marker(sp, "S%d" % i, at, "spawn_point", {"index": i})
		m.rotation.y = atan2(-(bar_xz.x - at.x), -(bar_xz.y - at.z)) # Godot forward is -Z


# --- markers -----------------------------------------------------------------

func _build_markers(markers: Node3D) -> void:
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = 0.12
	cyl.bottom_radius = 0.12
	cyl.height = 1.0
	for m: Dictionary in _data["markers"]:
		var type: String = m["type"]
		if type in ["spawn", "cover", "prop", "jump_barrier"]:
			continue
		var pos: Vector3 = _marker_pos(m["id"])
		match String(m["id"]):
			"ceiling_handle", "buzzer":
				pos.y += float(m["height_m"])
			"vent_button":
				pos = _rect_min(Rect2i(_cell(m["cell"]), Vector2i.ONE), 0) + Vector3(1.0, 0.25, 1.5)
			"trust_monitor":
				pos += Vector3(0, 1.0, 0)
			"intercom":
				pos += Vector3(0, 1.2, -0.7)
			"art_button":
				pos += Vector3(0.6, 1.0, -0.6)
			"bigdoor_spot":
				pos.z -= 1.0 # wall centre line
		var node: Marker3D = _marker(markers, String(m["id"]), pos, type, m)
		match type:
			"lever_bank", "fusion_spot", "timed_gate", "holding_cell", "cage":
				pass
			_:
				_visual(node, "Proxy", Vector3(0, 0.15, 0), _box_mesh(Vector3(0.3, 0.3, 0.3)), "green")
	# One marker per lever in the bank, so each can be wired up on its own.
	var bank: Dictionary = _find_marker("trust_levers")
	var levers: Node3D = _group_node(markers, "Levers")
	var cells: Array = bank["cells"]
	for i: int in cells.size():
		var p: Vector3 = _cell_center(_cell(cells[i]), 0) + Vector3(0, 0, -0.4)
		var lm: Marker3D = _marker(levers, "Lever_%d" % i, p, "bank_lever", {"index": i, "bank": "trust_levers", "target": bank["target"]})
		_visual(lm, "Proxy", Vector3(0, 0.5, 0), cyl, "red")
	var p: Dictionary = _data["prize"]
	var prize: Marker3D = _marker(markers, "mug", _cell_center(_cell(p["cell"]), 6.8), "prize", p)
	prize.add_to_group("objective", true)
	_visual(prize, "Proxy", Vector3(0, 0.2, 0), _box_mesh(Vector3(0.3, 0.4, 0.3)), "white")
	for can: Dictionary in _data["canisters"]:
		var cm: Marker3D = _marker(markers, "Dispenser_" + String(can["power"]), _cell_center(_cell(can["cell"]), 0), "canister", can)
		_visual(cm, "Proxy", Vector3(0, 0.6, 0), _box_mesh(Vector3(0.8, 1.2, 0.8)), "dark")
	var conns: Node3D = _group_node(markers, "Connections")
	for con: Dictionary in _data["connections"]:
		var y: float = FLOOR_Y[con["floor"]]
		var pos: Vector3 = _rect_center(_rect(con["rect"]), y) if con.has("rect") else _cell_center(_cell(con["cell"]), y)
		_marker(conns, String(con["id"]), pos, "connection", con)


# --- guards ------------------------------------------------------------------

func _build_guards(parent: Node3D) -> void:
	var cap: CapsuleMesh = CapsuleMesh.new()
	cap.radius = 0.4
	cap.height = 1.8
	for g: Dictionary in _data["guards"]:
		var id: String = g["id"]
		var y: float = FLOOR_Y[g["floor"]]
		var node: Node3D = _group_node(parent, id)
		node.add_to_group("guard_spawn", true)
		for k: String in g:
			node.set_meta(k, g[k])
		var start: Marker3D = _marker(node, "Start", _cell_center(_cell(g["start"]), y), "guard_start", {"id": id})
		_visual(start, "Proxy", Vector3(0, 0.9, 0), cap, "red")
		var route: Array = g["route"]
		if route.is_empty():
			continue
		var path: Path3D = Path3D.new()
		path.name = "Patrol"
		_add(node, path)
		path.add_to_group("patrol_path", true)
		var curve: Curve3D = Curve3D.new()
		for c: Variant in route:
			curve.add_point(_cell_center(_cell(c), y))
		path.curve = curve
		path.set_meta("loop", bool(g.get("loop", true)))
		path.set_meta("speed_mps", float(g.get("speed_mps", 2.0)))
		_count("patrols")


# --- zones -------------------------------------------------------------------

func _build_zones(zones: Node3D) -> void:
	var rooms: Node3D = _group_node(zones, "Rooms")
	for r: Dictionary in _data["rooms"]:
		var rect: Rect2i = _rect(r["rect"])
		var y: float = FLOOR_Y[r["floor"]]
		var h: float = GYM_H - 0.6 if r["id"] == "gym" else 5.4
		var a: Area3D = _area(rooms, "Room_" + String(r["id"]), _rect_min(rect, y), _rect_size(rect, h), "room_zone")
		a.set_meta("id", r["id"])
		a.set_meta("display_name", r["name"])
		a.set_meta("outdoor", bool(r.get("outdoor", false)))
	var exits: Node3D = _group_node(zones, "Exits")
	var cp: Rect2i = _rect(_room("carpark")["rect"])
	var a2: Area3D = _area(exits, "Exit_carpark", _rect_min(cp, 0), _rect_size(cp, 3.0), "exit_zone")
	a2.set_meta("escape", "carpark")
	a2.set_meta("needs_plant", false)


# --- lighting ----------------------------------------------------------------

## Same budget as level 01: one shadowed key light, shadowless omnis with tight ranges, no GI or post effects.
## (At runtime LevelLighting replaces these with its rig; they are here for the editor and the screenshot tool.)
func _build_lighting(lighting: Node3D) -> void:
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("1a2340")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c9d4f0")
	env.ambient_light_energy = 0.45
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we: WorldEnvironment = WorldEnvironment.new()
	we.name = "Env"
	we.environment = env
	_add(lighting, we)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-55, 30, 0)
	sun.light_color = Color("ffe8c8")
	sun.light_energy = 0.6
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 80.0
	sun.light_bake_mode = Light3D.BAKE_STATIC
	_add(lighting, sun)
	for r: Dictionary in _data["rooms"]:
		if bool(r.get("outdoor", false)):
			continue
		var rect: Rect2i = _rect(r["rect"])
		var y: float = FLOOR_Y[r["floor"]]
		var span: float = maxf(rect.size.x, rect.size.y) * C
		var high: float = 10.0 if r["id"] == "gym" else 4.6
		var l: OmniLight3D = OmniLight3D.new()
		l.name = "Light_" + String(r["id"])
		l.position = _rect_center(rect, y + high)
		l.omni_range = clampf(span * 0.9, 9.0, 26.0)
		l.omni_attenuation = 1.2
		l.light_energy = 1.4 if r["id"] == "gym" else 0.9
		l.light_color = Color("fff0d0")
		l.light_bake_mode = Light3D.BAKE_STATIC
		_add(lighting, l)
		_count("lights")


# --- navmesh -----------------------------------------------------------------

## Baked from the static colliders under Nav (Geometry + Props). Gates are outside Nav, so the mesh runs through
## closed doors and the game decides what is passable (same as level 01).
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
