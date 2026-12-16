extends CineMoment
## THE COLLAPSE: the rumble builds, the alarm sweeps red, a crack races across the floor and up the wall (crash
## zoom), the ceiling lets go, the chandelier drops, columns topple and a wall of dust swallows the camera.
##
## targets (all optional):
##   origin         a spot on the floor facing the wall that cracks (local -Z). With "stage": false only the crack,
##                  debris, dust, alarm light and camera are added on top of the real room.
##   wall_distance  metres from origin to that wall (default 9), ceiling: ceiling height (default 7)
##   caption        String (default "RUN!")
## In a level with an authored anchor (anchors.json "collapse") `c.play({})` is enough: the anchor data gives "wall_distance",
## "ceiling" and "half_width" (half the width of the strip where rubble falls). Only the crack, debris, dust, one alarm beacon,
## the moonlight shaft and a hot glow are added (3 shadowless lights), the room is the real one.

const G: float = 15.0
const CRACK_T: Vector2 = Vector2(1.35, 2.55)
const DROP_T: float = 2.75

var _wall: float = 9.0
var _ceil: float = 7.0
var _crack: Array[MeshInstance3D] = []
var _path: PackedVector3Array = PackedVector3Array()
var _chunks: CineKit.Swarm
var _dust: CineKit.Swarm
var _wall_dust: CineKit.Swarm
var _sparks: CineKit.Swarm
var _alarm: Array[Node3D] = []
var _alarm_beams: Array[MeshInstance3D] = []
var _key: SpotLight3D
var _shaft: MeshInstance3D
var _shaft_light: SpotLight3D
var _columns: Array[Node3D] = []
var _slabs: Array[MeshInstance3D] = []
var _chandelier: Node3D
var _hot: OmniLight3D
var _hw: float = 5.5
var _back: float = 4.0 ## how far the last shot pulls back (metres)


func anchor_id() -> String:
	return "collapse"


func _init() -> void:
	duration = 5.6


