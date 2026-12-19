extends CineMoment
## THE GETAWAY: the crew sprints out and dives into the van in slow motion as the museum goes up behind them, the
## door slams, the van peels out, and the camera cranes up and back to watch it drive into the sunrise.
##
## targets (all optional):
##   origin      where the van waits: local +X is the way out, local -Z is the building. With an origin the level is the
##               set (no street, no sunrise sky); pass "stage": true to still get the stand-alone set.
##   crew        Array[int]: crew model indices in running order (default [0, 2, 3, 1])
##   door        Vector3 / Node3D the crew runs from (default 11 m towards the building)
##   caption     String (default "TO BE CONTINUED?")
## In a level with an authored anchor (anchors.json "escape") `c.play({})` is enough: the anchor data gives "door" (local
## [x,y,z] of the museum door the crew runs from), "crew_spread" (crew spacing at the door) or "crew_lane" (two lanes for a narrow stair), "run_time" (sprint seconds), "crane_x" (crane swing, default 13 m), "drive_scale" (how much of the van's getaway run is driven: the street is
## short) and "hide_nodes" (the level's own getaway truck, hidden while the doubles' van stands in for it, restored after).
## The level is the set: no street, no sky, no sun disc; the blast, dust and masonry fly from the real door.

const RUN_T0: float = 0.1
const RUN_GAP: float = 0.3
const RUN_TIME: float = 1.45
const DIVE_TIME: float = 0.5
const BLAST: float = 1.75
const GO: float = 3.55
const CUT: float = 3.3

var van: CineVan
var crew: Array[CineKit.Actor] = []
var _facade: Array[Node3D] = []
var _door: Vector3 = Vector3(0, 0.3, -10.5)
var _dust: CineKit.Swarm
var _plume: CineKit.Swarm
var _chunks: CineKit.Swarm
var _embers: CineKit.Swarm
var _flash: OmniLight3D
var _fill: OmniLight3D
var _drive: float = 1.0
var _rt: float = RUN_TIME ## seconds each hero takes from the door to the take-off (anchor "run_time": short runs need a faster sprint)
var _crane: float = 13.0 ## how far the final crane shot swings back along -X (anchor "crane_x": trees and shop fronts limit it)
var _lead: float = 5.0 ## how far ahead of the van the crane shot looks (anchor "look_lead")
var _lane: float = 0.0 ## > 0: two lanes (+- lane m) staggered 1 m deep, for a narrow stair (anchor "crew_lane")
var _spread: float = 0.9 ## crew spacing at the door (a narrow stair: anchor "crew_spread")


func anchor_id() -> String:
	return "escape"


func _init() -> void:
	duration = 8.0


