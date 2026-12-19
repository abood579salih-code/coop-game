class_name LightingRig
extends Node3D
## The runtime light rig for one level: night sky, WorldEnvironment (AgX, glow, SSAO, SSIL, SSR, fog, volumetric fog),
## moonlight, practical lights, reflection probes and the alarm beacons. Built by LevelLighting.apply().
## Quality-dependent things (which lights cast shadows, post effects, probes, distance fade) are re-applied whenever the
## Gfx preset changes. Alarm: red rotating beacons plus a colour-grade shift while Game.alarm_level > 0 or phase is GETAWAY.
## Light budget: at most Gfx preset "shadow_lights" omni/spot lights have shadows, in priority order (lower number first).

const SKY_SHADER: Shader = preload("res://render/night_sky.gdshader")

const MOON_COLOR: Color = Color(0.60, 0.72, 1.0)
const WARM: Color = Color(1.0, 0.76, 0.48)
const SODIUM: Color = Color(1.0, 0.68, 0.32)
const GOLD: Color = Color(1.0, 0.80, 0.42)
const STEEL: Color = Color(0.66, 0.78, 1.0)
const RED: Color = Color(1.0, 0.14, 0.10)
const CASE_GLOW: Color = Color(0.70, 0.92, 1.0)
## Fixed manual exposure per zone (no auto-exposure): the rig blends between these by where the camera stands.
const EXPOSURE_STREET: float = 1.25
const EXPOSURE_INTERIOR: float = 0.92
const EXPOSURE_VAULT: float = 0.78
## AgX shoulder (research: white 6 to 8, contrast about 1.15). Tuned by eye in the shot tour.
const AGX_WHITE: float = 7.0
const AGX_CONTRAST: float = 1.15
const ALARM_AMBIENT: Color = Color(0.55, 0.08, 0.10)

var env: Environment
var moon: DirectionalLight3D
var fog_density: float = 0.0035
var vfog_density: float = 0.010

var _lights: Array[Light3D] = []
var _shadow_candidates: Array[Dictionary] = []
var _probes: Array[ReflectionProbe] = []
var _rain: RainFX
var _shafts: Array[FogVolume] = []
var _area_lights: Array[Light3D] = []
var _beacons: Array[Node3D] = []
var _beacon_mesh: Mesh
var _beacon_mat: StandardMaterial3D
var _sky_mat: ShaderMaterial
var _base_ambient: Color
var _base_fog: Color
var _base_moon_color: Color
var _base_moon_energy: float
var _base_sat: float = 1.08
var _alarm: float = 0.0
var _alarm_target: float = 0.0
var _route_lights: Array[Light3D] = []
var _route: float = 0.0
var _route_target: float = 0.0
var _last_look_a: float = -1.0
var _last_look_r: float = -1.0
var _zones: Array[Dictionary] = [] ## [{box: AABB, exposure: float}], first match wins; no match = EXPOSURE_STREET
var _exposure: float = EXPOSURE_STREET
var _look: int = 0
var _finish: ScreenFinish


func _ready() -> void:
	Gfx.changed.connect(_apply_quality)
	Game.alarm_level_changed.connect(func(_l: int) -> void: _refresh_alarm_target())
	Game.phase_changed.connect(func(_p: Game.Phase) -> void: _refresh_alarm_target())
	_refresh_alarm_target()
	if Cli.has("force-alarm"):
		_alarm_target = 1.0
		_alarm = 1.0
	_apply_alarm_look()
	set_process(_alarm_target > 0.0 or _alarm > 0.0)


# ---- Environment and sky ---------------------------------------------------------------------------------------------

