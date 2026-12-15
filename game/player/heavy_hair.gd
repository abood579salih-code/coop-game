extends Node3D

const HAT_SIDES := 128
const LOC_SIDES := 12
const LOC_RINGS := 19
const GOLD := Color(0.78, 0.52, 0.21, 1.0)

class Loc:
	var pivot: Node3D
	var length_factor: float
	var spread: float
	var phase: float
	var amount := 0.0
	var velocity := 0.0

var _beanie: MeshInstance3D
var _locs: Array[Loc] = []
var _powered := false
var _time := 0.0
var _previous_origin := Vector3.ZERO
var _motion := Vector3.ZERO


func setup() -> void:
	if _beanie != null:
		return
	_beanie = _build_beanie()
	add_child(_beanie)
	var lock_material := _make_loc_material()
	for i in 8:
		_build_loc(i, lock_material)
	set_powered(_powered, true)


func set_powered(active: bool, instant: bool = false) -> void:
	if _powered == active and not instant:
		return
	_powered = active
	if _beanie == null:
		return
	_beanie.visible = not active
	for loc in _locs:
		if instant:
			loc.amount = 1.0 if active else 0.0
			loc.velocity = 0.0
			loc.pivot.visible = active
			_pose_loc(loc)
		elif active:
			loc.pivot.visible = true
	_previous_origin = global_position if is_inside_tree() else Vector3.ZERO
	set_process(active or not instant)


func _process(delta: float) -> void:
	var dt := minf(delta, 0.033)
	var world_motion := (global_position - _previous_origin) / maxf(delta, 0.001)
	_previous_origin = global_position
	var local_motion := global_basis.orthonormalized().transposed() * world_motion
	_motion = _motion.lerp(local_motion.limit_length(8.0), 1.0 - exp(-9.0 * dt))
	_time += dt
	var target := 1.0 if _powered else 0.0
	var moving := _powered
	for loc in _locs:
		var frequency := lerpf(12.0, 9.3, loc.length_factor)
		loc.velocity += ((target - loc.amount) * frequency * frequency - loc.velocity * frequency * 1.24) * dt
		loc.amount += loc.velocity * dt
		if not _powered and absf(loc.amount) < 0.02 and absf(loc.velocity) < 0.15:
			loc.amount = 0.0
			loc.velocity = 0.0
			loc.pivot.visible = false
		else:
			moving = true
		_pose_loc(loc)
	set_process(moving)


func _pose_loc(loc: Loc) -> void:
	var deployed := clampf(loc.amount, 0.0, 1.0)
	var bounce := sin(_time * 5.0 + loc.phase) * 0.021
	var lean := clampf(_motion.z * 0.016 - _motion.y * 0.012, -0.13, 0.13)
	loc.pivot.rotation = Vector3(
		lerpf(-2.12, 0.0, loc.amount) + deployed * (bounce + lean),
		sin(_time * 3.5 + loc.phase) * 0.025 * deployed,
		(1.0 - deployed) * loc.spread + deployed * clampf(_motion.x * 0.023, -0.15, 0.15)
	)


