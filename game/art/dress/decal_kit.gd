class_name DecalKit
extends RefCounted
## Baked mesh decals (no Decal nodes): thin quads 1 to 3 cm above a surface, batched per 24 m chunk into one mesh with two
## surfaces: soft contact AO (black, alpha-blended, strength in vertex alpha) and stains / wear / paint / rugs from the
## decal atlas (tools/art/gen_decals.py). Static, built once per level by LevelDressing; visual only, no collision, no
## shadows, culled by visibility range. Everything is a no-op unless `DecorCollision.visuals` (windowed, art on).

const CHUNK: float = 24.0
const ATLAS: String = "res://art/textures/decal_atlas.png"

enum Tile { CRACK_A, CRACK_B, TAR, OIL, MANHOLE, DRAIN, LEAVES, ZONE, RUG, MEDALLION, SCUFFS, GRIME, LANE, PUDDLE, PLANK, SIDEWALK_STAIN }

static var _chunks: Dictionary = {} ## Vector3i -> {"ao": arrays, "st": arrays}
static var _ao_tex: Texture2D
static var _strip_tex: Texture2D
static var count: int = 0


static func begin() -> void:
	_chunks.clear()
	count = 0


static func _arrays() -> Dictionary:
	return {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "u": PackedVector2Array(), "i": PackedInt32Array()}


static func _bucket(p: Vector3, kind: String) -> Dictionary:
	var ck: Vector3i = Vector3i(floori(p.x / CHUNK), floori(p.y / 6.5), floori(p.z / CHUNK))
	if not _chunks.has(ck):
		_chunks[ck] = {"ao": _arrays(), "st": _arrays(), "ao2": _arrays(), "solid": _arrays()}
	return _chunks[ck][kind]


static func _quad(bk: Dictionary, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, col: Color,
		u0: Vector2, u1: Vector2) -> void:
	var v: PackedVector3Array = bk["v"]
	var base: int = v.size()
	v.append_array([a, b, c, d])
	var nn: PackedVector3Array = bk["n"]
	nn.append_array([n, n, n, n])
	var cc: PackedColorArray = bk["c"]
	cc.append_array([col, col, col, col])
	var uu: PackedVector2Array = bk["u"]
	uu.append_array([Vector2(u0.x, u1.y), Vector2(u1.x, u1.y), Vector2(u1.x, u0.y), Vector2(u0.x, u0.y)])
	var ii: PackedInt32Array = bk["i"]
	# Godot front faces are clockwise: wind so that the geometric normal opposes n
	if (b - a).cross(c - a).dot(n) > 0.0:
		ii.append_array([base, base + 2, base + 1, base, base + 3, base + 2])
	else:
		ii.append_array([base, base + 1, base + 2, base, base + 2, base + 3])
	bk["v"] = v
	bk["n"] = nn
	bk["c"] = cc
	bk["u"] = uu
	bk["i"] = ii
	count += 1


static func _tile_uv(tile: int) -> Array[Vector2]:
	var col: int = tile % 4
	var row: int = tile / 4
	var inset: float = 0.003
	return [Vector2(col * 0.25 + inset, row * 0.25 + inset), Vector2((col + 1) * 0.25 - inset, (row + 1) * 0.25 - inset)]


## A decal lying on a horizontal surface at `center` (its y is the surface height), `size` in metres, rotated by `yaw`.
static func stain(tile: int, center: Vector3, size: Vector2, yaw: float = 0.0, tint: Color = Color.WHITE, lift: float = 0.014) -> void:
	if not DecorCollision.visuals:
		return
	var uv: Array[Vector2] = _tile_uv(tile)
	var ax: Vector3 = Vector3(cos(yaw), 0, -sin(yaw)) * size.x * 0.5
	var az: Vector3 = Vector3(sin(yaw), 0, cos(yaw)) * size.y * 0.5
	var c: Vector3 = center + Vector3(0, lift, 0)
	_quad(_bucket(c, "st"), c - ax - az, c + ax - az, c + ax + az, c - ax + az, Vector3.UP, tint, uv[0], uv[1])


## A decal on a vertical wall: `normal` is the wall's outward normal (horizontal), `center` a point on the wall plane.
static func wall_stain(tile: int, center: Vector3, normal: Vector3, size: Vector2, tint: Color = Color.WHITE, lift: float = 0.012) -> void:
	if not DecorCollision.visuals:
		return
	var uv: Array[Vector2] = _tile_uv(tile)
	var right: Vector3 = Vector3.UP.cross(normal).normalized()
	var c: Vector3 = center + normal * lift
	var ax: Vector3 = right * size.x * 0.5
	var ay: Vector3 = Vector3.UP * size.y * 0.5
	_quad(_bucket(c, "st"), c - ax - ay, c + ax - ay, c + ax + ay, c - ax + ay, normal, tint, uv[0], uv[1])


## Soft contact shadow ellipse on the floor under a prop (`strength` 0..1 of black at the centre).
static func ao_blob(center: Vector3, size: Vector2, yaw: float = 0.0, strength: float = 0.6) -> void:
	if not DecorCollision.visuals:
		return
	var ax: Vector3 = Vector3(cos(yaw), 0, -sin(yaw)) * size.x * 0.5
	var az: Vector3 = Vector3(sin(yaw), 0, cos(yaw)) * size.y * 0.5
	var c: Vector3 = center + Vector3(0, 0.008, 0)
	_quad(_bucket(c, "ao"), c - ax - az, c + ax - az, c + ax + az, c - ax + az, Vector3.UP, Color(0, 0, 0, strength), Vector2(0, 0), Vector2(1, 1))