func _build() -> void:
	_wall = float(targets.get("wall_distance", anchor.get("wall_distance", 9.0)))
	_ceil = float(targets.get("ceiling", anchor.get("ceiling", 7.0)))
	_hw = float(anchor.get("half_width", 5.5))
	_back = float(anchor.get("back_m", 4.0))
	if standalone:
		_build_stage()
	_build_crack()
	# alarm: two rotating red beacons high on the side walls (2 shadowless spots + beams)
	for sx: float in [-1.0, 1.0]:
		var pivot: Node3D = Node3D.new()
		pivot.position = Vector3(sx * (5.5 if standalone else _hw + 0.8), _ceil - 1.2, -_wall * 0.45)
		add_child(pivot)
		if standalone or sx < 0.0: # in a level one beacon lights, the other is a glow and a beam only (lights budget)
			var l: SpotLight3D = CineKit.spot(pivot, Vector3.ZERO, Vector3(0, -0.35, -1), CineKit.RED, 7.0, 22.0, 32.0)
			l.name = "Beacon"
		var b: MeshInstance3D = CineKit.beam(pivot, 13.0, 0.12, 2.6, Color(1.0, 0.1, 0.06, 0.2))
		CineKit.beam_pivot(b).rotation.x = -0.34
		CineKit.billboard(pivot, 0.9, Color(1.0, 0.15, 0.1, 0.95), Vector3.ZERO)
		_alarm.append(pivot)
		_alarm_beams.append(b)
	# moonlight through the hole the ceiling leaves
	_shaft = CineKit.beam(self, _ceil + 1.0, 1.3, 2.4, Color(0.7, 0.82, 1.0, 0.3), 0.5)
	CineKit.beam_pivot(_shaft).position = Vector3(-0.6, _ceil + 0.4, -_wall * 0.5)
	CineKit.beam_pivot(_shaft).rotation = Vector3(-PI * 0.5 + 0.12, 0, 0)
	_shaft_light = CineKit.spot(self, Vector3(-0.6, _ceil + 2.0, -_wall * 0.5), Vector3(-0.3, 0, -_wall * 0.5 + 0.8), Color(0.7, 0.82, 1.0), 0.0, _ceil + 8.0, 30.0)
	_hot = CineKit.omni(self, Vector3.ZERO, Color(1.0, 0.55, 0.2), 0.0, 5.0)
	# rubble: closed-form chunks under gravity that come to rest on the floor
	var stone: StandardMaterial3D = CineKit.flat_mat(Color.WHITE, 0.9)
	stone.vertex_color_use_as_albedo = true
	_chunks = CineKit.Swarm.chunks(self, stone)
	_chunks.gravity = Vector3(0, -G, 0)
	_chunks.floor_y = 0.12
	_dust = CineKit.Swarm.puffs(self, false)
	_dust.drag = 0.9
	_dust.gravity = Vector3(0, 0.25, 0)
	_sparks = CineKit.Swarm.stars(self)
	_sparks.gravity = Vector3(0, -7.0, 0)
	_sparks.floor_y = 0.03
	for i: int in 120:
		var born: float = DROP_T - 0.5 + CineKit.rnd(i, 1) * 2.6 if i > 14 else 0.3 + CineKit.rnd(i, 1) * 2.0
		var o: Vector3 = Vector3((CineKit.rnd(i, 2) - 0.5) * 2.0 * _hw, _ceil - 0.2, -_wall + 0.6 + CineKit.rnd(i, 3) * (_wall + 3.0))
		var size: float = 0.16 + pow(CineKit.rnd(i, 4), 2.2) * (1.0 if i > 14 else 0.2)
		var shade: float = 0.42 + CineKit.rnd(i, 5) * 0.4
		_chunks.add(o, Vector3((CineKit.rnd(i, 6) - 0.5) * 2.0, -CineKit.rnd(i, 7) * 2.0, (CineKit.rnd(i, 8) - 0.3) * 2.0), born, 3.0, size, size,
			Color(shade, shade * 0.96, shade * 0.9), CineKit.rnd_dir(i, 9) * 5.0)
		# impact puff where (and when) it lands
		var fall: float = sqrt(2.0 * _ceil / G)
		if i % 2 == 0:
			_dust.add(Vector3(o.x, 0.3, o.z + 0.6), Vector3((CineKit.rnd(i, 10) - 0.5) * 2.5, 0.7, 1.0 + CineKit.rnd(i, 11) * 1.5), born + fall * 0.95,
				1.6 + CineKit.rnd(i, 12), 0.4, 2.4 + size * 3.0, Color(0.74, 0.7, 0.64, 0.42))
	for i: int in 60: # trickles from the ceiling while the rumble builds, then streams along the crack
		var x: float = (CineKit.rnd(i, 21) - 0.5) * 1.64 * _hw
		var z: float = -_wall + 0.5 + CineKit.rnd(i, 22) * (_wall + 1.0)
		_dust.add(Vector3(x, _ceil - 0.3, z), Vector3(0, -2.2 - CineKit.rnd(i, 23) * 1.5, 0), 0.1 + CineKit.rnd(i, 24) * 2.6, 1.6, 0.12, 0.7, Color(0.8, 0.76, 0.7, 0.34))
	# the wall of dust that ends the shot
	_wall_dust = CineKit.Swarm.puffs(self, false)
	_wall_dust.drag = 0.25
	for i: int in 70:
		_wall_dust.add(Vector3((CineKit.rnd(i, 31) - 0.5) * 2.36 * _hw, 0.4 + CineKit.rnd(i, 32) * 4.5, -_wall + 1.0 + CineKit.rnd(i, 33) * 4.0),
			Vector3((CineKit.rnd(i, 34) - 0.5) * 1.5, 0.5, 5.5 + CineKit.rnd(i, 35) * 5.0), 3.5 + CineKit.rnd(i, 36) * 1.3, 3.2, 1.6, 7.5 + CineKit.rnd(i, 37) * 3.0,
			Color(0.66, 0.62, 0.58, 0.75))
	at(3.05, func() -> void: say(str(targets.get("caption", "RUN!"))))


