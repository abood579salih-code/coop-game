class_name HqBuilder
extends RefCounted
## Builds the whole of "The Daily Caper" under a Node3D: shell (floors, 0.3 m two-skin walls with door and window
## openings, slabs, trim), practical lights at the brief's colour temperatures, furniture (HqProps), the five stations,
## the Trophy Vault, the Morgue ledger, the delighters. Pure: no autoloads, so tests can run it under `godot -s`.
## Returns a refs dictionary: {surf, stations{id: HqStation}, spawn_points, trophy_room, scrapbook, delight, lights[], vault_door}.

const ZMAT: Dictionary = {
	"hall": {"wall": "plaster", "dado": "enamel_green", "dado_h": 1.3, "trim": "cream", "rail": "brass", "floor": "woodblock", "ceil": "plaster"},
	"dock": {"wall": "brick_painted", "dado": "concrete_oily", "dado_h": 1.0, "trim": "steel_dark", "rail": "steel_dark", "floor": "concrete_oily", "ceil": "corrugated"},
	"vault": {"wall": "timber_dark", "dado": "velvet_burgundy", "dado_h": 0.8, "trim": "brass", "rail": "brass", "floor": "timber_dark", "ceil": "timber_dark"},
	"morgue": {"wall": "oak", "dado": "green_leather", "dado_h": 1.1, "trim": "oak", "rail": "brass", "floor": "oak", "ceil": "newsprint"},
	"wardrobe": {"wall": "red_velvet", "dado": "plywood", "dado_h": 1.0, "trim": "plywood", "rail": "brass", "floor": "plywood", "ceil": "plaster"},
	"break": {"wall": "plaster", "dado": "slate", "dado_h": 1.0, "trim": "cream", "rail": "brass", "floor": "lino", "ceil": "plaster"},
	"roof": {"wall": "tar", "dado": "", "dado_h": 0.0, "trim": "galvanised", "rail": "galvanised", "floor": "tar", "ceil": "tar"},
	"ext": {"wall": "brick", "dado": "", "dado_h": 0.0, "trim": "", "rail": "", "floor": "asphalt", "ceil": "tar"},
}

var s: HqSurf
var root: Node3D
var refs: Dictionary = {"stations": {}, "lights": []}
var _light_root: Node3D


static func build(parent: Node3D) -> Dictionary:
	var b: HqBuilder = HqBuilder.new()
	b._run(parent)
	return b.refs


func _run(parent: Node3D) -> void:
	root = parent
	s = HqSurf.new(parent)
	refs["surf"] = s
	_light_root = Node3D.new()
	_light_root.name = "HqLights"
	parent.add_child(_light_root)
	_shell()
	HqProps.populate(self)
	_spawns()
	s.finish()


# --- walls ------------------------------------------------------------------------------------------------------

func zone_h(z: String) -> float:
	return HqLayout.zone_size(z).y if HqLayout.ZONES.has(z) else 0.0


func floor_y(z: String) -> float:
	return HqLayout.zone_pos(z).y if HqLayout.ZONES.has(z) else 0.0


## openings: [{c: centre along the wall, w: width, h: height (default DOOR_H), sill: height of the sill (default 0)}]
func wall_x(xl: float, z0: float, z1: float, west: String, east: String, openings: Array = []) -> void:
	_wall(true, xl, z0, z1, west, east, openings)


func wall_z(zl: float, x0: float, x1: float, north: String, south: String, openings: Array = []) -> void:
	_wall(false, zl, x0, x1, north, south, openings)


