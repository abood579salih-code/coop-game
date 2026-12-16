class_name ArchKit
extends RefCounted
## Architecture layer on top of the gameplay boxes (visual only; collision is never touched). SurfaceDresser hands every
## wall run (one coplanar face of one box, one room style) to dress_run(), which sweeps real moulding profiles along it:
## skirting, panelled dado with chair rail, picture rail, plaster cornice, bays of pilasters, a dark contact strip on the
## floor, and on exteriors a limestone plinth, string course, bracketed cornice and parapet coping. Because a run covers
## the whole face of a box (not 2 m cells) the mouldings are continuous by construction.
## finish() then finds openings (gaps between coplanar wall faces) and dresses them: door casings with a head, or a
## segmental arch with spandrels and impost blocks for wide portals.
## Projection limits: below 3 m nothing sits more than 8 cm proud of its wall face (so no decor collision is needed);
## above 3 m anything goes. Profiles are lists of (depth, lateral) points from the wall, out and back (see sweep()).

# --- profiles: (depth from wall, height) ---
const SKIRTING: Array[Vector2] = [Vector2(0, 0), Vector2(0.05, 0), Vector2(0.05, 0.12), Vector2(0.04, 0.14), Vector2(0.025, 0.15), Vector2(0.025, 0.17), Vector2(0, 0.18)]
const CHAIR_RAIL: Array[Vector2] = [Vector2(0, 0), Vector2(0.05, 0), Vector2(0.07, 0.025), Vector2(0.07, 0.07), Vector2(0.05, 0.1), Vector2(0.03, 0.12), Vector2(0, 0.12)]
const BRASS_LINE: Array[Vector2] = [Vector2(0, 0), Vector2(0.075, 0), Vector2(0.075, 0.025), Vector2(0, 0.025)]
const PICTURE_RAIL: Array[Vector2] = [Vector2(0, 0), Vector2(0.04, 0), Vector2(0.06, 0.02), Vector2(0.06, 0.045), Vector2(0.04, 0.07), Vector2(0, 0.07)]
## Plaster cornice: 35 cm high, 25 cm projection, cove then fillet then corona.
const CORNICE: Array[Vector2] = [Vector2(0, 0), Vector2(0.04, 0), Vector2(0.05, 0.025), Vector2(0.09, 0.05), Vector2(0.14, 0.11), Vector2(0.19, 0.19), Vector2(0.22, 0.26),
		Vector2(0.25, 0.27), Vector2(0.25, 0.32), Vector2(0.2, 0.33), Vector2(0.12, 0.35), Vector2(0, 0.35)]
const CASING: Array[Vector2] = [Vector2(0, 0), Vector2(0.04, 0), Vector2(0.05, 0.02), Vector2(0.05, 0.05), Vector2(0.075, 0.07), Vector2(0.075, 0.16), Vector2(0.05, 0.18), Vector2(0.03, 0.2), Vector2(0, 0.2)]
const STEEL_FRAME: Array[Vector2] = [Vector2(0, 0), Vector2(0.06, 0), Vector2(0.075, 0.015), Vector2(0.075, 0.13), Vector2(0.06, 0.145), Vector2(0, 0.145)]
const PLINTH_CAP: Array[Vector2] = [Vector2(0, 0), Vector2(0.075, 0), Vector2(0.075, 0.04), Vector2(0.05, 0.07), Vector2(0.03, 0.09), Vector2(0, 0.09)]
const STRING_COURSE: Array[Vector2] = [Vector2(0, 0), Vector2(0.14, 0), Vector2(0.14, 0.04), Vector2(0.12, 0.08), Vector2(0.12, 0.3), Vector2(0.15, 0.32), Vector2(0.15, 0.38), Vector2(0, 0.38)]
## Exterior bracketed cornice (above 3 m): 55 cm high, 40 cm out.
const EXT_CORNICE: Array[Vector2] = [Vector2(0, 0), Vector2(0.1, 0), Vector2(0.12, 0.05), Vector2(0.22, 0.12), Vector2(0.3, 0.2), Vector2(0.4, 0.3), Vector2(0.4, 0.38), Vector2(0.32, 0.4), Vector2(0.32, 0.46),
		Vector2(0.42, 0.48), Vector2(0.42, 0.55), Vector2(0, 0.55)]
