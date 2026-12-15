extends Node3D
## Cosmetic model. Geometry is built once per power and handedness in forearm units.
## The local origin sits at the elbow and the wrist is at -Y.

const POWER_COLORS: Dictionary = {
	&"phase": Color("9d4edd"),
	&"shrink": Color("3a86ff"),
	&"grow": Color("e63946"),
	&"stretch": Color("52b788"),
	&"swap": Color("fb8500"),
	&"doodle": Color("f5b800"),
	&"throw_voice": Color("ee62bb"),
	&"possess": Color("abcf41"),
	&"rewind": Color("edaa86"),
	&"speed": Color("ff5841"),
	&"gravity": Color("65b7ed"),
	&"copycat": Color("4cdecd"),
}
const UNDERSUIT := Color("1a2036")
const SEAM := Color("394467")
const WHITE := Color("fff1cf")
const FALLBACK := Color("9eafdc")

static var _models: Dictionary = {}
static var _primitives: Dictionary = {}
static var _armor_material: StandardMaterial3D

var _display: MeshInstance3D
var _armor: SurfaceTool
var _lights: SurfaceTool
var _armor_vertices: int
var _light_vertices: int
var _primary: Color
var _bright: Color
var _dark: Color
var _side: float


static func tint(id: StringName) -> Color:
	return POWER_COLORS.get(id, FALLBACK)


func setup(id: StringName, length: float, radius: float, side: float) -> void:
	if id == &"" or length <= 0.0 or radius <= 0.0:
		if _display != null:
			_display.visible = false
		return
	var model_id: StringName = id if POWER_COLORS.has(id) else &"unknown"
	_side = -1.0 if side < 0.0 else 1.0
	var key := "%s/%s" % [model_id, _side]
	if not _models.has(key):
		_models[key] = _build(model_id)
	if _display == null:
		_display = MeshInstance3D.new()
		_display.name = "Armor"
		_display.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_display)
	_display.mesh = _models[key]
	_display.scale = Vector3(radius, length, radius)
	_display.visible = true


func _build(id: StringName) -> ArrayMesh:
	_primary = tint(id)
	_bright = _primary.lerp(WHITE, 0.38)
	_dark = _primary.lerp(UNDERSUIT, 0.56)
	_armor = SurfaceTool.new()
	_armor.begin(Mesh.PRIMITIVE_TRIANGLES)
	_lights = SurfaceTool.new()
	_lights.begin(Mesh.PRIMITIVE_TRIANGLES)
	_armor_vertices = 0
	_light_vertices = 0

	# A tapered fabric sleeve, a wrist seal and a colored rim tie the set together.
	_piece(&"taper", Vector3(0, -0.61, 0), Vector3(1.10, 0.76, 1.10), UNDERSUIT)
	_piece(&"octagon", Vector3(0, -0.91, 0), Vector3(0.98, 0.15, 0.98), SEAM)
	_piece(&"octagon", Vector3(0, -0.97, 0), Vector3(1.03, 0.05, 1.03), _bright)
	match id:
		&"phase":
			_phase()
		&"shrink":
			_shrink()
		&"grow":
			_grow()
		&"stretch":
			_stretch()
		&"swap":
			_swap()
		&"doodle":
			_doodle()
		&"throw_voice":
			_throw_voice()
		&"possess":
			_possess()
		&"rewind":
			_rewind()
		&"speed":
			_speed()
		&"gravity":
			_gravity()
		&"copycat":
			_copycat()
		_:
			_piece(&"taper", Vector3(0, -0.58, 0), Vector3(1.32, 0.54, 1.32), _primary)
			_line(Vector3(0, -0.36, -1.32), Vector3(0, -0.84, -1.13), 0.16, _bright, true)

	if _armor_material == null:
		_armor_material = StandardMaterial3D.new()
		_armor_material.vertex_color_use_as_albedo = true
		_armor_material.vertex_color_is_srgb = true
		_armor_material.roughness = 0.42
		_armor_material.metallic = 0.12
	_armor.set_material(_armor_material)
	var mesh := _armor.commit()
	var luminous := StandardMaterial3D.new()
	luminous.vertex_color_use_as_albedo = true
	luminous.vertex_color_is_srgb = true
	luminous.roughness = 0.32
	luminous.emission_enabled = true
	luminous.emission = _primary.lerp(Color.WHITE, 0.3)
	luminous.emission_energy_multiplier = 0.85
	_lights.set_material(luminous)
	_lights.commit(mesh)
	_armor = null
	_lights = null
	return mesh


