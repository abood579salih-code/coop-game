class_name MeshKit
extends RefCounted
## Tiny procedural mesh builder for the prop library: boxes (optionally chamfered), lathes, blobs, quads,
## one surface per material slot, optional vertex colours. Godot front faces are clockwise, handled in _tri().
## Usage: var k := MeshKit.new(3); k.box(0, ...); var mesh := k.build()  (then set materials per surface)

var _v: Array[PackedVector3Array] = []
var _n: Array[PackedVector3Array] = []
var _c: Array[PackedColorArray] = []
var _i: Array[PackedInt32Array] = []


func _init(slots: int = 1) -> void:
	for s: int in slots:
		_v.append(PackedVector3Array())
		_n.append(PackedVector3Array())
		_c.append(PackedColorArray())
		_i.append(PackedInt32Array())


func _vert(slot: int, p: Vector3, n: Vector3, col: Color) -> int:
	_v[slot].append(p)
	_n[slot].append(n)
	_c[slot].append(col)
	return _v[slot].size() - 1


## Flat or smooth triangle; vertices a,b,c with outward normal hint nrm (ZERO = geometric, either winding).
func tri(slot: int, a: Vector3, b: Vector3, c: Vector3, col: Color = Color.WHITE, nrm: Vector3 = Vector3.ZERO) -> void:
	var g: Vector3 = (b - a).cross(c - a)
	if g.length_squared() < 1e-12:
		return
	var face_n: Vector3 = g.normalized()
	if nrm == Vector3.ZERO:
		nrm = face_n
	if face_n.dot(nrm) > 0.0: # Godot front face is clockwise: geometric normal must oppose the outward one
		var t: Vector3 = b
		b = c
		c = t
	var ia: int = _vert(slot, a, nrm, col)
	var ib: int = _vert(slot, b, nrm, col)
	var ic: int = _vert(slot, c, nrm, col)
	_i[slot].append_array([ia, ib, ic])


func tri_n(slot: int, a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3, ca: Color, cb: Color, cc: Color) -> void:
	var g: Vector3 = (b - a).cross(c - a)
	if g.length_squared() < 1e-12:
		return
	if g.normalized().dot(na + nb + nc) > 0.0:
		var t: Vector3 = b
		b = c
		c = t
		t = nb
		nb = nc
		nc = t
		var tc: Color = cb
		cb = cc
		cc = tc
	var ia: int = _vert(slot, a, na, ca)
	var ib: int = _vert(slot, b, nb, cb)
	var ic: int = _vert(slot, c, nc, cc)
	_i[slot].append_array([ia, ib, ic])


func quad(slot: int, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color = Color.WHITE, nrm: Vector3 = Vector3.ZERO) -> void:
	if nrm == Vector3.ZERO:
		nrm = (b - a).cross(d - a).normalized()
	tri(slot, a, b, c, col, nrm)
	tri(slot, a, c, d, col, nrm)


## Box centred at `center` (local to xf) with half-size h; bevel > 0 chamfers all 12 edges.
func box(slot: int, center: Vector3, size: Vector3, bevel: float = 0.0, col: Color = Color.WHITE, xf: Transform3D = Transform3D.IDENTITY, skip_bottom: bool = false) -> void:
	var h: Vector3 = size * 0.5
	var b: float = minf(bevel, minf(h.x, minf(h.y, h.z)) * 0.95)
	var P := func(sx: float, sy: float, sz: float, ix: float, iy: float, iz: float) -> Vector3:
		# corner (sx,sy,sz in -1/+1) pulled inwards by b on the axes flagged by ix/iy/iz (0/1)
		return xf * (center + Vector3(sx * (h.x - b * ix), sy * (h.y - b * iy), sz * (h.z - b * iz)))
	var nx := xf.basis * Vector3.RIGHT
	var ny := xf.basis * Vector3.UP
	var nz := xf.basis * Vector3.BACK
	# 6 faces (inset)
	for s: float in [-1.0, 1.0]:
		quad(slot, P.call(s, -1, -1, 0, 1, 1), P.call(s, 1, -1, 0, 1, 1), P.call(s, 1, 1, 0, 1, 1), P.call(s, -1, 1, 0, 1, 1), col, nx * s)
		if not (skip_bottom and s < 0.0):
			quad(slot, P.call(-1, s, -1, 1, 0, 1), P.call(1, s, -1, 1, 0, 1), P.call(1, s, 1, 1, 0, 1), P.call(-1, s, 1, 1, 0, 1), col, ny * s)
		quad(slot, P.call(-1, -1, s, 1, 1, 0), P.call(1, -1, s, 1, 1, 0), P.call(1, 1, s, 1, 1, 0), P.call(-1, 1, s, 1, 1, 0), col, nz * s)
	if b <= 0.0:
		return
	_chamfer_edges(slot, h, b, col, xf, center)


