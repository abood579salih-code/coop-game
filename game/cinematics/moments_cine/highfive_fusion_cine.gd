extends CineMoment
## THE HIGH-FIVE: two heroes swing in, their hands meet, time drops to 0.1, the camera orbits 180 degrees round the
## contact point while each hero's colour pours down their arm and merges, a shockwave ring and a lens flash, then
## the speed ramps back to 1.0 and they strike the pose.
##
## Params: color_a / color_b (exports, or targets.color_a / color_b). Other targets (all optional):
##   origin      floor point between the two players, local +X pointing from A to B (see origin_between()).
##   crew_a, crew_b   crew model indices (default 0 and 1)
##   caption     String emitted on contact (default "": the Moments "SLAP!" card sits on top by itself)
##   burst       false to skip the gameplay FusionBurstVFX at the release

@export var color_a: Color = Color("e63946")
@export var color_b: Color = Color("3a86ff")

const HIT: float = 0.9
const SLOW_END: float = 1.38
const BACK: float = 1.85

var a: CineKit.Actor
var b: CineKit.Actor
var contact: Vector3 = Vector3(0, 1.7, 0)
var _xa: float = -0.6
var _xb: float = 0.6
var _ring: MeshInstance3D
var _ring2: MeshInstance3D
var _floor_ring: MeshInstance3D
var _core: MeshInstance3D
var _glow_a: OmniLight3D
var _glow_b: OmniLight3D
var _pop: OmniLight3D
var _in_a: CineKit.Swarm
var _out: CineKit.Swarm
var _halo: MeshInstance3D


## Transform for targets.origin from two player positions (feet).
static func origin_between(pos_a: Vector3, pos_b: Vector3) -> Transform3D:
	var x: Vector3 = (pos_b - pos_a) * Vector3(1, 0, 1)
	x = x.normalized() if x.length() > 0.01 else Vector3.RIGHT
	return Transform3D(Basis(x, Vector3.UP, x.cross(Vector3.UP)), (pos_a + pos_b) * 0.5)


func anchor_id() -> String:
	return "highfive_fusion"


func _init() -> void:
	duration = 3.3


