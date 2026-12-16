extends CineMoment
## THE VAULT: dolly in on the wheel, three tumblers clunk, the round door swings with dust and god-rays spilling
## out, and the camera pushes through the opening to the glowing prize on its plinth.
##
## targets (all optional):
##   prize_node  Node3D to feature as the prize. In the tree already: the camera ends on it where it stands.
##               Not in the tree: it is placed on the plinth (and handed back, un-parented, on finish).
##   origin      floor centre of the doorway, local -Z = into the vault. With "stage": false nothing is built but the
##               rays, dust and sparkle, so the level's own vault is the set; "door_node" (Node3D) is then swung open.
##   caption     String, emitted when the prize is revealed (default "", no caption)
## In a level with an authored anchor (anchors.json "vault_reveal") nothing needs passing: `c.play({})`. The anchor data names
## the real nodes: "door_node" (the vault gate: hidden while a stand-in steel door of the doorway's size swings open, restored
## after), "prize_node" (the real prize, filmed where it stands), "door_c" (doorway centre above the anchor, default [0,1.9,0]).
## Call it right after the level opens the gate (set_gate_open): the camera flies through the doorway, so the gate must not collide.

const DOOR_C: Vector3 = Vector3(0, 1.9, 0)
const CLUNKS: Array[float] = [0.75, 1.25, 1.75]
const OPEN_T: Vector2 = Vector2(2.15, 4.1)

var prize: Node3D
var _prize_pos: Vector3 = Vector3(0, 1.55, -5.4)
var _own_prize: bool = false
var _borrowed: bool = false
var _hinge: Node3D
var _wheel: Node3D
var _bolts: Array[Node3D] = []
var _rays: Array[MeshInstance3D] = []
var _dust: CineKit.Swarm
var _motes: CineKit.Swarm
var _sparkle: CineKit.Swarm
var _halo: MeshInstance3D
var _glow: OmniLight3D
var _spill: SpotLight3D
var _door_node: Node3D
var _door_yaw0: float = 0.0
var _door_c: Vector3 = DOOR_C
var _slab: bool = false ## in-level stand-in door (a slab the size of the real doorway), no round vault door
var _jamb: float = 1.0 ## half width of the real doorway


func anchor_id() -> String:
	return "vault_reveal"


func _init() -> void:
	duration = 7.0