## Dark gradient strip on the floor along a wall base from p0 to p1 (both at floor height), `out` the horizontal direction
## pointing away from the wall into the room, `width` metres, darkest at the wall.
static func ao_strip(p0: Vector3, p1: Vector3, out: Vector3, width: float = 0.55, strength: float = 0.5) -> void:
	if not DecorCollision.visuals:
		return
	var lift: Vector3 = Vector3(0, 0.007, 0)
	var a: Vector3 = p0 + lift
	var b: Vector3 = p1 + lift
	var bk: Dictionary = _bucket((a + b) * 0.5, "ao2")
	# u runs across (wall = 0, away = 1); the strip texture is a vertical linear gradient on v: dark at v = 0
	_quad(bk, a, b, b + out * width, a + out * width, Vector3.UP, Color(0, 0, 0, strength), Vector2(0, 0), Vector2(1, 1))


## Solid coloured quad on a floor (inlay bands, borders): corners a,b,c,d in order, `color` alpha = opacity.
static func solid(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color, lift: float = 0.01) -> void:
	if not DecorCollision.visuals:
		return
	var l: Vector3 = Vector3(0, lift, 0)
	_quad(_bucket((a + c) * 0.5, "solid"), a + l, b + l, c + l, d + l, Vector3.UP, color, Vector2.ZERO, Vector2.ONE)


## Rectangular inlay ring: the band between `inner` and `outer` rectangles (xz), floor height y.
static func ring(outer: Rect2, inner: Rect2, y: float, color: Color) -> void:
	var o0: Vector2 = outer.position
	var o1: Vector2 = outer.end
	var i0: Vector2 = inner.position
	var i1: Vector2 = inner.end
	solid(Vector3(o0.x, y, o0.y), Vector3(o1.x, y, o0.y), Vector3(o1.x, y, i0.y), Vector3(o0.x, y, i0.y), color)
	solid(Vector3(o0.x, y, i1.y), Vector3(o1.x, y, i1.y), Vector3(o1.x, y, o1.y), Vector3(o0.x, y, o1.y), color)
	solid(Vector3(o0.x, y, i0.y), Vector3(i0.x, y, i0.y), Vector3(i0.x, y, i1.y), Vector3(o0.x, y, i1.y), color)
	solid(Vector3(i1.x, y, i0.y), Vector3(o1.x, y, i0.y), Vector3(o1.x, y, i1.y), Vector3(i1.x, y, i1.y), color)


static func _ao_texture() -> Texture2D:
	if _ao_tex == null:
		var g: Gradient = Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.45, 0.8, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1.0), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0.12), Color(1, 1, 1, 0.0)])
		var t: GradientTexture2D = GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 128
		t.height = 128
		_ao_tex = t
	return _ao_tex


static func _strip_texture() -> Texture2D:
	if _strip_tex == null:
		var g: Gradient = Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.25, 0.6, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1.0), Color(1, 1, 1, 0.5), Color(1, 1, 1, 0.14), Color(1, 1, 1, 0.0)])
		var t: GradientTexture2D = GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_LINEAR
		t.fill_from = Vector2(0.5, 1.0) # v = 1 is the top row of the image in texture space; our quad maps wall to v = 1
		t.fill_to = Vector2(0.5, 0.0)
		t.width = 8
		t.height = 128
		_strip_tex = t
	return _strip_tex


static func _mat(kind: String) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if kind == "solid":
		m.roughness = 0.18
		m.render_priority = 2
	elif kind == "st":
		m.albedo_texture = load(ATLAS) as Texture2D
		m.roughness = 0.6
		m.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
		m.render_priority = 2
	else:
		m.albedo_texture = _ao_texture() if kind == "ao" else _strip_texture()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.disable_fog = true
		m.render_priority = 1
	m.resource_name = "decal_" + kind
	return m


## Builds one MeshInstance3D per chunk under `parent`. Call once after every dresser has queued its decals.
static func build(parent: Node3D) -> void:
	if not DecorCollision.visuals or _chunks.is_empty():
		_chunks.clear()
		return
	var mats: Dictionary = {"ao": _mat("ao"), "ao2": _mat("ao2"), "st": _mat("st"), "solid": _mat("solid")}
	var out: Node3D = Node3D.new()
	out.name = "MeshDecals"
	parent.add_child(out)
	for ck: Vector3i in _chunks:
		var mesh: ArrayMesh = ArrayMesh.new()
		for kind: String in ["ao", "ao2", "solid", "st"]:
			var bk: Dictionary = _chunks[ck][kind]
			if (bk["i"] as PackedInt32Array).is_empty():
				continue
			var arr: Array = []
			arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = bk["v"]
			arr[Mesh.ARRAY_NORMAL] = bk["n"]
			arr[Mesh.ARRAY_COLOR] = bk["c"]
			arr[Mesh.ARRAY_TEX_UV] = bk["u"]
			arr[Mesh.ARRAY_INDEX] = bk["i"]
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			mesh.surface_set_material(mesh.get_surface_count() - 1, mats[kind])
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.name = "Decals_%d_%d_%d" % [ck.x, ck.y, ck.z]
		mi.mesh = mesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 70.0
		out.add_child(mi)
	_chunks.clear()