func _build() -> void:
	color_a = targets.get("color_a", color_a)
	color_b = targets.get("color_b", color_b)
	if standalone:
		_build_stage()
	a = CineKit.Actor.make(self, int(targets.get("crew_a", 0)))
	b = CineKit.Actor.make(self, int(targets.get("crew_b", 1)))
	a.set_shadows(true)
	b.set_shadows(true)
	# solve where each hero must stand so both right hands land on the contact point
	contact.y = 0.0
	for it: int in 2:
		for who: CineKit.Actor in [a, b]:
			var dirx: float = 1.0 if who == a else -1.0
			who.position = Vector3(-dirx * 0.6, 0, 0)
			who.face(Vector3(dirx, 0, 0))
			_pose(who, 1.0, 0.0, Vector3(0, 1.72 if it == 0 else contact.y, -dirx * 0.0))
			var hand: Vector3 = to_local(who.bone_pos(&"RightHand"))
			if it == 0:
				contact.y += hand.y * 0.5
			elif who == a:
				_xa = who.position.x - hand.x - 0.03
			else:
				_xb = who.position.x - hand.x + 0.03
	contact = Vector3(0, contact.y, 0)
	# energy: each colour streams in along the arm before the hit, mixed sparks drift out of it in slow motion
	_in_a = CineKit.Swarm.stars(self)
	_out = CineKit.Swarm.stars(self)
	_out.drag = 2.2
	for i: int in 120:
		var first: bool = i % 2 == 0
		var src: Vector3 = Vector3((_xa if first else _xb) * (1.0 + CineKit.rnd(i, 1) * 0.6), 0.5 + CineKit.rnd(i, 2) * 1.4, (CineKit.rnd(i, 3) - 0.5) * 0.9)
		var life: float = 0.28 + CineKit.rnd(i, 4) * 0.22
		var born: float = 0.25 + CineKit.rnd(i, 5) * (HIT + 0.42 - 0.25) - life * 0.2
		_in_a.add(src, (contact - src) / life, born, life, 0.3, 0.1, color_a if first else color_b)
	for i: int in 150:
		var d: Vector3 = CineKit.rnd_dir(i, 11)
		d.x *= 0.45 # the burst fans out in the plane between the two heroes
		var col: Color = [color_a, color_b, Color(1.0, 0.95, 0.8)][i % 3]
		_out.add(contact + d * 0.05, d.normalized() * (4.0 + CineKit.rnd(i, 12) * 9.0), HIT + CineKit.rnd(i, 13) * 0.1, 0.5 + CineKit.rnd(i, 14) * 0.5,
			0.36, 0.05, col)
	_ring = CineKit.ring(self, 7.0, Color(1.0, 0.95, 0.85, 1.0))
	_ring.rotation.y = PI * 0.5 # the plane between the two heroes
	_ring2 = CineKit.ring(self, 4.6, color_a.lerp(color_b, 0.5).lightened(0.4), true)
	_floor_ring = CineKit.ring(self, 11.0, Color(1.0, 0.9, 0.7, 0.8))
	_floor_ring.rotation.x = -PI * 0.5
	_floor_ring.position.y = 0.04
	for r: MeshInstance3D in [_ring, _ring2]:
		r.position = contact
	_halo = CineKit.billboard(self, 7.0, color_a.lerp(color_b, 0.5).lightened(0.2), Vector3(0, 1.5, 1.6))
	for i: int in 70: # the fused aura: both colours rising round the pose
		_out.add(Vector3((CineKit.rnd(i, 41) - 0.5) * 2.6, CineKit.rnd(i, 42) * 0.6, (CineKit.rnd(i, 43) - 0.3) * 1.4), Vector3(0, 3.0 + CineKit.rnd(i, 44) * 3.0, 0),
			BACK - 0.1 + CineKit.rnd(i, 45) * 1.4, 0.7 + CineKit.rnd(i, 46) * 0.5, 0.3, 0.06, [color_a, color_b][i % 2])
	_core = CineKit.billboard(self, 1.0, Color(1.0, 0.97, 0.9, 1.0), contact)
	_glow_a = CineKit.omni(self, Vector3(_xa, 1.3, 0.5), color_a, 0.0, 5.0)
	_glow_b = CineKit.omni(self, Vector3(_xb, 1.3, 0.5), color_b, 0.0, 5.0)
	_pop = CineKit.omni(self, contact, Color(1.0, 0.95, 0.85), 0.0, 12.0)
	if str(targets.get("caption", "")) != "":
		at(HIT, func() -> void: say(str(targets["caption"])))
	if targets.get("burst", true):
		at(SLOW_END, func() -> void:
			if playing and ResourceLoader.exists(FusionBurstVFX.SCENE_PATH):
				FusionBurstVFX.play_fusion(self, to_global(contact), color_a, color_b))