func _build_beanie() -> MeshInstance3D:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var knit := StandardMaterial3D.new()
	knit.vertex_color_use_as_albedo = true
	knit.roughness = 0.94
	surface.set_material(knit)
	# The crown and separate folded cuff share one surface. Profile entries are Y, X radius, Z radius.
	var crown := PackedVector3Array([
		Vector3(1.873, 0.132, 0.140), Vector3(1.883, 0.134, 0.140),
		Vector3(1.895, 0.135, 0.139), Vector3(1.907, 0.134, 0.135),
		Vector3(1.920, 0.130, 0.129), Vector3(1.933, 0.123, 0.119),
		Vector3(1.946, 0.113, 0.107), Vector3(1.958, 0.099, 0.093),
		Vector3(1.969, 0.083, 0.075), Vector3(1.978, 0.063, 0.055),
		Vector3(1.984, 0.040, 0.034), Vector3(1.987, 0.019, 0.017),
		Vector3(1.988, 0.001, 0.001),
	])
	_add_hat_profile(surface, crown, 0, false)
	var cuff := PackedVector3Array([
		Vector3(1.850, 0.126, 0.133), Vector3(1.852, 0.134, 0.142),
		Vector3(1.857, 0.140, 0.148), Vector3(1.862, 0.141, 0.149),
		Vector3(1.868, 0.142, 0.150), Vector3(1.874, 0.142, 0.150),
		Vector3(1.880, 0.142, 0.149), Vector3(1.886, 0.142, 0.148),
		Vector3(1.891, 0.140, 0.146), Vector3(1.894, 0.135, 0.141),
		Vector3(1.895, 0.131, 0.138),
	])
	_add_hat_profile(surface, cuff, crown.size() * HAT_SIDES, true)
	surface.generate_normals()
	var instance := MeshInstance3D.new()
	instance.name = "MustardBeanie"
	instance.mesh = surface.commit()
	return instance


func _add_hat_profile(surface: SurfaceTool, profile: PackedVector3Array, offset: int, is_cuff: bool) -> void:
	for row in profile.size():
		var ring := profile[row]
		var height := clampf((ring.x - 1.886) / 0.102, 0.0, 1.0)
		var fold := minf(ring.y / 0.045, 1.0)
		for side in HAT_SIDES:
			var angle := TAU * float(side) / HAT_SIDES
			var column := angle * 32.0 + sin(float(row) * 1.8) * 0.31
			var rib := 0.5 + 0.5 * cos(column)
			var ridge := rib * (0.0018 if is_cuff else 0.00105) * fold
			var stitch := 0.96 + 0.11 * rib + 0.045 * cos(column * 0.5 - row * 2.4)
			var base := Color("#b77a26") if is_cuff else Color("#c18731")
			if is_cuff and (row == 1 or row == 9):
				stitch *= 0.83
			surface.set_color(Color(base.r * stitch, base.g * stitch, base.b * stitch))
			surface.add_vertex(Vector3(
				cos(angle) * (ring.y + ridge) + 0.021 * height * height,
				ring.x - sin(angle) * 0.018 * fold,
				0.037 + 0.020 * height * height + sin(angle) * (ring.z + ridge)
			))
	_add_strip_indices(surface, offset, profile.size(), HAT_SIDES, false)


func _make_loc_material() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;