func _build_stage() -> void:
	cam.environment = CineKit.environment(Color(0.01, 0.012, 0.03), Color(0.03, 0.03, 0.06), Color(0.42, 0.46, 0.7), 0.4, Color(0.14, 0.12, 0.16), 0.01, 1.15)
	cam.environment.background_mode = Environment.BG_COLOR
	cam.environment.background_color = Color(0.01, 0.012, 0.025)
	var marble: Material = CineKit.art("marble", Color(0.55, 0.52, 0.5))
	var wall_m: Material = CineKit.art("wallpaper_navy", Color(0.16, 0.2, 0.36))
	var white: Material = CineKit.art("marble_white", Color(0.8, 0.8, 0.82))
	var brass: Material = CineKit.art("brass", Color(0.8, 0.6, 0.25))
	CineKit.box(self, Vector3(16, 0.2, _wall + 16.0), Vector3(0, -0.1, -_wall * 0.5 + 4.0), marble)
	CineKit.box(self, Vector3(16, _ceil, 0.5), Vector3(0, _ceil * 0.5, -_wall - 0.25), wall_m)
	CineKit.box(self, Vector3(16, 0.9, 0.6), Vector3(0, 0.45, -_wall - 0.1), CineKit.art("wood", Color(0.3, 0.2, 0.14)))
	CineKit.box(self, Vector3(16, 0.5, 0.7), Vector3(0, _ceil - 0.25, -_wall - 0.1), white)
	for sx: float in [-1.0, 1.0]:
		CineKit.box(self, Vector3(0.5, _ceil, _wall + 16.0), Vector3(sx * 7.6, _ceil * 0.5, -_wall * 0.5 + 4.0), wall_m)
		# paintings on the back wall, a display case each side
		var fr: MeshInstance3D = CineKit.prop(self, "frame", 1 if sx > 0.0 else 2, Vector3(sx * 4.6, 3.0, -_wall + 0.05))
		fr.scale = Vector3.ONE * 1.5
		CineKit.prop(self, "display_case", 0, Vector3(sx * 5.4, 0, -_wall * 0.35), 0.0)
	CineKit.prop(self, "statue", 0, Vector3(-4.4, 0, -_wall + 2.0), 0.35, true).scale = Vector3.ONE * 0.62
	# four columns in front of the back wall (pivot at the base so they can topple)
	for i: int in 4:
		var col: Node3D = Node3D.new()
		col.position = Vector3(-6.0 + i * 4.0, 0, -_wall + 1.3)
		add_child(col)
		var shaft: MeshInstance3D = MeshInstance3D.new()
		var cm: CylinderMesh = CylinderMesh.new()
		cm.top_radius = 0.36
		cm.bottom_radius = 0.42
		cm.height = _ceil - 0.9
		shaft.mesh = cm
		shaft.material_override = white
		shaft.position.y = 0.4 + (_ceil - 0.9) * 0.5
		col.add_child(shaft)
		CineKit.box(col, Vector3(1.1, 0.4, 1.1), Vector3(0, 0.2, 0), white)
		CineKit.box(col, Vector3(1.05, 0.3, 1.05), Vector3(0, _ceil - 0.4, 0), brass)
		_columns.append(col)
	# coffered ceiling: a grid of slabs, three of which drop
	for ix: int in 4:
		for iz: int in 4:
			var slab: MeshInstance3D = CineKit.box(self, Vector3(3.8, 0.35, 3.3), Vector3(-6.0 + ix * 4.0, _ceil + 0.17, -_wall + 1.7 + iz * 3.4), CineKit.art("plaster", Color(0.7, 0.66, 0.6)))
			if (ix == 1 and iz == 1) or (ix == 2 and iz == 2) or (ix == 1 and iz == 2):
				_slabs.append(slab)
	CineKit.box(self, Vector3(16.5, 0.3, _wall + 16.0), Vector3(0, _ceil + 2.6, -_wall * 0.5 + 4.0), CineKit.flat_mat(Color(0.02, 0.02, 0.04)))
	# chandelier on its chain
	_chandelier = Node3D.new()
	_chandelier.position = Vector3(1.6, _ceil, -_wall * 0.5 + 1.2)
	add_child(_chandelier)
	CineKit.box(_chandelier, Vector3(0.06, 1.5, 0.06), Vector3(0, -0.75, 0), brass)
	var ch: MeshInstance3D = CineKit.prop(_chandelier, "chandelier", 0, Vector3(0, -1.5, 0))
	ch.position.y = -1.5 - ch.mesh.get_aabb().end.y
	CineKit.omni(_chandelier, Vector3(0, -2.0, 0), Color(1.0, 0.78, 0.5), 2.5, 9.0).name = "Glow"
	# one cool key with shadows from the front-left
	_key = CineKit.spot(self, Vector3(-5.5, _ceil - 0.6, 5.5), Vector3(0.5, 1.5, -_wall + 1.0), Color(0.72, 0.82, 1.0), 24.0, 26.0, 46.0, true)


