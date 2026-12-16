class_name CeilingDresser
extends RefCounted
## Ceiling dressing for the museum rooms: a coffered grid (beams with brass fillets, recessed emissive light panels),
## a stepped cornice with a glowing cove strip, long recessed light strips for the steel rooms, and the skylight frame.
## One mesh per call (materials = surfaces), shadows off, visibility range as a safety net. Decor only: no collision.
## Slots: 0 beam / body, 1 brass trim, 2 light, 3 dark panel.


## Coffered ceilings: `items` = [{rect: Rect2 (x/z), y: float (ceiling height), hole: Rect2 (optional opening), cornice: bool}],
## all baked into one mesh. Cells are about `cell` metres.
static func coffers(parent: Node3D, node_name: String, items: Array, cell: float, mats: Array, vis_end: float = 90.0) -> MeshInstance3D:
	var k: MeshKit = MeshKit.new(4)
	for it: Dictionary in items:
		var rect: Rect2 = it["rect"]
		var y: float = it["y"]
		var hole: Rect2 = it.get("hole", Rect2())
		var nx: int = maxi(int(round(rect.size.x / cell)), 1)
		var nz: int = maxi(int(round(rect.size.y / cell)), 1)
		var cx: float = rect.size.x / nx
		var cz: float = rect.size.y / nz
		var bw: float = 0.36
		var bh: float = 0.3
		for i: int in range(1, nx):
			_beam_z(k, rect.position.x + i * cx, rect, y, bw, bh, hole)
		for j: int in range(1, nz):
			_beam_x(k, rect.position.y + j * cz, rect, y, bw, bh, hole)
		# coffer insets: brass rim, dark recess, emissive light panel (large in a checker, small in the rest)
		for i: int in nx:
			for j: int in nz:
				var c: Vector3 = Vector3(rect.position.x + (i + 0.5) * cx, y, rect.position.y + (j + 0.5) * cz)
				if hole.size.x > 0.0 and hole.grow(0.2).has_point(Vector2(c.x, c.z)):
					continue
				var lw: float = cx - bw - 0.5
				var ld: float = cz - bw - 0.5
				# recess floor, then two stepped mouldings (ovolo + egg-and-dart band) so every coffer shows inner shadow
				k.box(3, c + Vector3(0, 0.06, 0), Vector3(cx - bw - 0.1, 0.04, cz - bw - 0.1), 0.0)
				k.box(0, c + Vector3(0, -0.04, 0), Vector3(cx - bw - 0.06, 0.1, cz - bw - 0.06), 0.015)
				k.box(3, c + Vector3(0, -0.04, 0), Vector3(cx - bw - 0.22, 0.12, cz - bw - 0.22), 0.0)
				k.box(1, c + Vector3(0, -0.09, 0), Vector3(cx - bw - 0.14, 0.025, cz - bw - 0.14), 0.0)
				k.box(0, c + Vector3(0, -0.14, 0), Vector3(cx - bw - 0.3, 0.06, cz - bw - 0.3), 0.01)
				# light panels in only one coffer in four (bright pools with dark between)
				if i % 2 == 0 and j % 2 == 0:
					k.box(2, c + Vector3(0, 0.0, 0), Vector3(lw * 0.5, 0.02, ld * 0.5), 0.0)
		if it.get("cornice", true):
			_cornice(k, rect, y)
	return _finish(parent, node_name, k, mats, vis_end)


