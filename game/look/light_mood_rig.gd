class_name LightMoodRig
extends Node3D
## Ready-to-use mood dressing for L2 (clockwork amber) and L3 (abyss). Self-contained: builds lights + particles under `parent`,
## touches no level file. Budget: at most 3 shadowed lights per mood (the main thread's LightingRig caps scene-wide, so call
## set_shadows(false) on the low Gfx tiers). Everything is parented to this node: queue_free() removes it all.
##   var rig := LightMoodRig.build(level_root, &"clockwork_amber", Vector3(0, 0, 0), Vector3(24, 8, 24))
## center = floor-level centre of the play area, size = its extents (x, height, z).

var kind: StringName = &""
var shadow_lights: Array[Light3D] = []
var _tweens: Array[Tween] = []


static func build(parent: Node3D, mood: StringName, center: Vector3 = Vector3.ZERO, size: Vector3 = Vector3(24, 8, 24)) -> LightMoodRig:
	var rig := LightMoodRig.new()
	rig.name = "LightMoodRig_%s" % mood
	rig.kind = mood
	parent.add_child(rig)
	rig.position = center
	match mood:
		&"clockwork_amber": rig._clockwork(size)
		&"abyss_green": rig._abyss(size)
	return rig


func set_shadows(on: bool) -> void:
	for l in shadow_lights:
		l.shadow_enabled = on