const COPING: Array[Vector2] = [Vector2(0, 0), Vector2(0.08, 0), Vector2(0.08, 0.1), Vector2(0.05, 0.14), Vector2(0, 0.14)]

const PILASTER_SPACING: float = 4.0
const WIDE_OPENING: float = 3.0
const MAX_OPENING: float = 9.0

static var _faces: Array[Dictionary] = []


static func begin() -> void:
	_faces.clear()


## Sweeps `prof` along a run. A profile point is (depth, lateral): depth along `out` (away from the wall), lateral along `lat`.
## The run goes along `axis` from r0 to r1; `origin` is the wall-plane point where depth = lateral = r = 0 (the wall's t axis
## coordinate is 0 there, like in SurfaceDresser). Profiles are traversed bottom (low lateral) -> outside -> back to the wall at
## the top, which fixes the face normals. Both ends are capped.
static func sweep(sd: SurfaceDresser, mat: String, origin: Vector3, out: Vector3, lat: Vector3, axis: Vector3, r0: float, r1: float, prof: Array[Vector2], caps: bool = true) -> void:
	if r1 - r0 < 0.02:
		return
	for i: int in prof.size() - 1:
		var p: Vector2 = prof[i]
		var q: Vector2 = prof[i + 1]
		if p.is_equal_approx(q):
			continue
		var nrm: Vector3 = (out * (q.y - p.y) - lat * (q.x - p.x)).normalized()
		var a: Vector3 = origin + out * p.x + lat * p.y + axis * r0
		var b: Vector3 = origin + out * p.x + lat * p.y + axis * r1
		var c: Vector3 = origin + out * q.x + lat * q.y + axis * r1
		var d: Vector3 = origin + out * q.x + lat * q.y + axis * r0
		sd._quad(mat, a, b, c, d, nrm)
	if caps:
		for end: int in 2:
			var r: float = r0 if end == 0 else r1
			var nrm2: Vector3 = -axis if end == 0 else axis
			var p0: Vector3 = origin + out * prof[0].x + lat * prof[0].y + axis * r
			for i: int in range(1, prof.size() - 1):
				var pa: Vector3 = origin + out * prof[i].x + lat * prof[i].y + axis * r
				var pb: Vector3 = origin + out * prof[i + 1].x + lat * prof[i + 1].y + axis * r
				sd._quad(mat, p0, pa, pb, pb, nrm2)


# --- runs --------------------------------------------------------------------

static func note_face(n: Vector3, origin: Vector3, t: Vector3, t0: float, t1: float, y0: float, y1: float) -> void:
	if y1 - y0 < 4.0:
		return
	_faces.append({"n": n, "origin": origin, "t": t, "t0": t0, "t1": t1, "y0": y0, "y1": y1})


