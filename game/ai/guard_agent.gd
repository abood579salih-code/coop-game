class_name GuardAgent
extends Node3D
## Gray-box body for one guard, the same on every peer. Holds no logic: GuardManager pushes state into it.
## Swap it for a real model by setting GuardManager.agent_scene to a scene whose root has these three methods.

const MARKS: Array = ["", "?", "!", "?", "", "@"] # indexed by GuardBrain.State
const CLIP_HZ: float = 5.0 ## wall clipping rate of the cone, only while it is visible
const CONE_SEGMENTS: int = 16
const CONE_CULL_M: float = 45.0 ## cone and clip raycasts are skipped beyond this distance from every local camera / player
const LIGHT_CULL_M: float = 30.0 ## guard flashlight SpotLight3D is switched off beyond this distance
const REF_REFRESH_MS: int = 500 ## the camera / player position cache is rebuilt at most this often (shared by all guards)
const CONE_Y: float = 0.06
const REACTION_SUSPICION: float = 0.5 ## STUNNED with at least this suspicion is the "!" reaction beat (spot sets 1.0, a catch sets 0.0)
const METER_RED_AT: float = 0.7
const METER_SIZE: Vector2 = Vector2(1.2, 0.2) # chunky enough to read at 8 m (was 0.9 x 0.12, about 8 px tall at 720p)
const COL_CALM: Color = Color(1.0, 0.97, 0.75, 0.12)
const COL_AMBER: Color = Color(1.0, 0.7, 0.15, 0.2)
const COL_SEARCH: Color = Color(1.0, 0.45, 0.08, 0.24)
const COL_CHASE: Color = Color(1.0, 0.1, 0.08, 0.3)
const METER_SHADER: String = """shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never;
uniform float fill = 0.0;
uniform vec4 fill_color : source_color = vec4(1.0, 0.75, 0.15, 1.0);
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	bool on = UV.x <= fill;
	ALBEDO = on ? fill_color.rgb : vec3(0.05);
	ALPHA = on ? 1.0 : 0.7;
	if (UV.y < 0.12 || UV.y > 0.88 || UV.x < 0.02 || UV.x > 0.98) { ALBEDO = vec3(0.0); ALPHA = 0.9; } // dark outline so it reads on any floor
}
"""

const CONE_SHADER: String = """shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;
uniform vec4 color : source_color = vec4(1.0, 1.0, 1.0, 0.1);
uniform float radii[17]; // 0..1 of the drawn length, one per fan edge (wall clipping)
void vertex() {
	int i = int(UV.x + 0.5);
	VERTEX.xz *= radii[clamp(i, 0, 16)];
}
void fragment() {
	ALBEDO = color.rgb;
	ALPHA = color.a;
}
"""

## Debug toggle: draw the old always-on wedge (fov_deg, cone_draw_range). Off by default; launch with `--show-cones`
## (or set this true in a test before the agent enters the tree). Normal play shows only the flashlight beam at suspicion >= investigate_at.
static var debug_cones: bool = OS.get_cmdline_args().has("--show-cones") or OS.get_cmdline_user_args().has("--show-cones")
static var _beam_shader: Shader
static var _mesh: CapsuleMesh
static var _nose: BoxMesh
static var _mat: StandardMaterial3D

## Set false (before add_child) to keep the gray-box capsule, e.g. in tests that only need the API.
var use_rigged_visual: bool = DisplayServer.get_name() != "headless"

var _mark: Label3D
var _speech: Label3D
var _speech_left: float = 0.0
static var _cone_meshes: Dictionary = {} # fov_deg -> unit-radius fan, shared
static var _meter_mesh: QuadMesh
static var _meter_shader: Shader
static var _cone_shader: Shader

## Read by GuardEyes (ui/hud/guard_eyes.gd): suspicion 0..1 and 0 calm, 1 alert (investigate / search), 2 chase or reaction beat.
var suspicion_view: float = 0.0
var state_view: int = 0
var config: GuardConfig
var cone: MeshInstance3D
var cone_color: Color = Color(0, 0, 0, 0)
var meter: MeshInstance3D