func _build() -> void:
	var dc: Array = anchor.get("door_c", []) as Array
	if dc.size() == 3:
		_door_c = Vector3(float(dc[0]), float(dc[1]), float(dc[2]))
	_jamb = float(anchor.get("door_half_width", 1.0))
	if standalone:
		_build_stage()
	elif stage_mode == &"anchor":
		_slab = true
		_build_slab_door()
	_door_node = targets.get("door_node") as Node3D
	if _door_node == null and stage_mode == &"anchor":
		_door_node = lvl_node(str(anchor.get("door_node", "")))
		if _door_node != null and _door_node.visible:
			_door_node.visible = false # the stand-in door takes its place
			_hidden.append(_door_node)
		_door_node = null # the stand-in swings, the real gate is left where it is
	if _door_node != null:
		_door_yaw0 = _door_node.rotation.y
	# the prize
	var given: Node3D = targets.get("prize_node") as Node3D
	if given == null and stage_mode == &"anchor":
		given = lvl_node(str(anchor.get("prize_node", "")))
	if given != null and given.is_inside_tree():
		prize = given
		_prize_pos = to_local(given.global_position) + Vector3(0, float(anchor.get("prize_lift", 0.0)), 0)
	elif given != null:
		prize = given
		_borrowed = true
		add_child(prize)
		prize.position = _prize_pos
	else:
		_own_prize = true
		prize = _make_gem()
		prize.position = _prize_pos
	_halo = CineKit.billboard(self, 2.6, Color(1.0, 0.72, 0.3, 0.32), _prize_pos)
	_glow = CineKit.omni(self, _prize_pos + Vector3(0, 0.5, 0.6), CineKit.GOLD, 0.0, 9.0)
	# light pouring out of the doorway: 6 shafts, one spill light on the corridor floor
	for i: int in 6:
		var b: MeshInstance3D = CineKit.beam(self, 9.0 + CineKit.rnd(i, 3) * 3.0, 0.25, 1.0 + CineKit.rnd(i, 4) * 0.7, Color(1.0, 0.82, 0.5, 0.17), 0.7)
		var pv: Node3D = CineKit.beam_pivot(b)
		pv.position = _door_c + Vector3((CineKit.rnd(i, 1) - 0.5) * 1.6, (CineKit.rnd(i, 2) - 0.5) * 1.6, -0.6)
		pv.rotation = Vector3((CineKit.rnd(i, 5) - 0.6) * 0.35, PI + (CineKit.rnd(i, 6) - 0.5) * 0.6, 0)
		_rays.append(b)
	_spill = CineKit.spot(self, _door_c + Vector3(0, 0.6, -2.5), _door_c + Vector3(0, -_door_c.y, 4.0), CineKit.GOLD, 0.0, 16.0, 40.0)
	# dust shaken off the seal, motes in the shafts, gold sparkle round the prize
	_dust = CineKit.Swarm.puffs(self, false)
	_dust.gravity = Vector3(0, -0.9, 0)
	_dust.drag = 1.2
	for i: int in 70:
		var a: float = CineKit.rnd(i, 11) * TAU
		var born: float = CLUNKS[i % 3] if i < 18 else OPEN_T.x + CineKit.rnd(i, 12) * 1.1
		_dust.add(_door_c + Vector3(cos(a) * 1.75 * (_jamb / 1.95 if _slab else 1.0), sin(a) * 1.75 * (0.8 if _slab else 1.0), 0.45), Vector3(cos(a) * 0.5, -0.2 + sin(a) * 0.4, 0.5 + CineKit.rnd(i, 13) * 1.4),
			born, 1.6 + CineKit.rnd(i, 14) * 1.4, 0.15, 0.9 + CineKit.rnd(i, 15) * 0.9, Color(0.85, 0.8, 0.7, 0.16))
	_motes = CineKit.Swarm.puffs(self, true)
	for i: int in 90:
		_motes.add(_door_c + Vector3((CineKit.rnd(i, 21) - 0.5) * 3.0 * (_jamb / 1.95 if _slab else 1.0), (CineKit.rnd(i, 22) - 0.5) * 3.0, 0.5 + CineKit.rnd(i, 23) * 6.0),
			Vector3((CineKit.rnd(i, 24) - 0.5) * 0.2, 0.06, 0.25), OPEN_T.x + 0.4 + CineKit.rnd(i, 25) * 3.5, 1.6, 0.03, 0.06, Color(1.0, 0.85, 0.55, 0.9))
	_sparkle = CineKit.Swarm.stars(self)
	for i: int in 80:
		var d: Vector3 = CineKit.rnd_dir(i, 31)
		_sparkle.add(_prize_pos + d * (0.3 + CineKit.rnd(i, 32) * 1.5), Vector3(0, 0.25 + CineKit.rnd(i, 33) * 0.3, 0),
			3.4 + CineKit.rnd(i, 34) * 3.4, 0.5 + CineKit.rnd(i, 35) * 0.5, 0.08, 0.42, Color(1.0, 0.86, 0.45, 1.0))
	if str(targets.get("caption", "")) != "":
		at(5.9, func() -> void: say(str(targets["caption"])))