void fragment() {
	float gold = smoothstep(0.25, 0.8, COLOR.a);
	ALBEDO = COLOR.rgb;
	METALLIC = mix(0.0, 0.67, gold);
	ROUGHNESS = mix(0.89, 0.30, gold);
}
"""
	var material := ShaderMaterial.new()
	material.shader = shader
	return material


func _build_loc(index: int, material: ShaderMaterial) -> void:
	var roots := [-0.077, -0.055, -0.037, -0.012, 0.016, 0.041, 0.064, 0.083]
	var tips := [-0.151, -0.106, -0.075, -0.031, 0.022, 0.061, 0.107, 0.144]
	var ends := [1.684, 1.724, 1.703, 1.744, 1.713, 1.749, 1.692, 1.715]
	var widths := [0.022, 0.020, 0.019, 0.017, 0.019, 0.018, 0.021, 0.024]
	var origin := Vector3(roots[index], 1.942 - absf(roots[index]) * 0.42, -0.036)
	var tip_x: float = tips[index]
	var tip_y: float = ends[index]
	var side_weight := absf(tip_x) / 0.151
	var tip_depth := lerpf(-0.161, -0.075, pow(side_weight, 1.9))
	var root_x := origin.x
	var points := PackedVector3Array([
		Vector3.ZERO,
		Vector3(lerpf(root_x, tip_x, 0.47), origin.y - 0.023, lerpf(-0.105, -0.080, side_weight)) - origin,
		Vector3(lerpf(root_x, tip_x, 0.85), lerpf(origin.y, tip_y, 0.43), lerpf(-0.150, -0.086, side_weight)) - origin,
		Vector3(tip_x + sin(index * 2.31) * 0.010, lerpf(origin.y, tip_y, 0.72), tip_depth - 0.010) - origin,
		Vector3(tip_x, tip_y, tip_depth) - origin,
	])
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(material)
	var width: float = widths[index]
	_add_loc_profile(surface, points, width, index, 0, LOC_RINGS, 0.0, 1.0, false)
	if index in [0, 2, 4, 6, 7]:
		var band := 0.56 + 0.085 * sin(index * 1.76)
		_add_loc_profile(surface, points, width, index, LOC_RINGS * LOC_SIDES, 7, band, band + 0.069, true)
	surface.generate_normals()
	var mesh := MeshInstance3D.new()
	mesh.mesh = surface.commit()
	var loc := Loc.new()
	loc.pivot = Node3D.new()
	loc.pivot.name = "FringeLoc%d" % (index + 1)
	loc.pivot.position = origin
	loc.pivot.add_child(mesh)
	loc.phase = index * 1.67
	loc.spread = tip_x * 2.4
	loc.length_factor = clampf((1.76 - tip_y) / 0.09, 0.0, 1.0)
	add_child(loc.pivot)
	_locs.append(loc)


func _add_loc_profile(
	surface: SurfaceTool, points: PackedVector3Array, width: float,
	seed: int, offset: int, rings: int, start: float, end: float, is_gold: bool
) -> void:
	for ring in rings:
		var u := float(ring) / (rings - 1)
		var t := lerpf(start, end, u)
		var center := _curve(points, t)
		var direction := (_curve(points, t + 0.006) - _curve(points, t - 0.006)).normalized()
		var axis_a := direction.cross(Vector3.FORWARD).normalized()
		var axis_b := direction.cross(axis_a)
		var radius := width * (0.74 + 0.25 * sin(t * PI)) * sqrt(clampf((1.0 - t) * 9.0, 0.0, 1.0))
		radius = maxf(radius, 0.001)
		if is_gold:
			radius += 0.0016 + 0.0029 * sin(u * PI) + 0.0013 * sin(u * TAU * 2.5)
		for side in LOC_SIDES:
			var angle := TAU * float(side) / LOC_SIDES
			var strand := sin(angle * 3.0 + t * 24.0 + seed)
			var irregularity := (0.04 if is_gold else 0.095) * strand
			var tone := 1.0 + irregularity + 0.08 * cos(angle * 2.0 - t * 19.0 + seed)
			var pigment := GOLD if is_gold else Color(0.145, 0.111, 0.089, 0.0)
			surface.set_color(Color(pigment.r * tone, pigment.g * tone, pigment.b * tone, pigment.a))
			surface.add_vertex(center + (axis_a * cos(angle) + axis_b * sin(angle) * 0.89) * radius * (1.0 + irregularity))
	_add_strip_indices(surface, offset, rings, LOC_SIDES, true)


func _curve(points: PackedVector3Array, t: float) -> Vector3:
	var scaled := clampf(t, 0.0, 1.0) * (points.size() - 1)
	var segment := mini(int(scaled), points.size() - 2)
	return points[segment].cubic_interpolate(
		points[segment + 1], points[maxi(segment - 1, 0)],
		points[mini(segment + 2, points.size() - 1)], scaled - segment
	)


func _add_strip_indices(surface: SurfaceTool, offset: int, rows: int, sides: int, reverse: bool) -> void:
	for row in rows - 1:
		for side in sides:
			var a := offset + row * sides + side
			var b := offset + row * sides + (side + 1) % sides
			surface.add_index(a)
			surface.add_index(b + sides if reverse else b)
			surface.add_index(b if reverse else b + sides)
			surface.add_index(a)
			surface.add_index(a + sides if reverse else b + sides)
			surface.add_index(b + sides if reverse else a + sides)