## One wall face run in one style. `origin` carries the plane coordinate, `t` the along-wall axis, [t0,t1] the extent.
static func dress_run(sd: SurfaceDresser, st: Dictionary, origin: Vector3, n: Vector3, t: Vector3, t0: float, t1: float, y0: float, y1: float) -> void:
	var hgt: float = y1 - y0
	var key: String = String(st.get("key", ""))
	var exterior: bool = key == "ext"
	var full_storey: bool = hgt >= 4.0
	var ceil_y: float = y1 - (0.3 if y1 > 9.0 else 0.5)
	var at_top: bool = fmod(y1, 6.0) < 0.05 and hgt >= 2.5
	var up: Vector3 = Vector3.UP
	var dado: String = String(st.get("dado", ""))
	var floor_y: float = y0 + (0.05 if exterior else 0.0)
	if full_storey and not exterior and key != "roofedge":
		DecalKit.ao_strip(origin + t * t0 + Vector3(0, floor_y, 0), origin + t * t1 + Vector3(0, floor_y, 0), n, 0.55, 0.5)
	if dado != "" and full_storey:
		sweep(sd, "wood", origin + up * y0, n, up, t, t0, t1, SKIRTING)
		sd._relief(dado, origin, n, t, t0, t1, y0 + 0.18, y0 + 0.97, 0.035, false)
		sweep(sd, "wood", origin + up * (y0 + 0.97), n, up, t, t0, t1, CHAIR_RAIL)
		sweep(sd, "brass", origin + up * (y0 + 1.1), n, up, t, t0, t1, BRASS_LINE)
		if hgt >= 4.5:
			sweep(sd, "wood", origin + up * (y0 + 3.14), n, up, t, t0, t1, PICTURE_RAIL)
	elif full_storey and not exterior and key != "roofedge" and key != "c":
		# hard rooms (steel, concrete): a plain kick plate so the wall does not just stop at the floor
		sweep(sd, "steel_dark" if String(st.get("mat", "")).begins_with("steel") else "concrete_dark", origin + up * y0, n, up, t, t0, t1, SKIRTING)
	if String(st.get("crown", "")) != "" and at_top:
		sweep(sd, "plaster", origin + up * (ceil_y - 0.35), n, up, t, t0, t1, CORNICE)
	if exterior:
		_exterior_run(sd, origin, n, t, t0, t1, y0, y1, hgt)
	if bool(st.get("pilasters", false)) and hgt >= 4.5 and t1 - t0 >= 5.0:
		var k: int = int(ceilf((t0 + 0.9) / PILASTER_SPACING))
		var p: float = k * PILASTER_SPACING
		while p <= t1 - 0.9:
			_pilaster(sd, origin, n, t, p, y0, ceil_y)
			p += PILASTER_SPACING


static func _exterior_run(sd: SurfaceDresser, origin: Vector3, n: Vector3, t: Vector3, t0: float, t1: float, y0: float, y1: float, hgt: float) -> void:
	var up: Vector3 = Vector3.UP
	if hgt >= 4.0:
		# limestone plinth course instead of brick to the ground (7.5 cm proud, under the 8 cm limit)
		sd._relief("limestone", origin, n, t, t0, t1, y0, y0 + 0.95, 0.06, false)
		sweep(sd, "limestone", origin + up * (y0 + 0.95), n, up, t, t0, t1, PLINTH_CAP)
	if hgt >= 4.0 and absf(y1 - y0 - 6.0) < 0.1:
		var top: float = y1
		if y1 < 9.0: # ground storey: string course below the first floor
			sweep(sd, "limestone", origin + up * (top - 0.42), n, up, t, t0, t1, STRING_COURSE)
		else: # top storey: bracketed cornice under the parapet
			sweep(sd, "limestone", origin + up * (top - 0.6), n, up, t, t0, t1, EXT_CORNICE)
	elif hgt < 2.0 and hgt > 0.5 and y0 > 9.0:
		sweep(sd, "limestone", origin + up * (y1 - 0.14), n, up, t, t0, t1, COPING)


static func _pilaster(sd: SurfaceDresser, origin: Vector3, n: Vector3, t: Vector3, p: float, y0: float, ceil_y: float) -> void:
	var m: String = "limestone"
	sd._relief(m, origin, n, t, p - 0.23, p + 0.23, y0, y0 + 0.3, 0.08, true)
	sd._relief(m, origin, n, t, p - 0.17, p + 0.17, y0 + 0.3, ceil_y - 0.55, 0.075, false)
	# fluting: two dark grooves are suggested by thin recessed strips (0.5 cm proud, in the shaft's darker sibling)
	for off: float in [-0.07, 0.07]:
		sd._relief("limestone_dark", origin, n, t, p + off - 0.012, p + off + 0.012, y0 + 0.34, ceil_y - 0.6, 0.079, false)
	sd._relief(m, origin, n, t, p - 0.23, p + 0.23, ceil_y - 0.55, ceil_y - 0.35, 0.14, true)
	sd._relief(m, origin, n, t, p - 0.27, p + 0.27, ceil_y - 0.35, ceil_y - 0.3, 0.16, true)


