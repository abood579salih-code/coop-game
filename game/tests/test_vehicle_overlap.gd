extends SceneTree
## Level 01 vehicles (parked cars, vans, laundry van, ice-cream truck) must not overlap each other, street props, or any gameplay
## collision box, with CLEARANCE metres to spare. Oriented footprints (VehicleFactory.footprint) are tested with SAT in the XZ
## plane, and the heights must overlap too. The vehicle's own gameplay box (LaundryVan) is ignored. Runs under -s:
##   godot --headless --path game -s res://tests/test_vehicle_overlap.gd

const SCENE: String = "res://levels/level_01/level_01_greybox.tscn"
const CLEARANCE: float = 0.3
const VEHICLE_H: float = 2.5

var _failures: int = 0


func _initialize() -> void:
	# the checker itself: two sedans 4.7 m apart bumper to bumper (0.2 m gap) must be flagged, 5.0 m apart (0.5 m gap) must pass
	var self_fp: Vector2 = VehicleFactory.footprint("car", 0)
	var s0: Dictionary = _obb("car/self0", Vector3.ZERO, Basis.IDENTITY, Vector3(self_fp.x, VEHICLE_H, self_fp.y), false)
	_check(_overlap(s0, _obb("car/self1", Vector3(self_fp.x + 0.2, 0, 0), Basis.IDENTITY, Vector3(self_fp.x, VEHICLE_H, self_fp.y), false), CLEARANCE), "selftest: 0.2 m gap is flagged")
	_check(not _overlap(s0, _obb("car/self2", Vector3(self_fp.x + 0.5, 0, 0), Basis.IDENTITY, Vector3(self_fp.x, VEHICLE_H, self_fp.y), false), CLEARANCE), "selftest: 0.5 m gap passes")
	_check(_overlap(s0, _obb("car/self3", Vector3(1.0, 0, 1.0), Basis(Vector3.UP, 0.6), Vector3(self_fp.x, VEHICLE_H, self_fp.y), false), CLEARANCE), "selftest: rotated overlap flagged")
	var level: Node3D = (load(SCENE) as PackedScene).instantiate() as Node3D
	root.add_child(level)
	for i: int in 6:
		await physics_frame
		await process_frame
	var profile: RefCounted = DressProfiles.make("level_01", level)
	SurfaceTags.apply(level, profile)
	DecorCollision.begin(true) # the windowed placement path: the laundry van and getaway truck are only placed with the art on
	DecorCollision.record = true
	DecorCollision.recorded.clear()
	Level01Dresser.apply(level)
	DecorCollision.record = false
	var vehicles: Array[Dictionary] = []
	var props: Array[Dictionary] = []
	for r: Dictionary in DecorCollision.recorded:
		var kind: String = r["kind"]
		var xf: Transform3D = r["xf"]
		if kind == "car" or kind == "laundry_van":
			var fp: Vector2 = VehicleFactory.footprint(kind, int(r["variant"]))
			var sc: Vector3 = xf.basis.get_scale()
			vehicles.append(_obb("%s/%d@(%.1f,%.1f)" % [kind, int(r["variant"]), xf.origin.x, xf.origin.z], xf.origin, xf.basis.orthonormalized(),
				Vector3(fp.x * sc.x, VEHICLE_H, fp.y * sc.z), kind == "laundry_van" and int(r["variant"]) == 0))
		elif DecorCollision.SHAPES.has(kind):
			for b: Array in DecorCollision.SHAPES[kind]["boxes"]:
				var sz: Vector3 = b[1]
				props.append(_obb("%s@(%.1f,%.1f)" % [kind, xf.origin.x, xf.origin.z], xf * (b[0] as Vector3), xf.basis.orthonormalized(), sz, false))
	var statics: Array[Dictionary] = []
	_gather(level, statics)
	print("[vehicles] %d vehicles, %d prop boxes, %d gameplay boxes" % [vehicles.size(), props.size(), statics.size()])
	_check(vehicles.size() >= 4, "found vehicles (%d)" % vehicles.size()) # the getaway ice-cream truck is the GetawayCar gadget now, not a batched prop
	for i: int in vehicles.size():
		var a: Dictionary = vehicles[i]
		print("  ", a["name"], " yaw=%.1f" % rad_to_deg(atan2(-(a["basis"] as Basis).x.z, (a["basis"] as Basis).x.x)))
		for j: int in range(i + 1, vehicles.size()):
			_check(not _overlap(a, vehicles[j], CLEARANCE), "%s clear of %s" % [a["name"], vehicles[j]["name"]])
		for o: Dictionary in props:
			_check(not _overlap(a, o, CLEARANCE), "%s clear of %s" % [a["name"], o["name"]])
		for o: Dictionary in statics:
			if bool(a["own_box"]) and String(o["name"]).contains("LaundryVan"):
				continue
			_check(not _overlap(a, o, CLEARANCE), "%s clear of gameplay box %s" % [a["name"], o["name"]])
	print("[vehicles] failures: ", _failures)
	quit(1 if _failures > 0 else 0)