func _phase() -> void:
	# Separated armor rings and slanted energy ribs leave a dark gap between plates.
	for level: float in [-0.34, -0.70]:
		_piece(&"torus", Vector3(0, level, 0), Vector3(1.53, 1.0, 1.40), _dark)
		_piece(&"torus", Vector3(0, level - 0.022, 0), Vector3(1.48, 0.47, 1.39), _bright)
	for index in 5:
		var angle := TAU * index / 5.0
		var rim := Vector3(cos(angle), 0, sin(angle))
		var rotated := rim.rotated(Vector3.UP, _side * 0.62)
		_line(rim * 1.3 + Vector3.UP * -0.35, rotated * 1.23 + Vector3.UP * -0.73, 0.15, _bright, true)
	_piece(&"diamond", Vector3(_side * 0.83, -0.53, -0.95), Vector3(0.58, 0.20, 0.49), _primary)
	_piece(&"diamond", Vector3(_side * 1.00, -0.53, -1.10), Vector3(0.30, 0.12, 0.25), _bright, Vector3.ZERO, true)


func _shrink() -> void:
	# Tight, nested chevrons run down to a narrow glass focusing tip.
	_piece(&"taper", Vector3(0, -0.55, 0), Vector3(1.25, 0.60, 1.21), _dark)
	for index in 3:
		var y := -0.31 - index * 0.19
		var width := 1.12 - index * 0.16
		var tip := Vector3(0, y - 0.16, -1.25)
		for direction: float in [-1.0, 1.0]:
			var edge := Vector3(direction * width, y, -0.78)
			_line(edge, tip, 0.28, _primary)
			_line(edge + Vector3(0, 0.023, -0.09), tip + Vector3(0, 0.023, -0.09), 0.070, _bright, true)
	_piece(&"diamond", Vector3(0, -0.94, -1.06), Vector3(0.33, 0.16, 0.31), _bright, Vector3.ZERO, true)


func _grow() -> void:
	# Broad overlapping impact plates, bolt heads and a thick knuckle guard.
	_piece(&"taper", Vector3(0, -0.67, 0), Vector3(1.52, 0.62, 1.50), _dark, Vector3(PI, 0, 0))
	for index in 3:
		var size := 1.31 + index * 0.18
		var y := -0.40 - index * 0.23
		_piece(&"octagon", Vector3(0, y, 0), Vector3(size, 0.16, size), _primary)
		_piece(&"octagon", Vector3(0, y + 0.075, 0), Vector3(size - 0.04, 0.037, size - 0.04), _bright)
	for direction: float in [-1.0, 1.0]:
		_piece(&"box", Vector3(direction * 1.13, -0.91, -0.81), Vector3(0.70, 0.10, 0.84), _dark, Vector3(0, -direction * 0.5, 0))
		_piece(&"ball", Vector3(direction * 0.72, -0.85, -1.48), Vector3(0.22, 0.034, 0.16), _bright, Vector3.ZERO, true)
	_piece(&"box", Vector3(0, -0.89, -1.55), Vector3(1.0, 0.045, 0.16), _bright, Vector3.ZERO, true)