# --- openings ----------------------------------------------------------------

## Finds openings between coplanar full-height wall faces and dresses them. Call after every box was merged.
static func finish(sd: SurfaceDresser) -> void:
	var groups: Dictionary = {}
	for f: Dictionary in _faces:
		var n: Vector3 = f["n"]
		var origin: Vector3 = f["origin"]
		var plane: float = origin.x if absf(n.x) > 0.5 else origin.z
		var k: String = "%d_%d_%d_%d" % [int(n.x), int(n.z), roundi(plane * 50.0), roundi(float(f["y0"]) * 4.0)]
		if not groups.has(k):
			groups[k] = []
		groups[k].append(f)
	for k: String in groups:
		var list: Array = groups[k]
		list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["t0"]) < float(b["t0"]))
		var end: float = float(list[0]["t1"])
		for i: int in range(1, list.size()):
			var f: Dictionary = list[i]
			var gap: float = float(f["t0"]) - end
			if gap >= 0.8 and gap <= MAX_OPENING:
				_opening(sd, f, end, float(f["t0"]))
			end = maxf(end, float(f["t1"]))


static func _opening(sd: SurfaceDresser, f: Dictionary, a: float, b: float) -> void:
	var n: Vector3 = f["n"]
	var t: Vector3 = f["t"]
	var origin: Vector3 = f["origin"]
	var y0: float = f["y0"]
	var mid: float = (a + b) * 0.5
	var probe: Vector3 = origin + t * mid + n * 0.3 + Vector3(0, y0 + 1.0, 0)
	var st: Dictionary = sd.profile.wall_style(probe, n, null, y0)
	var key: String = String(st.get("key", ""))
	if key == "ext" or key == "roofedge" or key == "":
		return
	var dado: String = String(st.get("dado", ""))
	var steel: bool = String(st.get("mat", "")).begins_with("steel")
	var mat: String = "wood" if dado != "" else ("steel_dark" if steel else "concrete_dark")
	var prof: Array[Vector2] = CASING if dado != "" else STEEL_FRAME
	var w: float = b - a
	var head_y: float = y0 + 3.0
	var up: Vector3 = Vector3.UP
	if w >= WIDE_OPENING and dado != "":
		_arch(sd, st, origin, n, t, a, b, y0)
		return
	# jambs: lateral = distance from the opening edge outwards along -t (left) and +t (right)
	sweep(sd, mat, origin + t * a + up * y0, n, -t, up, 0.0, 3.0, prof)
	sweep(sd, mat, origin + t * b + up * y0, n, t, up, 0.0, 3.0, prof)
	# head across the opening, overlapping the jambs
	var ext: float = prof[prof.size() - 1].y
	sweep(sd, mat, origin + up * head_y, n, up, t, a - ext, b + ext, prof)
	_door_details(sd, origin, n, t, a, b, y0, head_y, dado != "", mat)


