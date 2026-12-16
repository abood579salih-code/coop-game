class_name StreetDresser
extends RefCounted
## Dresses a street described by a frame: `center` is the road centre line at s=0, `d` runs along the street, `side`
## across it (t axis). Ground overlays (sidewalks, kerbs, lane paint), street furniture (lamps, trees, benches, bins,
## hydrants, bollards, cones, parked cars) and the opposite shop row. Everything is decor: no collision, visibility ranges
## on small props, lamps / trees / bollards in MultiMeshes. Props keep clear of `avoid` (markers, spawns, exits).

var center: Vector3
var d: Vector3 = Vector3.RIGHT
var side: Vector3 = Vector3.BACK
var length: float = 80.0
var road_half: float = 4.2 ## road covers t in [-road_half, road_half]
var walk_a: float = 4.0 ## sidewalk width on the -t side (kerb at -road_half)
var walk_b: float = 3.0 ## sidewalk width on the +t side
var avoid: Array[Vector4] = [] ## x,y,z = position, w = radius
var avoid_rects: Array[Rect2] = [] ## xz rectangles to keep clear
var parent: Node3D
var batch: PropBatcher
var batch_ns: PropBatcher
var seed_v: int = 3
## true = the street gets real profile: asphalt surface cambered 2% with a gutter, 15 cm kerb with a bullnose, sidewalk
## slabs 4 cm proud, dropped kerb at the crossing, tree pits, manholes, drains, cracks and worn paint as mesh decals.
## The matching flat asphalt top face must then be skipped by the profile (Level01Profile does). Collision stays flat:
## the road shows 1 to 10 cm below the collision plane, the sidewalk 4 cm above it.
var cambered: bool = false

const WALK_Y: float = 0.04
static var _g_on: bool = false
static var _g_center: Vector3
static var _g_d: Vector3
static var _g_side: Vector3
static var _g_len: float = 0.0
static var _g_half: float = 0.0
static var _g_wa: float = 0.0
static var _g_wb: float = 0.0

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _lamp_nodes: Node3D


## Visual road height across the street (t = 0 centre line): flat crown, 2% camber, deeper gutter pan at the kerb.
func road_y(t: float) -> float:
	var u: float = clampf(absf(t) / road_half, 0.0, 1.0)
	return -0.012 - 0.040 * u * u - 0.05 * smoothstep(0.9, 1.0, u)


## Feeds the wet street shader: the road axis (gutter puddles) and the street lamps / neon signs found under `root`
## (their LightHint markers) so puddles mirror them. Call after the street and the shop rows were built.
static func wet_reflectors(root: Node3D, c: Vector3, side_axis: Vector3, half_width: float) -> void:
	var pos: PackedVector3Array = PackedVector3Array()
	var col: PackedVector3Array = PackedVector3Array()
	for n: Node in root.find_children("LightHint_*", "Marker3D", true, false):
		var h: Marker3D = n as Marker3D
		var kind: String = String(h.get_meta("kind", ""))
		if kind != "streetlamp" and kind != "neon":
			continue
		var p: Vector3 = h.global_position
		if absf(p.z - c.z) > 16.0 or pos.size() >= ArtMats.WET_MAX_EMITTERS:
			continue
		var cc: Color = h.get_meta("color", Color.WHITE)
		pos.append(p)
		var e: float = 3.2 if kind == "streetlamp" else 1.8
		col.append(Vector3(cc.r, cc.g, cc.b) * e)
	ArtMats.set_street_layout(c, side_axis, half_width, pos, col)


static func reset_ground() -> void:
	_g_on = false


## Where the visible ground is at p (road camber, sidewalk), or p.y elsewhere. Only meaningful after a cambered street was built.
static func ground_y(p: Vector3) -> float:
	if not _g_on or p.y > 0.5:
		return p.y
	var rel: Vector3 = p - _g_center
	var s: float = rel.dot(_g_d)
	var t: float = rel.dot(_g_side)
	if s < 0.0 or s > _g_len:
		return p.y
	if absf(t) < _g_half:
		var u: float = absf(t) / _g_half
		return -0.012 - 0.040 * u * u - 0.05 * smoothstep(0.9, 1.0, u)
	if (t < 0.0 and t > -_g_half - _g_wa) or (t > 0.0 and t < _g_half + _g_wb):
		return WALK_Y
	return p.y