func _chamfer_edges(slot: int, h: Vector3, b: float, col: Color, xf: Transform3D, center: Vector3) -> void:
	# 12 edge strips (45 degree) and 8 corner triangles
	for ai: int in 3:
		var ui: int = (ai + 1) % 3
		var wi: int = (ai + 2) % 3
		var len_a: float = h[ai] - b
		for su: float in [-1.0, 1.0]:
			for sw: float in [-1.0, 1.0]:
				var pa := Vector3.ZERO
				var pb := Vector3.ZERO
				pa[ui] = su * h[ui]
				pa[wi] = sw * (h[wi] - b)
				pb[ui] = su * (h[ui] - b)
				pb[wi] = sw * h[wi]
				var a0: Vector3 = pa
				a0[ai] = -len_a
				var a1: Vector3 = pa
				a1[ai] = len_a
				var b0: Vector3 = pb
				b0[ai] = -len_a
				var b1: Vector3 = pb
				b1[ai] = len_a
				var nl := Vector3.ZERO
				nl[ui] = su
				nl[wi] = sw
				quad(slot, xf * (center + a0), xf * (center + a1), xf * (center + b1), xf * (center + b0), col, (xf.basis * nl).normalized())
	var inner: Vector3 = h - Vector3(b, b, b)
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				var cx: Vector3 = xf * (center + Vector3(sx * h.x, sy * inner.y, sz * inner.z))
				var cy: Vector3 = xf * (center + Vector3(sx * inner.x, sy * h.y, sz * inner.z))
				var cz: Vector3 = xf * (center + Vector3(sx * inner.x, sy * inner.y, sz * h.z))
				tri(slot, cx, cy, cz, col, (xf.basis * Vector3(sx, sy, sz)).normalized())


## Surface of revolution around local Y. profile: Array of Vector2(radius, y) from bottom to top.
## smooth = vertex normals interpolated along the profile; otherwise hard edges.
func lathe(slot: int, profile: Array, segs: int, col: Color = Color.WHITE, xf: Transform3D = Transform3D.IDENTITY, smooth: bool = true, col_top: Color = Color(0, 0, 0, 0)) -> void:
	var rings: int = profile.size()
	var use_grad: bool = col_top.a > 0.0
	for i: int in rings - 1:
		var p0: Vector2 = profile[i]
		var p1: Vector2 = profile[i + 1]
		var t: Vector2 = p1 - p0
		var prof_n: Vector2 = Vector2(t.y, -t.x).normalized() # outward (r, y) normal
		var n0: Vector2 = prof_n
		var n1: Vector2 = prof_n
		if smooth:
			if i > 0:
				var tp: Vector2 = p0 - (profile[i - 1] as Vector2)
				n0 = (prof_n + Vector2(tp.y, -tp.x).normalized()).normalized()
			if i + 2 < rings:
				var tn: Vector2 = (profile[i + 2] as Vector2) - p1
				n1 = (prof_n + Vector2(tn.y, -tn.x).normalized()).normalized()
		var c0: Color = col.lerp(col_top, float(i) / (rings - 1)) if use_grad else col
		var c1: Color = col.lerp(col_top, float(i + 1) / (rings - 1)) if use_grad else col
		for s: int in segs:
			var a0: float = TAU * float(s) / segs
			var a1: float = TAU * float(s + 1) / segs
			var d0 := Vector3(cos(a0), 0, sin(a0))
			var d1 := Vector3(cos(a1), 0, sin(a1))
			var v00: Vector3 = d0 * p0.x + Vector3(0, p0.y, 0)
			var v10: Vector3 = d1 * p0.x + Vector3(0, p0.y, 0)
			var v01: Vector3 = d0 * p1.x + Vector3(0, p1.y, 0)
			var v11: Vector3 = d1 * p1.x + Vector3(0, p1.y, 0)
			var nm00: Vector3 = d0 * n0.x + Vector3(0, n0.y, 0)
			var nm10: Vector3 = d1 * n0.x + Vector3(0, n0.y, 0)
			var nm01: Vector3 = d0 * n1.x + Vector3(0, n1.y, 0)
			var nm11: Vector3 = d1 * n1.x + Vector3(0, n1.y, 0)
			if not smooth:
				var fl: Vector3 = (d0 + d1).normalized() * prof_n.x + Vector3(0, prof_n.y, 0)
				nm00 = fl
				nm10 = fl
				nm01 = fl
				nm11 = fl
			var bs: Basis = xf.basis
			if p0.x > 0.0001:
				tri_n(slot, xf * v00, xf * v10, xf * v11, bs * nm00, bs * nm10, bs * nm11, c0, c0, c1)
			if p1.x > 0.0001:
				tri_n(slot, xf * v00, xf * v11, xf * v01, bs * nm00, bs * nm11, bs * nm01, c0, c1, c1)


