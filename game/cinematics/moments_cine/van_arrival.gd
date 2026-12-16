extends CineMoment
## OPENING NIGHT: the crew's van screeches in on the wet street, the side door slides open, the four heroes spill
## out one by one, and the camera whips round to a low-angle line-up, then looks over their heads at the museum.
##
## targets (all optional):
##   origin      Node3D / Transform3D / Vector3: centre of the line-up; local -Z is "towards the museum", the van stops
##               3.8 m behind (+Z). With an origin the real level is the set; without, a small street is built.
##   crew        Array[int]: crew model index per line-up slot, left to right (default [2, 0, 1, 3])
##   caption     String (default "OPENING NIGHT")

const LAND_X: Array[float] = [-2.3, -0.78, 0.78, 2.3]
const EXIT_T0: float = 2.55
const EXIT_GAP: float = 0.4
const JUMP: float = 0.55
const VAN_Z: float = 3.9
const POSES: Array[StringName] = [&"fist_up", &"crossed", &"hips", &"hips"]

var van: CineVan
var crew: Array[CineKit.Actor] = []
var _rain: CineKit.Rain
var _smoke: CineKit.Swarm
var _spray: CineKit.Swarm
var _twinkle: CineKit.Swarm
var _rim: SpotLight3D
var _key: OmniLight3D
var _search: Array[Node3D] = []


func _init() -> void:
	duration = 7.6


func _build() -> void:
	if standalone:
		var set_: Dictionary = CineSets.street(self, false)
		cam.environment = set_["env"]
		_search.assign(set_["search"])
	van = CineVan.make(self, 1.0)
	var order: Array = targets.get("crew", [2, 0, 1, 3])
	for i: int in 4:
		var a: CineKit.Actor = CineKit.Actor.make(self, int(order[i % order.size()]))
		a.set_shadows(i == 1 or i == 2)
		crew.append(a)
	_rain = CineKit.Rain.make(self, 300)
	# tyre smoke and road spray, born along the skid
	_smoke = CineKit.Swarm.puffs(self, false)
	_smoke.drag = 1.6
	_spray = CineKit.Swarm.puffs(self, true)
	_spray.gravity = Vector3(0, -9.0, 0)
	_spray.floor_y = 0.02
	for i: int in 46:
		var born: float = 0.75 + CineKit.rnd(i, 1) * 1.25
		var vp: Vector3 = _van_pos(born)
		var side: float = -1.0 if i % 2 == 0 else 1.0
		var o: Vector3 = vp + Vector3((CineKit.rnd(i, 2) - 0.5) * 4.0, 0.25, side * 1.0)
		_smoke.add(o, Vector3(-3.0 + CineKit.rnd(i, 3) * 2.0, 0.9 + CineKit.rnd(i, 4), side * (0.4 + CineKit.rnd(i, 5))),
			born, 1.5 + CineKit.rnd(i, 6), 0.5, 2.6 + CineKit.rnd(i, 7) * 1.6, Color(0.72, 0.78, 0.92, 0.34))
	for i: int in 90:
		var born: float = 0.6 + CineKit.rnd(i, 21) * 1.35
		var vp: Vector3 = _van_pos(born)
		var side: float = -1.0 if i % 2 == 0 else 1.0
		_spray.add(vp + Vector3((CineKit.rnd(i, 22) - 0.5) * 4.4, 0.1, side * 1.05),
			Vector3(-1.0 - CineKit.rnd(i, 23) * 5.0, 1.5 + CineKit.rnd(i, 24) * 3.5, side * CineKit.rnd(i, 25) * 3.5),
			born, 0.7, 0.09, 0.03, Color(0.8, 0.9, 1.0, 0.9))
	# puddle sparkle: glints that wink on the wet road and the kerb
	_twinkle = CineKit.Swarm.stars(self)
	for i: int in 110:
		_twinkle.add(Vector3((CineKit.rnd(i, 31) - 0.5) * 22.0, 0.03, -5.0 + CineKit.rnd(i, 32) * 11.0), Vector3.ZERO,
			CineKit.rnd(i, 33) * duration, 0.35 + CineKit.rnd(i, 34) * 0.4, 0.1, 0.5,
			Color(0.85, 0.92, 1.0, 0.95) if i % 3 != 0 else Color(1.0, 0.8, 0.5, 0.95))
	# hero light: a cool rim from above the van and a warm key from the museum side (shadowless, 2 lights)
	_rim = CineKit.spot(self, Vector3(0.0, 5.2, 3.4), Vector3(0, 1.4, 0.2), Color(0.62, 0.78, 1.0), 0.0, 12.0, 34.0)
	_key = CineKit.omni(self, Vector3(-1.5, 1.6, -4.6), Color(1.0, 0.76, 0.5), 0.0, 9.0)
	at(6.35, func() -> void: say(str(targets.get("caption", "OPENING NIGHT"))))


func _van_pos(t: float) -> Vector3:
	return Vector3(40.0 * (1.0 - CineKit.ease_out(CineKit.seg(t, 0.0, 2.0), 2.4)), 0.0, VAN_Z)