func world_pos(s: float, t: float, y: float = 0.0) -> Vector3:
	return center + d * s + side * t + Vector3(0, y, 0)


func _free(p: Vector3, extra: float = 0.0) -> bool:
	for r: Rect2 in avoid_rects:
		if r.grow(extra).has_point(Vector2(p.x, p.z)):
			return false
	for a: Vector4 in avoid:
		var dx: float = p.x - a.x
		var dz: float = p.z - a.z
		if dx * dx + dz * dz < (a.w + extra) * (a.w + extra):
			return false
	return true


static func yaw_for(dir: Vector3) -> float:
	return atan2(-dir.z, dir.x)


func build(root: Node3D) -> void:
	parent = Node3D.new()
	parent.name = "StreetDressing"
	root.add_child(parent)
	_rng.seed = seed_v
	if DecorCollision.visuals:
		if cambered:
			_g_on = true
			_g_center = center
			_g_d = d
			_g_side = side
			_g_len = length
			_g_half = road_half
			_g_wa = walk_a
			_g_wb = walk_b
			_street_surface()
		else:
			_g_on = false
			_ground_overlays()
	_lamps()
	_trees()
	_furniture()
	_cars()


# --- ground ------------------------------------------------------------------

func _ground_overlays() -> void:
	var k: MeshKit = MeshKit.new(4) # 0 sidewalk, 1 kerb, 2 white paint, 3 yellow paint
	var y: float = 0.012
	var ta0: float = -road_half - walk_a
	# sidewalks
	_flat(k, 0, 0.0, length, ta0, -road_half, y)
	_flat(k, 0, 0.0, length, road_half, road_half + walk_b, y)
	# kerbs (tiny lip)
	for sgn: float in [-1.0, 1.0]:
		var t0: float = sgn * road_half
		_box_strip(k, 1, 0.0, length, minf(t0, t0 + sgn * 0.0) - (0.28 if sgn < 0 else 0.0), maxf(t0, t0) + (0.28 if sgn > 0 else 0.0), 0.05)
	# lane paint: dashed centre (yellow double), edge lines (white), a crosswalk block near the middle
	var s: float = 1.0
	while s < length - 3.0:
		_flat(k, 3, s, s + 2.6, -0.14, -0.06, y + 0.004)
		_flat(k, 3, s, s + 2.6, 0.06, 0.14, y + 0.004)
		s += 6.0
	_flat(k, 2, 0.0, length, -road_half + 0.5, -road_half + 0.6, y + 0.004)
	_flat(k, 2, 0.0, length, road_half - 0.6, road_half - 0.5, y + 0.004)
	var cw_s: float = length * 0.34
	for i: int in 9:
		var t0: float = -road_half + 0.9 + i * ((road_half * 2.0 - 1.8) / 9.0)
		_flat(k, 2, cw_s, cw_s + 3.0, t0, t0 + 0.55, y + 0.004)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "GroundOverlay"
	mi.mesh = k.build([ArtMats.get_mat("sidewalk"), ArtMats.get_mat("kerb"), _paint(Color(0.85, 0.86, 0.82)), _paint(Color(0.95, 0.72, 0.1))])
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


func _paint(c: Color) -> StandardMaterial3D:
	var m: StandardMaterial3D = ArtMats.paint(c, 0.0, 0.55)
	return m


func _flat(k: MeshKit, slot: int, s0: float, s1: float, t0: float, t1: float, y: float) -> void:
	k.quad(slot, world_pos(s0, t0, y), world_pos(s1, t0, y), world_pos(s1, t1, y), world_pos(s0, t1, y), Color.WHITE, Vector3.UP)


func _box_strip(k: MeshKit, slot: int, s0: float, s1: float, t0: float, t1: float, h: float) -> void:
	var c: Vector3 = world_pos((s0 + s1) * 0.5, (t0 + t1) * 0.5, h * 0.5)
	var basis: Basis = Basis(Vector3.UP, yaw_for(d))
	k.box(slot, Vector3.ZERO, Vector3(s1 - s0, h, t1 - t0), 0.0, Color.WHITE, Transform3D(basis, c))


