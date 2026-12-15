class_name StairKit
extends RefCounted
## Real stairs and balustrades over the gameplay ramps and rail boxes (their collision, groups and names are untouched; the
## original gray-box meshes are only hidden).
## - Stairs_* ramps: marble treads with 3 cm nosing, risers, a red runner, closed wooden stringers, turned balusters about 13 cm
##   apart on both sides, newel posts top and bottom and a continuous brass-capped handrail at 1.0 m, underside soffit.
## - Rail_* boxes (mezzanine void ring, stair holes): the same balustrade along the box.
## - Columns under the mezzanine edge every 4 to 5 m (decor collision on layer 5 like every other decor prop).
## Everything is baked into one mesh per call site (no shadows beyond 40 m); balusters and treads share one material each.

const RISER: float = 0.18
const BALUSTER_STEP: float = 0.13
const RAIL_H: float = 1.0

static var _columns: Array[Vector3] = []


static func apply(world: Node3D, root: Node3D) -> void:
	if not DecorCollision.visuals:
		return
	var k: MeshKit = MeshKit.new(5) # 0 marble tread, 1 carpet runner, 2 wood (stringer, baluster, newel), 3 brass (rail cap), 4 limestone riser
	var any: bool = false
	for n: Node in world.find_children("Stairs_*", "StaticBody3D", true, false):
		if world.is_ancestor_of(n) and _stair(n as StaticBody3D, k):
			any = true
	for n: Node in world.find_children("Rail_*", "StaticBody3D", true, false):
		if world.is_ancestor_of(n) and _rail(n as StaticBody3D, k):
			any = true
	if any:
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.name = "StairsAndRails"
		mi.mesh = k.build([ArtMats.get_mat("marble_white"), ArtMats.get_mat("carpet_red"), ArtMats.get_mat("wood"), ArtMats.get_mat("brass"), ArtMats.get_mat("limestone")])
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 90.0
		root.add_child(mi)


static func _hide(b: StaticBody3D) -> BoxMesh:
	for c: Node in b.get_children():
		if c is MeshInstance3D and (c as MeshInstance3D).mesh is BoxMesh:
			(c as MeshInstance3D).visible = false
			return (c as MeshInstance3D).mesh as BoxMesh
	return null


## A stair run from the ramp box: the top surface line lo -> hi, width along the box's local X.
static func _stair(b: StaticBody3D, k: MeshKit) -> bool:
	if not String(b.name).begins_with("Stairs_"):
		return false
	var bm: BoxMesh = _hide(b)
	if bm == null or bm.size.y > 0.5:
		return false # the half landing is a plain slab: stays as it is (hidden mesh must stay visible)
	var xf: Transform3D = b.global_transform
	var w: float = bm.size.x
	var len: float = bm.size.z
	var zdir: Vector3 = xf.basis.z.normalized()
	var top_c: Vector3 = xf.origin + xf.basis.y.normalized() * bm.size.y * 0.5
	var lo: Vector3 = top_c - zdir * len * 0.5
	var hi: Vector3 = top_c + zdir * len * 0.5
	if lo.y > hi.y:
		var t: Vector3 = lo
		lo = hi
		hi = t
	var rise: float = hi.y - lo.y
	var run: Vector3 = Vector3(hi.x - lo.x, 0.0, hi.z - lo.z)
	var run_len: float = run.length()
	var n: int = maxi(int(round(rise / RISER)), 2)
	var dr: float = run_len / n
	var dh: float = rise / n
	var fwd: Vector3 = run / run_len
	var side: Vector3 = Vector3.UP.cross(fwd).normalized() # across the stair
	var yaw_basis: Basis = Basis(side, Vector3.UP, -fwd) # local X across, Y up, Z back down the run (box centre-based)
	# treads and risers: tread i top sits at the ramp plane's height at the tread centre (visual error under half a riser)
	for i: int in n:
		var d0: float = i * dr
		var h_top: float = lo.y + (i + 0.5) * dh
		var base: Vector3 = Vector3(lo.x, 0, lo.z) + fwd * (d0 + dr * 0.5)
		var xf_t: Transform3D = Transform3D(yaw_basis, Vector3(base.x, h_top - 0.025, base.z))
		k.box(0, Vector3.ZERO, Vector3(w - 0.24, 0.05, dr + 0.03), 0.012, Color.WHITE, xf_t)
		k.box(1, Vector3(0, 0.027, 0), Vector3(w * 0.55, 0.006, dr * 0.9), 0.0, Color.WHITE, xf_t)
		var xf_r: Transform3D = Transform3D(yaw_basis, Vector3(base.x, h_top - dh * 0.5 - 0.02, base.z) - fwd * (dr * 0.5 - 0.01))
		k.box(4, Vector3.ZERO, Vector3(w - 0.24, dh - 0.02, 0.025), 0.004, Color.WHITE, xf_r)
	# closed stringers on both sides (a sloped slab 10 cm thick, 40 cm deep) and the soffit between them
	var slope_basis: Basis = _slope_basis(side, fwd, rise, run_len)
	var mid: Vector3 = (lo + hi) * 0.5
	for sg: float in [-1.0, 1.0]:
		var c: Vector3 = mid + side * sg * (w * 0.5 - 0.06) - Vector3.UP * 0.2
		k.box(2, Vector3.ZERO, Vector3(0.1, 0.42, sqrt(run_len * run_len + rise * rise) + 0.1), 0.012, Color.WHITE, Transform3D(slope_basis, c))
	k.box(2, Vector3.ZERO, Vector3(w - 0.2, 0.05, sqrt(run_len * run_len + rise * rise) + 0.05), 0.0, Color.WHITE, Transform3D(slope_basis, mid - Vector3.UP * 0.33))
	# balusters, newels and handrails
	for sg: float in [-1.0, 1.0]:
		var off: Vector3 = side * sg * (w * 0.5 - 0.06)
		var steps: int = int(sqrt(run_len * run_len + rise * rise) / BALUSTER_STEP)
		for j: int in steps + 1:
			var f: float = float(j) / steps
			var p: Vector3 = lo.lerp(hi, f) + off
			k.cyl(2, 0.016, RAIL_H - 0.04, 6, Color.WHITE, Transform3D(Basis.IDENTITY, p + Vector3(0, 0.02, 0)))
		var a: Vector3 = lo + off + Vector3(0, RAIL_H, 0)
		var z: Vector3 = hi + off + Vector3(0, RAIL_H, 0)
		k.tube(3, [a, z], 0.03, 8)
		k.tube(2, [a + Vector3(0, -0.04, 0), z + Vector3(0, -0.04, 0)], 0.022, 6)
		for end: Vector3 in [lo, hi]:
			_newel(k, end + off)
	return true