var _last_state: int = -1
var _last_mark_key: int = -1
var _cone_mat: ShaderMaterial
var show_cone: bool = true ## false hides the floor wedge only; meter and marks stay (level data "show_cone")
var los_mask: int = 1 ## physics layers that clip the cone, same as GuardManager.los_mask (perception LOS)
var cone_radii := PackedFloat32Array() ## 17 values 0..1, reused, pushed to the shader
var ray_func: Callable ## optional override (from: Vector3, to: Vector3) -> float hit distance or -1.0; tests / headless stubs
var _clip_t: float = -1.0
var _look_offset: float = 0.0
static var _ref_pos := PackedVector3Array() ## camera + player positions, shared by every guard
static var _ref_msec: int = -100000
var _far: bool = false ## beyond CONE_CULL_M of every reference position: no cone, no clip rays
var _dark: bool = false ## flashlight forced off (far away or knocked out)
var _near_t: float = 0.0
var _ray: PhysicsRayQueryParameters3D
var _meter_mat: ShaderMaterial
var _pulse_t: float = 0.0
var _flash: MeshInstance3D
var _flash_left: float = 0.0
var _slump_target: float = 0.0

func _ready() -> void:
	add_to_group(&"guard_agents")
	if _mesh == null: # one mesh + one material shared by every guard
		_mat = StandardMaterial3D.new()
		_mat.albedo_color = Color(0.25, 0.3, 0.55)
		_mesh = CapsuleMesh.new()
		_mesh.radius = 0.4
		_mesh.height = 1.8
		_mesh.material = _mat
		_nose = BoxMesh.new()
		_nose.size = Vector3(0.2, 0.2, 0.5)
		_nose.material = _mat
	var body := MeshInstance3D.new()
	body.mesh = _mesh
	body.position.y = 0.9
	add_child(body)
	var nose := MeshInstance3D.new() # shows which way the guard faces
	nose.mesh = _nose
	nose.position = Vector3(0.0, 1.5, -0.5)
	add_child(nose)
	# Interim rigged body (crew GLB). On failure the gray-box capsule stays, same pattern as Player._setup_crew.
	if use_rigged_visual and GuardVisual.attach(self):
		body.hide()
		nose.hide()
	elif use_rigged_visual:
		push_warning("guard visual failed to load for %s, using capsule" % name)
	_mark = _label(2.3, 96)
	_speech = _label(2.8, 40)
	if config == null:
		config = GuardConfig.new()
	_build_cone()
	_build_meter()
	_refresh()

## GuardManager hands over the shared config so the wedge matches what the guard really sees.
func set_config(c: GuardConfig) -> void:
	config = c
	if cone != null:
		_build_cone()
		_refresh()

## Head turn from the brain (radians, relative to the body). Rigged body: whole model by half (no head bone override); the beam follows fully.
func set_look_offset(v: float) -> void:
	if absf(v - _look_offset) < 0.002:
		return
	_look_offset = v
	if cone != null:
		cone.rotation.y = v
	var vis: Node = get_node_or_null("GuardVisual")
	if vis is GuardVisual:
		(vis as GuardVisual).set_look_offset(v)

func set_show_cone(v: bool) -> void:
	show_cone = v
	_apply_cone_color(sin(_pulse_t * 4.0) * 0.5 + 0.5)

func set_los_mask(m: int) -> void:
	los_mask = m

func set_guard_state(new_state: int, p_suspicion: float) -> void:
	_last_state = new_state
	suspicion_view = clampf(p_suspicion, 0.0, 1.0)
	_refresh()

## Cheap per-frame push of the live suspicion (the state callback alone misses the slow fill).
func set_suspicion(v: float) -> void:
	v = clampf(v, 0.0, 1.0)
	if absf(v - suspicion_view) > 0.005:
		suspicion_view = v
		_refresh()

