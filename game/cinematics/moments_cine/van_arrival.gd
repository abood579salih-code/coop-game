extends CineMoment
## OPENING NIGHT: the crew's van screeches in on the wet street, the side door slides open, the four heroes spill
## out one by one, and the camera whips round to a low-angle line-up, then looks over their heads at the museum.
##
## targets (all optional):
##   origin      Node3D / Transform3D / Vector3: centre of the line-up on the ground. The van stops 3.9 m behind it (+Z) with
##               the museum (or any building) further behind the van; the camera shoots the heroes from -Z, low, with
##               the van and the lit building at their backs. With an origin the real level is the set (you vouch for
##               the space). Without one see CineStage: open ground in the level if it fits stage_spec(), else the
##               cinematic's own street on an isolated stage 500 m above the level (no level at all = plays in place).
##   crew        Array[int]: crew model index per line-up slot, left to right (default [2, 0, 1, 3])
##   caption     String (default "OPENING NIGHT")

const LAND_X: Array[float] = [-2.3, -0.78, 0.78, 2.3]
const EXIT_T0: float = 2.55
const EXIT_GAP: float = 0.4
const JUMP: float = 0.55
const VAN_Z: float = 3.9
const DRIVE_LEVEL: float = 18.0 ## metres the van drives in from, when it shares the level; 40 on its own street
const DRIVE_STREET: float = 40.0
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
var _drive: float = DRIVE_STREET
var _land: Array[Vector3] = [] ## each hero's landing spot, cine-local, on the real ground


func _init() -> void:
	duration = 7.6
	search_level = true
	card_y = 0.27 # the crane shot has the heroes in the lower third: the title goes up on the museum


func anchor_id() -> String:
	return "van_arrival"


## Local frame: origin = middle of the line-up on the ground, +Z towards the van lane and the building behind it.
func stage_spec() -> Dictionary:
	return {
		"flat": [Vector3(-4.5, 0, 0), Vector3(4.5, 0, 0), Vector3(0, 0, VAN_Z), Vector3(8, 0, VAN_Z), Vector3(DRIVE_LEVEL - 2.0, 0, VAN_Z)],
		"boxes": [
			[Vector3(0, 2.7, -0.2), Vector3(9.6, 4.6, 3.2)], # the line-up (8 m wide, 5 m high)
			[Vector3(DRIVE_LEVEL * 0.5 + 0.9, 1.9, VAN_Z), Vector3(DRIVE_LEVEL + 7.2, 3.0, 5.2)], # the van's lane and parking spot (wide: it slides sideways while braking)
		],
		"segs": [ # the lens paths: whip start, low hero orbit, crane
			[Vector3(1, 1.2, VAN_Z), Vector3(-7.4, 0.5, 5.6)], [Vector3(0, 1.2, 0.6), Vector3(0, 0.4, -5.2)],
			[Vector3(0, 1.2, 0.6), Vector3(-5.0, 1.4, -3.0)], [Vector3(0, 1.2, 1.5), Vector3(5.2, 4.6, -6.4)],
		],
		"cam_spheres": [Vector3(-7.4, 0.5, 5.6), Vector3(0, 0.4, -5.2), Vector3(-5.0, 1.4, -3.0), Vector3(5.2, 4.6, -6.4), Vector3(4.6, 6.2, -8.0)], # no wall or car beside the lens
		"sky": [Vector3(0, 0.5, 0), Vector3(0, 0.5, VAN_Z)], "sky_h": 9.0,
		"backdrop": [Vector3(0, 2.0, VAN_Z), Vector3(0, 0, 1), 4.5, 45.0], # a building behind the van
	}


func _build() -> void:
	_drive = DRIVE_STREET if standalone else float(anchor.get("drive_m", DRIVE_LEVEL))
	if standalone:
		var set_: Dictionary = CineSets.street(self, false)
		cam.environment = set_["env"]
		_search.assign(set_["search"])
		# the street set has the museum on -Z: turn it round (and onto the road) so it stands behind the van, lit, at the heroes' backs
		var root: Node3D = set_["root"] as Node3D
		root.rotation.y = PI
		root.position = Vector3(0, 0, 2.0)
	van = CineVan.make(self, 1.0)
	if not standalone:
		van._cabin.visible = false # in the real level: three fill lights only (headlamps, rim, key)
	var order: Array = targets.get("crew", [2, 0, 1, 3])
	for i: int in 4:
		var a: CineKit.Actor = CineKit.Actor.make(self, int(order[i % order.size()]))
		a.set_shadows(i == 1 or i == 2)
		crew.append(a)
	_place_lineup()
	_rain = CineKit.Rain.make(self, 340)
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
			born, 1.5 + CineKit.rnd(i, 6), 0.5, 2.6 + CineKit.rnd(i, 7) * 1.6, Color(0.72, 0.78, 0.92, 0.2))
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
	_key = CineKit.omni(self, Vector3(-1.5, 1.7, -3.9), Color(1.0, 0.76, 0.5), 0.0, 12.0)
	at(6.35, func() -> void: say(str(targets.get("caption", "OPENING NIGHT"))))


func _van_pos(t: float) -> Vector3:
	return Vector3(_drive * (1.0 - CineKit.ease_out(CineKit.seg(t, 0.0, 2.0), 2.4)), 0.0, VAN_Z)


