class_name SurfaceDresser
extends RefCounted
## Re-skins the gray-box. Static axis-aligned boxes (floors, walls, lintels...) have their BoxMesh replaced by merged
## chunk meshes: every face is classified (floor / wall inside a given room / facade / ceiling) by the level profile and
## gets a material from ArtMats, walls get a wood dado, brass chair rail and cornice. Collision is NOT touched.
## Bodies that other code frees or hides (collapse floors, gates, statue parts, props) keep their own mesh and only get a
## material_override. Profiles (dress_profiles.gd) implement:
##   wall_style(probe: Vector3, n: Vector3, body: StaticBody3D, y0: float) -> Dictionary {key, mat, dado, rail, crown}
##   top_mat(body, probe) -> String, ceiling_mat(body, probe) -> String
##   keep_mat(body) -> String ("" = merge this body)

const CHUNK_XZ: float = 40.0
const CHUNK_Y: float = 6.5
const SEG: float = 2.0

var profile: RefCounted
var _acc: Dictionary = {} ## chunk key -> {mat name -> {v, n, i}}
var merged_bodies: int = 0


func _init(p: RefCounted) -> void:
	profile = p


## Dress every StaticBody3D child (recursively) of `roots`. Returns the root node of merged meshes.
func run(bodies: Array[StaticBody3D], parent: Node3D) -> Node3D:
	ArchKit.begin()
	for body: StaticBody3D in bodies:
		var mi: MeshInstance3D = _first_mesh(body)
		if mi == null:
			continue
		var keep: String = profile.keep_mat(body)
		if keep == "=":
			continue
		var bm: BoxMesh = mi.mesh as BoxMesh
		if keep != "" or bm == null or not _axis_aligned(body):
			var mname: String = keep if keep != "" else profile.fallback_mat(body, mi)
			if mname != "" and mname != "=":
				mi.material_override = ArtMats.get_mat(mname) if not mname.begins_with("#") else ArtMats.paint(Color(mname))
			continue
		_merge_box(body, mi, bm)
		mi.queue_free()
		merged_bodies += 1
	ArchKit.finish(self)
	var out: Node3D = Node3D.new()
	out.name = "ArtGeometry"
	parent.add_child(out)
	for ck: Vector3i in _acc:
		var chunk: Dictionary = _acc[ck]
		var mesh: ArrayMesh = ArrayMesh.new()
		for mat_name: String in chunk:
			var d: Dictionary = chunk[mat_name]
			var arr: Array = []
			arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = d["v"]
			arr[Mesh.ARRAY_NORMAL] = d["n"]
			arr[Mesh.ARRAY_INDEX] = d["i"]
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			mesh.surface_set_material(mesh.get_surface_count() - 1, ArtMats.get_mat(mat_name))
		var inst: MeshInstance3D = MeshInstance3D.new()
		inst.name = "Chunk_%d_%d_%d" % [ck.x, ck.y, ck.z]
		inst.mesh = mesh
		out.add_child(inst)
	_acc.clear()
	return out


func _first_mesh(body: Node) -> MeshInstance3D:
	for c: Node in body.get_children():
		if c is MeshInstance3D:
			return c
	return null


func _axis_aligned(body: Node3D) -> bool:
	var b: Basis = body.global_transform.basis
	return b.x.is_equal_approx(Vector3.RIGHT) and b.y.is_equal_approx(Vector3.UP) and b.z.is_equal_approx(Vector3.BACK)


# --- emission ----------------------------------------------------------------

func _bucket(c: Vector3, mat_name: String) -> Dictionary:
	var ck: Vector3i = Vector3i(floori(c.x / CHUNK_XZ), floori(c.y / CHUNK_Y), floori(c.z / CHUNK_XZ))
	if not _acc.has(ck):
		_acc[ck] = {}
	var chunk: Dictionary = _acc[ck]
	if not chunk.has(mat_name):
		chunk[mat_name] = {"v": PackedVector3Array(), "n": PackedVector3Array(), "i": PackedInt32Array()}
	return chunk[mat_name]