func cyl(slot: int, radius: float, height: float, segs: int = 12, col: Color = Color.WHITE, xf: Transform3D = Transform3D.IDENTITY, bevel: float = 0.0, caps: bool = true) -> void:
	var b: float = minf(bevel, minf(radius, height * 0.5) * 0.9)
	var prof: Array = []
	if caps:
		prof.append(Vector2(0, 0))
	if b > 0.0:
		prof.append(Vector2(radius - b, 0))
		prof.append(Vector2(radius, b))
		prof.append(Vector2(radius, height - b))
		prof.append(Vector2(radius - b, height))
	else:
		prof.append(Vector2(radius, 0))
		prof.append(Vector2(radius, height))
	if caps:
		prof.append(Vector2(0, height))
	lathe(slot, prof, segs, col, xf, b > 0.0 and false)


## Lumpy sphere (tree canopy blobs). noise_amt is relative radius variation. Colour shades from col_lo (bottom) to col_hi.
func blob(slot: int, center: Vector3, radius: Vector3, seed_v: float, noise_amt: float, col_lo: Color, col_hi: Color, rings: int = 7, segs: int = 11) -> void:
	var grid: Array = []
	for r: int in rings + 1:
		var phi: float = PI * float(r) / rings
		var row: Array = []
		for s: int in segs:
			var th: float = TAU * float(s) / segs
			var dir := Vector3(sin(phi) * cos(th), cos(phi), sin(phi) * sin(th))
			var nz: float = sin(dir.x * 3.1 + seed_v) * sin(dir.y * 2.7 + seed_v * 1.7) * sin(dir.z * 3.3 + seed_v * 0.6)
			var rad: float = 1.0 + noise_amt * (nz + 0.5 * sin(dir.y * 6.0 + dir.x * 4.0 + seed_v * 2.3))
			row.append([center + Vector3(dir.x * radius.x, dir.y * radius.y, dir.z * radius.z) * rad, dir])
		grid.append(row)
	for r: int in rings:
		for s: int in segs:
			var s2: int = (s + 1) % segs
			var a: Array = grid[r][s]
			var b: Array = grid[r][s2]
			var c: Array = grid[r + 1][s2]
			var d: Array = grid[r + 1][s]
			var ja: float = 0.12 * sin(a[0].x * 7.3 + a[0].z * 5.1 + seed_v * 3.0)
			var jb: float = 0.12 * sin(d[0].x * 7.3 + d[0].z * 5.1 + seed_v * 3.0)
			var ca: Color = col_lo.lerp(col_hi, clampf((a[1].y * 0.5 + 0.5) + ja, 0.0, 1.0))
			var cb: Color = col_lo.lerp(col_hi, clampf((d[1].y * 0.5 + 0.5) + jb, 0.0, 1.0))
			if r > 0:
				tri_n(slot, a[0], b[0], c[0], a[1], b[1], c[1], ca, ca, cb)
			if r < rings - 1:
				tri_n(slot, a[0], c[0], d[0], a[1], c[1], d[1], ca, cb, cb)