func _build() -> void:
	if standalone:
		var set_: Dictionary = CineSets.street(self, true)
		cam.environment = set_["env"]
		_facade.assign(set_["facade"])
		var disc: MeshInstance3D = MeshInstance3D.new()
		var sm: SphereMesh = SphereMesh.new()
		sm.radius = 7.0
		sm.height = 14.0
		disc.mesh = sm
		var sun_m: StandardMaterial3D = StandardMaterial3D.new()
		sun_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sun_m.albedo_color = Color(3.0, 2.0, 1.0)
		sun_m.disable_fog = true
		disc.material_override = sun_m
		disc.position = Vector3(190, 5.0, 3.0)
		add_child(disc)
		CineKit.billboard(self, 120.0, Color(1.0, 0.5, 0.25, 0.45), Vector3(185, 6.0, 3.0))
	var ad: Array = anchor.get("door", []) as Array
	if ad.size() == 3 and not targets.has("door"):
		_door = Vector3(float(ad[0]), float(ad[1]), float(ad[2]))
	else:
		_door = target_pos("door", _door)
	_drive = float(anchor.get("drive_scale", 1.0))
	_spread = float(anchor.get("crew_spread", 0.9))
	_lane = float(anchor.get("crew_lane", 0.0))
	_rt = float(anchor.get("run_time", RUN_TIME))
	_crane = float(anchor.get("crane_x", 13.0))
	_lead = float(anchor.get("look_lead", 5.0))
	van = CineVan.make(self, -1.0)
	van.pose(Vector3(0, 0, 1.5), 0.0)
	if not standalone:
		van._cabin.visible = false # in the real level: head lamp, blast flash and one fill only (3 lights)
	var order: Array = targets.get("crew", [0, 2, 3, 1])
	for i: int in 4:
		var a: CineKit.Actor = CineKit.Actor.make(self, int(order[i % order.size()]))
		a.set_shadows(true)
		crew.append(a)
	_flash = CineKit.omni(self, _door + Vector3(0, 2.5, 1.5), Color(1.0, 0.6, 0.25), 0.0, 22.0)
	_fill = CineKit.omni(self, Vector3(3.0, 1.6, -1.5), Color(1.0, 0.8, 0.62), 2.2, 9.0)
	# blast out of the doors, rolling street dust, the tall plume, flying masonry, embers
	_dust = CineKit.Swarm.puffs(self, false)
	_dust.drag = 0.8
	_plume = CineKit.Swarm.puffs(self, false)
	_plume.drag = 0.35
	var stone: StandardMaterial3D = CineKit.flat_mat(Color.WHITE, 0.9)
	stone.vertex_color_use_as_albedo = true
	_chunks = CineKit.Swarm.chunks(self, stone)
	_chunks.gravity = Vector3(0, -12.0, 0)
	_chunks.floor_y = 0.2
	_embers = CineKit.Swarm.stars(self)
	_embers.gravity = Vector3(0, -1.5, 0)
	_embers.drag = 0.6
	for i: int in 80:
		var born: float = BLAST + CineKit.rnd(i, 1) * 1.6
		var x: float = (CineKit.rnd(i, 2) - 0.5) * 16.0
		_dust.add(Vector3(_door.x + x, 0.6 + CineKit.rnd(i, 3) * 2.5, _door.z + 1.0), Vector3(x * 0.25, 0.6 + CineKit.rnd(i, 4), 4.0 + CineKit.rnd(i, 5) * 5.0),
			born, 2.6 + CineKit.rnd(i, 6) * 1.6, 0.8, 4.5 + CineKit.rnd(i, 7) * 3.0, Color(0.84, 0.74, 0.64, 0.5))
	for i: int in 90:
		var born: float = BLAST + 0.2 + CineKit.rnd(i, 11) * 5.6
		_plume.add(Vector3(_door.x + (CineKit.rnd(i, 12) - 0.5) * 22.0, 2.0 + CineKit.rnd(i, 13) * 6.0, _door.z - 1.0 - CineKit.rnd(i, 14) * 5.0),
			Vector3((CineKit.rnd(i, 15) - 0.5) * 2.0, 3.0 + CineKit.rnd(i, 16) * 3.5, 0.6), born, 4.5, 3.0, 11.0 + CineKit.rnd(i, 17) * 6.0,
			Color(0.4, 0.33, 0.34, 0.7) if i % 4 != 0 else Color(0.95, 0.6, 0.4, 0.55))
	for i: int in 70:
		var born: float = BLAST + pow(CineKit.rnd(i, 21), 2.0) * 2.5
		var size: float = 0.12 + pow(CineKit.rnd(i, 22), 2.5) * 0.6
		var shade: float = 0.3 + CineKit.rnd(i, 23) * 0.3
		_chunks.add(_door + Vector3((CineKit.rnd(i, 24) - 0.5) * 12.0, 1.0 + CineKit.rnd(i, 25) * 7.0, 0.8),
			Vector3((CineKit.rnd(i, 26) - 0.5) * 6.0, 3.0 + CineKit.rnd(i, 27) * 6.0, 2.5 + CineKit.rnd(i, 28) * 7.5), born, 4.0, size, size,
			Color(shade, shade * 0.93, shade * 0.84), CineKit.rnd_dir(i, 29) * 6.0)
	for i: int in 90:
		_embers.add(_door + Vector3((CineKit.rnd(i, 31) - 0.5) * 5.0, 0.5 + CineKit.rnd(i, 32) * 3.0, 0.8),
			Vector3((CineKit.rnd(i, 33) - 0.5) * 7.0, 2.0 + CineKit.rnd(i, 34) * 5.0, 3.0 + CineKit.rnd(i, 35) * 9.0), BLAST + CineKit.rnd(i, 36) * 0.9,
			1.2 + CineKit.rnd(i, 37), 0.3, 0.08, Color(1.0, 0.6, 0.2, 1.0))
	for i: int in 40: # tyre smoke and the dust the van drags behind it
		var born: float = GO + CineKit.rnd(i, 41) * 3.0
		_dust.add(Vector3(_van_x(born) - 2.4, 0.3, 1.5 + (CineKit.rnd(i, 42) - 0.5) * 2.0), Vector3(-1.5, 0.8 + CineKit.rnd(i, 43), (CineKit.rnd(i, 44) - 0.5) * 1.5),
			born, 1.8 + CineKit.rnd(i, 45), 0.5, 3.0 + CineKit.rnd(i, 46) * 1.5, Color(0.9, 0.82, 0.74, 0.4))
	at(6.5, func() -> void: say(str(targets.get("caption", "TO BE CONTINUED?"))))


func _van_x(t: float) -> float:
	var a: float = maxf(t - GO, 0.0)
	return (3.6 * a * a if a < 1.2 else 3.6 * 1.44 + 8.64 * (a - 1.2)) * _drive


func _time_scale(t: float) -> float:
	# 1.0 -> 0.3 as the first hero leaves the ground, back up as the door slams
	var d: float = _rt - RUN_TIME
	return lerpf(1.0, 0.3, CineKit.smooth(CineKit.seg(t, 1.45 + d, 1.7 + d)) * (1.0 - CineKit.smooth(CineKit.seg(t, 2.85 + d, 3.3 + d))))