func _wall(along_z: bool, line: float, a0: float, a1: float, neg: String, pos: String, openings: Array) -> void:
	var ops: Array = openings.duplicate()
	ops.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return float(p["c"]) < float(q["c"]))
	for side: int in 2:
		var zone: String = neg if side == 0 else pos
		var other: String = pos if side == 0 else neg
		var m: Dictionary = ZMAT.get(zone if ZMAT.has(zone) else "ext")
		var y0: float = floor_y(zone) if zone != "ext" else floor_y(other)
		var top: float = y0 + (zone_h(zone) if zone != "ext" else zone_h(other) + HqLayout.SLAB)
		var l0: float = line - HqLayout.SKIN if side == 0 else line
		var l1: float = line if side == 0 else line + HqLayout.SKIN
		var cursor: float = a0
		for o: Dictionary in ops:
			var lo: float = float(o["c"]) - float(o["w"]) * 0.5
			var hi: float = float(o["c"]) + float(o["w"]) * 0.5
			_piece(along_z, l0, l1, cursor, lo, y0 - 0.3, top, String(m["wall"]), zone, true)
			var sill: float = float(o.get("sill", 0.0))
			_piece(along_z, l0, l1, lo, hi, y0 - 0.3, y0 + sill, String(m["wall"]), zone, sill > 0.0)
			_piece(along_z, l0, l1, lo, hi, y0 + sill + float(o.get("h", HqLayout.DOOR_H)), top, String(m["wall"]), zone, false)
			cursor = hi
		_piece(along_z, l0, l1, cursor, a1, y0 - 0.3, top, String(m["wall"]), zone, true)
		_trim_run(along_z, line, side, a0, a1, ops, zone, y0, top)
	for o: Dictionary in ops: # the casing round each opening: architrave + a reveal liner (wall thickness reads)
		_casing(along_z, line, o, neg, pos)
	# one collider per solid piece (both skins together)
	var hmax: float = maxf(floor_y(neg) + zone_h(neg), floor_y(pos) + zone_h(pos))
	var y_lo: float = minf(floor_y(neg) if neg != "ext" else 99.0, floor_y(pos) if pos != "ext" else 99.0) - 0.3
	var cz: String = neg if neg != "ext" else pos
	var cursor2: float = a0
	for o: Dictionary in ops:
		var lo2: float = float(o["c"]) - float(o["w"]) * 0.5
		var hi2: float = float(o["c"]) + float(o["w"]) * 0.5
		_wall_col(along_z, line, cursor2, lo2, y_lo, hmax, cz)
		var sill2: float = float(o.get("sill", 0.0))
		if sill2 > 0.0:
			_wall_col(along_z, line, lo2, hi2, y_lo, y_lo + 0.3 + sill2, cz)
		_wall_col(along_z, line, lo2, hi2, y_lo + 0.3 + sill2 + float(o.get("h", HqLayout.DOOR_H)), hmax, cz)
		cursor2 = hi2
	_wall_col(along_z, line, cursor2, a1, y_lo, hmax, cz)


func _wall_col(along_z: bool, line: float, a: float, b: float, y0: float, y1: float, zone: String) -> void:
	if b - a < 0.01 or y1 - y0 < 0.01:
		return
	var c: Vector3 = Vector3(line, (y0 + y1) * 0.5, (a + b) * 0.5) if along_z else Vector3((a + b) * 0.5, (y0 + y1) * 0.5, line)
	var sz: Vector3 = Vector3(HqLayout.WALL, y1 - y0, b - a) if along_z else Vector3(b - a, y1 - y0, HqLayout.WALL)
	s.collider(zone, c, sz)


func _piece(along_z: bool, l0: float, l1: float, a: float, b: float, y0: float, y1: float, mat: String, zone: String, _full: bool) -> void:
	if b - a < 0.005 or y1 - y0 < 0.005:
		return
	var mn: Vector3 = Vector3(l0, y0, a) if along_z else Vector3(a, y0, l0)
	var mx: Vector3 = Vector3(l1, y1, b) if along_z else Vector3(b, y1, l1)
	s.box(zone, mat, mn, mx, 0.0, false)


## skirting 14 cm, dado + rail, picture rail / cornice, on the inside face of one skin
func _trim_run(along_z: bool, line: float, side: int, a0: float, a1: float, ops: Array, zone: String, y0: float, top: float) -> void:
	if zone == "ext" or String(ZMAT[zone]["trim"]) == "":
		return
	var m: Dictionary = ZMAT[zone]
	var inner: float = line - HqLayout.SKIN if side == 0 else line + HqLayout.SKIN # face the room sees
	var dir: float = -1.0 if side == 0 else 1.0 # direction from face towards the wall core; trim sits proud the other way
	var cursor: float = a0
	var spans: Array = []
	for o: Dictionary in ops:
		if float(o.get("sill", 0.0)) > 0.0:
			continue
		spans.append([cursor, float(o["c"]) - float(o["w"]) * 0.5])
		cursor = float(o["c"]) + float(o["w"]) * 0.5
	spans.append([cursor, a1])
	for sp: Array in spans:
		var a: float = sp[0]
		var b: float = sp[1]
		_strip(along_z, inner, dir, a, b, y0, y0 + 0.14, 0.025, String(m["trim"])) # skirting
		if float(m["dado_h"]) > 0.0:
			_strip(along_z, inner, dir, a, b, y0 + 0.14, y0 + float(m["dado_h"]), 0.012, String(m["dado"]))
			_strip(along_z, inner, dir, a, b, y0 + float(m["dado_h"]), y0 + float(m["dado_h"]) + 0.05, 0.035, String(m["rail"]))
	_strip(along_z, inner, dir, a0, a1, top - 0.14, top, 0.07, String(m["trim"])) # cornice