## Cambered road, gutter pans, kerb stones with a bullnose, raised sidewalk slabs, dropped kerb at the crossing, plus the
## decals (lane paint, manholes, drains, cracks, tar patches, oil, leaves, pavement stains). One mesh, four materials.
func _street_surface() -> void:
	var k: MeshKit = MeshKit.new(5) # 0 asphalt, 1 kerb granite + gutter, 2 sidewalk, 3 white paint, 4 iron
	var xs: Array[float] = []
	var steps: int = 14
	for i: int in steps + 1:
		xs.append(-road_half + 2.0 * road_half * float(i) / steps)
	# road surface
	for i: int in steps:
		var t0: float = xs[i]
		var t1: float = xs[i + 1]
		var gutter: bool = absf((t0 + t1) * 0.5) > road_half - 0.35
		var a: Vector3 = world_pos(0.0, t0, road_y(t0))
		var b: Vector3 = world_pos(length, t0, road_y(t0))
		var c: Vector3 = world_pos(length, t1, road_y(t1))
		var e: Vector3 = world_pos(0.0, t1, road_y(t1))
		var nrm: Vector3 = (side * -(road_y(t1) - road_y(t0)) / (t1 - t0) + Vector3.UP).normalized()
		k.quad(1 if gutter else 0, a, b, c, e, Color.WHITE, nrm)
	# gutter pan: a dedicated narrow strip at the very edge (concrete) so the kerb face has a dark seam
	for sgn: float in [-1.0, 1.0]:
		var edge: float = sgn * road_half
		# kerb stone: 17 cm wide, from the gutter up to 5 cm above the road level of the sidewalk, bullnose top edge
		var kc: Vector3 = world_pos(length * 0.5, edge + sgn * 0.085, (road_y(road_half) + WALK_Y + 0.01) * 0.5)
		var kb: Basis = Basis(Vector3.UP, yaw_for(d))
		var kh: float = WALK_Y + 0.01 - road_y(road_half)
		# dropped kerb: split the stone around the crossing
		var cw_s: float = length * 0.34
		var segs: Array = [[0.0, cw_s - 0.5], [cw_s + 3.5, length]]
		for sg: Array in segs:
			var l: float = float(sg[1]) - float(sg[0])
			var ctr: Vector3 = world_pos((float(sg[0]) + float(sg[1])) * 0.5, edge + sgn * 0.085, 0.0)
			ctr.y = kc.y
			k.box(1, Vector3.ZERO, Vector3(l, kh, 0.17), 0.04, Color.WHITE, Transform3D(kb, ctr))
		# ramp of the dropped kerb: sidewalk surface sloping down to the road
		var ra: Vector3 = world_pos(cw_s - 0.5, edge + sgn * 0.6, WALK_Y)
		var rb: Vector3 = world_pos(cw_s + 3.5, edge + sgn * 0.6, WALK_Y)
		var rc: Vector3 = world_pos(cw_s + 3.5, edge, road_y(road_half) + 0.03)
		var rd: Vector3 = world_pos(cw_s - 0.5, edge, road_y(road_half) + 0.03)
		k.quad(2, ra, rb, rc, rd, Color.WHITE, Vector3.UP)
	# sidewalk slabs (4 cm proud, chamfered edge)
	var ta0: float = -road_half - walk_a
	var kb2: Basis = Basis(Vector3.UP, yaw_for(d))
	for w: Array in [[ta0, -road_half - 0.17], [road_half + 0.17, road_half + walk_b]]:
		var tm: float = (float(w[0]) + float(w[1])) * 0.5
		var c2: Vector3 = world_pos(length * 0.5, tm, WALK_Y * 0.5)
		k.box(2, Vector3.ZERO, Vector3(length, WALK_Y, float(w[1]) - float(w[0])), 0.012, Color.WHITE, Transform3D(kb2, c2), true)
	# crosswalk bars (painted, follow the camber)
	var cw: float = length * 0.34
	for i: int in 9:
		var t0: float = -road_half + 0.9 + i * ((road_half * 2.0 - 1.8) / 9.0)
		var t1: float = t0 + 0.55
		var ya: float = road_y(t0) + 0.006
		var yb: float = road_y(t1) + 0.006
		k.quad(3, world_pos(cw, t0, ya), world_pos(cw + 3.0, t0, ya), world_pos(cw + 3.0, t1, yb), world_pos(cw, t1, yb), Color.WHITE, Vector3.UP)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "StreetSurface"
	mi.mesh = k.build([ArtMats.get_mat("asphalt"), ArtMats.get_mat("kerb"), ArtMats.get_mat("sidewalk"), _paint(Color(0.82, 0.83, 0.78)), ArtMats.get_mat("painted_dark")])
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	_street_decals()