## moon_dir points from the scene toward the moon. Ambient is a flat cool colour (probes override it indoors).
func setup_environment(moon_dir: Vector3, ambient: Color, ambient_energy: float) -> void:
	_sky_mat = ShaderMaterial.new()
	_sky_mat.shader = SKY_SHADER
	_sky_mat.set_shader_parameter("moon_dir", moon_dir.normalized())
	var sky: Sky = Sky.new()
	sky.sky_material = _sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = ambient
	env.ambient_light_energy = ambient_energy
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = EXPOSURE_STREET
	env.tonemap_white = 1.6
	env.tonemap_agx_white = AGX_WHITE ## 4.6+: where scene white clips to display white; lower rolls highlights off sooner
	env.tonemap_agx_contrast = AGX_CONTRAST
	env.glow_intensity = 0.9
	env.glow_strength = 1.0
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.1
	env.glow_hdr_scale = 2.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	for i: int in 7:
		env.set_glow_level(i, [0.0, 0.4, 0.8, 1.0, 0.7, 0.3, 0.0][i])
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.2
	env.adjustment_saturation = _base_sat
	env.adjustment_color_correction = ColorGrade.get_lut(0)
	env.fog_light_color = Color(0.10, 0.115, 0.15)
	env.fog_light_energy = 1.0
	env.fog_sky_affect = 0.0
	env.fog_aerial_perspective = 0.12
	env.volumetric_fog_albedo = Color(0.80, 0.88, 1.0)
	env.volumetric_fog_emission = Color(0, 0, 0)
	env.volumetric_fog_length = 55.0
	env.volumetric_fog_detail_spread = 2.0
	env.volumetric_fog_gi_inject = 0.2
	env.volumetric_fog_ambient_inject = 0.15
	env.volumetric_fog_anisotropy = 0.72
	env.volumetric_fog_temporal_reprojection_enabled = true
	_base_ambient = ambient
	_base_fog = env.fog_light_color
	var we: WorldEnvironment = WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = env
	add_child(we)


func add_moon(moon_dir: Vector3, energy: float = 0.95) -> void:
	moon = DirectionalLight3D.new()
	moon.name = "Moon"
	moon.light_color = MOON_COLOR
	moon.light_energy = energy
	moon.light_angular_distance = 0.5
	moon.shadow_enabled = true
	moon.shadow_bias = 0.04
	moon.shadow_normal_bias = 1.2
	moon.directional_shadow_split_1 = 0.18
	moon.directional_shadow_blend_splits = true
	moon.directional_shadow_fade_start = 0.85
	moon.light_volumetric_fog_energy = 1.6
	moon.basis = Basis.looking_at(-moon_dir.normalized(), Vector3.UP)
	add_child(moon)
	_base_moon_color = MOON_COLOR
	_base_moon_energy = energy


# ---- Practical lights ------------------------------------------------------------------------------------------------

## shadow_priority 0 = never shadowed, otherwise the lower the number the sooner it gets a shadow budget slot.
func omni(nm: String, pos: Vector3, color: Color, energy: float, light_range: float, shadow_priority: int = 0,
		atten: float = 1.6, fog: float = 1.0) -> OmniLight3D:
	var l: OmniLight3D = OmniLight3D.new()
	l.name = nm
	l.position = pos
	l.light_color = color
	l.light_energy = energy
	l.omni_range = light_range
	l.omni_attenuation = atten
	l.omni_shadow_mode = OmniLight3D.SHADOW_DUAL_PARABOLOID
	l.light_specular = 0.5
	l.light_volumetric_fog_energy = fog
	l.shadow_bias = 0.04
	l.shadow_normal_bias = 0.55
	add_child(l)
	_register(l, shadow_priority)
	return l


func spot(nm: String, pos: Vector3, target: Vector3, color: Color, energy: float, light_range: float, angle: float,
		shadow_priority: int = 0, atten: float = 1.3, fog: float = 1.0) -> SpotLight3D:
	var l: SpotLight3D = SpotLight3D.new()
	l.name = nm
	var dir: Vector3 = (target - pos).normalized()
	var up: Vector3 = Vector3.FORWARD if absf(dir.dot(Vector3.UP)) > 0.95 else Vector3.UP
	l.transform = Transform3D(Basis.looking_at(dir, up), pos)
	l.light_color = color
	l.light_energy = energy
	l.spot_range = light_range
	l.spot_angle = angle
	l.spot_attenuation = atten
	l.spot_angle_attenuation = 1.4
	l.light_specular = 0.5
	l.light_volumetric_fog_energy = fog
	l.shadow_bias = 0.03
	l.shadow_normal_bias = 0.5
	add_child(l)
	_register(l, shadow_priority)
	return l