func _strip(along_z: bool, face: float, dir: float, a: float, b: float, y0: float, y1: float, proud: float, mat: String) -> void:
	if b - a < 0.01:
		return
	var f0: float = face
	var f1: float = face - dir * proud
	var l0: float = minf(f0, f1)
	var l1: float = maxf(f0, f1)
	var mn: Vector3 = Vector3(l0, y0, a) if along_z else Vector3(a, y0, l0)
	var mx: Vector3 = Vector3(l1, y1, b) if along_z else Vector3(b, y1, l1)
	s.box("trim", mat, mn, mx, 0.008, false)


## architrave frame (both faces) round an opening
func _casing(along_z: bool, line: float, o: Dictionary, neg: String, pos: String) -> void:
	var y0: float = 0.0
	for z: String in [neg, pos]:
		if z != "ext":
			y0 = floor_y(z)
	var w: float = float(o["w"])
	var h: float = float(o.get("h", HqLayout.DOOR_H))
	var sill: float = float(o.get("sill", 0.0))
	var c: float = float(o["c"])
	var mat: String = "timber_dark" if neg == "vault" or pos == "vault" else ("brass" if sill > 0.0 and false else "cream")
	var cw: float = 0.07
	for face: int in 2:
		var f: float = line - HqLayout.SKIN - 0.012 if face == 0 else line + HqLayout.SKIN + 0.012
		var fa: float = f - 0.025 if face == 0 else f
		var fb: float = f if face == 0 else f + 0.025
		for sidev: float in [-1.0, 1.0]:
			var x0: float = c + sidev * (w * 0.5 + cw * 0.5) - cw * 0.5
			_casing_box(along_z, fa, fb, x0, x0 + cw, y0 + sill, y0 + sill + h + cw, mat)
		_casing_box(along_z, fa, fb, c - w * 0.5 - cw, c + w * 0.5 + cw, y0 + sill + h, y0 + sill + h + cw, mat)
		if sill > 0.0:
			_casing_box(along_z, fa - (0.04 if face == 0 else 0.0), fb + (0.0 if face == 0 else 0.04), c - w * 0.5 - cw, c + w * 0.5 + cw, y0 + sill - 0.05, y0 + sill, mat)
	if sill <= 0.0: # threshold plate
		_casing_box(along_z, line - HqLayout.WALL * 0.5, line + HqLayout.WALL * 0.5, c - w * 0.5, c + w * 0.5, y0, y0 + 0.012, "brass")


func _casing_box(along_z: bool, l0: float, l1: float, a: float, b: float, y0: float, y1: float, mat: String) -> void:
	var mn: Vector3 = Vector3(l0, y0, a) if along_z else Vector3(a, y0, l0)
	var mx: Vector3 = Vector3(l1, y1, b) if along_z else Vector3(b, y1, l1)
	s.box("trim", mat, mn, mx, 0.006, false)


# --- shell -----------------------------------------------------------------------------------------------------