func _shot(t: float) -> void:
	# ---- van: brake, slide out, rock on its springs
	var k: float = CineKit.seg(t, 0.95, 2.0)
	var skid: float = sin(k * PI) * (1.0 - k * 0.35)
	var rock: float = exp(-3.5 * maxf(t - 2.0, 0.0)) * sin(maxf(t - 2.0, 0.0) * 13.0) if t > 2.0 else 0.0
	van.pose(_van_pos(t), PI + 0.5 * skid + 0.07 * CineKit.smooth(k), 0.13 * skid + 0.05 * rock, -0.05 * skid + 0.02 * rock)
	van.door_open = CineKit.ease_out(CineKit.seg(t, 2.2, 2.6), 2.5)
	van.lights = 1.0 + 0.5 * CineKit.pulse(t, 4.9, 0.25)
	# ---- crew: out of the door one by one, land, turn to the museum, strike the pose
	var door: Vector3 = to_local(van.door_point())
	for i: int in 4:
		var a: CineKit.Actor = crew[i]
		var t0: float = EXIT_T0 + EXIT_GAP * i
		var land: Vector3 = Vector3(LAND_X[i], 0.0, 0.25 * absf(LAND_X[i]) - 0.35)
		a.visible = t >= t0
		if not a.visible:
			continue
		var j: float = CineKit.seg(t, t0, t0 + JUMP)
		var since: float = t - t0 - JUMP
		var p: Vector3 = door.lerp(land, CineKit.ease_out(j, 1.6))
		p.y = lerpf(door.y, 0.0, j * j) + 0.85 * sin(j * PI)
		a.position = p
		a.face(Vector3.FORWARD, (1.0 - CineKit.smooth(j)) * (0.9 if LAND_X[i] > 0.0 else -0.9))
		var squash: float = 1.0 - 0.16 * CineKit.pulse(since, 0.07, 0.16) if since > 0.0 else 1.0
		a.scale = Vector3(2.0 - squash, squash, 2.0 - squash) 
		a.act(&"idle", t + i * 0.7, true)
		if since < 0.0:
			a.act(&"jump", (0.25 + 0.4 * j) * a.clip_length(&"jump"))
			a.stance(&"cheer" if i % 2 == 0 else &"ready", 0.8)
		else:
			# land in a crouch, rise, then each hero settles into a signature stance
			var settle: float = CineKit.smooth(since / 0.45)
			a.act(&"power_up", 0.5, false, (1.0 - settle) * 0.9)
			var hero: float = CineKit.spring(CineKit.seg(t, 4.55 + 0.09 * i, 5.15 + 0.09 * i), 1.0, 5.0)
			a.stance(&"relaxed", settle)
			a.stance(POSES[a.index], hero)
			a.bend(&"Chest", Vector3(-6.0 * hero, 0, 0))
			a.bend(&"Head", Vector3(-8.0 * hero, (-12.0 if LAND_X[i] > 0.0 else 12.0) * (1.0 - hero), 0))
	# ---- light
	_rim.light_energy = 15.0 * CineKit.smooth(CineKit.seg(t, 2.4, 3.4))
	_key.light_energy = 2.6 * CineKit.smooth(CineKit.seg(t, 2.6, 4.4))
	# ---- camera
	var van_look: Vector3 = van.position + Vector3(0, 1.1, 0)
	var a_pos: Vector3 = Vector3(-7.4 + 0.3 * t, 0.24, 5.6) + CineKit.shake(t, 0.05 * CineKit.pulse(t, 1.5, 0.8))
	var a_tgt: Vector3 = Vector3(maxf(van_look.x, 1.0), 1.0, VAN_Z)
	var c: Vector3 = Vector3(0, 1.15, 0.6)
	var ob: float = CineKit.smooth(CineKit.seg(t, 2.1, 4.7))
	var ang: float = lerpf(PI + 0.95, PI, ob)
	var b_pos: Vector3 = CineKit.orbit(c, lerpf(6.2, 5.6, ob), lerpf(0.2, -0.85, ob), ang)
	var b_tgt: Vector3 = Vector3(0, lerpf(1.25, 1.35, ob), lerpf(1.6, 0.0, ob))
	if t < 1.7:
		CineKit.look(cam, a_pos, a_tgt, -3.0, lerpf(34.0, 44.0, CineKit.seg(t, 0.0, 1.7)))
	elif t < 2.1:
		var w: float = CineKit.whip(CineKit.seg(t, 1.7, 2.1))
		CineKit.look(cam, a_pos.lerp(b_pos, w), a_tgt.lerp(b_tgt, w), lerpf(-3.0, 0.0, w) + 9.0 * sin(w * PI), lerpf(44.0, 50.0, w) + 16.0 * sin(w * PI))
	elif t < 6.15:
		var push: float = CineKit.smooth(CineKit.seg(t, 4.7, 6.15))
		CineKit.look(cam, b_pos + Vector3(0, 0, 0.7 * push), b_tgt + Vector3(0, 0.12 * push, 0), 0.0, lerpf(50.0, 41.0, push))
	else:
		var r: float = CineKit.ease_out(CineKit.seg(t, 6.15, duration), 2.0)
		CineKit.look(cam, Vector3(-5.2 + 0.6 * r, 5.0 + 1.4 * r, 6.6 + 1.6 * r), Vector3(1.0, 1.1 + 0.4 * r, -7.0), 0.0, lerpf(52.0, 47.0, r))
	for i: int in _search.size():
		_search[i].rotation = Vector3(2.25 + 0.2 * sin(t * 0.7 + i * 2.0), (0.5 if i == 0 else -0.5) + 0.45 * sin(t * 0.5 + i * 1.7), 0)
	_rain.evaluate(t, Vector3(cam.position.x, 0, cam.position.z - 2.0))
	_smoke.evaluate(t)
	_spray.evaluate(t)
	_twinkle.evaluate(t)