func _build_crack() -> void:
	# main path: across the floor to the wall, then up the wall to the ceiling; jagged but deterministic
	var pts: PackedVector3Array = PackedVector3Array()
	var n_floor: int = 12
	for i: int in n_floor + 1:
		var k: float = float(i) / n_floor
		pts.append(Vector3(0.9 - 0.9 * k + (CineKit.rnd(i, 51) - 0.5) * 0.9 * sin(k * PI), 0.015, lerpf(4.2, -_wall + 0.02, k)))
	var n_wall: int = 10
	var top: float = _ceil if standalone else _ceil - 1.2 # in a level the crack stops short of the real ceiling (the lens rides its tip)
	for i: int in range(1, n_wall + 1):
		var k: float = float(i) / n_wall
		pts.append(Vector3((CineKit.rnd(i, 52) - 0.5) * 1.3 * sin(k * PI) + 0.3 * k, k * top, -_wall + 0.03))
	_path = pts
	var total: float = 0.0
	for i: int in pts.size() - 1:
		total += pts[i].distance_to(pts[i + 1])
	_crack.append(_ribbon(pts, 0.0, 1.0, 0.6, n_floor))
	# side branches sprout as the tip passes
	var run: float = 0.0
	for i: int in pts.size() - 1:
		run += pts[i].distance_to(pts[i + 1])
		if i % 3 != 1:
			continue
		var on_wall: bool = i >= n_floor
		var dir: Vector3 = Vector3(1.0 if CineKit.rnd(i, 53) > 0.5 else -1.0, 0.5 if on_wall else 0.0, 0.0 if on_wall else -0.4).normalized()
		var bp: PackedVector3Array = PackedVector3Array()
		var p: Vector3 = pts[i + 1]
		for j: int in 5:
			bp.append(p)
			p += dir * (0.35 + CineKit.rnd(i * 7 + j, 54) * 0.4) + Vector3(0, (CineKit.rnd(i * 7 + j, 55) - 0.5) * 0.5 if on_wall else 0.0, (CineKit.rnd(i * 7 + j, 56) - 0.5) * 0.5 if not on_wall else 0.0)
		var s0: float = run / total
		_crack.append(_ribbon(bp, s0, minf(s0 + 0.14, 1.0), 0.24, 0 if on_wall else 99))


