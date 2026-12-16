class_name GuardAgent
extends Node3D
## Gray-box body for one guard, the same on every peer. Holds no logic: GuardManager pushes state into it.
## Swap it for a real model by setting GuardManager.agent_scene to a scene whose root has these three methods.

const MARKS: Array = ["", "?", "!", "?", "", "@"] # indexed by GuardBrain.State
const CONE_MAX_LEN: float = 9.0 ## drawn length cap in metres (view_range is 14, a longer wedge floods the floor)
const CONE_SEGMENTS: int = 16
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

static var _mesh: CapsuleMesh
static var _nose: BoxMesh
static var _mat: StandardMaterial3D

var _mark: Label3D
var _speech: Label3D
var _speech_left: float = 0.0
static var _cone_meshes: Dictionary = {} # fov_deg -> unit-radius fan, shared
static var _meter_mesh: QuadMesh
static var _meter_shader: Shader

## Read by GuardEyes (ui/hud/guard_eyes.gd): suspicion 0..1 and 0 calm, 1 alert (investigate / search), 2 chase or reaction beat.
var suspicion_view: float = 0.0
var state_view: int = 0
var config: GuardConfig
var cone: MeshInstance3D
var cone_color: Color = Color(0, 0, 0, 0)
var meter: MeshInstance3D

var _last_state: int = -1
var _last_mark_key: int = -1
var _cone_mat: StandardMaterial3D
var _meter_mat: ShaderMaterial
var _pulse_t: float = 0.0

func _ready() -> void:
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
	_mark = _label(2.3, 96)
	_speech = _label(2.8, 40)
	add_to_group(&"guard_agents")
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
	cone.visible = c.a > 0.0
	if c != cone_color:
		cone_color = c
		_cone_mat.albedo_color = c

func _build_cone() -> void:
	var fov: float = config.fov_deg
	var length: float = minf(config.view_range, CONE_MAX_LEN)
	if not _cone_meshes.has(fov):
		var pts := PackedVector3Array()
		var idx := PackedInt32Array()
		var half: float = deg_to_rad(fov * 0.5)
		pts.append(Vector3(0.0, CONE_Y, 0.0))
		for i: int in CONE_SEGMENTS + 1:
			var a: float = lerpf(-half, half, float(i) / CONE_SEGMENTS)
			pts.append(Vector3(sin(a), CONE_Y, -cos(a))) # unit radius, forward is -Z like the guard
		for i: int in CONE_SEGMENTS:
			idx.append_array(PackedInt32Array([0, i + 1, i + 2]))
		var arr: Array = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = pts
		arr[Mesh.ARRAY_INDEX] = idx
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		_cone_meshes[fov] = m
	if cone == null:
		cone = MeshInstance3D.new()
		cone.name = "VisionCone"
		cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_cone_mat = StandardMaterial3D.new()
		_cone_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_cone_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_cone_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_cone_mat.disable_receive_shadows = true
		_cone_mat.render_priority = -1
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

func tick(delta: float) -> void:
	if _last_state == GuardBrain.State.SEARCH: # gentle pulse: colour only, no mesh work
		_pulse_t += delta
		_apply_cone_color(sin(_pulse_t * 4.0) * 0.5 + 0.5)
	if _speech_left > 0.0:
		_speech_left -= delta
		if _speech_left <= 0.0:
			_speech.text = ""

func _label(y: float, size: int) -> Label3D:
	var l := Label3D.new()
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = size
	l.position.y = y
	l.no_depth_test = true
	add_child(l)
	return l
