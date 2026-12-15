class_name PropBatcher
extends RefCounted
## Static batching for decor: bakes many prop instances into a few chunk meshes (one surface per material per chunk),
## so a room full of frames, benches and plants costs a handful of draw calls instead of one per prop and surface.

const CHUNK: float = 24.0

var _acc: Dictionary = {} ## chunk key -> {material instance id -> {mat, v, n, c, i}}
var count: int = 0


func add(kind: String, variant: int, xf: Transform3D) -> void:
	DecorCollision.note(kind, variant, xf) # collision is recorded in every mode, meshes only when the art is on
	if not DecorCollision.visuals:
		return
	var mesh: ArrayMesh = PropFactory.mesh(kind, variant)
	add_mesh(mesh, xf)


func add_mesh(mesh: ArrayMesh, xf: Transform3D) -> void:
	var ck: Vector3i = Vector3i(floori(xf.origin.x / CHUNK), floori(xf.origin.y / 8.0), floori(xf.origin.z / CHUNK))
	if not _acc.has(ck):
		_acc[ck] = {}
	var chunk: Dictionary = _acc[ck]
	var nb: Basis = xf.basis.inverse().transposed()
	for s: int in mesh.get_surface_count():
		var mat: Material = mesh.surface_get_material(s)
		var key: int = mat.get_instance_id() if mat != null else 0
		if not chunk.has(key):
			chunk[key] = {"mat": mat, "v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "u": PackedVector2Array(), "i": PackedInt32Array()}
		var d: Dictionary = chunk[key]
		var arr: Array = mesh.surface_get_arrays(s)
		var src_v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var src_n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var src_c: PackedColorArray = arr[Mesh.ARRAY_COLOR]
		var src_i: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var src_u: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV] if arr[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
		if src_u.size() != src_v.size():
			src_u.resize(src_v.size())
		var base: int = (d["v"] as PackedVector3Array).size()
		var dv: PackedVector3Array = d["v"]
		var dn: PackedVector3Array = d["n"]
		var dc: PackedColorArray = d["c"]
		var di: PackedInt32Array = d["i"]
		for j: int in src_v.size():
			dv.append(xf * src_v[j])
			dn.append((nb * src_n[j]).normalized())
		dc.append_array(src_c)
		var du: PackedVector2Array = d["u"]
		du.append_array(src_u)
		d["u"] = du
		for idx: int in src_i:
			di.append(base + idx)
		d["v"] = dv
		d["n"] = dn
		d["c"] = dc
		d["i"] = di
	count += 1


func build(parent: Node3D, node_name: String, shadows: bool = true, vis_end: float = 0.0) -> void:
	var out: Node3D = Node3D.new()
	out.name = node_name
	parent.add_child(out)
	for ck: Vector3i in _acc:
		var mesh: ArrayMesh = ArrayMesh.new()
		for key: int in _acc[ck]:
			var d: Dictionary = _acc[ck][key]
			var arr: Array = []
			arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = d["v"]
			arr[Mesh.ARRAY_NORMAL] = d["n"]
			arr[Mesh.ARRAY_COLOR] = d["c"]
			arr[Mesh.ARRAY_TEX_UV] = d["u"]
			arr[Mesh.ARRAY_INDEX] = d["i"]
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			if d["mat"] != null:
				mesh.surface_set_material(mesh.get_surface_count() - 1, d["mat"])
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.name = "Batch_%d_%d_%d" % [ck.x, ck.y, ck.z]
		mi.mesh = mesh
		if not shadows:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if vis_end > 0.0:
			mi.visibility_range_end = vis_end
		out.add_child(mi)
	_acc.clear()