func _shot(t: float) -> void:
	# ---- van
	var a: float = maxf(t - GO, 0.0)
	var squat: float = 0.07 * CineKit.pulse(a, 0.35, 0.5) if a > 0.0 else 0.0
	var dive_rock: float = 0.0
	for i: int in 4:
		var land: float = RUN_T0 + RUN_GAP * i + _rt + DIVE_TIME
		dive_rock += exp(-6.0 * (t - land)) * sin((t - land) * 16.0) * 0.035 if t > land else 0.0
	van.pose(Vector3(_van_x(t), 0, 1.5), 0.04 * sin(a * 3.0) * minf(a, 1.0), dive_rock, squat)
	van.door_open = 1.0 - CineKit.ease_in(CineKit.seg(t, 3.25, 3.5), 2.0)
	var door_pt: Vector3 = to_local(van.door_point())
	# ---- crew: sprint down the steps, then dive (in slow motion) through the open door
	for i: int in 4:
		var c: CineKit.Actor = crew[i]
		var t0: float = RUN_T0 + RUN_GAP * i
		var start: Vector3 = _door + (Vector3((i - 1.5) * _spread, 0, 0.6) if _lane <= 0.0 else Vector3(float((i % 2) * 2 - 1) * _lane, 0, 0.6 + float(1 - i / 2) * 1.0))
		var takeoff: Vector3 = Vector3(door_pt.x + ((i - 1.5) * 0.25 if _lane <= 0.0 else float((i % 2) * 2 - 1) * 0.55), 0, door_pt.z - 2.3)
		var run: float = CineKit.seg(t, t0, t0 + _rt)
		var dive: float = CineKit.seg(t, t0 + _rt, t0 + _rt + DIVE_TIME)
		c.visible = dive < 1.0
		if not c.visible:
			continue
		var p: Vector3 = start.lerp(takeoff, run)
		p.y = lerpf(start.y, 0.0, CineKit.smooth(run * 2.5))
		c.face(takeoff - start)
		c.rotation.x = -0.22
		c.act(&"run", (t - t0) * 1.35 * (RUN_TIME / _rt), true)
		if dive > 0.0:
			p = takeoff.lerp(door_pt + Vector3(0, 0.15, 0.5), dive)
			p.y += 0.75 * sin(dive * PI)
			c.face(door_pt - takeoff)
			c.rotation.x = lerpf(-0.22, -1.25, CineKit.smooth(dive * 1.6))
			c.act(&"jump", 0.5, false, CineKit.smooth(dive * 3.0))
			c.stance(&"dive", CineKit.smooth(dive * 2.5))
		c.position = p
	# ---- the museum goes up
	var boom: float = maxf(t - BLAST, 0.0)
	_flash.light_energy = 26.0 * exp(-2.2 * boom) * (1.0 if t >= BLAST else 0.0) + 3.0 * CineKit.smooth(boom) * (0.7 + 0.3 * sin(t * 11.0))
	for i: int in _facade.size():
		var k: float = CineKit.ease_in(CineKit.seg(t, BLAST + 0.5 + i * 0.5, BLAST + 4.2 + i * 0.5), 1.8)
		_facade[i].position.y = 0.15 - 6.0 * k + 0.05 * sin(t * 37.0 + i) * (1.0 if t > BLAST else 0.0)
		_facade[i].rotation = Vector3(0.4 * k * (1.0 if i != 1 else -0.7), 0, (i - 1) * 0.22 * k)
	bars.flash = 0.5 * exp(-7.0 * boom) if t >= BLAST else 0.0
	# ---- camera: low by the van as they dive, then the crane
	if t < CUT:
		var push: float = CineKit.smooth(t / CUT)
		CineKit.look(cam, Vector3(3.9 - 0.5 * push, 0.7 + 0.1 * push, -1.0 + 0.25 * push) + CineKit.shake(t, 0.05 * exp(-3.0 * boom) if t > BLAST else 0.0, 25.0),
			Vector3(-1.2, 1.35, -3.6).lerp(Vector3(-0.6, 1.3, -1.0), push), -3.0, 47.0)
	else:
		var k: float = CineKit.smooth(CineKit.seg(t, CUT, duration))
		var rise: float = CineKit.smooth(CineKit.seg(t, GO + 0.2, duration))
		var pos: Vector3 = Vector3(-6.5 - _crane * rise, 0.75 + 6.6 * rise, 4.6 + 4.6 * rise)
		var tgt: Vector3 = Vector3(lerpf(0.0, van.position.x * 0.55 + _lead, k), lerpf(1.2, 3.2, rise), lerpf(1.5, -3.5, rise))
		CineKit.look(cam, pos + CineKit.shake(t, 0.03 * (1.0 - rise), 19.0), tgt, 0.0, lerpf(44.0, 38.0, rise))
	_dust.evaluate(t)
	_plume.evaluate(t)
	_chunks.evaluate(t)
	_embers.evaluate(t)