## True during the reaction beat: STUNNED right after spotting a hero (suspicion 1.0), as opposed to the caught or power stun (0).
func is_reaction() -> bool:
	return _last_state == GuardBrain.State.STUNNED and suspicion_view >= REACTION_SUSPICION

## Cone colour for a state and suspicion; alpha 0 = hidden. Static so tests and other bodies can reuse it.
static func cone_color_for(state: int, suspicion: float, reaction: bool, pulse: float = 0.0) -> Color:
	var s: GuardBrain.State = state as GuardBrain.State
	if s == GuardBrain.State.CHASE or reaction:
		return COL_CHASE
	if s == GuardBrain.State.STUNNED:
		return Color(0, 0, 0, 0)
	var base: Color = COL_CALM
	if s == GuardBrain.State.INVESTIGATE:
		base = COL_AMBER
	elif s == GuardBrain.State.SEARCH:
		base = COL_SEARCH
		base.a *= 1.0 + 0.35 * pulse
		return base
	return base.lerp(COL_AMBER, clampf(suspicion, 0.0, 1.0) * 0.85) # tint toward amber as suspicion rises

func _refresh() -> void:
	if _mark == null:
		return
	var reaction: bool = is_reaction()
	var key: int = _last_state * 2 + (1 if reaction else 0)
	if key != _last_mark_key:
		_last_mark_key = key
		if reaction:
			_mark.text = "!"
		else:
			_mark.text = MARKS[_last_state] if _last_state >= 0 and _last_state < MARKS.size() else ""
	if reaction or _last_state == GuardBrain.State.CHASE:
		state_view = 2
	elif _last_state == GuardBrain.State.INVESTIGATE or _last_state == GuardBrain.State.SEARCH:
		state_view = 1
	else:
		state_view = 0
	_apply_cone_color(0.0 if _last_state != GuardBrain.State.SEARCH else sin(_pulse_t * 4.0) * 0.5 + 0.5)
	if meter != null:
		var show: bool = suspicion_view > 0.02
		meter.visible = show
		if show:
			_meter_mat.set_shader_parameter("fill", suspicion_view)
			_meter_mat.set_shader_parameter("fill_color", Color(1.0, 0.12, 0.1) if suspicion_view >= METER_RED_AT else Color(1.0, 0.75, 0.15))

func _apply_cone_color(pulse: float) -> void:
	if cone == null:
		return
	var c: Color = cone_color_for(_last_state, suspicion_view, is_reaction(), pulse)
	if not debug_cones:
		var attentive: bool = suspicion_view >= config.investigate_at and _last_state != GuardBrain.State.STUNNED
		c = Color(1.0, 0.95, 0.78, config.beam_alpha) if attentive or is_reaction() else Color(0, 0, 0, 0)
	cone.visible = c.a > 0.0 and show_cone and not _far
	if c != cone_color:
		cone_color = c
		_cone_mat.set_shader_parameter("color", c)

## Drawn length: the real detect range, capped by config.cone_draw_range (view_range 14 is drawn as 9).
func _cone_length() -> float:
	return minf(config.view_range, config.cone_draw_range) if debug_cones else config.beam_length

func _cone_fov() -> float:
	return config.fov_deg if debug_cones else config.beam_fov_deg