func _shell() -> void:
	# alley ground
	s.box("ext", "asphalt", Vector3(-60, -0.6, -60), Vector3(60, -0.02, 70), 0.0, false)
	s.collider("ext", Vector3(0, -0.3, 5), Vector3(120, 0.6, 130))
	for z: String in HqLayout.ZONES:
		_floor_ceiling(z)
	# Loading Dock walls
	var dock_door: Dictionary = {"c": 0.0, "w": 3.0, "h": 2.7}
	wall_z(5.15, -7.0, -4.0, "hall", "ext")
	wall_z(5.15, -4.0, 4.0, "hall", "dock", [dock_door])
	wall_z(5.15, 4.0, 7.0, "hall", "ext")
	wall_x(-4.15, 5.3, 11.6, "ext", "dock")
	wall_x(4.15, 5.3, 11.6, "dock", "ext", [{"c": 8.0, "w": 1.2, "h": 2.2}])
	wall_z(11.45, -4.0, 4.0, "dock", "ext", [{"c": -1.4, "w": 1.0, "h": 1.0, "sill": 1.6}, {"c": 1.4, "w": 1.0, "h": 1.0, "sill": 1.6}])
	# Hall
	wall_x(-7.15, -5.3, -2.5, "ext", "hall")
	wall_x(-7.15, -2.5, 2.5, "morgue", "hall", [{"c": 1.4, "w": 1.4}])
	wall_x(-7.15, 2.5, 5.3, "ext", "hall", [{"c": 3.8, "w": 1.2, "h": 1.6, "sill": 2.0}])
	wall_x(7.15, -5.3, -4.0, "hall", "ext")
	wall_x(7.15, -4.0, 4.0, "hall", "vault", [{"c": 2.5, "w": 2.4}])
	wall_x(7.15, 4.0, 5.3, "hall", "ext")
	wall_z(-5.15, -7.0, -2.0, "wardrobe", "hall", [{"c": -6.2, "w": 1.2}])
	wall_z(-5.15, -2.0, 7.0, "ext", "hall", [{"c": 1.5, "w": 1.6, "h": 1.5, "sill": 3.9}, {"c": 4.5, "w": 1.6, "h": 1.5, "sill": 3.9}])
	# Hall clerestory on the south wall (wired glass)
	# (south wall pieces beside the dock door are plain; the glass sits in the two outer bays)
	# Vault
	wall_z(-4.15, 7.3, 17.3, "ext", "vault")
	wall_z(4.15, 7.3, 17.3, "vault", "ext")
	wall_x(17.45, -4.3, 4.3, "vault", "ext")
	# Morgue
	wall_z(-2.65, -13.3, -7.3, "ext", "morgue")
	wall_z(2.65, -13.3, -7.3, "morgue", "ext")
	wall_x(-13.45, -2.8, 2.8, "ext", "morgue")
	# Wardrobe
	wall_x(-7.15, -10.6, -5.3, "ext", "wardrobe")
	wall_x(-1.85, -10.6, -5.3, "wardrobe", "ext")
	wall_z(-10.45, -7.0, -2.0, "ext", "wardrobe")
	_windows()
	_break_room_shell()
	_roof_shell()
	_stairs_to_roof()


func _floor_ceiling(z: String) -> void:
	var m: Dictionary = ZMAT[z]
	var p: Vector3 = HqLayout.zone_pos(z)
	var sz: Vector3 = HqLayout.zone_size(z)
	var x0: float = p.x
	var x1: float = p.x + sz.x
	var z0: float = p.z
	var z1: float = p.z + sz.z
	if z == "break":
		s.box(z, String(m["floor"]), Vector3(x0, 2.7, z0), Vector3(x1, 3.0, z1), 0.0, true)
		return
	if z == "roof":
		return # the roof deck is the dock slab, see _roof_shell
	var e: float = HqLayout.SKIN
	s.box(z, String(m["floor"]), Vector3(x0 - e, -0.3, z0 - e), Vector3(x1 + e, 0.0, z1 + e), 0.0, true)
	# ceiling slab: underside skin in the room material, top skin tar
	var top: float = sz.y
	var open_stair: bool = z == "dock"
	var mat_c: String = String(m["ceil"])
	var ex: float = HqLayout.WALL
	if open_stair:
		return # the dock slab is the roof deck, built with its stair opening in _roof_shell
	s.box(z, mat_c, Vector3(x0 - ex, top, z0 - ex), Vector3(x1 + ex, top + 0.12, z1 + ex), 0.0, false)
	s.box(z, "tar", Vector3(x0 - ex, top + 0.12, z0 - ex), Vector3(x1 + ex, top + HqLayout.SLAB, z1 + ex), 0.0, false)
	s.collider(z, Vector3((x0 + x1) * 0.5, top + 0.15, (z0 + z1) * 0.5), Vector3(sz.x + 2 * ex, HqLayout.SLAB, sz.z + 2 * ex))
	# ceiling cornice cove is part of the wall trim; add a ceiling rose per room centre
	s.box("trim", String(m["trim"]) if String(m["trim"]) != "" else "cream", Vector3((x0 + x1) * 0.5 - 0.45, top - 0.05, (z0 + z1) * 0.5 - 0.45), Vector3((x0 + x1) * 0.5 + 0.45, top, (z0 + z1) * 0.5 + 0.45), 0.02, false)