## Landing spots on the real ground. In a shared level each one is nudged sideways until a capsule fits, it is >= 1.3 m
## from the others and >= 1.5 m from the parked van (a stage-search spot is clear already, this is the safety net).
func _place_lineup() -> void:
	_land.clear()
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var shared: bool = stage_mode == &"level" or stage_mode == &"supplied" or stage_mode == &"anchor"
	var vb: Transform3D = global_transform * Transform3D(Basis(Vector3.UP, PI + 0.07), Vector3(0, 1.45, VAN_Z))
	var van_box: AABB = AABB(vb * Vector3(-3.1, -1.45, -1.45), Vector3.ZERO)
	for c: int in 8:
		van_box = van_box.expand(vb * Vector3(-3.1 if c & 1 == 0 else 3.1, -1.45 if c & 2 == 0 else 1.45, -1.45 if c & 4 == 0 else 1.45))
	var placed: Array[Vector3] = []
	for i: int in 4:
		var want: Vector3 = to_global(Vector3(LAND_X[i], 0.0, 0.25 * absf(LAND_X[i]) - 0.35))
		if shared:
			want.y = CineStage.ground_y(space, want + Vector3(0, 0.5, 0), want.y)
			want = CineStage.nudge(space, want, global_transform.basis.x, placed, [van_box])
		placed.append(want)
		_land.append(to_local(want))


## Where the hero wearing crew model `color_index` ends the cinematic, in world space, plus the yaw (Player convention:
## forward is -Z) that faces the building behind the van. Gameplay puts the real hero exactly here when the cinematic ends,
## so the camera hand-off lands on the pose the actors struck (CineHooks.hand_off). Valid once the cinematic is built.
func hero_spot(color_index: int) -> Dictionary:
	var order: Array = targets.get("crew", [2, 0, 1, 3])
	var slot: int = order.find(color_index % 4)
	if slot < 0 or slot >= _land.size():
		slot = clampi(color_index, 0, _land.size() - 1)
	var to_museum: Vector3 = global_basis * Vector3(0, 0, 1) ## local +Z: van lane, then the building
	return {"pos": to_global(_land[slot]), "yaw": atan2(-to_museum.x, -to_museum.z)}


func _shot(t: float) -> void:
	# ---- van: brake, slide out, rock on its springs
	var k: float = CineKit.seg(t, 0.95, 2.0)
	var skid: float = sin(k * PI) * (1.0 - k * 0.35)
	var rock: float = exp(-3.5 * maxf(t - 2.0, 0.0)) * sin(maxf(t - 2.0, 0.0) * 13.0) if t > 2.0 else 0.0
	van.pose(_van_pos(t), PI + 0.5 * skid + 0.07 * CineKit.smooth(k), 0.13 * skid + 0.05 * rock, -0.05 * skid + 0.02 * rock)
	van.door_open = CineKit.ease_out(CineKit.seg(t, 2.2, 2.6), 2.5)
	van.lights = 1.0 + 0.5 * CineKit.pulse(t, 4.9, 0.25)
	# ---- crew: out of the door one by one, land, turn to the museum, strike the pose
	# they leave the door already clear of the van body (0.78 m out: half a body width plus a margin)
	var door: Vector3 = to_local(van.door_point() + van.door_normal() * 0.78)
	van.travel(_drive - van.position.x)
	for i: int in 4:
		var a: CineKit.Actor = crew[i]
		var t0: float = EXIT_T0 + EXIT_GAP * i
		var land: Vector3 = _land[i]
		a.visible = t >= t0
		if not a.visible:
			continue
		var j: float = CineKit.seg(t, t0, t0 + JUMP)
		var since: float = t - t0 - JUMP
		var p: Vector3 = door.lerp(land, CineKit.ease_out(j, 1.6))
		p.y = lerpf(door.y, land.y, j * j) + 0.85 * sin(j * PI)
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
	_key.light_energy = 3.8 * CineKit.smooth(CineKit.seg(t, 2.6, 4.4))
	# ---- camera
	var van_look: Vector3 = van.position + Vector3(0, 1.1, 0)
	var a_pos: Vector3 = Vector3(-7.4 + 0.3 * t, 0.24, 5.6) + CineKit.shake(t, 0.05 * CineKit.pulse(t, 1.5, 0.8))
	var a_tgt: Vector3 = Vector3(maxf(van_look.x, 1.0), 1.0, VAN_Z)
	var c: Vector3 = Vector3(0, 1.15, 0.6)
	var ob: float = CineKit.smooth(CineKit.seg(t, 2.1, 4.7))
	var ang: float = lerpf(PI + 0.95, PI, ob)
	var ks: float = float(anchor.get("cam_scale", 1.0)) # tight sites (level_00 car park): the -Z lens distances shrink
	var b_pos: Vector3 = CineKit.orbit(c, lerpf(6.2, 5.6, ob) * ks, lerpf(0.2, -0.85, ob), ang)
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
		# crane up and back on the hero side: heroes below, the van and the lit museum rising behind them
		var r: float = CineKit.ease_out(CineKit.seg(t, 6.15, duration), 2.0)
		CineKit.look(cam, Vector3((5.2 - 0.6 * r) * ks, 4.6 + 1.6 * r, (-6.4 - 1.6 * r) * ks), Vector3(-0.6, 1.2 + 0.4 * r, 3.2), 0.0, lerpf(50.0, 46.0, r))
	cam.fov += float(anchor.get("fov_add", 0.0)) # tight sites: a wider lens instead of a lens inside the wall
	for i: int in _search.size():
		_search[i].rotation = Vector3(2.25 + 0.2 * sin(t * 0.7 + i * 2.0), (0.5 if i == 0 else -0.5) + 0.45 * sin(t * 0.5 + i * 1.7), 0)
	_rain.evaluate(t, Vector3(cam.position.x, 0, cam.position.z + 2.0))
	_smoke.evaluate(t)
	_spray.evaluate(t)
	_twinkle.evaluate(t)