## Row(s) of long recessed light strips for steel rooms (laser hall, vault) plus ring beams between them.
static func strips(parent: Node3D, node_name: String, rect: Rect2, y: float, along_x: bool, count: int, mats: Array, vis_end: float = 90.0) -> MeshInstance3D:
	var k: MeshKit = MeshKit.new(4)
	for i: int in count:
		var t: float = (i + 0.5) / count
		if along_x:
			var z: float = rect.position.y + t * rect.size.y
			k.box(2, Vector3(rect.get_center().x, y - 0.06, z), Vector3(rect.size.x - 1.6, 0.04, 0.4), 0.0)
			k.box(1, Vector3(rect.get_center().x, y - 0.04, z), Vector3(rect.size.x - 1.4, 0.03, 0.55), 0.0)
		else:
			var x: float = rect.position.x + t * rect.size.x
			k.box(2, Vector3(x, y - 0.06, rect.get_center().y), Vector3(0.4, 0.04, rect.size.y - 1.6), 0.0)
			k.box(1, Vector3(x, y - 0.04, rect.get_center().y), Vector3(0.55, 0.03, rect.size.y - 1.4), 0.0)
		# ring beams between the strips
		var tb: float = float(i) / count
		if i > 0:
			if along_x:
				k.box(0, Vector3(rect.get_center().x, y - 0.14, rect.position.y + tb * rect.size.y), Vector3(rect.size.x, 0.28, 0.3), 0.02)
			else:
				k.box(0, Vector3(rect.position.x + tb * rect.size.x, y - 0.14, rect.get_center().y), Vector3(0.3, 0.28, rect.size.y), 0.02)
	_cornice(k, rect, y)
	return _finish(parent, node_name, k, mats, vis_end)


## Skylight frame: perimeter beam and mullions every ~2 m across the opening at height `y`.
static func skylight_frame(parent: Node3D, node_name: String, hole: Rect2, y: float, mats: Array) -> MeshInstance3D:
	var k: MeshKit = MeshKit.new(4)
	var c: Vector2 = hole.get_center()
	# perimeter
	k.box(0, Vector3(c.x, y, hole.position.y), Vector3(hole.size.x + 0.5, 0.5, 0.5), 0.05)
	k.box(0, Vector3(c.x, y, hole.end.y), Vector3(hole.size.x + 0.5, 0.5, 0.5), 0.05)
	k.box(0, Vector3(hole.position.x, y, c.y), Vector3(0.5, 0.5, hole.size.y + 0.5), 0.05)
	k.box(0, Vector3(hole.end.x, y, c.y), Vector3(0.5, 0.5, hole.size.y + 0.5), 0.05)
	k.box(1, Vector3(c.x, y - 0.27, hole.position.y + 0.02), Vector3(hole.size.x, 0.05, 0.1), 0.01)
	k.box(1, Vector3(c.x, y - 0.27, hole.end.y - 0.02), Vector3(hole.size.x, 0.05, 0.1), 0.01)
	var nxm: int = int(round(hole.size.x / 2.0))
	var nzm: int = int(round(hole.size.y / 2.0))
	for i: int in range(1, nxm):
		k.box(0, Vector3(hole.position.x + i * hole.size.x / nxm, y, c.y), Vector3(0.14, 0.22, hole.size.y), 0.02)
	for j: int in range(1, nzm):
		k.box(0, Vector3(c.x, y, hole.position.y + j * hole.size.y / nzm), Vector3(hole.size.x, 0.22, 0.14), 0.02)
	# brass finials where the bars cross
	for i: int in range(1, nxm):
		for j: int in range(1, nzm):
			k.box(1, Vector3(hole.position.x + i * hole.size.x / nxm, y + 0.0, hole.position.y + j * hole.size.y / nzm), Vector3(0.24, 0.26, 0.24), 0.03)
	return _finish(parent, node_name, k, mats, 120.0)


static func _beam_z(k: MeshKit, x: float, rect: Rect2, y: float, bw: float, bh: float, hole: Rect2) -> void:
	for seg: Vector2 in _segments(rect.position.y, rect.end.y, x, hole, true):
		var len: float = seg.y - seg.x
		if len < 0.2:
			continue
		var zc: float = (seg.x + seg.y) * 0.5
		k.box(0, Vector3(x, y - bh * 0.5, zc), Vector3(bw, bh, len), 0.03)
		k.box(1, Vector3(x, y - bh - 0.005, zc), Vector3(bw * 0.55, 0.025, len), 0.0)