func _build_cone() -> void:
	var fov: float = _cone_fov()
	var length: float = _cone_length()
	if not _cone_meshes.has(fov):
		var pts := PackedVector3Array()
		var idx := PackedInt32Array()
		var half: float = deg_to_rad(fov * 0.5)
		var uvs := PackedVector2Array()
		pts.append(Vector3(0.0, CONE_Y, 0.0))
		uvs.append(Vector2(0.0, 0.0))
		for i: int in CONE_SEGMENTS + 1:
			uvs.append(Vector2(float(i), 0.0)) # fan edge index, read by the shader
			var a: float = lerpf(-half, half, float(i) / CONE_SEGMENTS)
			pts.append(Vector3(sin(a), CONE_Y, -cos(a))) # unit radius, forward is -Z like the guard
		for i: int in CONE_SEGMENTS:
			idx.append_array(PackedInt32Array([0, i + 1, i + 2]))
		var arr: Array = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = pts
		arr[Mesh.ARRAY_TEX_UV] = uvs
		arr[Mesh.ARRAY_INDEX] = idx
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		_cone_meshes[fov] = m
	if cone == null:
		cone = MeshInstance3D.new()
		cone.name = "VisionCone"
		cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if _cone_shader == null:
			_cone_shader = Shader.new()
			_cone_shader.code = CONE_SHADER
			_beam_shader = Shader.new()
			_beam_shader.code = CONE_SHADER.replace("blend_mix", "blend_add") # unshaded additive flashlight beam, no light node
		_cone_mat = ShaderMaterial.new()
		_cone_mat.shader = _cone_shader if debug_cones else _beam_shader
		_cone_mat.render_priority = -1
		cone_radii.resize(CONE_SEGMENTS + 1)
		cone_radii.fill(1.0)
		_cone_mat.set_shader_parameter("radii", cone_radii)
		cone.material_override = _cone_mat
		add_child(cone)
	cone.mesh = _cone_meshes[fov]
	cone.scale = Vector3(length, 1.0, length) # the only per-guard change; the mesh is never rebuilt

func _build_meter() -> void:
	if _meter_mesh == null:
		_meter_mesh = QuadMesh.new()
		_meter_mesh.size = METER_SIZE
		_meter_shader = Shader.new()
		_meter_shader.code = METER_SHADER
	meter = MeshInstance3D.new()
	meter.name = "SuspicionMeter"
	meter.mesh = _meter_mesh
	meter.position.y = 1.95
	meter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_meter_mat = ShaderMaterial.new()
	_meter_mat.shader = _meter_shader
	meter.material_override = _meter_mat
	meter.visible = false
	add_child(meter)

func show_bark(_bark_id: StringName, line: String) -> void:
	_speech.text = line
	_speech_left = 3.0

## Hit feedback (every peer, via GuardManager._rpc_hit): a short white flash, and on a knockout the body slumps 80 degrees
## about X until the guard wakes (GuardManager calls clear_slump when the state leaves STUNNED).
func hit_react(down: bool, kind: StringName = &"hit") -> void:
	_flash_left = 0.12
	if _flash == null:
		_flash = MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.5
		sm.height = 1.0
		var fm := StandardMaterial3D.new()
		fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fm.albedo_color = Color(1, 1, 1, 0.55)
		fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sm.material = fm
		_flash.mesh = sm
		_flash.position.y = 1.1
		_flash.scale = Vector3(1.0, 1.7, 1.0)
		_flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_flash)
	var fm2: StandardMaterial3D = (_flash.mesh as SphereMesh).material as StandardMaterial3D
	if fm2 != null:
		fm2.albedo_color = Color(1.0, 0.5, 0.1, 0.55) if kind == &"burn" else Color(1, 1, 1, 0.55)
	_flash.visible = true
	if down:
		_slump_target = deg_to_rad(80.0)

func clear_slump() -> void:
	_slump_target = 0.0