func _build_stage() -> void:
	cam.environment = CineKit.environment(Color(0.01, 0.012, 0.02), Color(0.02, 0.025, 0.04), Color(0.35, 0.45, 0.7), 0.3, Color(0.10, 0.10, 0.14), 0.004, 1.05)
	cam.environment.background_mode = Environment.BG_COLOR
	cam.environment.background_color = Color(0.008, 0.01, 0.016)
	var steel: Material = CineKit.art("steel_dark", Color(0.3, 0.33, 0.4))
	var floor_m: Material = CineKit.art("steel_floor", Color(0.25, 0.28, 0.34))
	CineKit.box(self, Vector3(11, 0.2, 26), Vector3(0, -0.1, 0), floor_m)
	for sx: float in [-1.0, 1.0]:
		CineKit.box(self, Vector3(0.5, 5.2, 12), Vector3(sx * 3.4, 2.6, 6.3), steel)
		CineKit.box(self, Vector3(0.5, 5.2, 10), Vector3(sx * 5.0, 2.6, -5.3), steel)
		for i: int in 3: # corridor ribs with a cool light strip
			CineKit.box(self, Vector3(0.3, 5.2, 0.35), Vector3(sx * 3.05, 2.6, 2.0 + i * 3.0), CineKit.art("painted_dark", Color(0.15, 0.16, 0.22)))
			CineKit.box(self, Vector3(0.06, 3.0, 0.1), Vector3(sx * 2.88, 2.4, 2.0 + i * 3.0), CineKit.glow_mat(Color(0.5, 0.75, 1.0), 1.6))
		# shelves of gold bars inside
		for row: int in 3:
			CineKit.box(self, Vector3(1.2, 0.08, 6.0), Vector3(sx * 4.1, 0.7 + row * 1.0, -5.0), steel)
			for n: int in 9:
				if CineKit.rnd(n + row * 9, int(sx) + 40) > 0.8:
					continue
				for h: int in 1 + int(CineKit.rnd(n + row * 9, 41) * 2.6):
					CineKit.box(self, Vector3(0.5, 0.16, 0.3), Vector3(sx * 4.05, 0.84 + row * 1.0 + h * 0.17, -7.6 + n * 0.62), CineKit.art("prize_gold", Color(0.95, 0.72, 0.18)))
	CineKit.box(self, Vector3(11, 0.3, 26), Vector3(0, 5.3, 0), steel)
	CineKit.box(self, Vector3(11, 5.4, 0.5), Vector3(0, 2.6, -10.2), steel)
	for i: int in 7: # deposit-box wall: brass frames and warm strips behind the prize
		CineKit.box(self, Vector3(0.08, 4.2, 0.08), Vector3(-3.6 + i * 1.2, 2.5, -9.9), CineKit.glow_mat(Color(1.0, 0.7, 0.3), 1.4))
	for r: int in 4:
		CineKit.box(self, Vector3(8.4, 0.1, 0.14), Vector3(0, 0.9 + r * 1.1, -9.92), CineKit.art("brass", Color(0.8, 0.6, 0.25)))
	# the wall with its round opening
	var wall: CSGCombiner3D = CSGCombiner3D.new()
	add_child(wall)
	var slab: CSGBox3D = CSGBox3D.new()
	slab.size = Vector3(7.0, 5.4, 0.8)
	slab.position = Vector3(0, 2.6, 0)
	slab.material = steel
	wall.add_child(slab)
	var hole: CSGCylinder3D = CSGCylinder3D.new()
	hole.radius = 1.72
	hole.height = 1.6
	hole.sides = 40
	hole.rotation.x = PI * 0.5
	hole.position = DOOR_C
	hole.operation = CSGShape3D.OPERATION_SUBTRACTION
	hole.material = CineKit.art("brass", Color(0.8, 0.6, 0.25))
	wall.add_child(hole)
	var collar: MeshInstance3D = MeshInstance3D.new()
	var tm: TorusMesh = TorusMesh.new()
	tm.inner_radius = 1.7
	tm.outer_radius = 2.02
	tm.rings = 48
	collar.mesh = tm
	collar.material_override = CineKit.art("brass", Color(0.8, 0.6, 0.25))
	collar.rotation.x = PI * 0.5
	collar.position = DOOR_C + Vector3(0, 0, 0.4)
	add_child(collar)
	# the door on its hinge (left edge), wheel and three tumbler bolts
	_hinge = Node3D.new()
	_hinge.position = DOOR_C + Vector3(-1.95, 0, 0.42)
	add_child(_hinge)
	var leaf: MeshInstance3D = MeshInstance3D.new()
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = 1.84
	cm.bottom_radius = 1.84
	cm.height = 0.5
	cm.radial_segments = 48
	leaf.mesh = cm
	leaf.material_override = CineKit.art("steel", Color(0.5, 0.55, 0.62))
	leaf.rotation.x = PI * 0.5
	leaf.position = Vector3(1.95, 0, 0.25)
	_hinge.add_child(leaf)
	CineKit.box(_hinge, Vector3(0.5, 1.2, 0.3), Vector3(0.0, 0, 0.2), CineKit.art("brass", Color(0.8, 0.6, 0.25)))
	_wheel = Node3D.new()
	_wheel.position = Vector3(1.95, 0, 0.56)
	_hinge.add_child(_wheel)
	CineKit.prop(_wheel, "vault_ring", 0, Vector3.ZERO).scale = Vector3.ONE * 0.92
	for i: int in 3:
		var arm: Node3D = Node3D.new()
		arm.position = Vector3(1.95, 0, 0.52)
		arm.rotation.z = PI * 0.5 + i * TAU / 3.0
		_hinge.add_child(arm)
		var bolt: MeshInstance3D = CineKit.box(arm, Vector3(0.62, 0.26, 0.2), Vector3(1.72, 0, 0), CineKit.art("brass", Color(0.8, 0.6, 0.25)))
		_bolts.append(bolt)
	# plinth and a pin light from above (the one shadow caster)
	var pl: MeshInstance3D = CineKit.prop(self, "plinth", 0, Vector3(_prize_pos.x, 0, _prize_pos.z), 0.0, true)
	_prize_pos.y = pl.mesh.get_aabb().end.y + 0.55
	CineKit.box(self, Vector3(3.0, 0.03, 3.0), Vector3(_prize_pos.x, 0.012, _prize_pos.z), CineKit.flat_mat(Color(0.28, 0.03, 0.05), 0.95))
	CineKit.spot(self, _prize_pos + Vector3(0.4, 3.6, 0.6), _prize_pos, Color(1.0, 0.9, 0.7), 9.0, 8.0, 26.0, true)
	CineKit.spot(self, Vector3(1.5, 4.6, 8.0), DOOR_C, Color(0.62, 0.76, 1.0), 4.5, 16.0, 34.0)