func _register(l: Light3D, shadow_priority: int) -> void:
	l.set_meta("base_color", l.light_color)
	_lights.append(l)
	if shadow_priority > 0:
		_shadow_candidates.append({"light": l, "prio": shadow_priority})


## A street lamp pool: a downward sodium spot.
func street_lamp(nm: String, pos: Vector3, shadow_priority: int = 0, energy: float = 16.0) -> SpotLight3D:
	return spot(nm, pos, pos + Vector3.DOWN, SODIUM, energy, 16.0, 64.0, shadow_priority, 1.2, 1.5)


## Gold getaway-route marker: dark until the GETAWAY phase, then fades in (gold means "go here"). Not tinted by the alarm.
func route_light(nm: String, pos: Vector3, energy: float = 7.0, light_range: float = 8.0) -> OmniLight3D:
	var l: OmniLight3D = omni(nm, pos, GOLD, 0.0, light_range, 0, 1.4, 4.0)
	l.set_meta("route_energy", energy)
	l.set_meta("is_route", true)
	l.light_specular = 0.2
	_route_lights.append(l)
	return l


# ---- Reflection probes -----------------------------------------------------------------------------------------------

## Box probe, rendered once. Interior probes drop the sky and replace the flat outdoor ambient with a dim warm one.
func probe(nm: String, center: Vector3, size: Vector3, interior: bool, ambient: Color = Color(0.9, 0.72, 0.55),
		ambient_energy: float = 0.55) -> ReflectionProbe:
	var p: ReflectionProbe = ReflectionProbe.new()
	p.name = nm
	p.position = center
	p.size = size
	p.update_mode = ReflectionProbe.UPDATE_ONCE
	p.box_projection = true
	p.interior = interior
	p.enable_shadows = true
	p.max_distance = maxf(size.x, size.z) * 0.8
	p.intensity = 1.0
	if interior:
		p.ambient_mode = ReflectionProbe.AMBIENT_COLOR
		p.ambient_color = ambient
		p.ambient_color_energy = ambient_energy
	add_child(p)
	_probes.append(p)
	return p


## Drizzle that follows the camera outdoors (hidden inside the given interior boxes and below the High preset).
func add_rain(interior: Array[AABB]) -> void:
	_rain = RainFX.new()
	_rain.interior = interior
	add_child(_rain)


# ---- Light shafts and area lights --------------------------------------------------------------------------------------

## A soft cone of fog under a lamp head so the lamp's volumetric energy reads as a visible shaft. `pos` is the lamp head.
## Volumetric fog only (High and up); the FogVolume is hidden at lower presets.
func lamp_shaft(pos: Vector3, radius: float = 2.6, height: float = 6.5, color: Color = Color(1.0, 0.74, 0.46), density: float = 0.06) -> FogVolume:
	var fv: FogVolume = FogVolume.new()
	fv.name = "Shaft%d" % _shafts.size()
	fv.shape = RenderingServer.FOG_VOLUME_SHAPE_CONE
	fv.size = Vector3(radius * 2.0, height, radius * 2.0)
	fv.position = pos + Vector3(0, -height * 0.5, 0)
	var fm: FogMaterial = FogMaterial.new()
	fm.density = density
	fm.albedo = color
	fm.emission = color * 0.004
	fm.height_falloff = 0.0
	fm.edge_fade = 0.6
	fv.material = fm
	add_child(fv)
	_shafts.append(fv)
	return fv


## A box of fog (the atrium skylight shaft): the moon's volumetric energy makes the god ray inside it.
func box_shaft(nm: String, center: Vector3, size: Vector3, color: Color, density: float) -> FogVolume:
	var fv: FogVolume = FogVolume.new()
	fv.name = nm
	fv.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	fv.size = size
	fv.position = center
	var fm: FogMaterial = FogMaterial.new()
	fm.density = density
	fm.albedo = color
	fm.edge_fade = 0.5
	fv.material = fm
	add_child(fv)
	_shafts.append(fv)
	return fv