func _stretch() -> void:
	# A staggered spring wraps between two bright terminal collars.
	_piece(&"octagon", Vector3(0, -0.27, 0), Vector3(1.44, 0.16, 1.40), _dark)
	_piece(&"octagon", Vector3(0, -0.87, 0), Vector3(1.37, 0.13, 1.34), _primary)
	var last := Vector3(1.23, -0.28, 0)
	for index in range(1, 30):
		var fraction := index / 29.0
		var angle := fraction * TAU * 2.35 * _side
		var next := Vector3(cos(angle) * 1.23, -0.28 - fraction * 0.60, sin(angle) * 1.23)
		_line(last, next, 0.22, _primary)
		_line(last * Vector3(1.07, 1, 1.07), next * Vector3(1.07, 1, 1.07), 0.08, _bright, true)
		last = next
	_line(Vector3(_side * 1.36, -0.27, 0.2), Vector3(_side * 1.36, -0.85, 0.2), 0.13, _bright)


func _swap() -> void:
	# Opposed arrows on the face; swept fins make their direction readable in profile.
	_piece(&"octagon", Vector3(0, -0.59, 0), Vector3(1.34, 0.45, 1.29), _dark)
	for direction: float in [-1.0, 1.0]:
		var x := direction * 0.50
		var base := Vector3(x, -0.59 + direction * 0.22, -1.24)
		var tip := Vector3(x, -0.59 - direction * 0.26, -1.24)
		_line(base, tip, 0.21, _bright, true)
		for wing: float in [-1.0, 1.0]:
			_line(Vector3(x + wing * 0.35, tip.y + direction * 0.10, -1.24), tip, 0.20, _bright, true)
		_piece(&"box", Vector3(direction * 1.16, -0.58 + direction * 0.14, 0), Vector3(0.64, 0.43, 1.15), _primary, Vector3(0, 0, direction * 0.64))
		_piece(&"box", Vector3(direction * 1.59, -0.53 + direction * 0.14, 0), Vector3(0.18, 0.16, 0.85), _bright)


func _doodle() -> void:
	# An oversized pencil tucked through a fluted gold drawing cuff.
	_piece(&"hexagon", Vector3(0, -0.65, 0), Vector3(1.36, 0.41, 1.29), _primary)
	_piece(&"torus", Vector3(0, -0.45, 0), Vector3(1.37, 0.65, 1.34), _bright)
	var pencil := _side * 1.18
	_piece(&"hexagon", Vector3(pencil, -0.55, -0.66), Vector3(0.53, 0.64, 0.53), _primary)
	_piece(&"hexagon", Vector3(pencil, -0.31, -0.66), Vector3(0.59, 0.09, 0.59), WHITE)
	_piece(&"ball", Vector3(pencil, -0.24, -0.66), Vector3(0.55, 0.10, 0.55), Color("fd7891"))
	_piece(&"cone", Vector3(pencil, -0.93, -0.66), Vector3(0.53, 0.15, 0.53), Color("ffd396"), Vector3(PI, 0, 0))
	_piece(&"diamond", Vector3(pencil, -1.00, -0.66), Vector3(0.19, 0.07, 0.19), _bright, Vector3.ZERO, true)
	var zigzag := [Vector3(-0.65, -0.53, -1.18), Vector3(-0.34, -0.72, -1.22), Vector3(0.15, -0.55, -1.22), Vector3(0.61, -0.72, -1.18)]
	for index in range(1, zigzag.size()):
		_line(zigzag[index - 1], zigzag[index], 0.13, WHITE, true)


func _throw_voice() -> void:
	var face := Vector3(_side * 0.40, -0.50, -1.19)
	var speaker_angle := Vector3(PI * 0.5, 0, 0)
	_piece(&"cone", face, Vector3(1.10, 0.23, 0.85), _primary, speaker_angle)
	_piece(&"torus", face + Vector3(0, 0, -0.43), Vector3(1.10, 0.17, 0.85), _bright, speaker_angle, true)
	_piece(&"octagon", face + Vector3(0, 0, -0.38), Vector3(0.86, 0.03, 0.66), _dark, speaker_angle)
	for index in 3:
		var offset := Vector3(0, (index - 1) * 0.055, -0.46)
		_line(face + offset - Vector3(0.57, 0, 0), face + offset + Vector3(0.57, 0, 0), 0.079, _bright, true)