## Quad a,b,c,d (any winding) with outward normal n.
func _quad(mat_name: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
	var bk: Dictionary = _bucket((a + c) * 0.5, mat_name)
	var v: PackedVector3Array = bk["v"]
	var base: int = v.size()
	if (b - a).cross(c - a).dot(n) > 0.0: # Godot front faces are clockwise
		var t: Vector3 = b
		b = d
		d = t
	v.append_array([a, b, c, d])
	var nn: PackedVector3Array = bk["n"]
	nn.append_array([n, n, n, n])
	var idx: PackedInt32Array = bk["i"]
	idx.append_array([base, base + 1, base + 2, base, base + 2, base + 3])
	bk["v"] = v
	bk["n"] = nn
	bk["i"] = idx


## Thin box shell standing on a wall face: front, top, bottom and the two ends. `out` is the wall's outward normal,
## `t` the horizontal tangent, [t0,t1] along the wall, [y0,y1] in height, depth in metres.
func _relief(mat_name: String, origin: Vector3, out: Vector3, t: Vector3, t0: float, t1: float, y0: float, y1: float, depth: float, with_bottom: bool = true) -> void:
	var o: Vector3 = origin + out * depth
	var p00: Vector3 = o + t * t0 + Vector3(0, y0, 0)
	var p10: Vector3 = o + t * t1 + Vector3(0, y0, 0)
	var p11: Vector3 = o + t * t1 + Vector3(0, y1, 0)
	var p01: Vector3 = o + t * t0 + Vector3(0, y1, 0)
	_quad(mat_name, p00, p10, p11, p01, out)
	_quad(mat_name, p01, p11, p11 - out * depth, p01 - out * depth, Vector3.UP)
	if with_bottom:
		_quad(mat_name, p00, p10, p10 - out * depth, p00 - out * depth, Vector3.DOWN)
	_quad(mat_name, p10, p10 - out * depth, p11 - out * depth, p11, t)
	_quad(mat_name, p00, p00 - out * depth, p01 - out * depth, p01, -t)


func _merge_box(body: StaticBody3D, mi: MeshInstance3D, bm: BoxMesh) -> void:
	var c: Vector3 = body.global_position + mi.position
	var h: Vector3 = bm.size * 0.5
	var mn: Vector3 = c - h
	var mx: Vector3 = c + h
	# Vertical faces: +x, -x, +z, -z
	for f: int in 4:
		var n: Vector3 = [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD][f]
		var t: Vector3 = Vector3.BACK if absf(n.x) > 0.5 else Vector3.RIGHT
		var plane: Vector3 = Vector3(mx.x if n.x > 0.5 else (mn.x if n.x < -0.5 else 0.0), 0.0, mx.z if n.z > 0.5 else (mn.z if n.z < -0.5 else 0.0))
		var t_min: float = mn.z if t == Vector3.BACK else mn.x
		var t_max: float = mx.z if t == Vector3.BACK else mx.x
		var origin: Vector3 = plane
		if t == Vector3.BACK:
			origin.z = 0.0
		else:
			origin.x = 0.0
		# segment boundaries on the 2 m grid
		var cuts: Array[float] = [t_min]
		var s: float = (floorf(t_min / SEG) + 1.0) * SEG
		while s < t_max - 0.01:
			cuts.append(s)
			s += SEG
		cuts.append(t_max)
		var styles: Array[Dictionary] = []
		for k: int in cuts.size() - 1:
			var tm: float = (cuts[k] + cuts[k + 1]) * 0.5
			var probe: Vector3 = origin + t * tm + n * 0.3
			probe.y = mn.y + minf(1.0, bm.size.y * 0.5)
			styles.append(profile.wall_style(probe, n, body, mn.y))
		if styles.size() > 0 and styles[0].get("arch", false):
			ArchKit.note_face(n, origin, t, t_min, t_max, mn.y, mx.y)
		var k: int = 0
		while k < styles.size():
			var j: int = k
			while j + 1 < styles.size() and styles[j + 1]["key"] == styles[k]["key"]:
				j += 1
			var st: Dictionary = styles[k]
			var t0: float = cuts[k]
			var t1: float = cuts[j + 1]
			var p00: Vector3 = origin + t * t0 + Vector3(0, mn.y, 0)
			var p10: Vector3 = origin + t * t1 + Vector3(0, mn.y, 0)
			var p11: Vector3 = origin + t * t1 + Vector3(0, mx.y, 0)
			var p01: Vector3 = origin + t * t0 + Vector3(0, mx.y, 0)
			_quad(st["mat"], p00, p10, p11, p01, n)
			var hgt: float = mx.y - mn.y
			if st.get("arch", false):
				ArchKit.dress_run(self, st, origin, n, t, t0, t1, mn.y, mx.y)
			else:
				if st.get("dado", "") != "" and hgt > 2.0:
					_relief(st["dado"], origin, n, t, t0, t1, mn.y, mn.y + 1.1, 0.035, false)
					_relief("brass", origin, n, t, t0, t1, mn.y + 1.1, mn.y + 1.2, 0.07)
				if st.get("crown", "") != "" and hgt > 4.0:
					_relief(st["crown"], origin, n, t, t0, t1, mx.y - 0.25, mx.y, 0.12, true)
					_relief("brass", origin, n, t, t0, t1, mx.y - 0.3, mx.y - 0.25, 0.13)
			k = j + 1
	# Top face
	var top_probe: Vector3 = Vector3(c.x, mx.y + 0.3, c.z)
	var top_name: String = profile.top_mat(body, top_probe)
	if top_name != "-":
		_quad(top_name, Vector3(mn.x, mx.y, mn.z), Vector3(mn.x, mx.y, mx.z), Vector3(mx.x, mx.y, mx.z), Vector3(mx.x, mx.y, mn.z), Vector3.UP)
	# Bottom (ceilings): only where a player can see it
	if mn.y >= 2.5:
		var x0: float = mn.x
		while x0 < mx.x - 0.01:
			var x1: float = minf((floorf(x0 / SEG) + 1.0) * SEG, mx.x)
			var z0: float = mn.z
			while z0 < mx.z - 0.01:
				var z1: float = minf((floorf(z0 / SEG) + 1.0) * SEG, mx.z)
				var pr: Vector3 = Vector3((x0 + x1) * 0.5, mn.y - 0.3, (z0 + z1) * 0.5)
				_quad(profile.ceiling_mat(body, pr), Vector3(x0, mn.y, z0), Vector3(x1, mn.y, z0), Vector3(x1, mn.y, z1), Vector3(x0, mn.y, z1), Vector3.DOWN)
				z0 = z1
			x0 = x1