## A rectangular ceiling panel (AreaLight3D, Godot 4.7+): soft wrap light and a visible rectangular highlight on marble.
## Skipped silently where the class does not exist. `facing` is the direction the panel shines.
func area_panel(nm: String, pos: Vector3, size: Vector2, color: Color, energy: float, light_range: float,
		facing: Vector3 = Vector3.DOWN) -> Light3D:
	if not ClassDB.class_exists("AreaLight3D"):
		return null
	var l: Light3D = ClassDB.instantiate("AreaLight3D") as Light3D
	l.name = nm
	var up: Vector3 = Vector3.FORWARD if absf(facing.dot(Vector3.UP)) > 0.95 else Vector3.UP
	l.transform = Transform3D(Basis.looking_at(facing, up), pos)
	l.light_color = color
	l.light_energy = energy
	l.set("area_size", size)
	l.set("area_range", light_range)
	l.light_specular = 0.6
	add_child(l)
	_area_lights.append(l)
	return l


# ---- Alarm beacons ---------------------------------------------------------------------------------------------------

## A red rotating beacon: small emissive housing and two opposed shadowless spots that sweep round. Hidden until alarm.
func beacon(pos: Vector3, light_range: float = 15.0) -> Node3D:
	if _beacon_mesh == null:
		var m: SphereMesh = SphereMesh.new()
		m.radius = 0.22
		m.height = 0.36
		m.radial_segments = 12
		m.rings = 5
		_beacon_mesh = m
		_beacon_mat = StandardMaterial3D.new()
		_beacon_mat.albedo_color = Color(0.4, 0.02, 0.02)
		_beacon_mat.emission_enabled = true
		_beacon_mat.emission = RED
		_beacon_mat.emission_energy_multiplier = 4.0
	var b: Node3D = Node3D.new()
	b.name = "Beacon%d" % _beacons.size()
	b.position = pos
	var housing: MeshInstance3D = MeshInstance3D.new()
	housing.mesh = _beacon_mesh
	housing.material_override = _beacon_mat
	housing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.add_child(housing)
	for side: float in [1.0, -1.0]:
		var l: SpotLight3D = SpotLight3D.new()
		l.light_color = RED
		l.light_energy = 14.0
		l.spot_range = light_range
		l.spot_angle = 24.0
		l.spot_attenuation = 0.8
		l.light_specular = 0.2
		l.light_volumetric_fog_energy = 2.0
		l.basis = Basis.looking_at(Vector3(0, -0.12, -side), Vector3.UP)
		l.set_meta("base_energy", 14.0)
		b.add_child(l)
		_lights.append(l)
	b.visible = false
	add_child(b)
	_beacons.append(b)
	return b


func _refresh_alarm_target() -> void:
	var t: float = 0.0
	if Game.phase == Game.Phase.GETAWAY or Game.alarm_level >= 2:
		t = 1.0
	elif Game.alarm_level >= 1:
		t = 0.6
	if Cli.has("force-alarm"):
		t = 1.0
	_alarm_target = t
	_route_target = 1.0 if Game.phase == Game.Phase.GETAWAY or Cli.has("force-alarm") else 0.0
	set_process(true)


## Fixed exposure per zone: the first box containing the camera wins, otherwise the street value. Eased, never reactive
## to scene brightness, so there is no auto-exposure pumping.
func set_exposure_zones(zones: Array[Dictionary]) -> void:
	_zones = zones
	set_process(true)


func _update_exposure(delta: float) -> void:
	if env == null or _zones.is_empty():
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	var target: float = EXPOSURE_STREET
	var look: int = 0
	for z: Dictionary in _zones:
		if (z["box"] as AABB).has_point(cam.global_position):
			target = float(z["exposure"])
			look = int(z.get("look", 0))
			break
	_exposure = lerpf(_exposure, target, 1.0 - exp(-3.0 * delta))
	env.tonemap_exposure = _exposure
	if look != _look: # the LUT swaps at the door (a zone change is a cut, not a blend)
		_look = look
		env.adjustment_color_correction = ColorGrade.get_lut(look)