## A flat jagged strip along `pts`; UV.x runs from u0 to u1 so one `progress` uniform reveals main crack and branches.
func _ribbon(pts: PackedVector3Array, u0: float, u1: float, width: float, floor_count: int) -> MeshInstance3D:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var total: float = 0.0
	for i: int in pts.size() - 1:
		total += pts[i].distance_to(pts[i + 1])
	var run: float = 0.0
	for i: int in pts.size():
		if i > 0:
			run += pts[i].distance_to(pts[i - 1])
		var k: float = run / maxf(total, 0.001)
		var w: float = width * (0.3 + 0.7 * sin(clampf(k * 0.92 + 0.04, 0.0, 1.0) * PI)) * (0.55 + 0.9 * CineKit.rnd(i, 57))
		var u: float = lerpf(u0, u1, k)
		var lift: Vector3 = Vector3(0, 0.0, 0.0)
		st.set_uv(Vector2(u, 0.0))
		st.add_vertex(pts[i] + Vector3(-w, 0, 0) + lift)
		st.set_uv(Vector2(u, 1.0))
		st.add_vertex(pts[i] + Vector3(w, 0, 0) + lift)
	var sh: Shader = Shader.new()
	sh.code = "shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform float progress = 0.0;
uniform float heat = 1.0;
float heat_floor(float h){ return 0.25 + 0.75 * h; }
void fragment(){
	if (UV.x > progress) { discard; }
	float edge = abs(UV.y - 0.5) * 2.0;
	float tip = smoothstep(0.12, 0.0, progress - UV.x) * heat;
	float chip = smoothstep(0.62, 0.8, edge);
	float glow = smoothstep(0.6, 0.0, edge);
	ALBEDO = mix(vec3(0.004, 0.003, 0.006), vec3(0.8, 0.76, 0.7), chip) + vec3(1.0, 0.32, 0.08) * glow * (0.35 + 2.2 * tip) * heat_floor(heat);
}"
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = sh
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("floor_count", floor_count)
	add_child(mi)
	return mi


func _tip(progress: float) -> Vector3:
	var f: float = clampf(progress, 0.0, 1.0) * (_path.size() - 1)
	var i: int = mini(int(f), _path.size() - 2)
	return _path[i].lerp(_path[i + 1], f - i)


func _time_scale(t: float) -> float:
	# the breath before the ceiling lets go
	return 1.0 - 0.6 * CineKit.pulse(t, DROP_T - 0.12, 0.3)


