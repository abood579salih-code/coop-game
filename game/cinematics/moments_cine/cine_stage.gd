class_name CineStage
extends RefCounted
## Where a cinematic plays. A cinematic that is not handed an `origin` asks CineStage.choose():
##   level     a clear patch of the real level was found (footprint boxes, camera lines, open sky, optional backdrop wall)
##   isolated  nothing clear (tight annex, interior): the cinematic builds its OWN stage 500 m above the level
##   preview   there is no level (no collider anywhere): play where it is, as the stand-alone previews always did
## Everything here is physics queries (PhysicsDirectSpaceState3D): box / capsule shapes, rays and sphere sweeps.

const ISOLATED_AT: Vector3 = Vector3(0.0, 500.0, 0.0)
const MASK: int = 0xFFFFFFFF
const RADII: Array[float] = [0.0, 5.0, 9.0, 13.0, 18.0, 24.0, 32.0]
const YAWS: int = 8
const MAX_TRIES: int = 4000

## Evaluated candidate counter of the last find_spot (tests and logs).
static var last_tries: int = 0


static func space_of(n: Node3D) -> PhysicsDirectSpaceState3D:
	return n.get_world_3d().direct_space_state


## true when the world has any physics body at all around the origin (a level is loaded).
static func in_level(space: PhysicsDirectSpaceState3D) -> bool:
	var q: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	var b: BoxShape3D = BoxShape3D.new()
	b.size = Vector3(1500, 1500, 1500)
	q.shape = b
	q.collision_mask = MASK
	return not space.intersect_shape(q, 1).is_empty()


static func box_blocked(space: PhysicsDirectSpaceState3D, xf: Transform3D, size: Vector3, exclude: Array[RID] = []) -> bool:
	var q: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	var b: BoxShape3D = BoxShape3D.new()
	b.size = size
	q.shape = b
	q.transform = xf
	q.collision_mask = MASK
	q.exclude = exclude
	return not space.intersect_shape(q, 1).is_empty()


static func capsule_blocked(space: PhysicsDirectSpaceState3D, feet: Vector3, radius: float = 0.42, height: float = 1.8, lift: float = 0.2) -> bool:
	var q: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	var c: CapsuleShape3D = CapsuleShape3D.new()
	c.radius = radius
	c.height = height - lift
	q.shape = c
	q.transform = Transform3D(Basis.IDENTITY, feet + Vector3(0, lift + (height - lift) * 0.5, 0))
	q.collision_mask = MASK
	return not space.intersect_shape(q, 1).is_empty()


## A ray is clear from a to b (optionally a sphere of `radius` swept along it).
static func line_clear(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3, radius: float = 0.0) -> bool:
	var rq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(a, b)
	rq.collision_mask = MASK
	if not space.intersect_ray(rq).is_empty():
		return false
	if radius > 0.0:
		var q: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
		var s: SphereShape3D = SphereShape3D.new()
		s.radius = radius
		q.shape = s
		q.transform = Transform3D(Basis.IDENTITY, a)
		q.motion = b - a
		q.collision_mask = MASK
		var cm: PackedFloat32Array = space.cast_motion(q)
		return cm.size() < 1 or cm[0] >= 0.999 or cm[0] <= 0.0 # [0,0] = already touching at the start: the ray said it is open
	return true


## First walkable ground under `p` (ray from 3 m above to 8 m below, surface not steeper than ~30 degrees), else null.
static func ground(space: PhysicsDirectSpaceState3D, p: Vector3) -> Variant:
	var rq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(p + Vector3(0, 3.0, 0), p - Vector3(0, 8.0, 0))
	rq.collision_mask = MASK
	var h: Dictionary = space.intersect_ray(rq)
	if h.is_empty() or (h["normal"] as Vector3).y < 0.85:
		return null
	return h["position"]


## Ground height (world y) under a world position, `fallback` if the ray finds none.
static func ground_y(space: PhysicsDirectSpaceState3D, p: Vector3, fallback: float) -> float:
	var g: Variant = ground(space, p)
	return fallback if g == null else (g as Vector3).y


## Search the real level for open ground that fits `spec` (see CineMoment.stage_spec). Returns {"xform": Transform3D} or {}.
## Candidates: level spawn markers and the players, each with a ring of positions around them, 8 headings each, nearest first.
static func find_spot(n: Node3D, spec: Dictionary) -> Dictionary:
	var space: PhysicsDirectSpaceState3D = space_of(n)
	var anchors: Array[Vector3] = []
	var sp: Node = n.get_tree().root.find_child("SpawnPoints", true, false)
	if sp != null:
		for c: Node in sp.get_children():
			if c is Node3D:
				anchors.append((c as Node3D).global_position)
	for pl: Node in n.get_tree().root.find_children("*", "Player", true, false):
		if pl is Node3D:
			anchors.append((pl as Node3D).global_position)
	last_tries = 0
	for r: float in RADII:
		for anchor: Vector3 in anchors:
			var steps: int = 1 if r == 0.0 else 12
			for k: int in steps:
				var ang: float = TAU * float(k) / float(steps)
				var p: Vector3 = anchor + Vector3(sin(ang), 0.0, cos(ang)) * r
				var g: Variant = ground(space, p)
				if g == null:
					continue
				for yi: int in YAWS:
					last_tries += 1
					if last_tries > MAX_TRIES:
						return {}
					var xf: Transform3D = Transform3D(Basis(Vector3.UP, TAU * float(yi) / float(YAWS)), g as Vector3)
					if footprint_clear(space, xf, spec):
						return {"xform": xf}
	return {}