## Joinery and wear for a plain doorway (no leaf, the gap stays walkable): plinth blocks at the casing feet, corner rosettes at
## the head, a brass threshold saddle on the floor and a scuffed, traffic-worn patch in front. All baked into the chunk meshes
## (existing wood / brass surfaces) and the decal batch, so it adds no draw calls.
static func _door_details(sd: SurfaceDresser, origin: Vector3, n: Vector3, t: Vector3, a: float, b: float, y0: float, head_y: float, trim: bool, mat: String) -> void:
	if trim:
		sd._relief(mat, origin, n, t, a - 0.24, a + 0.0, y0, y0 + 0.24, 0.08, false) # plinth blocks
		sd._relief(mat, origin, n, t, b, b + 0.24, y0, y0 + 0.24, 0.08, false)
		sd._relief(mat, origin, n, t, a - 0.24, a + 0.04, head_y, head_y + 0.24, 0.08, true) # head corner blocks
		sd._relief(mat, origin, n, t, b - 0.04, b + 0.24, head_y, head_y + 0.24, 0.08, true)
		sd._relief("brass", origin, n, t, a - 0.17, a - 0.07, head_y + 0.07, head_y + 0.17, 0.088, true) # rosettes
		sd._relief("brass", origin, n, t, b + 0.07, b + 0.17, head_y + 0.07, head_y + 0.17, 0.088, true)
	sd._relief("brass" if trim else "steel_dark", origin, n, t, a, b, y0, y0 + 0.014, 0.22, false) # threshold saddle
	var mid: Vector3 = origin + t * ((a + b) * 0.5) + n * 0.7 + Vector3(0, y0, 0)
	DecalKit.stain(DecalKit.Tile.SCUFFS, mid, Vector2((b - a) + 0.8, 1.5), 0.0, Color(1, 1, 1, 0.8), 0.016)


## Segmental arch: archivolt band following a shallow arc (rise 0.5 m) with plaster-coloured spandrels and impost blocks.
static func _arch(sd: SurfaceDresser, st: Dictionary, origin: Vector3, n: Vector3, t: Vector3, a: float, b: float, y0: float) -> void:
	var rise: float = 0.5
	var half: float = (b - a) * 0.5
	var cx: float = (a + b) * 0.5
	var top: float = y0 + 3.0
	var spring: float = top - rise
	var radius: float = (half * half + rise * rise) / (2.0 * rise)
	var cy: float = top - radius
	var segs: int = 14
	var pts: Array[Vector2] = []
	for i: int in segs + 1:
		var u: float = -half + 2.0 * half * float(i) / float(segs)
		pts.append(Vector2(cx + u, cy + sqrt(maxf(radius * radius - u * u, 0.0))))
	var wall_mat: String = String(st.get("mat", "plaster"))
	var up: Vector3 = Vector3.UP
	for i: int in segs:
		var p: Vector2 = pts[i]
		var q: Vector2 = pts[i + 1]
		# spandrel strip: wall material from the arc up to the lintel line, 2 cm proud so it hides the open corners
		var pa: Vector3 = origin + t * p.x + up * p.y + n * 0.02
		var pb: Vector3 = origin + t * q.x + up * q.y + n * 0.02
		sd._quad(wall_mat, pa, pb, pb + up * (top - q.y), pa + up * (top - p.y), n)
		# archivolt: 20 cm band proud 6.5 cm, following the arc (normal tilts with the arc)
		var mid: Vector2 = (p + q) * 0.5
		var radial: Vector3 = (t * (mid.x - cx) + up * (mid.y - cy)).normalized()
		var band: float = 0.2
		var ia: Vector3 = origin + t * p.x + up * p.y
		var ib: Vector3 = origin + t * q.x + up * q.y
		var oa: Vector3 = ia + (t * (p.x - cx) + up * (p.y - cy)).normalized() * band
		var ob: Vector3 = ib + (t * (q.x - cx) + up * (q.y - cy)).normalized() * band
		var proud: Vector3 = n * 0.065
		sd._quad("limestone", ia + proud, ib + proud, ob + proud, oa + proud, n)
		sd._quad("limestone", ia, ib, ib + proud, ia + proud, -radial) # intrados soffit edge
		sd._quad("limestone", oa, ob, ob + proud, oa + proud, radial)
	# jamb strips from floor to the spring line and imposts
	for side: int in 2:
		var edge: float = a if side == 0 else b
		var dir_out: Vector3 = -t if side == 0 else t
		sweep(sd, "limestone", origin + t * edge + up * y0, n, dir_out, up, 0.0, spring - y0, CASING)
		var ix: float = edge + (-0.28 if side == 0 else 0.0)
		sd._relief("limestone", origin, n, t, ix, ix + 0.28, spring - 0.14, spring + 0.1, 0.075, true)