# ---------------------------------------------------------------------------- L2
## Swinging pendulum spot (moving shadows), brass-warm fill lamp, faint teal rim from the other side, drifting dust motes.
func _clockwork(size: Vector3) -> void:
	var pivot := Node3D.new()
	pivot.name = "PendulumPivot"
	pivot.position = Vector3(0, size.y, 0)
	add_child(pivot)
	var spot := SpotLight3D.new()
	spot.name = "PendulumLight"
	spot.light_color = Color(1.0, 0.70, 0.30)
	spot.light_energy = 9.0
	spot.spot_range = size.y * 1.8
	spot.spot_angle = 48.0
	spot.spot_attenuation = 0.8
	spot.shadow_enabled = true
	spot.shadow_bias = 0.04
	spot.light_volumetric_fog_energy = 1.4
	spot.position = Vector3(0, -size.y * 0.15, 0)
	spot.rotation_degrees = Vector3(-90, 0, 0)
	pivot.add_child(spot)
	shadow_lights.append(spot)
	# The bob: a brass sphere on a rod so the light visibly hangs from something.
	var bob := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.28
	sm.height = 0.56
	bob.mesh = sm
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color(0.85, 0.6, 0.22)
	bm.metallic = 1.0
	bm.roughness = 0.3
	bm.emission_enabled = true
	bm.emission = Color(1.0, 0.66, 0.26)
	bm.emission_energy_multiplier = 1.6
	bob.material_override = bm
	bob.position = Vector3(0, -size.y * 0.15, 0)
	bob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pivot.add_child(bob)
	# swing: ±26 deg around X and a lazy Z drift, sinusoidal ease so it reads as a pendulum
	var swing := create_tween().set_loops()
	swing.tween_property(pivot, "rotation_degrees:x", 26.0, 2.2).from(-26.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	swing.tween_property(pivot, "rotation_degrees:x", -26.0, 2.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tweens.append(swing)
	var drift := create_tween().set_loops()
	drift.tween_property(pivot, "rotation_degrees:z", 8.0, 5.1).from(-8.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	drift.tween_property(pivot, "rotation_degrees:z", -8.0, 5.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tweens.append(drift)

	var fill := OmniLight3D.new()
	fill.name = "BrassFill"
	fill.light_color = Color(1.0, 0.62, 0.28)
	fill.light_energy = 2.2
	fill.omni_range = size.x * 0.7
	fill.position = Vector3(0, size.y * 0.35, 0)
	add_child(fill)
	var flick := create_tween().set_loops()
	flick.tween_property(fill, "light_energy", 2.6, 0.9).set_trans(Tween.TRANS_SINE)
	flick.tween_property(fill, "light_energy", 1.9, 1.3).set_trans(Tween.TRANS_SINE)
	_tweens.append(flick)

	var rim := OmniLight3D.new()
	rim.name = "TealRim"
	rim.light_color = Color(0.25, 0.75, 0.75)
	rim.light_energy = 0.7
	rim.omni_range = size.x * 1.0
	rim.position = Vector3(size.x * 0.45, size.y * 0.6, -size.z * 0.15)
	add_child(rim)

	add_child(_dust_motes(size, Color(1.0, 0.82, 0.5, 0.55), 70))


func _dust_motes(size: Vector3, tint: Color, amount: int) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = "DustMotes"
	p.amount = amount
	p.lifetime = 14.0
	p.preprocess = 14.0
	p.visibility_aabb = AABB(-size * 0.6, size * 1.2)
	p.position = Vector3(0, size.y * 0.5, 0)
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = size * 0.5
	pm.gravity = Vector3(0.02, 0.012, 0.0)
	pm.initial_velocity_min = 0.02
	pm.initial_velocity_max = 0.12
	pm.direction = Vector3(0.4, 0.3, 0.2)
	pm.spread = 180.0
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.35
	pm.turbulence_noise_scale = 3.0
	pm.scale_min = 0.5
	pm.scale_max = 1.2
	var curve := CurveTexture.new()
	var c := Curve.new()
	c.add_point(Vector2(0, 0))
	c.add_point(Vector2(0.15, 1))
	c.add_point(Vector2(0.85, 1))
	c.add_point(Vector2(1, 0))
	curve.curve = c
	pm.scale_curve = curve
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.05, 0.05)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = tint
	m.albedo_texture = _soft_dot()
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.disable_receive_shadows = true
	q.material = m
	p.draw_pass_1 = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


static var _dot_tex: Texture2D
static func _soft_dot() -> Texture2D:
	if _dot_tex == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 32
		t.height = 32
		_dot_tex = t
	return _dot_tex


# ---------------------------------------------------------------------------- L3
## Caustic-like moving light (spot projector, slowly rotating/swaying), slow drips, low green mist, acid accent lights.
func _abyss(size: Vector3) -> void:
	var caustic := SpotLight3D.new()
	caustic.name = "CausticLight"
	caustic.light_color = Color(0.45, 0.95, 0.85)
	caustic.light_energy = 22.0
	caustic.spot_range = size.y * 2.2
	caustic.spot_angle = 55.0
	caustic.spot_attenuation = 0.5
	caustic.light_projector = caustic_texture()
	caustic.shadow_enabled = true
	caustic.shadow_bias = 0.05
	caustic.light_volumetric_fog_energy = 1.6
	caustic.position = Vector3(0, size.y, 0)
	caustic.rotation_degrees = Vector3(-90, 0, 0)
	add_child(caustic)
	shadow_lights.append(caustic)
	# Wobble: slow twist plus gentle sway -> the projected network crawls over the floor like water light.
	var twist := create_tween().set_loops()
	twist.tween_property(caustic, "rotation_degrees:z", 360.0, 38.0).from(0.0) # Euler YXZ: Z spins about the beam
	_tweens.append(twist)
	var sway := create_tween().set_loops()
	sway.tween_property(caustic, "rotation_degrees:x", -84.0, 6.5).from(-96.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	sway.tween_property(caustic, "rotation_degrees:x", -96.0, 6.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tweens.append(sway)
	var breathe := create_tween().set_loops()
	breathe.tween_property(caustic, "light_energy", 27.0, 3.1).set_trans(Tween.TRANS_SINE)
	breathe.tween_property(caustic, "light_energy", 16.0, 4.3).set_trans(Tween.TRANS_SINE)
	_tweens.append(breathe)

	# acid accents (unshadowed): toxic green at one flank, a sick yellow-green at the other
	var spots: Array = [[Vector3(-0.38, 0.5, 0.2), Color(0.55, 1.0, 0.15), 2.2], [Vector3(0.4, 0.45, -0.1), Color(0.75, 1.0, 0.1), 1.4]]
	for i in spots.size():
		var o := OmniLight3D.new()
		o.name = "AcidAccent%d" % i
		o.light_color = spots[i][1]
		o.light_energy = spots[i][2]
		o.omni_range = size.x * 0.7
		o.position = Vector3(spots[i][0].x * size.x, spots[i][0].y * size.y, spots[i][0].z * size.z)
		add_child(o)
		var pulse := create_tween().set_loops()
		pulse.tween_interval(0.7 * i)
		pulse.tween_property(o, "light_energy", spots[i][2] * 1.5, 1.4 + i * 0.6).set_trans(Tween.TRANS_SINE)
		pulse.tween_property(o, "light_energy", spots[i][2] * 0.6, 2.1 + i * 0.5).set_trans(Tween.TRANS_SINE)
		_tweens.append(pulse)

	# slow drifting mist (FogVolume; needs volumetric fog on in the Environment)
	var fv := FogVolume.new()
	fv.name = "AbyssMist"
	fv.size = Vector3(size.x, size.y * 0.4, size.z)
	fv.position = Vector3(0, size.y * 0.2, 0)
	var fm := FogMaterial.new()
	fm.density = 0.05
	fm.albedo = Color(0.10, 0.45, 0.40)
	fm.emission = Color(0.0, 0.10, 0.08)
	fm.height_falloff = 1.2
	fv.material = fm
	add_child(fv)
	var mist := create_tween().set_loops()
	mist.tween_property(fv, "position:x", 2.0, 11.0).from(-2.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	mist.tween_property(fv, "position:x", -2.0, 11.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tweens.append(mist)

	add_child(_drips(size))
	var motes := _dust_motes(size, Color(0.6, 1.0, 0.8, 0.4), 60)
	motes.name = "Plankton"
	(motes.process_material as ParticleProcessMaterial).gravity = Vector3(0, 0.03, 0)
	add_child(motes)


func _drips(size: Vector3) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = "Drips"
	p.amount = 24
	p.lifetime = 2.6
	p.preprocess = 3.0
	p.visibility_aabb = AABB(-size * 0.6, size * 1.2)
	p.position = Vector3(0, size.y, 0)
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(size.x * 0.5, 0.05, size.z * 0.5)
	pm.gravity = Vector3(0, -3.2, 0)
	pm.initial_velocity_max = 0.1
	pm.scale_min = 0.6
	pm.scale_max = 1.1
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.03, 0.16)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = Color(0.6, 1.0, 0.5, 0.6)
	m.albedo_texture = _soft_dot()
	q.material = m
	p.draw_pass_1 = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


## Procedural caustic network (cellular noise ridges) for SpotLight3D.light_projector. Cached.
static var _caustic: Texture2D
static func caustic_texture() -> Texture2D:
	if _caustic != null:
		return _caustic
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_CELLULAR
	n.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	n.frequency = 0.05
	n.fractal_type = FastNoiseLite.FRACTAL_NONE
	var img := Image.create(256, 256, false, Image.FORMAT_L8)
	for y in 256:
		for x in 256:
			var v: float = n.get_noise_2d(x, y) * 0.5 + 0.5
			v = pow(clampf(1.0 - v * 2.2, 0.0, 1.0), 1.6) * 1.1 + 0.10
			# radial fade so the spot has no hard edge
			var d: float = Vector2(x - 128, y - 128).length() / 128.0
			v *= clampf(1.2 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(v, v, v, 1.0))
	_caustic = ImageTexture.create_from_image(img)
	return _caustic
