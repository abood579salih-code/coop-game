class_name EnvAssets
extends RefCounted
## Asset registry for the environment kit: a GPT-made .glb replaces the procedural prop of the same id as soon as it lands.
## Lookup for id `lamp`: res://assets/models/env/lamp/lamp.glb, then res://assets/models/env/<set>/lamp.glb (one folder
## level, the layout of docs/ART_DIRECTION_V2.md section 4). Beside it `lamp.meta.json` or `meta.json`:
##   {"collision": [{"center": [x,y,z], "size": [x,y,z], "rotY": 0.0}], "footstep": "metal", "tris": {...}, "bounds": ...}
## PropFactory.mesh(kind, variant) asks mesh("<kind>_<variant>") then mesh("<kind>") before building its fallback;
## DecorCollision.note() asks collision() so the collision of a swapped prop comes from the meta file, identically on every
## peer (the JSON is read headless too; only the mesh load is windowed-only).
## LODs: meshes named `<id>_LOD0/1/2` in the glb; only LOD0 (or an unsuffixed mesh) goes into the batched prop mesh.

const ROOT: String = "res://assets/models/env/"

static var _paths: Dictionary = {} ## id -> glb path ("" = none)
static var _meta: Dictionary = {}
static var _meshes: Dictionary = {}


## res://path of the glb for `id`, or "" when no asset exists yet.
static func glb_path(id: String) -> String:
	if _paths.has(id):
		return _paths[id]
	var p: String = ""
	var direct: String = ROOT + id + "/" + id + ".glb"
	if FileAccess.file_exists(direct) or ResourceLoader.exists(direct):
		p = direct
	else:
		var d: DirAccess = DirAccess.open(ROOT)
		if d != null:
			for sub: String in d.get_directories():
				var cand: String = ROOT + sub + "/" + id + ".glb"
				if FileAccess.file_exists(cand) or ResourceLoader.exists(cand):
					p = cand
					break
	_paths[id] = p
	return p


static func has(id: String) -> bool:
	return glb_path(id) != ""


## Parsed meta json of `id` ({} when missing).
static func meta(id: String) -> Dictionary:
	if _meta.has(id):
		return _meta[id]
	var out: Dictionary = {}
	var g: String = glb_path(id)
	if g != "":
		var base: String = g.get_basename()
		for cand: String in [base + ".meta.json", g.get_base_dir() + "/meta.json"]:
			if FileAccess.file_exists(cand):
				var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(cand))
				if parsed is Dictionary:
					out = parsed
					break
	_meta[id] = out
	return out


## Collision boxes from the meta file as [[Vector3 centre, Vector3 size, float rotY], ...]; [] when none (then the caller's
## own table applies). `kind`/`variant` are tried as "<kind>_<variant>" then "<kind>".
static func collision(kind: String, variant: int = 0) -> Array:
	for id: String in ["%s_%d" % [kind, variant], kind]:
		if not has(id):
			continue
		var out: Array = []
		for b: Variant in (meta(id).get("collision", []) as Array):
			if b is Dictionary and b.has("center") and b.has("size"):
				var c: Array = b["center"]
				var s: Array = b["size"]
				out.append([Vector3(c[0], c[1], c[2]), Vector3(s[0], s[1], s[2]), float(b.get("rotY", 0.0))])
		return out
	return []


static func footstep(kind: String, variant: int = 0, fallback: String = "concrete") -> String:
	for id: String in ["%s_%d" % [kind, variant], kind]:
		if has(id):
			var f: String = String(meta(id).get("footstep", ""))
			return {"wood": "wood", "metal": "metal", "soft": "soft"}.get(f, fallback)
	return fallback


## The glb flattened into one ArrayMesh (LOD0 only, node transforms baked, materials kept) or null. Windowed only.
static func mesh(id: String) -> ArrayMesh:
	if _meshes.has(id):
		return _meshes[id]
	var out: ArrayMesh = null
	var g: String = glb_path(id)
	if g != "" and DisplayServer.get_name() != "headless":
		var ps: PackedScene = load(g) as PackedScene
		if ps != null:
			var root: Node = ps.instantiate()
			out = ArrayMesh.new()
			_collect(root, Transform3D.IDENTITY, out)
			root.free()
			if out.get_surface_count() == 0:
				out = null
			else:
				out.resource_name = id
	_meshes[id] = out
	return out


static func _collect(n: Node, parent_xf: Transform3D, into: ArrayMesh) -> void:
	var xf: Transform3D = parent_xf
	if n is Node3D:
		xf = parent_xf * (n as Node3D).transform
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		var nm: String = String(n.name)
		var lod: bool = nm.contains("_LOD") and not nm.ends_with("_LOD0")
		if not lod:
			var m: Mesh = (n as MeshInstance3D).mesh
			for s: int in m.get_surface_count():
				var arr: Array = m.surface_get_arrays(s)
				var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				var nr: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] if arr[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
				var nb: Basis = xf.basis.inverse().transposed()
				for i: int in v.size():
					v[i] = xf * v[i]
				for i: int in nr.size():
					nr[i] = (nb * nr[i]).normalized()
				arr[Mesh.ARRAY_VERTEX] = v
				if nr.size() > 0:
					arr[Mesh.ARRAY_NORMAL] = nr
				arr[Mesh.ARRAY_TANGENT] = null # tangents would need re-baking; Godot rebuilds them from the normal map
				into.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
				var mat: Material = (n as MeshInstance3D).get_active_material(s)
				into.surface_set_material(into.get_surface_count() - 1, mat)
	for c: Node in n.get_children():
		_collect(c, xf, into)
