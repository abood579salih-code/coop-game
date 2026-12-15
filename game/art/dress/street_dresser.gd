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

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _lamp_nodes: Node3D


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