## In-level door: a steel slab the size of the real doorway (hinged on one jamb, opens towards the camera), wheel, three tumbler
## bolts. Same names as the round door (_hinge, _wheel, _bolts) so _shot drives both.
func _build_slab_door() -> void:
	var w: float = _jamb * 2.0
	var h: float = _door_c.y * 2.0
	var steel: Material = CineKit.art("steel_dark", Color(0.3, 0.33, 0.4)) # dark and rough: a bright steel slab blows out in the spill light
	var brass: Material = CineKit.art("brass", Color(0.8, 0.6, 0.25))
	_hinge = Node3D.new()
	_hinge.position = Vector3(_door_c.x - _jamb + 0.04, 0.0, 0.2)
	add_child(_hinge)
	CineKit.box(_hinge, Vector3(w - 0.08, h - 0.04, 0.22), Vector3((w - 0.08) * 0.5, _door_c.y, 0.0), steel)
	CineKit.box(_hinge, Vector3(w - 0.3, 0.12, 0.28), Vector3((w - 0.08) * 0.5, _door_c.y + h * 0.5 - 0.35, 0.0), brass)
	CineKit.box(_hinge, Vector3(w - 0.3, 0.12, 0.28), Vector3((w - 0.08) * 0.5, _door_c.y - h * 0.5 + 0.35, 0.0), brass)
	_wheel = Node3D.new()
	_wheel.position = Vector3((w - 0.08) * 0.5, _door_c.y, 0.26)
	_hinge.add_child(_wheel)
	CineKit.prop(_wheel, "vault_ring", 0, Vector3.ZERO).scale = Vector3.ONE * 0.5
	for i: int in 3: # tumbler bolts on the free edge: they slide out of the jamb (see _shot)
		_bolts.append(CineKit.box(_hinge, Vector3(0.5, 0.14, 0.16), Vector3(w - 0.08, _door_c.y + (i - 1) * 0.95, 0.0), brass))