static func _slope_basis(side: Vector3, fwd: Vector3, rise: float, run_len: float) -> Basis:
	var along: Vector3 = (fwd * run_len + Vector3.UP * rise).normalized()
	var up: Vector3 = along.cross(side).normalized()
	if up.y < 0.0:
		up = -up
	return Basis(side, up, along)


static func _newel(k: MeshKit, p: Vector3) -> void:
	k.box(2, p + Vector3(0, 0.55, 0), Vector3(0.14, 1.1, 0.14), 0.012)
	k.box(2, p + Vector3(0, 1.1, 0), Vector3(0.18, 0.05, 0.18), 0.01)
	k.lathe(3, [Vector2(0.0, 1.12), Vector2(0.05, 1.14), Vector2(0.07, 1.2), Vector2(0.05, 1.26), Vector2(0.0, 1.28)], 10, Color.WHITE, Transform3D(Basis.IDENTITY, p))


## Balustrade along a Rail_ box (long horizontal axis), standing on the box's floor.
static func _rail(b: StaticBody3D, k: MeshKit) -> bool:
	if not String(b.name).begins_with("Rail_"):
		return false
	var bm: BoxMesh = _hide(b)
	if bm == null:
		return false
	var c: Vector3 = b.global_position
	var along_x: bool = bm.size.x >= bm.size.z
	var len: float = bm.size.x if along_x else bm.size.z
	var base_y: float = c.y - bm.size.y * 0.5
	var dir: Vector3 = Vector3.RIGHT if along_x else Vector3.BACK
	var a: Vector3 = Vector3(c.x, base_y, c.z) - dir * len * 0.5
	var z: Vector3 = Vector3(c.x, base_y, c.z) + dir * len * 0.5
	# low rail, balusters, top rail with a wooden cap
	k.box(2, (a + z) * 0.5 + Vector3(0, 0.07, 0), Vector3(len if along_x else 0.12, 0.1, 0.12 if along_x else len), 0.01)
	var steps: int = maxi(int(len / BALUSTER_STEP), 1)
	for j: int in steps + 1:
		var p: Vector3 = a.lerp(z, float(j) / steps)
		k.cyl(2, 0.017, RAIL_H - 0.13, 6, Color.WHITE, Transform3D(Basis.IDENTITY, p + Vector3(0, 0.12, 0)))
	k.box(2, (a + z) * 0.5 + Vector3(0, RAIL_H - 0.01, 0), Vector3(len if along_x else 0.1, 0.045, 0.1 if along_x else len), 0.012)
	k.tube(3, [a + Vector3(0, RAIL_H + 0.03, 0), z + Vector3(0, RAIL_H + 0.03, 0)], 0.028, 8)
	for end: Vector3 in [a, z]:
		_newel(k, end)
	return true


# --- columns -----------------------------------------------------------------

## Free columns under the mezzanine edge, round the atrium void. Placement is deterministic and the decor collision is noted
## on every peer (mesh only when windowed): void = the opening in the mezzanine slab.
static func columns(void_rect: Rect2, batch: PropBatcher) -> void:
	var pts: Array[Vector2] = []
	var x0: float = void_rect.position.x - 0.35
	var x1: float = void_rect.end.x + 0.35
	var z0: float = void_rect.position.y - 0.35
	var z1: float = void_rect.end.y + 0.35
	var nx: int = maxi(int(round((x1 - x0) / 4.0)), 1)
	var nz: int = maxi(int(round((z1 - z0) / 4.5)), 1)
	for i: int in nx + 1:
		var x: float = lerpf(x0, x1, float(i) / nx)
		pts.append(Vector2(x, z0))
		pts.append(Vector2(x, z1))
	for j: int in range(1, nz):
		var z: float = lerpf(z0, z1, float(j) / nz)
		pts.append(Vector2(x0, z))
		pts.append(Vector2(x1, z))
	for p: Vector2 in pts:
		batch.add("column", 0, Transform3D(Basis.IDENTITY, Vector3(p.x, 0.0, p.y)))
