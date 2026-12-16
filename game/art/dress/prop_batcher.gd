class_name PropBatcher
extends RefCounted
## Static batching for decor: bakes many prop instances into a few chunk meshes (one surface per material per chunk),
## so a room full of frames, benches and plants costs a handful of draw calls instead of one per prop and surface.

const CHUNK: float = 24.0
const STREET_Z0: float = 39.0 ## street band (north kerb of the museum frontage to the shop row)
const STREET_Z1: float = 58.0
const STREET_X_PAD: float = 10.0
const STREET_CHUNK: float = 100.0

## kind -> Vector3(length along local X, width along local Z, strength): soft contact shadow under the prop
const AO_SIZES: Dictionary = {
	"car": Vector3(5.6, 2.7, 0.75), "laundry_van": Vector3(6.0, 2.9, 0.75), "bench": Vector3(2.4, 1.2, 0.5),
	"trash_bin": Vector3(1.1, 1.1, 0.55), "hydrant": Vector3(0.9, 0.9, 0.5), "bollard": Vector3(0.6, 0.6, 0.45),
	"museum_bench": Vector3(2.5, 1.2, 0.5), "display_case": Vector3(1.9, 1.9, 0.6), "plinth": Vector3(1.6, 1.6, 0.5),
	"potted_plant": Vector3(1.3, 1.3, 0.5), "stanchion": Vector3(0.7, 0.7, 0.4), "statue": Vector3(5.0, 5.0, 0.6),
	"cone": Vector3(0.6, 0.6, 0.4),
}
var _acc: Dictionary = {} ## chunk key -> {material instance id -> {mat, v, n, c, i}}
var count: int = 0


func add(kind: String, variant: int, xf: Transform3D) -> void:
	DecorCollision.note(kind, variant, xf) # collision is recorded in every mode, meshes only when the art is on
	if not DecorCollision.visuals:
		return
	var mesh: ArrayMesh = PropFactory.mesh(kind, variant)
	add_mesh(mesh, xf)
	if AO_SIZES.has(kind):
		var sz: Vector3 = AO_SIZES[kind]
		var sc: float = xf.basis.get_scale().x
		var yaw: float = atan2(-xf.basis.z.x, xf.basis.z.z) if kind == "car" or kind == "laundry_van" else atan2(-xf.basis.x.z, xf.basis.x.x)
		# cars and vans are modelled along +X, everything else along +X as well: the yaw of the local X axis in the xz plane
		yaw = atan2(-xf.basis.x.z, xf.basis.x.x)
		DecalKit.ao_blob(Vector3(xf.origin.x, StreetDresser.ground_y(xf.origin), xf.origin.z), Vector2(sz.x, sz.y) * sc, yaw, sz.z)


func add_mesh(mesh: ArrayMesh, xf: Transform3D) -> void:
	var ck: Vector3i = Vector3i(floori(xf.origin.x / CHUNK), floori(xf.origin.y / 8.0), floori(xf.origin.z / CHUNK))
	if xf.origin.z >= STREET_Z0 and xf.origin.z < STREET_Z1 and xf.origin.x > -STREET_X_PAD:
		# Gala Street is in view all at once (and again in every shadow pass): one street-long chunk costs far fewer draws than
		# the 24 m cells that cut across it. y bucket 100 keeps it apart from the interior batches.
		ck = Vector3i(floori((xf.origin.x + STREET_X_PAD) / STREET_CHUNK), 100, 0)
	if not _acc.has(ck):
		_acc[ck] = {}
	var chunk: Dictionary = _acc[ck]
	var nb: Basis = xf.basis.inverse().transposed()
	for s: int in mesh.get_surface_count():
		var mat: Material = mesh.surface_get_material(s)
		var tint: Color = Color.WHITE
		if mat != null and String(mat.resource_name).begins_with("vpaint_"):
			# vehicle paint is one material per colour: fold them into one shared material that reads the colour from the
			# vertices, so a street of cars costs one surface for paint instead of one per colour (per shadow pass too)
			tint = (mat as StandardMaterial3D).albedo_color
			mat = shared_paint()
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
		if tint == Color.WHITE:
			dc.append_array(src_c)
		else:
			for cj: int in src_c.size():
				dc.append(src_c[cj] * tint)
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


static var _paint_mat: StandardMaterial3D


## The single car-paint material the batches use (same finish as VehicleFactory._paint, colour from the vertices).
static func shared_paint() -> StandardMaterial3D:
	if _paint_mat == null:
		_paint_mat = StandardMaterial3D.new()
		_paint_mat.vertex_color_use_as_albedo = true
		_paint_mat.vertex_color_is_srgb = true
		_paint_mat.metallic = 0.55
		_paint_mat.roughness = 0.34
		_paint_mat.clearcoat_enabled = true
		_paint_mat.clearcoat = 0.85
		_paint_mat.clearcoat_roughness = 0.08
		_paint_mat.resource_name = "vpaint_shared"
	return _paint_mat