func _windows() -> void:
	# wired glass panes recessed into the window openings (glass sits 0.08 inside the wall core)
	_pane(true, -7.15, 3.8, 1.2, 2.0, 1.6)
	_pane(false, -5.15, 1.5, 1.6, 3.9, 1.5)
	_pane(false, -5.15, 4.5, 1.6, 3.9, 1.5)
	_pane(false, 11.45, -1.4, 1.0, 1.6, 1.0)
	_pane(false, 11.45, 1.4, 1.0, 1.6, 1.0)


func _pane(along_z: bool, line: float, c: float, w: float, sill: float, h: float, y0: float = 0.0) -> void:
	var mn: Vector3 = Vector3(line - 0.02, y0 + sill, c - w * 0.5) if along_z else Vector3(c - w * 0.5, y0 + sill, line - 0.02)
	var mx: Vector3 = Vector3(line + 0.02, y0 + sill + h, c + w * 0.5) if along_z else Vector3(c + w * 0.5, y0 + sill + h, line + 0.02)
	s.box("glass", "wired_glass", mn, mx, 0.0, false)
	# wire mesh: 3 mullions and 2 rails of 1.5 cm steel
	for i: int in range(1, 4):
		var t: float = float(i) / 4.0
		var a: float = c - w * 0.5 + w * t
		var mn2: Vector3 = Vector3(line - 0.025, y0 + sill, a - 0.008) if along_z else Vector3(a - 0.008, y0 + sill, line - 0.025)
		var mx2: Vector3 = Vector3(line + 0.025, y0 + sill + h, a + 0.008) if along_z else Vector3(a + 0.008, y0 + sill + h, line + 0.025)
		s.box("glass", "steel_dark", mn2, mx2, 0.0, false)
	for i: int in range(1, 3):
		var yy: float = y0 + sill + h * float(i) / 3.0
		var mn3: Vector3 = Vector3(line - 0.025, yy - 0.008, c - w * 0.5) if along_z else Vector3(c - w * 0.5, yy - 0.008, line - 0.025)
		var mx3: Vector3 = Vector3(line + 0.025, yy + 0.008, c + w * 0.5) if along_z else Vector3(c + w * 0.5, yy + 0.008, line + 0.025)
		s.box("glass", "steel_dark", mn3, mx3, 0.0, false)


func _break_room_shell() -> void:
	# mezzanine slab edge fascia, columns underneath, balustrade on the open sides, stairs from the hall
	s.box("break", "cream", Vector3(-1.15, 2.55, -5.0), Vector3(7.0, 2.7, -0.85), 0.02, false) # fascia / soffit beam
	for cx: float in [0.0, 3.0, 6.2]:
		_column(Vector3(cx, 0.0, -1.0), 2.55)
	# balustrade south edge (z=-1) and west edge (x=-1, gap for the stair landing z -4.7..-3.5)
	_balustrade(Vector3(-1.0, 3.0, -1.0), Vector3(7.0, 3.0, -1.0))
	_balustrade(Vector3(-1.0, 3.0, -1.0), Vector3(-1.0, 3.0, -3.45))
	# stairs: 17 risers of 0.1765, treads 0.265, from x=-5.5 at the hall floor up to the landing at x=-1.0
	var rise: float = 3.0 / 17.0
	var tread: float = 0.265
	for i: int in 17:
		var xa: float = -5.5 + i * tread
		s.box("break", "oak", Vector3(xa, 0.0, -4.98), Vector3(xa + tread, (i + 1) * rise, -3.5), 0.012, false)
		s.box("break", "oak", Vector3(xa - 0.03, (i + 1) * rise - 0.035, -4.98), Vector3(xa + tread, (i + 1) * rise, -3.48), 0.012, false) # nosing
	# stringers (closed) and the handrail on the open side
	var ang: float = atan2(3.0, 4.5)
	var len: float = sqrt(4.5 * 4.5 + 9.0)
	var kit: MeshKit = s.kit("break", "oak")
	var xf: Transform3D = Transform3D(Basis(Vector3(0, 0, 1), ang), Vector3(-3.25, 1.5 + 0.05, -3.46))
	kit.box(0, Vector3.ZERO, Vector3(len, 0.3, 0.05), 0.01, Color.WHITE, xf)
	var xf2: Transform3D = Transform3D(Basis(Vector3(0, 0, 1), ang), Vector3(-3.25, 1.5 + 0.9, -3.46))
	s.kit("break", "brass").box(0, Vector3.ZERO, Vector3(len, 0.05, 0.06), 0.01, Color.WHITE, xf2)
	for i: int in range(0, 17, 1):
		var xb: float = -5.5 + i * tread + tread * 0.5
		s.cbox("break", "brass", Vector3(xb, (i + 1) * rise + 0.45, -3.46), Vector3(0.025, 0.9, 0.025), 0.005, false)
	# collision ramp for the stair (steps are visual only)
	s.collider("break", Vector3(-3.25, 1.5, -4.24), Vector3(len, 0.2, 1.48), Basis(Vector3(0, 0, 1), ang))
	s.collider("break", Vector3(-5.6, 0.1, -4.24), Vector3(0.2, 0.2, 1.48)) # (kerb at the bottom so the ramp edge never snags)
	# break-room inner skins on the hall's north and east walls above the mezzanine
	s.box("break", "plaster", Vector3(-1.0, 3.0, -5.0), Vector3(7.0, 6.0, -4.985), 0.0, false)