## Frustum (box whose top rectangle is smaller / shifted), bottom at y=0 of `center`, for cabins and roofs.
func frustum(slot: int, center: Vector3, bottom: Vector2, top: Vector2, height: float, top_shift_x: float = 0.0, col: Color = Color.WHITE) -> void:
	var b: Array[Vector3] = [Vector3(-bottom.x, 0, -bottom.y) * 0.5, Vector3(bottom.x, 0, -bottom.y) * 0.5,
		Vector3(bottom.x, 0, bottom.y) * 0.5, Vector3(-bottom.x, 0, bottom.y) * 0.5]
	var t: Array[Vector3] = [Vector3(-top.x, 0, -top.y) * 0.5, Vector3(top.x, 0, -top.y) * 0.5,
		Vector3(top.x, 0, top.y) * 0.5, Vector3(-top.x, 0, top.y) * 0.5]
	for i: int in 4:
		b[i] += center
		t[i] += center + Vector3(top_shift_x, height, 0)
	for i: int in 4:
		var j: int = (i + 1) % 4
		var mid: Vector3 = (b[i] + b[j] + t[i] + t[j]) * 0.25 - (center + Vector3(top_shift_x * 0.5, height * 0.5, 0))
		quad(slot, b[i], b[j], t[j], t[i], col, mid.normalized())
	quad(slot, t[0], t[1], t[2], t[3], col, Vector3.UP)


## Tube along a polyline (ropes, pipes, rails). Radius r, `segs` sides.
func tube(slot: int, pts: Array, r: float, segs: int = 6, col: Color = Color.WHITE, xf: Transform3D = Transform3D.IDENTITY) -> void:
	var n: int = pts.size()
	var rings: Array = []
	for i: int in n:
		var p: Vector3 = pts[i]
		var dir: Vector3 = ((pts[mini(i + 1, n - 1)] as Vector3) - (pts[maxi(i - 1, 0)] as Vector3)).normalized()
		var ref: Vector3 = Vector3.UP if absf(dir.y) < 0.9 else Vector3.RIGHT
		var u: Vector3 = dir.cross(ref).normalized()
		var v: Vector3 = dir.cross(u).normalized()
		var ring: Array = []
		for s: int in segs:
			var a: float = TAU * float(s) / segs
			var off: Vector3 = u * cos(a) + v * sin(a)
			ring.append([xf * (p + off * r), (xf.basis * off).normalized()])
		rings.append(ring)
	for i: int in n - 1:
		for s: int in segs:
			var s2: int = (s + 1) % segs
			var a: Array = rings[i][s]
			var b: Array = rings[i][s2]
			var c: Array = rings[i + 1][s2]
			var d: Array = rings[i + 1][s]
			tri_n(slot, a[0], b[0], c[0], a[1], b[1], c[1], col, col, col)
			tri_n(slot, a[0], c[0], d[0], a[1], c[1], d[1], col, col, col)


## Torus around local Z (a ring standing up, like a vault wheel): major radius R, minor r.
func torus(slot: int, big_r: float, small_r: float, major_segs: int = 24, minor_segs: int = 8, col: Color = Color.WHITE, xf: Transform3D = Transform3D.IDENTITY) -> void:
	var pts: Array = []
	for i: int in major_segs + 1:
		var a: float = TAU * float(i) / major_segs
		pts.append(Vector3(cos(a) * big_r, sin(a) * big_r, 0))
	tube(slot, pts, small_r, minor_segs, col, xf)


func build(materials: Array = []) -> ArrayMesh:
	var mesh: ArrayMesh = ArrayMesh.new()
	for s: int in _v.size():
		if _i[s].is_empty():
			continue
		var arr: Array = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = _v[s]
		arr[Mesh.ARRAY_NORMAL] = _n[s]
		arr[Mesh.ARRAY_COLOR] = _c[s]
		arr[Mesh.ARRAY_INDEX] = _i[s]
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		if s < materials.size() and materials[s] != null:
			mesh.surface_set_material(mesh.get_surface_count() - 1, materials[s])
	return mesh