func _street_decals() -> void:
	var r: RandomNumberGenerator = RandomNumberGenerator.new()
	r.seed = 5150
	var yaw: float = yaw_for(d)
	var yellow: Color = Color(0.95, 0.72, 0.12, 0.92)
	var white: Color = Color(0.92, 0.92, 0.86, 0.9)
	# centre line: double yellow, dashed, worn; edge lines: broken white
	var s: float = 1.0
	while s < length - 3.0:
		for tt: float in [-0.1, 0.1]:
			DecalKit.stain(DecalKit.Tile.LANE, world_pos(s + 1.4, tt, road_y(tt)), Vector2(3.0, 1.0), yaw, yellow, 0.012)
		s += 6.0
	for sgn: float in [-1.0, 1.0]:
		var te: float = sgn * (road_half - 0.62)
		var e: float = 0.0
		while e < length:
			DecalKit.stain(DecalKit.Tile.LANE, world_pos(e + 2.6, te, road_y(te)), Vector2(5.6, 1.0), yaw, white, 0.012)
			e += 5.2 + r.randf() * 0.8
	# manholes, drains, patches, cracks, oil, leaves, pavement stains
	for mh: Vector3 in [Vector3(0.16, 0.0, 1.3), Vector3(0.55, 0.0, -1.2), Vector3(0.83, 0.0, 1.6)]:
		var pos: Vector3 = world_pos(length * mh.x, mh.z, road_y(mh.z))
		DecalKit.stain(DecalKit.Tile.MANHOLE, pos, Vector2(0.92, 0.92), r.randf() * TAU, Color.WHITE, 0.012)
	var ds: float = 7.0
	while ds < length - 4.0:
		for sgn: float in [-1.0, 1.0]:
			var te2: float = sgn * (road_half - 0.28)
			DecalKit.stain(DecalKit.Tile.DRAIN, world_pos(ds + r.randf() * 3.0, te2, road_y(te2)), Vector2(0.62, 0.42), yaw, Color.WHITE, 0.012)
			if r.randf() < 0.6:
				DecalKit.stain(DecalKit.Tile.LEAVES, world_pos(ds + 1.5 + r.randf() * 4.0, sgn * (road_half - 0.5), road_y(road_half - 0.5)), Vector2(2.4, 2.4), r.randf() * TAU, Color.WHITE, 0.014)
		ds += 12.0
	for tp: Vector4 in [Vector4(0.28, 1.6, 2.8, 1.8), Vector4(0.66, -2.0, 2.2, 3.0), Vector4(0.92, 1.0, 3.4, 1.6)]:
		DecalKit.stain(DecalKit.Tile.TAR, world_pos(length * tp.x, tp.y, road_y(tp.y)), Vector2(tp.z, tp.w), yaw + r.randf_range(-0.1, 0.1), Color.WHITE, 0.01)
	for i: int in 9:
		var ct: float = r.randf_range(-road_half + 0.8, road_half - 0.8)
		DecalKit.stain(r.randi_range(0, 1), world_pos(r.randf() * length, ct, road_y(ct)), Vector2(r.randf_range(2.4, 4.0), r.randf_range(2.4, 4.0)), r.randf() * TAU, Color(1, 1, 1, 0.9), 0.012)
	for i: int in 5:
		var ot: float = r.randf_range(-road_half + 1.0, road_half - 1.0)
		DecalKit.stain(DecalKit.Tile.OIL, world_pos(r.randf() * length, ot, road_y(ot)), Vector2(1.4, 1.1) * r.randf_range(0.8, 1.5), r.randf() * TAU, Color.WHITE, 0.011)
	for i: int in 7:
		var pdl: float = r.randf_range(-road_half + 1.0, road_half - 1.0)
		DecalKit.stain(DecalKit.Tile.PUDDLE, world_pos(r.randf() * length, pdl, road_y(pdl)), Vector2(2.6, 2.0) * r.randf_range(0.8, 1.6), r.randf() * TAU, Color.WHITE, 0.01)
	# sidewalks: cracks, stains, leaf litter, scuffs
	for side_t: Array in [[-road_half - walk_a, -road_half - 0.2], [road_half + 0.2, road_half + walk_b]]:
		var wt0: float = float(side_t[0])
		var wt1: float = float(side_t[1])
		for i: int in 14:
			var wt: float = r.randf_range(wt0 + 0.5, wt1 - 0.5)
			var ws: float = r.randf() * length
			var kind: int = [DecalKit.Tile.CRACK_A, DecalKit.Tile.CRACK_B, DecalKit.Tile.SIDEWALK_STAIN, DecalKit.Tile.SIDEWALK_STAIN, DecalKit.Tile.LEAVES, DecalKit.Tile.SCUFFS][i % 6]
			DecalKit.stain(kind, world_pos(ws, wt, WALK_Y), Vector2(2.2, 2.2) * r.randf_range(0.8, 1.6), r.randf() * TAU, Color(1, 1, 1, 0.9), 0.006)