## All the spec's tests against the world at `xf` (origin on the ground, local -Z = towards the shot's background).
static func footprint_clear(space: PhysicsDirectSpaceState3D, xf: Transform3D, spec: Dictionary) -> bool:
	for fp: Variant in spec.get("flat", []):
		var wp: Vector3 = xf * (fp as Vector3)
		var g: Variant = ground(space, wp)
		if g == null or absf((g as Vector3).y - xf.origin.y) > 0.3:
			return false
	for bx: Variant in spec.get("boxes", []):
		var b: Array = bx as Array
		if box_blocked(space, Transform3D(xf.basis, xf * (b[0] as Vector3)), b[1] as Vector3):
			return false
	for seg: Variant in spec.get("segs", []):
		var sg: Array = seg as Array
		if not line_clear(space, xf * (sg[0] as Vector3), xf * (sg[1] as Vector3), 0.35):
			return false
	for cp: Variant in spec.get("cam_spheres", []):
		var cv: Vector3 = cp as Vector3
		cv.y = maxf(cv.y, 1.2) # keep the sphere off the road itself
		if sphere_blocked(space, xf * cv, 1.1):
			return false
	var sky: float = float(spec.get("sky_h", 0.0))
	if sky > 0.0:
		for sp: Variant in spec.get("sky", []):
			var from: Vector3 = xf * (sp as Vector3)
			if not line_clear(space, from, from + Vector3(0, sky, 0)):
				return false
	var bd: Array = spec.get("backdrop", []) as Array
	if not bd.is_empty():
		var o: Vector3 = xf * (bd[0] as Vector3)
		var d: Vector3 = (xf.basis * (bd[1] as Vector3)).normalized()
		var rq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(o, o + d * float(bd[3]))
		rq.collision_mask = MASK
		var h: Dictionary = space.intersect_ray(rq)
		if h.is_empty() or o.distance_to(h["position"] as Vector3) < float(bd[2]):
			return false
	return true


## The decision. spec empty = "do not search, go isolated when in a level".
static func choose(n: Node3D, spec: Dictionary) -> Dictionary:
	var space: PhysicsDirectSpaceState3D = space_of(n)
	if not in_level(space):
		return {"mode": &"preview", "xform": n.global_transform}
	if not spec.is_empty():
		var hit: Dictionary = find_spot(n, spec)
		if not hit.is_empty():
			return {"mode": &"level", "xform": hit["xform"]}
	var at: Vector3 = ISOLATED_AT
	for i: int in 6:
		if not box_blocked(space, Transform3D(Basis.IDENTITY, at), Vector3(160, 100, 160)):
			break
		at.y += 300.0
	return {"mode": &"isolated", "xform": Transform3D(Basis.IDENTITY, at)}


## Move `feet` (world) sideways along `side` until a capsule fits, it keeps `gap` m from every point of `others` and
## `clear` m (horizontally) from every AABB in `avoid`. Returns the first position that works (else the input).
static func nudge(space: PhysicsDirectSpaceState3D, feet: Vector3, side: Vector3, others: Array[Vector3], avoid: Array[AABB], gap: float = 1.3, clear: float = 1.5) -> Vector3:
	var offsets: Array[float] = [0.0, 0.3, -0.3, 0.6, -0.6, 0.9, -0.9, 1.2, -1.2, 1.6, -1.6]
	for o: float in offsets:
		var p: Vector3 = feet + side * o
		var g: Variant = ground(space, p + Vector3(0, 0.5, 0))
		if g != null:
			p.y = (g as Vector3).y
		if capsule_blocked(space, p):
			continue
		var ok: bool = true
		for q: Vector3 in others:
			if Vector2(p.x - q.x, p.z - q.z).length() < gap:
				ok = false
		for a: AABB in avoid:
			var big: AABB = a.grow(clear)
			if p.x > big.position.x and p.x < big.end.x and p.z > big.position.z and p.z < big.end.z and p.y < a.end.y and p.y + 1.8 > a.position.y:
				ok = false
		if ok:
			return p
	return feet


## Directional lights of the level (outside `keep`) that would also light an isolated stage: returns the ones switched off.
static func mute_suns(tree: SceneTree, keep: Node) -> Array[Light3D]:
	var out: Array[Light3D] = []
	for l: Node in tree.root.find_children("*", "DirectionalLight3D", true, false):
		var d: DirectionalLight3D = l as DirectionalLight3D
		if d.visible and not keep.is_ancestor_of(d):
			d.visible = false
			out.append(d)
	return out


static func sphere_blocked(space: PhysicsDirectSpaceState3D, p: Vector3, radius: float) -> bool:
	var q: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	var s: SphereShape3D = SphereShape3D.new()
	s.radius = radius
	q.shape = s
	q.transform = Transform3D(Basis.IDENTITY, p)
	q.collision_mask = MASK
	return not space.intersect_shape(q, 1).is_empty()


## Name and path of the first collider a box touches ("" if none), for test messages.
static func box_hit_name(space: PhysicsDirectSpaceState3D, xf: Transform3D, size: Vector3) -> String:
	var q: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	var b: BoxShape3D = BoxShape3D.new()
	b.size = size
	q.shape = b
	q.transform = xf
	q.collision_mask = MASK
	var r: Array[Dictionary] = space.intersect_shape(q, 1)
	if r.is_empty():
		return ""
	var o: Object = r[0]["collider"] as Object
	return "%s (%s)" % [(o as Node).get_path(), (o as Node3D).global_position] if o is Node3D else str(o)