func tick(delta: float) -> void:
	if _flash_left > 0.0:
		_flash_left -= delta
		if _flash_left <= 0.0 and _flash != null:
			_flash.visible = false
	if not is_equal_approx(rotation.x, _slump_target):
		rotation.x = move_toward(rotation.x, _slump_target, 5.0 * delta)
	_near_t -= delta
	if _near_t <= 0.0:
		_near_t = float(REF_REFRESH_MS) / 1000.0
		_update_distance_cull()
	if cone != null and cone.visible:
		if _clip_t < 0.0:
			_clip_t = fmod(float(get_instance_id() % 997) / 997.0, 1.0) / CLIP_HZ # stagger per guard
		_clip_t -= delta
		if _clip_t <= 0.0:
			_clip_t = 1.0 / CLIP_HZ
			update_cone_clip()
	if _last_state == GuardBrain.State.SEARCH: # gentle pulse: colour only, no mesh work
		_pulse_t += delta
		_apply_cone_color(sin(_pulse_t * 4.0) * 0.5 + 0.5)
	if _speech_left > 0.0:
		_speech_left -= delta
		if _speech_left <= 0.0:
			_speech.text = ""

## Distances to the cached camera / player positions (rebuilt every REF_REFRESH_MS, not per guard per frame).
## With no camera or players (headless tests) nothing is culled.
func _update_distance_cull() -> void:
	if not is_inside_tree():
		return
	var now: int = Time.get_ticks_msec()
	if now - _ref_msec >= REF_REFRESH_MS:
		_ref_msec = now
		_ref_pos.clear()
		var cam: Camera3D = get_viewport().get_camera_3d()
		if cam != null:
			_ref_pos.append(cam.global_position)
		for n: Node in get_tree().get_nodes_in_group(&"players"):
			if n is Node3D:
				_ref_pos.append((n as Node3D).global_position)
	var nearest: float = INF
	for p: Vector3 in _ref_pos:
		nearest = minf(nearest, global_position.distance_to(p))
	var far: bool = not _ref_pos.is_empty() and nearest > CONE_CULL_M
	var knocked: bool = _last_state == GuardBrain.State.STUNNED
	var dark: bool = knocked or (not _ref_pos.is_empty() and nearest > LIGHT_CULL_M)
	if far != _far:
		_far = far
		_apply_cone_color(sin(_pulse_t * 4.0) * 0.5 + 0.5)
	if dark != _dark:
		_dark = dark
		var v: Node = get_node_or_null("GuardVisual")
		if v is GuardVisual and (v as GuardVisual).flashlight != null:
			(v as GuardVisual).flashlight.visible = not dark

func _label(y: float, size: int) -> Label3D:
	var l := Label3D.new()
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = size
	l.position.y = y
	l.no_depth_test = true
	add_child(l)
	return l

## Re-measures where walls stop each of the 17 fan edges and pushes it to the shader (no mesh or array allocation).
## Same layers as perception LOS. Does nothing when there is no physics space.
func update_cone_clip() -> void:
	if cone == null or not is_inside_tree():
		return
	var length: float = _cone_length()
	var half: float = deg_to_rad(_cone_fov() * 0.5)
	var eye: Vector3 = global_position + Vector3(0.0, config.eye_height, 0.0)
	var space: PhysicsDirectSpaceState3D = null
	if not ray_func.is_valid():
		var w: World3D = get_world_3d()
		if w == null:
			return
		space = w.direct_space_state
		if space == null:
			return
		if _ray == null:
			_ray = PhysicsRayQueryParameters3D.new()
		_ray.from = eye
		_ray.collision_mask = los_mask
	for i: int in CONE_SEGMENTS + 1:
		var a: float = lerpf(-half, half, float(i) / CONE_SEGMENTS)
		var local := Vector3(sin(a), 0.0, -cos(a))
		var dir: Vector3 = cone.global_transform.basis * local
		var to: Vector3 = eye + dir * length
		var d: float = -1.0
		if ray_func.is_valid():
			d = float(ray_func.call(eye, to))
		else:
			_ray.to = to
			var hit: Dictionary = space.intersect_ray(_ray)
			if not hit.is_empty() and not (hit["collider"] is CharacterBody3D): # a hero in the way is not cover
				d = eye.distance_to(hit["position"] as Vector3)
		cone_radii[i] = 1.0 if d < 0.0 else clampf(d / length, 0.0, 1.0)
	_cone_mat.set_shader_parameter("radii", cone_radii)