## Tree pit: dark soil with a cast-iron grate flush with the sidewalk (decal soil + a thin frame mesh baked into `kit`).
func _tree_pit(p: Vector3) -> void:
	if not DecorCollision.visuals or not cambered:
		return
	var y: float = ground_y(p)
	var h: float = 0.55
	var a: Vector3 = Vector3(p.x - h, y, p.z - h)
	DecalKit.solid(a, a + Vector3(2 * h, 0, 0), a + Vector3(2 * h, 0, 2 * h), a + Vector3(0, 0, 2 * h), Color(0.07, 0.055, 0.045, 1.0), 0.008)
	DecalKit.stain(DecalKit.Tile.DRAIN, Vector3(p.x, y, p.z), Vector2(1.2, 1.2), 0.0, Color(0.75, 0.75, 0.8, 1.0), 0.012)
	DecalKit.stain(DecalKit.Tile.LEAVES, Vector3(p.x, y, p.z), Vector2(2.6, 2.6), fmod(p.x * 12.9898 + p.z * 78.233, TAU), Color.WHITE, 0.016)


# --- furniture ---------------------------------------------------------------

func _lamps() -> void:
	_lamp_nodes = Node3D.new()
	_lamp_nodes.name = "StreetLamps"
	parent.add_child(_lamp_nodes)
	var xs: Array[Transform3D] = []
	var idx: int = 0
	for row: int in 2:
		var t: float = (-road_half - 0.6) if row == 0 else (road_half + 0.6)
		var arm_dir: Vector3 = side * (1.0 if row == 0 else -1.0)
		var s: float = 6.0 + (7.0 if row == 1 else 0.0)
		while s < length - 3.0:
			var p: Vector3 = world_pos(s, t)
			if _free(p, 1.2):
				var xf: Transform3D = Transform3D(Basis(Vector3.UP, yaw_for(arm_dir)), p)
				xs.append(xf)
				DecorCollision.note("streetlamp", 0, xf)
				if not DecorCollision.visuals:
					idx += 1
					s += 14.0
					continue
				var holder: Node3D = Node3D.new()
				holder.name = "Lamp%d" % idx
				holder.transform = xf
				var hint: Marker3D = Marker3D.new()
				hint.name = "LightHint_streetlamp"
				hint.position = Vector3(1.45, 5.55, 0.0)
				hint.set_meta("kind", "streetlamp")
				hint.set_meta("color", Color(1.0, 0.72, 0.4))
				hint.set_meta("energy", 6.0)
				hint.set_meta("range", 13.0)
				holder.add_child(hint)
				_lamp_nodes.add_child(holder)
				idx += 1
			s += 14.0
	if not DecorCollision.visuals:
		return
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = PropFactory.mesh("streetlamp")
	mm.instance_count = xs.size()
	for i: int in xs.size():
		mm.set_instance_transform(i, xs[i])
	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.name = "LampMesh"
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_end = 160.0
	parent.add_child(mmi)