func _column(p: Vector3, h: float) -> void:
	var k: MeshKit = s.kit("hall", "cream")
	var prof: Array = [Vector2(0.17, 0.0), Vector2(0.17, 0.08), Vector2(0.13, 0.12), Vector2(0.11, 0.2), Vector2(0.11, h - 0.2), Vector2(0.13, h - 0.12), Vector2(0.17, h - 0.08), Vector2(0.17, h)]
	k.lathe(0, prof, 14, Color.WHITE, Transform3D(Basis.IDENTITY, p))
	s.collider("hall", p + Vector3(0, h * 0.5, 0), Vector3(0.3, h, 0.3))


func _balustrade(a: Vector3, b: Vector3) -> void:
	var d: Vector3 = b - a
	var n: int = maxi(1, int(d.length() / 0.13))
	for i: int in n + 1:
		var p: Vector3 = a + d * (float(i) / n)
		s.cbox("break", "brass", p + Vector3(0, 0.45, 0), Vector3(0.025, 0.9, 0.025), 0.004, false)
	var mid: Vector3 = (a + b) * 0.5 + Vector3(0, 0.92, 0)
	var sz: Vector3 = Vector3(maxf(absf(d.x), 0.06), 0.05, maxf(absf(d.z), 0.06))
	s.cbox("break", "timber_dark", mid, sz, 0.012, false)
	s.collider("break", (a + b) * 0.5 + Vector3(0, 0.5, 0), Vector3(maxf(absf(d.x), 0.08), 1.0, maxf(absf(d.z), 0.08)))


func _roof_shell() -> void:
	# deck = dock slab (top at 4.3) with the stair opening; the 6 x 6 roof zone sits on it; parapet round the edge
	var top: float = 4.0
	var ex: float = HqLayout.WALL
	var x0: float = -4.3
	var x1: float = 4.3
	var z0: float = 5.0
	var z1: float = 11.6
	var hole_x0: float = -3.95
	var hole_x1: float = -2.65
	var hole_z1: float = 8.4
	var pieces: Array = [
		[x0, z0, hole_x0, z1], [hole_x1, z0, x1, z1], [hole_x0, hole_z1, hole_x1, z1], [hole_x0, z0, hole_x1, 5.3],
	]
	for p: Array in pieces:
		s.box("dock", "corrugated" if false else "steel_dark", Vector3(p[0], top, p[1]), Vector3(p[2], top + 0.1, p[3]), 0.0, false)
		s.box("roof", "tar", Vector3(p[0], top + 0.1, p[1]), Vector3(p[2], top + HqLayout.SLAB, p[3]), 0.0, false)
		s.collider("roof", Vector3((p[0] + p[2]) * 0.5, top + 0.15, (p[1] + p[3]) * 0.5), Vector3(p[2] - p[0], 0.3, p[3] - p[1]))
	# parapet 0.9 m with a galvanised coping
	var py: float = top + HqLayout.SLAB
	for w: Array in [[x0, z0, x1, z0 + 0.25], [x0, z1 - 0.25, x1, z1], [x0, z0, x0 + 0.25, z1], [x1 - 0.25, z0, x1, z1]]:
		s.box("roof", "brick", Vector3(w[0], py, w[1]), Vector3(w[2], py + 0.9, w[3]), 0.0, true)
		s.box("roof", "galvanised", Vector3(w[0] - 0.03, py + 0.9, w[1] - 0.03), Vector3(w[2] + 0.03, py + 0.95, w[3] + 0.03), 0.01, false)
	# the stairs to the roof (inside the dock, along the west wall): 22 risers
	# built in _stairs_to_roof