func _build_stage() -> void:
	cam.environment = CineKit.environment(Color(0.012, 0.014, 0.04), Color(0.05, 0.05, 0.12), Color(0.4, 0.45, 0.7), 0.5, Color(0.06, 0.06, 0.14), 0.02, 1.1)
	var floor_m: StandardMaterial3D = CineKit.flat_mat(Color(0.05, 0.055, 0.1), 0.25, 0.4)
	var disc: MeshInstance3D = MeshInstance3D.new()
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = 30.0
	cm.bottom_radius = 30.0
	cm.height = 0.2
	cm.radial_segments = 48
	disc.mesh = cm
	disc.material_override = floor_m
	disc.position.y = -0.1
	add_child(disc)
	for r: float in [3.2, 6.5]:
		var ring_m: MeshInstance3D = MeshInstance3D.new()
		var tm: TorusMesh = TorusMesh.new()
		tm.inner_radius = r - 0.05
		tm.outer_radius = r + 0.05
		tm.rings = 64
		ring_m.mesh = tm
		ring_m.material_override = CineKit.glow_mat(Color(1.0, 0.75, 0.3), 1.2)
		ring_m.scale.y = 0.2
		ring_m.position.y = 0.01
		add_child(ring_m)
	# a ring of pillars of light far back so the orbit has parallax
	for i: int in 14:
		var ang: float = TAU * i / 14.0
		var c: Color = [color_a, color_b][i % 2]
		CineKit.box(self, Vector3(0.16, 11.0, 0.16), Vector3(sin(ang) * 15.0, 5.5, cos(ang) * 15.0), CineKit.glow_mat(c, 1.6))
		CineKit.ground_glow(self, Vector3(sin(ang) * 13.2, 0.02, cos(ang) * 13.2), Vector2(2.0, 2.0), Color(c.r, c.g, c.b, 0.25)).scale = Vector3(1, 1, 3.5)
		CineKit.box(self, Vector3(2.4, 14.0, 2.4), Vector3(sin(ang + 0.22) * 21.0, 7.0, cos(ang + 0.22) * 21.0), CineKit.flat_mat(Color(0.04, 0.045, 0.09), 0.8))
	var key: SpotLight3D = CineKit.spot(self, Vector3(0.0, 7.0, 4.5), Vector3(0, 1.2, 0), Color(1.0, 0.95, 0.9), 22.0, 16.0, 30.0, true)
	key.name = "Key"
	CineKit.spot(self, Vector3(0.0, 6.0, -5.0), Vector3(0, 1.2, 0), Color(0.75, 0.85, 1.0), 16.0, 16.0, 32.0)


## Arm and body for the swing. k: 0 wind-up .. 1 hands together. after: 0..1 follow-through into the hero pose.
func _pose(who: CineKit.Actor, k: float, after: float, point: Vector3) -> void:
	who.act(&"idle", 0.0)
	who.stance(&"relaxed")
	who.aim(&"RightUpperArm", Vector3(0.35, 0.1, 0.95), 1.0 - k) # wound back
	who.aim(&"RightLowerArm", Vector3(0.1, 0.9, 0.5), 1.0 - k)
	who.aim(&"LeftUpperArm", Vector3(-0.35, -0.8, -0.45))
	who.aim(&"LeftLowerArm", Vector3(-0.1, -0.2, -1.0))
	who.aim(&"RightUpperLeg", Vector3(0.12, -1, -0.38))
	who.aim(&"RightLowerLeg", Vector3(0.08, -1, 0.22))
	who.aim(&"LeftUpperLeg", Vector3(-0.14, -1, 0.3))
	who.bend(&"Spine", Vector3(-10.0 * k, lerpf(28.0, -16.0, k), 0))
	if k > 0.0:
		who.reach_to(to_global(point), k * (1.0 - after))
	if after > 0.0:
		who.stance(&"fist_up" if who == a else &"crossed", after)


func _time_scale(t: float) -> float:
	if t < HIT - 0.07:
		return 1.0
	if t < SLOW_END:
		return lerpf(1.0, 0.1, CineKit.smooth(CineKit.seg(t, HIT - 0.07, HIT)))
	return lerpf(0.1, 1.0, CineKit.ease_in(CineKit.seg(t, SLOW_END, BACK), 2.0))