func _process(delta: float) -> void:
	_update_exposure(delta)
	_alarm = move_toward(_alarm, _alarm_target, delta * 1.6)
	_route = move_toward(_route, _route_target, delta * 0.8)
	if _alarm > 0.0:
		var spin: float = delta * (3.2 + 2.2 * _alarm)
		for b: Node3D in _beacons:
			b.rotate_y(spin)
	_apply_alarm_look()
	if _finish != null:
		_finish.set_alarm(_alarm)
	if _alarm <= 0.0 and _alarm_target <= 0.0 and _route <= 0.0 and _route_target <= 0.0 and _zones.is_empty():
		set_process(false)


## Colour-grade shift and beacon intensity for the current alarm blend (0 calm, 1 full alarm).
func _apply_alarm_look() -> void:
	if env == null:
		return
	var a: float = _alarm
	# Skip all the light/env writes when nothing moved: touching light params every frame can invalidate shadow caches.
	if is_equal_approx(a, _last_look_a) and is_equal_approx(_route, _last_look_r) and (a <= 0.0 and _route <= 0.0):
		return
	_last_look_a = a
	_last_look_r = _route
	env.ambient_light_color = _base_ambient.lerp(ALARM_AMBIENT, a * 0.8)
	# Every practical light bleeds toward villain red as the alarm rises (route lights stay gold).
	for l: Light3D in _lights:
		if is_instance_valid(l) and not l.has_meta("is_route"):
			l.light_color = (l.get_meta("base_color", l.light_color) as Color).lerp(Color(1.0, 0.16, 0.10), a * 0.7)
	var pulse: float = 0.75 + 0.25 * sin(Time.get_ticks_msec() * 0.006)
	for r: Light3D in _route_lights:
		if is_instance_valid(r):
			r.light_energy = float(r.get_meta("route_energy")) * _route * pulse
	env.fog_light_color = _base_fog.lerp(Color(0.25, 0.03, 0.05), a * 0.7)
	env.adjustment_saturation = _base_sat + 0.12 * a
	env.adjustment_contrast = 1.2 + 0.08 * a
	if moon != null:
		moon.light_color = _base_moon_color.lerp(Color(0.85, 0.55, 0.65), a * 0.5)
		moon.light_energy = _base_moon_energy * (1.0 - 0.25 * a)
	for b: Node3D in _beacons:
		b.visible = a > 0.01
		for c: Node in b.get_children():
			if c is SpotLight3D:
				(c as SpotLight3D).light_energy = float(c.get_meta("base_energy")) * a
	if _beacon_mat != null:
		_beacon_mat.emission_energy_multiplier = 1.0 + 4.0 * a


# ---- Quality ---------------------------------------------------------------------------------------------------------

func _apply_quality() -> void:
	if env == null:
		return
	var d: Dictionary = Gfx.data()
	Gfx.apply_to_environment(env, fog_density, vfog_density)
	if moon != null:
		moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if int(d["dir_splits"]) >= 4 \
				else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		moon.directional_shadow_max_distance = float(d["dir_distance"])
	var sorted: Array[Dictionary] = _shadow_candidates.duplicate()
	sorted.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return int(x["prio"]) < int(y["prio"]))
	var budget: int = int(d["shadow_lights"])
	for i: int in sorted.size():
		(sorted[i]["light"] as Light3D).shadow_enabled = i < budget
	var fade: float = float(d["light_fade"])
	for l: Light3D in _lights:
		l.distance_fade_enabled = true
		l.distance_fade_begin = 55.0 * fade
		l.distance_fade_shadow = 32.0 * fade
		l.distance_fade_length = 14.0
	for p: ReflectionProbe in _probes:
		p.visible = bool(d["probes"])
	var shafts_on: bool = bool(d["shafts"]) and int(d["vfog"]) > 0
	for fv: FogVolume in _shafts:
		fv.visible = shafts_on
	for al: Light3D in _area_lights:
		al.visible = bool(d["area"])
	if moon != null:
		moon.shadow_contact_shadows_allow = bool(d["contact"]) # needs project setting lights_and_shadows/contact_shadow
	ArtMats.set_rain(int(d["rain"]) > 0)
	if _rain != null:
		_rain.enabled_by_preset = int(d["rain"]) > 0


## Called by LevelLighting once the rig is built.
func finish() -> void:
	_finish = ScreenFinish.new()
	add_child(_finish)
	_apply_quality()