static func _beam_x(k: MeshKit, z: float, rect: Rect2, y: float, bw: float, bh: float, hole: Rect2) -> void:
	for seg: Vector2 in _segments(rect.position.x, rect.end.x, z, hole, false):
		var len: float = seg.y - seg.x
		if len < 0.2:
			continue
		var xc: float = (seg.x + seg.y) * 0.5
		k.box(0, Vector3(xc, y - bh * 0.5, z), Vector3(len, bh, bw), 0.03)
		k.box(1, Vector3(xc, y - bh - 0.005, z), Vector3(len, 0.025, bw * 0.55), 0.0)


## Spans [a,b] along a line at `fixed` that avoid the hole rectangle (`along_z`: the line runs along z at x = fixed).
static func _segments(a: float, b: float, fixed: float, hole: Rect2, along_z: bool) -> Array[Vector2]:
	var out: Array[Vector2] = []
	if hole.size.x <= 0.0:
		out.append(Vector2(a, b))
		return out
	var h0: float = hole.position.y if along_z else hole.position.x
	var h1: float = hole.end.y if along_z else hole.end.x
	var f0: float = hole.position.x if along_z else hole.position.y
	var f1: float = hole.end.x if along_z else hole.end.y
	if fixed > f0 - 0.2 and fixed < f1 + 0.2:
		if h0 > a:
			out.append(Vector2(a, h0 - 0.2))
		if h1 < b:
			out.append(Vector2(h1 + 0.2, b))
	else:
		out.append(Vector2(a, b))
	return out


## Stepped cornice round the rectangle with an emissive cove strip tucked into the step.
static func _cornice(k: MeshKit, rect: Rect2, y: float) -> void:
	var x0: float = rect.position.x
	var x1: float = rect.end.x
	var z0: float = rect.position.y
	var z1: float = rect.end.y
	for side: int in 4:
		var horizontal: bool = side < 2
		var len: float = rect.size.x if horizontal else rect.size.y
		var cpos: Vector3
		var sz1: Vector3
		var sz2: Vector3
		var cove: Vector3
		var inset: float = 0.0
		match side:
			0: cpos = Vector3((x0 + x1) * 0.5, y, z0)
			1: cpos = Vector3((x0 + x1) * 0.5, y, z1)
			2: cpos = Vector3(x0, y, (z0 + z1) * 0.5)
			3: cpos = Vector3(x1, y, (z0 + z1) * 0.5)
		var into: float = 1.0 if side in [0, 2] else -1.0
		if horizontal:
			sz1 = Vector3(len, 0.22, 0.34)
			sz2 = Vector3(len, 0.12, 0.62)
			cove = Vector3(len - 0.8, 0.04, 0.05)
			k.box(0, cpos + Vector3(0, -0.11, into * 0.17), sz1, 0.02)
			k.box(1, cpos + Vector3(0, -0.24, into * 0.33), Vector3(len, 0.03, 0.06), 0.0)
			k.box(0, cpos + Vector3(0, -0.06, into * 0.31), sz2, 0.02)
			k.box(2, cpos + Vector3(0, -0.15, into * 0.37), cove, 0.0)
		else:
			sz1 = Vector3(0.34, 0.22, len)
			sz2 = Vector3(0.62, 0.12, len)
			cove = Vector3(0.05, 0.04, len - 0.8)
			k.box(0, cpos + Vector3(into * 0.17, -0.11, 0), sz1, 0.02)
			k.box(1, cpos + Vector3(into * 0.33, -0.24, 0), Vector3(0.06, 0.03, len), 0.0)
			k.box(0, cpos + Vector3(into * 0.31, -0.06, 0), sz2, 0.02)
			k.box(2, cpos + Vector3(into * 0.37, -0.15, 0), cove, 0.0)


static func _finish(parent: Node3D, node_name: String, k: MeshKit, mats: Array, vis_end: float) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = k.build(mats)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = vis_end
	parent.add_child(mi)
	return mi