func _shot(t: float) -> void:
	var swing: float = CineKit.ease_in(CineKit.seg(t, 0.45, HIT), 2.2)
	var after: float = CineKit.spring(CineKit.seg(t, BACK - 0.2, BACK + 0.55), 1.0, 5.0)
	var step_in: float = CineKit.ease_out(CineKit.seg(t, 0.0, HIT), 2.0)
	var recoil: float = 0.35 * CineKit.ease_out(CineKit.seg(t, SLOW_END, BACK + 0.2), 2.0)
	var cam_side: Vector3 = Vector3(0, 0, -1) # where the camera ends: the heroes turn to it for the pose
	for who: CineKit.Actor in [a, b]:
		var dirx: float = 1.0 if who == a else -1.0
		var x_end: float = _xa if who == a else _xb
		who.position = Vector3(x_end - dirx * (1.5 * (1.0 - step_in) + recoil), 0, 0)
		who.face(Vector3(dirx, 0, 0).lerp(cam_side, 0.8 * CineKit.smooth(after)).normalized())
		_pose(who, swing, clampf(after, 0.0, 1.2), contact)
		if t < HIT * 0.8:
			who.act(&"run", t * 1.2 + (0.0 if who == a else 0.35), true, 0.6 * (1.0 - step_in))
		who.position.y = 0.1 * sin(step_in * PI)
	# ---- the hit
	var since: float = t - HIT
	var hit: float = 1.0 if since >= 0.0 else 0.0
	var charge: float = CineKit.smooth(CineKit.seg(t, 0.3, HIT))
	CineKit.ring_set(_ring, CineKit.ease_out(since / 0.5, 2.5) * 0.95, hit * (1.0 - CineKit.smooth(since / 0.5)) * 1.0, 0.035)
	CineKit.ring_set(_ring2, CineKit.ease_out(since / 0.34, 2.0) * 0.9, hit * (1.0 - CineKit.smooth(since / 0.34)) * 0.55, 0.06)
	CineKit.ring_set(_floor_ring, CineKit.ease_out((since - 0.03) / 0.6, 2.0) * 0.95, (1.0 if since > 0.03 else 0.0) * (1.0 - CineKit.smooth((since - 0.03) / 0.6)) * 0.8, 0.03)
	_core.scale = Vector3.ONE * (0.25 * charge * (1.0 - hit) + hit * (0.4 + 3.2 * exp(-18.0 * since) + 0.35 * (1.0 - CineKit.smooth(CineKit.seg(t, SLOW_END, BACK)))) * (1.0 - CineKit.smooth(CineKit.seg(t, BACK, BACK + 0.4))) + 0.001)
	_pop.light_energy = hit * (30.0 * exp(-14.0 * since) + 5.0 * (1.0 - CineKit.smooth(CineKit.seg(t, SLOW_END, BACK + 0.3))))
	_glow_a.light_energy = 5.0 * charge + 3.0 * CineKit.smooth(after)
	_glow_b.light_energy = 5.0 * charge + 3.0 * CineKit.smooth(after)
	_glow_a.position.x = a.position.x
	_glow_b.position.x = b.position.x
	bars.flash = hit * 0.85 * exp(-55.0 * since)
	_halo.scale = Vector3.ONE * (0.001 + clampf(after, 0.0, 1.1) * (0.9 + 0.06 * sin(t * 9.0)))
	# ---- camera: push in low, 180 degree orbit through the slow motion, settle on the pose
	var orbit_k: float = CineKit.smooth(CineKit.seg(t, HIT - 0.06, SLOW_END + 0.12))
	var ang: float = 0.42 + PI * orbit_k - 0.42 * CineKit.smooth(CineKit.seg(t, BACK, duration))
	var radius: float = lerpf(5.4, 3.3, CineKit.ease_out(t / HIT, 2.0)) + 0.5 * CineKit.smooth(CineKit.seg(t, SLOW_END, duration))
	# the orbit arcs up and over a shoulder so the hands are never hidden behind a hero
	var el: float = -0.16 + 1.3 * sin(orbit_k * PI) - 0.18 * CineKit.smooth(CineKit.seg(t, BACK, duration))
	var height: float = radius * sin(el)
	radius *= cos(el)
	var kick: Vector3 = CineKit.shake(t, 0.05 * exp(-30.0 * since) * hit + 0.05 * CineKit.pulse(t, BACK - 0.1, 0.2), 60.0)
	var tgt: Vector3 = contact + Vector3(0, -0.25 * CineKit.smooth(CineKit.seg(t, BACK, duration)), 0)
	CineKit.look(cam, CineKit.orbit(contact, radius, height, ang) + kick, tgt, 6.0 * sin(orbit_k * PI) - 3.0 * (1.0 - orbit_k),
		lerpf(46.0, 38.0, CineKit.ease_out(t / HIT, 2.0)) + 5.0 * exp(-20.0 * since) * hit + 2.0 * CineKit.smooth(CineKit.seg(t, SLOW_END, duration)))
	_in_a.evaluate(t)
	_out.evaluate(t)
