class_name GadgetFx
extends RefCounted
## Juice for the gadgets: positional sounds from assets/audio/gadgets (plus the shared pack), one-shot particle bursts,
## light flashes and squash-pops. Everything is cosmetic, runs on every peer from the gadget's host broadcast, and does
## nothing in a headless run. Budget: a burst is one GPUParticles3D of at most 48 quads, freed when done; no per-frame
## work while idle.

const AUDIO: String = "res://assets/audio/"
const SOUNDS: Dictionary = {
	&"glass_smash": "gadgets/glass_smash.ogg", &"keypad_beep": "gadgets/keypad_beep.ogg",
	&"keypad_ok": "gadgets/keypad_ok.ogg", &"keypad_bad": "gadgets/keypad_bad.ogg",
	&"card_swipe": "gadgets/card_swipe.ogg", &"card_pickup": "gadgets/card_pickup.ogg",
	&"card_denied": "gadgets/card_denied.ogg", &"vault_open": "gadgets/vault_open.ogg",
	&"zip_hook": "gadgets/zip_hook.ogg", &"zip_whirr": "gadgets/zip_whirr.ogg", &"zip_land": "gadgets/zip_land.ogg",
	&"truck_jingle": "gadgets/truck_jingle.ogg", &"truck_horn": "gadgets/truck_horn.ogg",
	&"engine_rev": "gadgets/engine_rev.ogg", &"alarm_hit": "alarms/alarm_hit.ogg",
}
const LOOPS: Array[StringName] = [&"zip_whirr", &"truck_jingle"]

static var _streams: Dictionary = {}
static var _mats: Dictionary = {}


static func enabled() -> bool:
	return DisplayServer.get_name() != "headless"


static func stream(id: StringName) -> AudioStream:
	if _streams.has(id):
		return _streams[id]
	var path: String = AUDIO + str(SOUNDS.get(id, ""))
	var s: AudioStream = null
	if SOUNDS.has(id) and ResourceLoader.exists(path):
		s = load(path) as AudioStream
		if s is AudioStreamOggVorbis and LOOPS.has(id):
			s = (s as AudioStreamOggVorbis).duplicate()
			(s as AudioStreamOggVorbis).loop = true
	_streams[id] = s
	return s


## One-shot positional sound at `pos` (world), freed when it ends.
static func play_at(parent: Node, id: StringName, pos: Vector3, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	if not enabled() or parent == null or not parent.is_inside_tree():
		return
	var s: AudioStream = stream(id)
	if s == null:
		return
	var p: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	p.stream = s
	p.volume_db = volume_db
	p.pitch_scale = pitch
	p.unit_size = 6.0
	p.max_distance = 60.0
	parent.add_child(p)
	p.global_position = pos
	p.finished.connect(p.queue_free)
	p.play()


## A looping positional sound that follows `node` (child of it). Returns the player so the caller can stop it.
static func loop_on(node: Node3D, id: StringName, volume_db: float = -4.0) -> AudioStreamPlayer3D:
	if not enabled() or node == null:
		return null
	var s: AudioStream = stream(id)
	if s == null:
		return null
	var p: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	p.stream = s
	p.volume_db = volume_db
	p.unit_size = 6.0
	p.max_distance = 60.0
	node.add_child(p)
	p.play()
	return p


static func stop_loop(p: AudioStreamPlayer3D) -> void:
	if p != null and is_instance_valid(p):
		p.queue_free()


static func _mat(color: Color, glow: float) -> StandardMaterial3D:
	var key: String = "%s_%s" % [color.to_html(), glow]
	if _mats.has(key):
		return _mats[key]
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = color
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if glow > 0.0 else BaseMaterial3D.SHADING_MODE_PER_PIXEL
	if color.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
	_mats[key] = m
	return m


## One-shot burst of small quads (glass shards, sparks, confetti). `spread` in degrees, `up` biases the direction.
static func burst(parent: Node, pos: Vector3, color: Color, amount: int = 32, speed: float = 5.0, size: float = 0.08,
		life: float = 0.9, spread: float = 180.0, gravity: float = -12.0, glow: float = 0.0) -> void:
	if not enabled() or parent == null or not parent.is_inside_tree():
		return
	var ps: GPUParticles3D = GPUParticles3D.new()
	ps.amount = clampi(amount, 1, 48)
	ps.one_shot = true
	ps.explosiveness = 0.95
	ps.lifetime = life
	ps.local_coords = false
	var pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = spread
	pm.initial_velocity_min = speed * 0.5
	pm.initial_velocity_max = speed
	pm.gravity = Vector3(0, gravity, 0)
	pm.angular_velocity_min = -540.0
	pm.angular_velocity_max = 540.0
	pm.scale_min = 0.5
	pm.scale_max = 1.3
	ps.process_material = pm
	var q: QuadMesh = QuadMesh.new()
	q.size = Vector2(size, size * 1.6)
	q.material = _mat(color, glow)
	ps.draw_pass_1 = q
	parent.add_child(ps)
	ps.global_position = pos
	ps.emitting = true
	ps.finished.connect(ps.queue_free)


## A short light pop (keypad accept, vault unlock, smash). Shadowless, tight range.
static func flash(parent: Node, pos: Vector3, color: Color, energy: float = 3.0, time: float = 0.35, range_m: float = 5.0) -> void:
	if not enabled() or parent == null or not parent.is_inside_tree():
		return
	var l: OmniLight3D = OmniLight3D.new()
	l.light_color = color
	l.light_energy = energy
	l.omni_range = range_m
	l.shadow_enabled = false
	parent.add_child(l)
	l.global_position = pos
	var tw: Tween = l.create_tween()
	tw.tween_property(l, "light_energy", 0.0, time)
	tw.tween_callback(l.queue_free)


## Squash-and-stretch pop on a visual node (never on bodies that carry gameplay scale).
static func pop(node: Node3D, amount: float = 0.25, time: float = 0.25) -> void:
	if not enabled() or node == null or not node.is_inside_tree():
		return
	if not node.has_meta(&"_pop_base"):
		node.set_meta(&"_pop_base", node.scale)
	var base: Vector3 = node.get_meta(&"_pop_base")
	var old: Variant = node.get_meta(&"_pop_tween", null)
	if old is Tween and (old as Tween).is_valid():
		(old as Tween).kill()
	var tw: Tween = node.create_tween()
	node.set_meta(&"_pop_tween", tw)
	tw.tween_property(node, "scale", base * Vector3(1.0 + amount, 1.0 - amount, 1.0 + amount), time * 0.3)
	tw.tween_property(node, "scale", base, time * 0.7).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


## Shared unshaded or lit material for gadget meshes (one per colour).
static func mat(color: Color, emissive: float = 0.0) -> StandardMaterial3D:
	var key: String = "m_%s_%s" % [color.to_html(), emissive]
	if _mats.has(key):
		return _mats[key]
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = color
	if color.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emissive > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emissive
	_mats[key] = m
	return m


static func box(parent: Node3D, size: Vector3, pos: Vector3, m: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.material_override = m
	parent.add_child(mi)
	return mi