func _possess() -> void:
	_piece(&"ball", Vector3(0, -0.58, -0.8), Vector3(2.90, 0.54, 1.45), _dark)
	_piece(&"ball", Vector3(0, -0.58, -1.36), Vector3(2.36, 0.28, 0.46), _primary)
	_piece(&"ball", Vector3(0, -0.58, -1.57), Vector3(1.72, 0.19, 0.25), _bright, Vector3.ZERO, true)
	_piece(&"diamond", Vector3(0, -0.58, -1.72), Vector3(0.39, 0.17, 0.28), UNDERSUIT)
	for direction: float in [-1.0, 1.0]:
		_line(Vector3(direction * 0.62, -0.44, -1.13), Vector3(direction * 1.33, -0.21, -0.71), 0.21, _primary)
		_line(Vector3(direction * 0.82, -0.47, -1.15), Vector3(direction * 1.51, -0.29, -0.67), 0.15, _bright)


func _rewind() -> void:
	_piece(&"octagon", Vector3(0, -0.59, 0), Vector3(1.24, 0.46, 1.20), _dark)
	var dial := Vector3(0, -0.55, -1.19)
	var facing := Vector3(PI * 0.5, 0, 0)
	_piece(&"octagon", dial, Vector3(1.45, 0.09, 1.02), _primary, facing)
	_piece(&"octagon", dial + Vector3(0, 0, -0.19), Vector3(1.22, 0.03, 0.86), UNDERSUIT, facing)
	for index in 12:
		var angle := TAU * index / 12.0
		var tick := Vector3(sin(angle), cos(angle) * 0.18, 0)
		_line(dial + tick * 0.90 + Vector3(0, 0, -0.27), dial + tick * 1.07 + Vector3(0, 0, -0.27), 0.067, _bright, true)
	_line(dial + Vector3(0, 0.14, -0.28), dial + Vector3(0, 0, -0.28), 0.10, _bright, true)
	_line(dial + Vector3(0, 0, -0.28), dial + Vector3(-0.60, -0.03, -0.28), 0.10, _bright, true)


func _speed() -> void:
	for direction: float in [-1.0, 1.0]:
		var root := Vector3(direction * 0.67, -0.88, -0.85)
		var wing := Vector3(direction * 1.67, -0.13, -0.47)
		_line(root, wing, 0.38, _dark)
		_line(root + Vector3(0, 0.04, -0.16), wing + Vector3(0, 0, -0.08), 0.23, _primary)
		_line(root + Vector3(0, 0.02, -0.25), wing + Vector3(0, 0, -0.15), 0.085, _bright, true)
	_piece(&"diamond", Vector3(0, -0.70, -1.17), Vector3(0.75, 0.40, 0.39), _primary)
	_piece(&"diamond", Vector3(0, -0.73, -1.37), Vector3(0.39, 0.22, 0.22), _bright, Vector3.ZERO, true)


func _gravity() -> void:
	for direction: float in [-1.0, 1.0]:
		var angle := Vector3(direction * 0.42, 0, direction * 0.32 * _side)
		_piece(&"torus", Vector3(0, -0.57, 0), Vector3(1.85, 0.89, 1.74), _dark, angle)
		_piece(&"torus", Vector3(0, -0.57, 0), Vector3(1.86, 0.42, 1.76), _bright, angle, true)
	_piece(&"ball", Vector3(0, -0.57, -1.38), Vector3(1.03, 0.20, 1.05), _primary)
	_piece(&"ball", Vector3(0, -0.58, -1.77), Vector3(0.62, 0.13, 0.44), _bright, Vector3.ZERO, true)