func _stairs_to_roof() -> void:
	var n: int = 22
	var total: float = 4.3
	var rise: float = total / n
	var tread: float = 0.25
	var z_start: float = 10.95
	for i: int in n:
		var za: float = z_start - (i + 1) * tread
		s.box("dock", "steel_dark", Vector3(-3.95, 0.0, za), Vector3(-2.65, (i + 1) * rise, za + tread), 0.01, false)
	var ang: float = atan2(total, n * tread)
	var len: float = sqrt(total * total + (n * tread) * (n * tread))
	s.collider("dock", Vector3(-3.3, total * 0.5, z_start - n * tread * 0.5), Vector3(1.3, 0.2, len), Basis(Vector3(1, 0, 0), -ang))
	# handrail on the open (east) side
	var kit: MeshKit = s.kit("dock", "galvanised")
	var xf: Transform3D = Transform3D(Basis(Vector3(1, 0, 0), -ang), Vector3(-2.6, total * 0.5 + 0.95, z_start - n * tread * 0.5))
	kit.box(0, Vector3.ZERO, Vector3(0.05, 0.05, len), 0.01, Color.WHITE, xf)
	for i: int in range(0, n, 2):
		var za2: float = z_start - (i + 1) * tread + tread * 0.5
		s.cbox("dock", "galvanised", Vector3(-2.6, (i + 1) * rise + 0.5, za2), Vector3(0.03, 1.0, 0.03), 0.005, false)


func _spawns() -> void:
	var sp: Node3D = root.get_node_or_null("SpawnPoints") as Node3D
	if sp == null:
		sp = Node3D.new()
		sp.name = "SpawnPoints"
		root.add_child(sp)
	var pts: Array[Vector3] = HqLayout.spawn_points()
	var out: Array = []
	for i: int in pts.size():
		var m: Marker3D = sp.get_node_or_null("S%d" % i) as Marker3D
		if m == null:
			m = Marker3D.new()
			m.name = "S%d" % i
			sp.add_child(m)
		m.position = pts[i]
		out.append(m)
	refs["spawn_points"] = out


# --- light helpers (used by HqProps) ------------------------------------------------------------------------------

func omni(pos: Vector3, zone: String, energy: float, rng: float, name: String = "Lamp", kelvin: float = 0.0) -> OmniLight3D:
	var l: OmniLight3D = OmniLight3D.new()
	l.name = name
	l.position = pos
	l.light_color = HqLayout.kelvin(kelvin if kelvin > 0.0 else float(HqLayout.ZONES[zone]["kelvin"]))
	l.light_energy = energy
	l.omni_range = rng
	l.omni_attenuation = 1.4
	l.shadow_enabled = false
	l.set_meta("base_energy", energy)
	l.set_meta("hq_zone", zone)
	_light_root.add_child(l)
	(refs["lights"] as Array).append(l)
	return l


func spot(pos: Vector3, target: Vector3, zone: String, energy: float, angle: float, rng: float, name: String = "Spot", kelvin: float = 0.0) -> SpotLight3D:
	var l: SpotLight3D = SpotLight3D.new()
	l.name = name
	l.position = pos
	l.light_color = HqLayout.kelvin(kelvin if kelvin > 0.0 else float(HqLayout.ZONES[zone]["kelvin"]))
	l.light_energy = energy
	l.spot_range = rng
	l.spot_angle = angle
	l.shadow_enabled = false
	l.set_meta("base_energy", energy)
	l.set_meta("hq_zone", zone)
	_light_root.add_child(l)
	l.look_at_from_position(pos, target, Vector3.FORWARD if absf((target - pos).normalized().y) > 0.99 else Vector3.UP)
	(refs["lights"] as Array).append(l)
	return l
