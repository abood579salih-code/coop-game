class_name CineChecker
extends RefCounted
## Per-frame sanity checks on a cinematic that is scrubbed with seek(t) (level_cine.gd --test): nothing the cinematic
## owns may intersect level collision or each other, and the lens must stay clear of everything. Returns error strings.

## true = a crew member may touch the van body (escape_cine: they dive in through its open door).
var crew_enters_van: bool = false

## cam_only = just the lens (for a supplied origin the caller owns the space, the lens must still stay clear).
func check(c: CineMoment, cam_only: bool = false) -> Array[String]:
	var errs: Array[String] = []
	var space: PhysicsDirectSpaceState3D = c.get_world_3d().direct_space_state
	var van: CineVan = null
	var crew: Array[CineKit.Actor] = []
	for ch: Node in c.get_children():
		if ch is CineVan:
			van = ch as CineVan
		elif ch is CineKit.Actor and (ch as CineKit.Actor).visible:
			crew.append(ch as CineKit.Actor)
	var cp: Vector3 = c.cam.global_position
	if CineStage.sphere_blocked(space, cp, 0.2):
		errs.append("camera inside level collision at %s" % cp)
	for d: AABB in c._decor:
		if d.grow(0.02).has_point(cp):
			errs.append("camera inside decor %s" % d)
			break
	if cam_only:
		return errs
	var vb: AABB = AABB()
	if van != null:
		vb = van.solid_aabb()
		if vb.grow(0.05).has_point(cp):
			errs.append("camera inside the van")
		# the van against the level: its oriented shell box, a hand above the road and a hand in from every side
		var ob: Array = van.oriented_box()
		var osz: Vector3 = (ob[1] as Vector3) - Vector3(0.24, 0.3, 0.24)
		var oxf: Transform3D = ob[0] as Transform3D
		oxf.origin += oxf.basis.y * 0.15 # lift the bottom a hand off the road (tyres and arch lips touch it by design)
		if CineStage.box_blocked(space, oxf, osz):
			errs.append("van intersects level collision: " + CineStage.box_hit_name(space, oxf, osz))
		var vdb: AABB = CineStage.box_aabb(ob[0] as Transform3D, Vector3.ZERO, (ob[1] as Vector3) - Vector3(0.24, 0.3, 0.24))
		for d: AABB in c._decor:
			if d.intersects(vdb):
				errs.append("van intersects decor %s" % d)
				break
	for a: CineKit.Actor in crew:
		var ab: AABB = CineKit.actor_aabb(a)
		if ab.grow(0.05).has_point(cp):
			errs.append("camera inside crew %d" % a.index)
		if CineStage.box_blocked(space, Transform3D(Basis.IDENTITY, ab.get_center() + Vector3(0, 0.1, 0)), Vector3(0.6, maxf(ab.size.y - 0.4, 0.1), 0.6)):
			errs.append("crew %d intersects level collision at %s" % [a.index, a.global_position])
		for d: AABB in c._decor:
			if d.intersects(ab.grow(-0.1)):
				errs.append("crew %d intersects decor %s" % [a.index, d])
				break
		if van != null and not crew_enters_van and ab.intersects(vb):
			errs.append("crew %d intersects the van body (%s vs %s)" % [a.index, ab, vb])
		for b: CineKit.Actor in crew:
			if b.index > a.index:
				var dxz: float = Vector2(a.global_position.x - b.global_position.x, a.global_position.z - b.global_position.z).length()
				if dxz < 0.85 and absf(a.global_position.y - b.global_position.y) < 1.2:
					errs.append("crew %d and %d overlap (%.2f m apart)" % [a.index, b.index, dxz])
	return errs