func _make_gem() -> Node3D:
	# a faceted brilliant: flat-shaded, each facet its own tone so it reads as cut glass under any light
	var root: Node3D = Node3D.new()
	add_child(root)
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n: int = 8
	var prof: Array[Vector2] = [Vector2(0.0, 0.3), Vector2(0.22, 0.3), Vector2(0.4, 0.12), Vector2(0.0, -0.52)]
	for seg_i: int in prof.size() - 1:
		for i: int in n:
			var a0: float = TAU * i / n + (PI / n if seg_i == 1 else 0.0)
			var a1: float = a0 + TAU / n
			var p: Array[Vector3] = [
				Vector3(cos(a0) * prof[seg_i].x, prof[seg_i].y, sin(a0) * prof[seg_i].x), Vector3(cos(a1) * prof[seg_i].x, prof[seg_i].y, sin(a1) * prof[seg_i].x),
				Vector3(cos(a1) * prof[seg_i + 1].x, prof[seg_i + 1].y, sin(a1) * prof[seg_i + 1].x), Vector3(cos(a0) * prof[seg_i + 1].x, prof[seg_i + 1].y, sin(a0) * prof[seg_i + 1].x)]
			var tone: float = 0.55 + 0.45 * CineKit.rnd(i + seg_i * 8, 77)
			st.set_color(Color(tone * 0.75, tone, 1.0))
			for idx: int in [0, 1, 2, 0, 2, 3]:
				st.add_vertex(p[idx])
	st.generate_normals()
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(0.6, 0.95, 1.0)
	m.metallic = 0.55
	m.roughness = 0.12
	m.emission_enabled = true
	m.emission = Color(0.2, 0.7, 1.0)
	m.emission_energy_multiplier = 0.45
	m.rim_enabled = true
	m.rim = 0.7
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	root.add_child(mi)
	var ring: MeshInstance3D = MeshInstance3D.new()
	var t: TorusMesh = TorusMesh.new()
	t.inner_radius = 0.39
	t.outer_radius = 0.445
	ring.mesh = t
	ring.material_override = CineKit.art("prize_gold", Color(0.95, 0.72, 0.18))
	ring.position.y = 0.12
	root.add_child(ring)
	return root