func _obb(n: String, c: Vector3, b: Basis, size: Vector3, own_box: bool) -> Dictionary:
	return {"name": n, "c": c, "basis": b, "half": size * 0.5, "own_box": own_box}


func _gather(n: Node, out: Array[Dictionary]) -> void:
	if n.name == &"DecorCollision" or n.name == &"ArtDressing":
		return
	if n is StaticBody3D:
		for ch: Node in n.get_children():
			if ch is CollisionShape3D and (ch as CollisionShape3D).shape is BoxShape3D:
				var cs: CollisionShape3D = ch as CollisionShape3D
				var sz: Vector3 = (cs.shape as BoxShape3D).size
				var gt: Transform3D = cs.global_transform
				var sc: Vector3 = gt.basis.get_scale()
				sz = Vector3(sz.x * sc.x, sz.y * sc.y, sz.z * sc.z)
				var top: float = gt.origin.y + sz.y * 0.5
				if top > 0.35 and sz.x < 60.0 and sz.z < 60.0: # skip floors / ground slabs
					out.append(_obb("%s/%s" % [n.name, cs.name], gt.origin, gt.basis.orthonormalized(), sz, false))
	for c: Node in n.get_children():
		_gather(c, out)


func _overlap(a: Dictionary, b: Dictionary, clear: float) -> bool:
	var ca: Vector3 = a["c"]
	var cb: Vector3 = b["c"]
	var ha: Vector3 = a["half"]
	var hb: Vector3 = b["half"]
	# height: a vehicle sits on y=0; props/boxes carry their own centre y
	var a_lo: float = 0.0 if String(a["name"]).begins_with("car") or String(a["name"]).begins_with("laundry") else ca.y - ha.y
	var a_hi: float = a_lo + (ha.y * 2.0 if a_lo == 0.0 else ha.y * 2.0)
	var b_lo: float = cb.y - hb.y
	var b_hi: float = cb.y + hb.y
	if String(b["name"]).begins_with("car") or String(b["name"]).begins_with("laundry"):
		b_lo = 0.0
		b_hi = hb.y * 2.0
	if a_hi < b_lo or b_hi < a_lo or minf(a_hi, b_hi) < 0.2:
		return false
	var axes: Array[Vector3] = []
	for bs: Basis in [a["basis"], b["basis"]]:
		axes.append(Vector3(bs.x.x, 0, bs.x.z).normalized())
		axes.append(Vector3(bs.z.x, 0, bs.z.z).normalized())
	var d: Vector3 = Vector3(cb.x - ca.x, 0, cb.z - ca.z)
	for ax: Vector3 in axes:
		if ax.length() < 0.5:
			continue
		var ra: float = _radius(a, ax) + clear
		var rb: float = _radius(b, ax)
		if absf(d.dot(ax)) > ra + rb:
			return false
	return true


func _radius(o: Dictionary, ax: Vector3) -> float:
	var bs: Basis = o["basis"]
	var h: Vector3 = o["half"]
	return absf(ax.dot(bs.x)) * h.x + absf(ax.dot(bs.z)) * h.z


func _check(ok: bool, msg: String) -> void:
	if not ok:
		_failures += 1
		print("FAIL: ", msg)