func _copycat() -> void:
	for direction: float in [-1.0, 1.0]:
		var cluster := Vector3(direction * 0.80, -0.57 + direction * 0.12, -0.82)
		_piece(&"diamond", cluster, Vector3(1.00, 0.36, 0.92), _dark)
		_piece(&"diamond", cluster + Vector3(direction * 0.14, 0, -0.29), Vector3(0.94, 0.32, 0.73), _primary)
		_piece(&"diamond", cluster + Vector3(direction * 0.25, 0, -0.52), Vector3(0.59, 0.21, 0.46), _bright, Vector3.ZERO, true)
		_line(cluster + Vector3(0, -0.08, -0.37), cluster + Vector3(-direction * 0.54, -0.19, -0.37), 0.12, WHITE, true)


func _line(start: Vector3, finish: Vector3, width: float, paint: Color, glow: bool = false) -> void:
	# Cross sections are proportioned to the sleeve. Keep connectors round on the
	# arm after the instance is stretched from normalized units to world units.
	var delta := finish - start
	var shape := Vector3(1, 3.9, 1)
	var direction := delta * shape
	var rotation := Quaternion(Vector3.UP, direction.normalized())
	var stroke := Basis(rotation).scaled(Vector3(1, 1.0 / shape.y, 1))
	stroke = stroke.scaled_local(Vector3(width, direction.length(), width))
	_append(&"rod", Transform3D(stroke, (start + finish) * 0.5), paint, glow)


func _piece(primitive: StringName, at: Vector3, dimensions: Vector3, paint: Color, angles: Vector3 = Vector3.ZERO, glow: bool = false) -> void:
	# Rotate in approximately isotropic sleeve space before scaling to arm length.
	var shape := Vector3(1, 3.9, 1)
	var basis := Basis.from_euler(angles).scaled_local(dimensions * shape)
	basis = basis.scaled(Vector3(1, 1.0 / shape.y, 1))
	_append(primitive, Transform3D(basis, at), paint, glow)


func _append(primitive: StringName, local: Transform3D, paint: Color, glow: bool) -> void:
	var batch: SurfaceTool = _lights if glow else _armor
	var first := _light_vertices if glow else _armor_vertices
	var arrays: Array = _primitive(primitive)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var normal_basis := local.basis.inverse().transposed()
	batch.set_color(paint)
	for index in vertices.size():
		batch.set_normal((normal_basis * normals[index]).normalized())
		batch.add_vertex(local * vertices[index])
	for index in indices:
		batch.add_index(first + index)
	if glow:
		_light_vertices += vertices.size()
	else:
		_armor_vertices += vertices.size()


static func _primitive(id: StringName) -> Array:
	if _primitives.has(id):
		return _primitives[id]
	var mesh: PrimitiveMesh
	match id:
		&"box":
			var box := BoxMesh.new()
			box.size = Vector3.ONE
			mesh = box
		&"ball", &"diamond":
			var ball := SphereMesh.new()
			ball.radial_segments = 4 if id == &"diamond" else 10
			ball.rings = 1 if id == &"diamond" else 4
			ball.radius = 0.5
			ball.height = 1.0
			mesh = ball
		&"torus":
			var ring := TorusMesh.new()
			ring.inner_radius = 0.80
			ring.outer_radius = 1.0
			ring.rings = 16
			ring.ring_segments = 6
			mesh = ring
		_:
			var cylinder := CylinderMesh.new()
			cylinder.radial_segments = 8 if id == &"octagon" else 6
			cylinder.rings = 0
			cylinder.height = 1.0
			cylinder.top_radius = 0.5 if id == &"rod" else 1.0
			cylinder.bottom_radius = cylinder.top_radius
			if id == &"taper":
				cylinder.bottom_radius = 0.77
			elif id == &"cone":
				cylinder.top_radius = 0.0
			mesh = cylinder
	var arrays := mesh.get_mesh_arrays()
	_primitives[id] = arrays
	return arrays