func _shot(t: float) -> void:
	var open: float = CineKit.smooth(CineKit.seg(t, OPEN_T.x, OPEN_T.y))
	var clunk: float = 0.0
	if _hinge != null:
		_wheel.rotation.z = -TAU * 1.25 * CineKit.smooth(CineKit.seg(t, 0.15, 2.05))
		for i: int in 3:
			var k: float = CineKit.spring(CineKit.seg(t, CLUNKS[i], CLUNKS[i] + 0.35), 1.5, 6.0)
			_bolts[i].position.x = (_jamb * 2.0 - 0.08 - 0.3 * k) if _slab else (1.72 - 0.5 * k)
		_hinge.rotation.y = -2.0 * open - 0.04 * CineKit.pulse(t, OPEN_T.x, 0.12)
	if _door_node != null:
		_door_node.rotation.y = _door_yaw0 - 2.0 * open
	for c: float in CLUNKS:
		clunk += exp(-9.0 * (t - c)) if t >= c else 0.0
	clunk += 1.6 * exp(-5.0 * (t - OPEN_T.x)) if t >= OPEN_T.x else 0.0
	# light
	var flood: float = CineKit.smooth(CineKit.seg(t, OPEN_T.x + 0.1, OPEN_T.y - 0.3))
	for i: int in _rays.size():
		CineKit.beam_power(_rays[i], flood * (0.75 + 0.25 * sin(t * 1.3 + i)) * (1.0 - 0.75 * CineKit.smooth(CineKit.seg(t, 4.6, 5.6))), t * 0.8 + i)
	_spill.light_energy = 9.0 * flood * (0.35 if _slab else 1.0)
	var lk: float = 0.5 if _slab else 1.0 # in a level the room is already lit: a gentler glow
	_glow.light_energy = (1.0 + 4.0 * flood + 0.6 * sin(t * 3.0)) * lk
	_halo.scale = Vector3.ONE * (0.55 + 0.5 * flood + 0.06 * sin(t * 2.4)) * (0.6 if _slab else 1.0)
	if _own_prize or _borrowed:
		prize.position = _prize_pos + Vector3(0, 0.06 * sin(t * 1.7), 0)
		prize.rotation.y = t * 0.9
	# camera: dolly on the wheel -> back off as the door swings -> through the opening -> low on the prize
	var p0: Vector3 = Vector3(1.1, 1.45, 7.6).lerp(Vector3(0.45, 1.75, 3.5), CineKit.smooth(CineKit.seg(t, 0.0, 2.1)))
	var t0: Vector3 = _door_c + Vector3(0, 0, 0.5)
	var p1: Vector3 = Vector3(1.0, 1.1, 5.2)
	var p2: Vector3 = _door_c + Vector3(0.1, -0.05, 0.4)
	var p3: Vector3 = _prize_pos + Vector3(1.2, -0.45, 3.1)
	var p_in: Vector3 = _door_c + Vector3(0.0, -0.2, -3.3) # in-level: through the doorway first, then round to the prize
	var pos: Vector3
	var tgt: Vector3
	var fov: float
	if t < 4.0:
		var back: float = CineKit.smooth(CineKit.seg(t, 2.1, 3.6))
		pos = p0.lerp(p1, back)
		tgt = t0.lerp(_door_c + Vector3(0, -0.1, -2.0), back)
		fov = lerpf(lerpf(46.0, 30.0, CineKit.smooth(CineKit.seg(t, 0.0, 2.1))), 44.0, back)
	else:
		var go: float = CineKit.seg(t, 4.0, 6.3)
		var e: float = CineKit.smooth(go)
		if _slab:
			# the doorway is a 2 m tunnel in a thick wall: straight through it, then a bend to the prize that stays in the open
			var thru: float = CineKit.smooth(clampf(go / 0.4, 0.0, 1.0))
			var bend: float = CineKit.smooth(clampf((go - 0.4) / 0.6, 0.0, 1.0))
			var c_in: Vector3 = p_in + Vector3(3.0, 0.3, -2.5)
			pos = p1.lerp(p_in, thru) if go < 0.4 else p_in.lerp(c_in, bend).lerp(c_in.lerp(p3, bend), bend)
		else:
			# quadratic bezier through the doorway
			pos = p1.lerp(p2, e).lerp(p2.lerp(p3, e), e)
		tgt = (_door_c + Vector3(0, -0.1, -2.0)).lerp(_prize_pos, CineKit.smooth(go * 1.6))
		fov = lerpf(44.0, 36.0, e)
	var orbit_end: float = CineKit.seg(t, 6.0, duration)
	pos += Vector3(-0.5 * orbit_end, 0.1 * orbit_end, 0) * (0.0 if _slab else 1.0)
	CineKit.look(cam, pos + CineKit.shake(t, 0.035 * clunk, 31.0), tgt, 1.2 * clunk * sin(t * 40.0), fov)
	_dust.evaluate(t)
	_motes.evaluate(t)
	_sparkle.evaluate(t)


func _on_finish() -> void:
	if _borrowed and is_instance_valid(prize) and prize.get_parent() == self:
		remove_child(prize)