func _trees() -> void:
	for variant: int in 2:
		var xs: Array[Transform3D] = []
		for row: int in 2:
			var t: float = (-road_half - walk_a + 1.0) if row == 0 else (road_half + walk_b - 0.9)
			var s: float = 4.0 + 5.0 * variant + (4.0 if row == 1 else 0.0)
			while s < length - 3.0:
				var p: Vector3 = world_pos(s, t)
				if _free(p, 2.2) and _rng.randf() < 0.85:
					var sc: float = _rng.randf_range(0.8, 1.2)
					xs.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(sc, sc * _rng.randf_range(0.9, 1.15), sc)), p))
				s += 12.0
		if xs.is_empty():
			continue
		for txf: Transform3D in xs:
			DecorCollision.note("tree", variant, txf)
			_tree_pit(txf.origin)
		if not DecorCollision.visuals:
			continue
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = PropFactory.mesh("tree", variant)
		mm.instance_count = xs.size()
		for i: int in xs.size():
			mm.set_instance_transform(i, xs[i])
		var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
		mmi.name = "Trees%d" % variant
		mmi.multimesh = mm
		mmi.visibility_range_end = 180.0
		parent.add_child(mmi)


func _furniture() -> void:
	var bxs: Array[Transform3D] = []
	var wall_t: float = -road_half - walk_a
	# benches + bins against the building side; hydrants on the kerb; bollard rows at the kerb
	var s: float = 12.0
	while s < length - 6.0:
		var p: Vector3 = world_pos(s, wall_t + 1.5)
		if _free(p, 2.0):
			batch_ns.add("bench", 0, Transform3D(Basis(Vector3.UP, _bench_yaw()), p))
			var bin_p: Vector3 = world_pos(s + 1.8, wall_t + 1.2)
			if _free(bin_p, 1.0):
				batch_ns.add("trash_bin", 0, Transform3D(Basis.IDENTITY, bin_p))
		s += 26.0
	s = 18.0
	while s < length - 6.0:
		var hp: Vector3 = world_pos(s, -road_half - 0.5)
		if _free(hp, 1.5):
			batch_ns.add("hydrant", 0, Transform3D(Basis.IDENTITY, hp))
		s += 31.0
	s = 2.0
	while s < length - 1.0:
		var bp: Vector3 = world_pos(s, -road_half - 0.35)
		if _free(bp, 1.0) and fmod(s, 24.0) < 8.0:
			bxs.append(Transform3D(Basis.IDENTITY, bp))
		s += 2.0
	for bxf: Transform3D in bxs:
		DecorCollision.note("bollard", 0, bxf)
	if not bxs.is_empty() and DecorCollision.visuals:
		var bol: MultiMesh = MultiMesh.new()
		bol.transform_format = MultiMesh.TRANSFORM_3D
		bol.mesh = PropFactory.mesh("bollard")
		bol.instance_count = bxs.size()
		for i: int in bxs.size():
			bol.set_instance_transform(i, bxs[i])
		var bm: MultiMeshInstance3D = MultiMeshInstance3D.new()
		bm.name = "Bollards"
		bm.multimesh = bol
		bm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bm.visibility_range_end = 90.0
		parent.add_child(bm)
	# a cluster of cones
	var cs: float = length * 0.62
	for i: int in 4:
		var cp: Vector3 = world_pos(cs + i * 1.3, road_half - 1.4 - i * 0.2)
		if _free(cp, 1.5):
			batch_ns.add("cone", 0, Transform3D(Basis.IDENTITY, cp))


func _bench_yaw() -> float:
	# Bench front (local +Z) must face the road (+side direction for the -t sidewalk): rotate +Z onto `side`.
	return atan2(side.x, side.z)


func _cars() -> void:
	var slots: Array = [[9.0, -2.4, 0], [22.0, -2.4, 1], [58.0, -2.4, 2], [14.0, 2.4, 3], [34.0, 2.4, 10], [70.0, 2.4, 4], [48.0, -2.4, 11]]
	for sl: Array in slots:
		var s: float = float(sl[0]) * length / 80.0
		var t: float = signf(float(sl[1])) * (road_half - 1.3)
		var p: Vector3 = world_pos(s, t)
		if not _free(p, 3.2):
			continue
		var fwd: Vector3 = d if t > 0.0 else -d # parked with traffic: opposite directions per side
		batch.add("car", int(sl[2]), Transform3D(Basis(Vector3.UP, yaw_for(fwd) + _rng.randf_range(-0.03, 0.03)), p))