func _shot(t: float) -> void:
	var rumble: float = 0.012 + 0.05 * CineKit.smooth(t / 2.6) + 0.07 * CineKit.smooth(CineKit.seg(t, DROP_T, 4.2))
	var progress: float = CineKit.ease_in(CineKit.seg(t, CRACK_T.x, CRACK_T.y), 1.7)
	for c: MeshInstance3D in _crack:
		(c.material_override as ShaderMaterial).set_shader_parameter("progress", progress)
		(c.material_override as ShaderMaterial).set_shader_parameter("heat", 1.0 - CineKit.smooth(CineKit.seg(t, CRACK_T.y, CRACK_T.y + 0.5)))
	var tip: Vector3 = _tip(progress)
	_hot.position = tip + Vector3(0, 0.3, 0.3)
	_hot.light_energy = 5.0 * CineKit.pulse(t, (CRACK_T.x + CRACK_T.y) * 0.5, (CRACK_T.y - CRACK_T.x) * 0.6)
	# alarm sweep
	for i: int in _alarm.size():
		_alarm[i].rotation.y = t * 4.6 + i * PI
		CineKit.beam_power(_alarm_beams[i], 0.75 + 0.25 * sin(t * 9.0))
	# power flickers and dies when the ceiling goes; moonlight pours through the hole
	var gone: float = CineKit.smooth(CineKit.seg(t, DROP_T, DROP_T + 0.5))
	if _key != null:
		var flick: float = 1.0 - 0.6 * CineKit.pulse(t, 1.1, 0.08) - 0.8 * CineKit.pulse(t, 2.1, 0.1)
		_key.light_energy = 24.0 * flick * (1.0 - 0.72 * gone)
	var hole: float = CineKit.smooth(CineKit.seg(t, DROP_T + 0.25, DROP_T + 0.9))
	CineKit.beam_power(_shaft, hole * 0.9, t)
	_shaft_light.light_energy = 22.0 * hole
	# set pieces
	for i: int in _slabs.size():
		var a: float = t - (DROP_T + i * 0.22)
		var s: MeshInstance3D = _slabs[i]
		if not s.has_meta("y0"):
			s.set_meta("y0", s.position.y)
		var y: float = float(s.get_meta("y0")) - 0.5 * G * a * a if a > 0.0 else float(s.get_meta("y0")) + rumble * 0.4 * sin(t * 31.0 + i)
		s.position.y = maxf(y, 0.2 + i * 0.2)
		s.rotation = Vector3(0.5 + i * 0.3, 0.3 * i, 0.4 - 0.3 * i) * clampf(a * 1.4, 0.0, 1.0) if a > 0.0 else Vector3.ZERO
	for i: int in _columns.size():
		var k: float = CineKit.ease_in(CineKit.seg(t, 3.0 + 0.18 * i, 4.5 + 0.18 * i), 2.4) if i == 1 or i == 2 else 0.0
		_columns[i].rotation = Vector3(1.25 * k, 0, (0.5 if i == 1 else -0.35) * k) + Vector3(sin(t * 23.0 + i), 0, cos(t * 19.0 + i)) * rumble * 0.12
	if _chandelier != null:
		var snap: float = 3.15
		var fall: float = maxf(t - snap, 0.0)
		_chandelier.rotation.z = (0.05 + 0.4 * CineKit.smooth(t / snap)) * sin(t * 5.2) * (1.0 if t < snap else 0.3)
		_chandelier.position.y = maxf(_ceil - 0.5 * G * fall * fall, 1.9)
		(_chandelier.get_node("Glow") as OmniLight3D).light_energy = 2.5 * (0.6 + 0.4 * sin(t * 37.0)) * (1.0 - CineKit.smooth(fall * 2.5))
	# camera
	if t < CRACK_T.x:
		var k: float = CineKit.smooth(t / CRACK_T.x)
		CineKit.look(cam, Vector3(2.9 - 0.5 * k, 0.85, 8.2 - 0.9 * k) + CineKit.shake(t, rumble), Vector3(0, 2.9, -_wall * 0.6), 2.0 + 2.5 * k, 52.0)
	elif t < DROP_T:
		# crash zoom onto the crack, then ride its tip across the floor and up the wall
		var z: float = CineKit.ease_out(CineKit.seg(t, CRACK_T.x, CRACK_T.x + 0.28), 3.0)
		var ride: float = CineKit.smooth(CineKit.seg(t, CRACK_T.x, CRACK_T.y))
		var pos: Vector3 = Vector3(2.4, 0.85, 7.3).lerp(Vector3(1.7, 1.5, 3.6), ride)
		CineKit.look(cam, pos + CineKit.shake(t, rumble * 0.6, 29.0), Vector3(0, 2.9, -_wall * 0.6).lerp(tip + Vector3(0, 0.5 * ride, 0), z), 4.5 - 10.0 * ride, lerpf(52.0, 40.0, z) + 10.0 * CineKit.smooth(CineKit.seg(t, CRACK_T.y - 0.25, DROP_T)))
	else:
		var k: float = CineKit.seg(t, DROP_T, duration)
		var back: float = CineKit.ease_in(CineKit.seg(t, 4.2, duration), 2.0)
		CineKit.look(cam, Vector3(-3.4 + 0.8 * k, 1.05 + 0.3 * k, 8.4 + _back * back) + CineKit.shake(t, rumble * 1.5, 21.0),
			Vector3(0.3, 3.1 - 0.9 * k, -_wall * 0.5), -5.0 + 3.0 * sin(t * 2.0), 56.0)
	_chunks.evaluate(t)
	_dust.evaluate(t)
	_wall_dust.evaluate(t)
	_sparks.evaluate(t)
	bars.flash = 0.0
