class_name GuardNav
extends RefCounted
## Cheap grid pathfinding built from the level JSON (rooms + doors), one AStarGrid2D per floor.
## Guards stay on their own floor. Paths are only asked for on state changes and at most every
## GuardConfig.repath_interval during a chase, so cost is negligible.

## Connection types a guard can walk through. Vents, shutters, ladders and cell doors are hero-only.
const WALKABLE_CONNECTIONS: Array = ["door", "front_door", "turnstile", "vault_door", "stairs"]

var cell_m: float = 2.0
var _grids: Dictionary = {} # floor y (float) -> AStarGrid2D
var _shut: Dictionary = {} # "floor_y:col:row" -> true while a shutter holds that door cell closed

static func from_level(level: Dictionary) -> GuardNav:
	var nav := GuardNav.new()
	var units: Dictionary = level.get("units", {})
	nav.cell_m = float(units.get("cell_m", 2.0))
	var size: Array = units.get("grid", [40, 28])
	var floors: Dictionary = units.get("floors", {"ground": 0.0})
	for floor_name: String in floors:
		var grid := AStarGrid2D.new()
		grid.region = Rect2i(0, 0, int(size[0]), int(size[1]))
		grid.cell_size = Vector2(nav.cell_m, nav.cell_m)
		grid.offset = Vector2(nav.cell_m, nav.cell_m) * 0.5
		grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		grid.update()
		grid.fill_solid_region(grid.region, true)
		for room: Dictionary in level.get("rooms", []):
			if room.get("floor", "ground") == floor_name:
				grid.fill_solid_region(_rect(room["rect"]), false)
		for c: Dictionary in level.get("connections", []):
			if c.get("floor", "ground") != floor_name or not WALKABLE_CONNECTIONS.has(c.get("type", "")):
				continue
			if c.has("rect"):
				grid.fill_solid_region(_rect(c["rect"]), false)
			elif c.has("cell"):
				grid.set_point_solid(Vector2i(int(c["cell"][0]), int(c["cell"][1])), false)
		nav._grids[float(floors[floor_name])] = grid
	return nav

## Mark one cell blocked/open at runtime (a shutter drops, a Doodled door appears).
func set_cell_solid(floor_y: float, cell: Vector2i, solid: bool) -> void:
	var grid: AStarGrid2D = _grid_for(floor_y)
	if grid != null and grid.is_in_boundsv(cell):
		grid.set_point_solid(cell, solid)

## A lockdown shutter closes/opens a door cell. While any is closed, a request with no route returns an empty path
## (the guard holds position) instead of the usual straight-line fallback that would walk it through the shutter.
func set_shutter(floor_y: float, cell: Vector2i, closed: bool) -> void:
	set_cell_solid(floor_y, cell, closed)
	var key: String = "%s:%d:%d" % [floor_y, cell.x, cell.y]
	if closed:
		_shut[key] = true
	else:
		_shut.erase(key)

func path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var grid: AStarGrid2D = _grid_for(from.y)
	var out := PackedVector3Array()
	if grid == null:
		out.append(to)
		return out
	var a: Vector2i = _cell(from)
	var b: Vector2i = _cell(to)
	if a == b or not grid.is_in_boundsv(a) or not grid.is_in_boundsv(b) or grid.is_point_solid(a) or grid.is_point_solid(b):
		out.append(to)
		return out
	var pts: PackedVector2Array = grid.get_point_path(a, b)
	if pts.size() < 2:
		if pts.is_empty() and not _shut.is_empty():
			return out # no route and a shutter is down: hold position
		out.append(to)
		return out
	# Skip the first point (the cell we are already in) and drop points that lie on a straight run.
	for i: int in range(1, pts.size() - 1):
		var d0: Vector2 = pts[i] - pts[i - 1]
		var d1: Vector2 = pts[i + 1] - pts[i]
		if not d0.is_equal_approx(d1):
			out.append(Vector3(pts[i].x, from.y, pts[i].y))
	out.append(Vector3(to.x, from.y, to.z))
	return out

func _cell(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / cell_m), floori(p.z / cell_m))

func _grid_for(y: float) -> AStarGrid2D:
	var best: AStarGrid2D = null
	var best_d: float = INF
	for fy: float in _grids:
		var d: float = absf(fy - y)
		if d < best_d:
			best_d = d
			best = _grids[fy]
	return best

static func _rect(r: Array) -> Rect2i:
	return Rect2i(int(r[0]), int(r[1]), int(r[2]) - int(r[0]) + 1, int(r[3]) - int(r[1]) + 1)
