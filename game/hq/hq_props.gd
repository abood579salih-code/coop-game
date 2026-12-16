class_name HqProps
extends RefCounted
## Furniture, set dressing, lights and stations for every HQ zone. Called by HqBuilder after the shell is up.
## Placeholder level: chamfered boxes, lathes and tubes (MeshKit). Real assets are listed as TODO next to each piece.

static var b: HqBuilder
static var s: HqSurf


static func populate(builder: HqBuilder) -> void:
	b = builder
	s = builder.s
	_dock()
	_hall()
	_vault()
	_morgue()
	_wardrobe()
	_break_room()
	_roof()
	_signs()
	_skyline()
	_delighters()


static func _node(name: String, kit: MeshKit, mats: Array, pos: Vector3, parent: Node3D = null) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = name
	mi.mesh = kit.build(mats)
	mi.position = pos
	(parent if parent != null else b.root).add_child(mi)
	return mi


static func _label(text: String, pos: Vector3, rot_y_deg: float, size: int, px: float, col: Color, zone: String = "", emissive: bool = false) -> Label3D:
	var l: Label3D = Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = px
	l.modulate = col
	l.outline_size = 0
	l.position = pos
	l.rotation_degrees.y = rot_y_deg
	l.shaded = false
	l.double_sided = false
	l.name = "Label_" + text.substr(0, 12).replace(" ", "_").replace("\n", "_")
	b.root.add_child(l)
	return l


static func _sign(text: String, pos: Vector3, rot_y: float, w: float = 1.2) -> void:
	# brass plate on a bracket: box + engraved label, facing +z locally rotated by rot_y
	var xf: Transform3D = Transform3D(Basis(Vector3.UP, deg_to_rad(rot_y)), pos)
	s.kit("trim", "brass").box(0, Vector3.ZERO, Vector3(w, 0.22, 0.03), 0.006, Color.WHITE, xf)
	var l: Label3D = _label(text, pos + xf.basis * Vector3(0, 0, 0.02), rot_y, 36, 0.0045, HqLayout.PALETTE["ink"])
	l.name = "Sign_" + text.replace(" ", "_")


static func _lamp(zone: String, pos: Vector3, energy: float = 2.4, rng: float = 8.0, shade: String = "enamel_green") -> void:
	var k: MeshKit = s.kit(zone, shade)
	var prof: Array = [Vector2(0.05, 0.0), Vector2(0.06, 0.04), Vector2(0.34, -0.2), Vector2(0.36, -0.22)]
	k.lathe(0, [Vector2(0.04, 0.0), Vector2(0.05, -0.04), Vector2(0.3, -0.22), Vector2(0.33, -0.26), Vector2(0.3, -0.26)], 18, Color.WHITE, Transform3D(Basis.IDENTITY, pos))
	s.cbox(zone, "steel_dark", pos + Vector3(0, 0.35, 0), Vector3(0.015, 0.7, 0.015), 0.0, false)
	s.cbox(zone, "window_lit", pos + Vector3(0, -0.2, 0), Vector3(0.14, 0.1, 0.14), 0.02, false)
	var zl: String = zone if HqLayout.ZONES.has(zone) else "hall"
	b.omni(pos + Vector3(0, -0.4, 0), zl, energy, rng, "Pendant")


# --- Loading Dock ------------------------------------------------------------------------------------------------

static func _dock() -> void:
	var z: String = "dock"
	# the getaway van (west flank faces the spawn): TODO asset models/hq_van.glb
	var van: MeshKit = MeshKit.new(4)
	var cx: float = 1.9
	van.box(0, Vector3(cx, 0.95, 9.25), Vector3(1.9, 1.5, 3.1), 0.1) # cargo box
	van.box(0, Vector3(cx, 0.75, 7.0), Vector3(1.88, 0.9, 1.5), 0.12) # bonnet/cab
	van.box(0, Vector3(cx, 1.4, 7.55), Vector3(1.8, 0.7, 1.1), 0.1) # cab roof
	van.box(3, Vector3(cx, 0.38, 6.17), Vector3(1.96, 0.16, 0.12), 0.04) # bumper
	van.box(3, Vector3(cx, 0.38, 10.83), Vector3(1.96, 0.16, 0.12), 0.04)
	van.box(1, Vector3.ZERO, Vector3(1.7, 0.5, 0.05), 0.02, Color.WHITE, Transform3D(Basis(Vector3(1, 0, 0), deg_to_rad(-22)), Vector3(cx, 1.42, 6.98))) # windscreen
	van.box(1, Vector3(cx - 0.91, 1.4, 7.5), Vector3(0.04, 0.4, 0.8), 0.01) # side windows
	van.box(1, Vector3(cx + 0.91, 1.4, 7.5), Vector3(0.04, 0.4, 0.8), 0.01)
	for wx: float in [-0.93, 0.93]:
		for wz: float in [7.0, 10.0]:
			van.cyl(2, 0.36, 0.26, 18, Color.WHITE, Transform3D(Basis(Vector3(0, 0, 1), PI * 0.5), Vector3(cx + wx, 0.36, wz)), 0.02)
			van.cyl(3, 0.18, 0.28, 12, Color.WHITE, Transform3D(Basis(Vector3(0, 0, 1), PI * 0.5), Vector3(cx + wx, 0.36, wz)), 0.0)
	_node("GetawayVan", van, [HqMats.get_mat("van_paint"), HqMats.get_mat("glass"), HqMats.get_mat("rubber"), HqMats.get_mat("steel")], Vector3.ZERO)
	s.cbox(z, "window_lit", Vector3(cx - 0.6, 0.78, 6.16), Vector3(0.28, 0.14, 0.04), 0.03, false) # headlights
	s.cbox(z, "window_lit", Vector3(cx + 0.6, 0.78, 6.16), Vector3(0.28, 0.14, 0.04), 0.03, false)
	s.collider(z, Vector3(cx, 1.1, 8.5), Vector3(1.96, 2.2, 4.7))
	_label("THE DAILY CAPER\nCIRCULATION", Vector3(cx - 0.955, 1.05, 9.25), -90, 80, 0.0032, HqLayout.PALETTE["cream"])
	# paper reels on pallets, drums, crates
	for i: int in 2:
		var px: float = 3.4
		var pz: float = 6.4 + i * 0.95
		s.cbox(z, "oak", Vector3(px, 0.07, pz), Vector3(0.9, 0.14, 0.9), 0.01, true)
		s.kit(z, "newsprint").cyl(0, 0.4, 1.0, 20, Color.WHITE, Transform3D(Basis.IDENTITY, Vector3(px, 0.14 + 0.5, pz)), 0.02)
	for i: int in 3:
		s.kit(z, "enamel_green").lathe(0, [Vector2(0.0, 0.0), Vector2(0.29, 0.0), Vector2(0.3, 0.05), Vector2(0.3, 0.85), Vector2(0.29, 0.9), Vector2(0.0, 0.9)], 16, Color.WHITE, Transform3D(Basis.IDENTITY, Vector3(3.3 - i * 0.55, 0, 10.7)))
		s.kit(z, "steel_dark").cyl(0, 0.3, 0.03, 16, Color.WHITE, Transform3D(Basis.IDENTITY, Vector3(3.3 - i * 0.55, 0.45, 10.7)))
	s.collider(z, Vector3(2.7, 0.45, 10.7), Vector3(1.6, 0.9, 0.65))
	s.cbox(z, "cardboard", Vector3(-1.4, 0.3, 10.75), Vector3(0.8, 0.6, 0.6), 0.02, true)
	s.cbox(z, "cardboard", Vector3(-0.5, 0.25, 10.8), Vector3(0.6, 0.5, 0.5), 0.02, true)
	s.cbox(z, "cardboard", Vector3(-1.2, 0.8, 10.75), Vector3(0.55, 0.4, 0.5), 0.02, false)
	# oil stain and floor markings (flat boxes in a darker mat, not quads)
	s.cbox(z, "rubber", Vector3(-0.6, 0.004, 8.6), Vector3(1.4, 0.008, 1.0), 0.0, false)
	for i: int in 5:
		s.cbox(z, "cream", Vector3(-1.6 + i * 0.0, 0.004, 6.0 + i * 0.0), Vector3(0.01, 0.002, 0.01), 0.0, false)
	s.cbox(z, "cream", Vector3(0.5, 0.004, 5.7), Vector3(4.6, 0.008, 0.08), 0.0, false) # safety line before the hall door
	# man door in the east wall: a plain steel door leaf (always shut, leads to the alley)
	s.cbox(z, "steel_dark", Vector3(3.97, 1.1, 8.0), Vector3(0.06, 2.2, 1.18), 0.01, false)
	# ceiling strip fixtures + caged bulbs
	b.omni(Vector3(0.0, 3.3, 8.2), z, 2.6, 7.5, "DockLamp")
	b.omni(Vector3(-1.8, 3.3, 6.0), z, 1.4, 6.0, "DockLamp2")
	for p: Vector3 in [Vector3(0, 3.55, 8.2), Vector3(-1.8, 3.55, 6.0), Vector3(2.0, 3.55, 6.5)]:
		s.cbox(z, "window_lit", p, Vector3(0.18, 0.14, 0.18), 0.03, false)
		s.cbox(z, "steel_dark", p + Vector3(0, 0.12, 0), Vector3(0.24, 0.1, 0.24), 0.01, false)
	var st: HqStation = HqStation.make("van", Vector3(0.55, 0.0, 8.6), 2.6)
	b.root.add_child(st)
	(b.refs["stations"] as Dictionary)["van"] = st


# --- Press Hall ------------------------------------------------------------------------------------------------------

static func _hall() -> void:
	var z: String = "hall"
	# floor border inlay and a rug under the editor's desk
	for r: Array in [[-6.55, -4.55, 6.55, -4.5], [-6.55, 4.5, 6.55, 4.55], [-6.55, -4.55, -6.5, 4.55], [6.5, -4.55, 6.55, 4.55]]:
		s.box(z, "timber_dark", Vector3(r[0], 0.0, r[1]), Vector3(r[2], 0.006, r[3]), 0.0, false)
	s.cbox(z, "velvet_burgundy", Vector3(-4.55, 0.008, 3.4), Vector3(3.2, 0.016, 2.2), 0.004, false)
	s.cbox(z, "brass", Vector3(-4.55, 0.01, 3.4), Vector3(3.3, 0.012, 2.3), 0.0, false)
	s.cbox(z, "velvet_burgundy", Vector3(-4.55, 0.0125, 3.4), Vector3(3.15, 0.014, 2.15), 0.0, false)
	# ---- the rotary press 6 x 2 x 3 (TODO asset: models/hq_rotary_press.glb)
	s.cbox(z, "steel_dark", Vector3(0, 0.2, 0), Vector3(6.0, 0.4, 2.0), 0.03, false)
	s.collider(z, Vector3(0, 1.5, 0), Vector3(6.0, 3.0, 2.0))
	for i: int in 4:
		var ux: float = -2.25 + i * 1.5
		for side: float in [-0.88, 0.88]:
			s.cbox(z, "enamel_green", Vector3(ux, 1.5, side), Vector3(1.3, 2.2, 0.16), 0.03, false)
			s.cbox(z, "brass", Vector3(ux, 2.65, side * 1.04), Vector3(1.0, 0.06, 0.04), 0.01, false)
		s.cbox(z, "enamel_green", Vector3(ux, 2.7, 0.0), Vector3(1.3, 0.16, 1.8), 0.03, false)
		s.cbox(z, "steel", Vector3(ux, 0.55, 0.0), Vector3(1.0, 0.3, 1.6), 0.03, false) # ink trough
	var rollers: Array = []
	for i: int in 4:
		for j: int in 3:
			var rk: MeshKit = MeshKit.new(2)
			rk.lathe(0, [Vector2(0.0, -0.8), Vector2(0.2, -0.8), Vector2(0.2, 0.8), Vector2(0.0, 0.8)], 20)
			for ringy: float in [-0.5, 0.0, 0.5]:
				rk.lathe(1, [Vector2(0.205, ringy - 0.015), Vector2(0.205, ringy + 0.015)], 20)
			var rn: MeshInstance3D = _node("Roller_%d_%d" % [i, j], rk, [HqMats.get_mat("steel"), HqMats.get_mat("brass")], Vector3(-2.25 + i * 1.5, 0.95 + j * 0.55, 0.0))
			rn.rotation_degrees.x = 90.0
			rn.add_to_group(&"hq_press_roller")
			rollers.append(rn)
	# the paper web and the reels (newsprint) at the west end
	s.cbox(z, "paper", Vector3(-0.2, 2.45, 0.0), Vector3(5.6, 0.01, 0.9), 0.0, false)
	for rz: float in [-0.5, 0.5]:
		s.kit(z, "newsprint").cyl(0, 0.52, 0.8, 24, Color.WHITE, Transform3D(Basis(Vector3(1, 0, 0), PI * 0.5), Vector3(-3.6, 0.95, rz * 1.2)), 0.02)
		s.cbox(z, "steel_dark", Vector3(-3.6, 0.5, rz * 1.2 + (0.48 if rz > 0 else -0.48)), Vector3(0.2, 1.0, 0.1), 0.02, false)
	s.collider(z, Vector3(-3.6, 0.7, 0.0), Vector3(1.2, 1.4, 2.2))
	# delivery belt, east end
	s.cbox(z, "steel_dark", Vector3(4.55, 0.8, 0.0), Vector3(3.0, 0.08, 0.9), 0.02, false)
	s.cbox(z, "rubber", Vector3(4.55, 0.85, 0.0), Vector3(3.0, 0.02, 0.8), 0.0, false)
	for lx: float in [3.2, 4.55, 5.9]:
		for lz: float in [-0.4, 0.4]:
			s.cbox(z, "steel_dark", Vector3(lx, 0.38, lz), Vector3(0.06, 0.76, 0.06), 0.01, false)
	s.collider(z, Vector3(4.55, 0.45, 0.0), Vector3(3.0, 0.9, 0.9))
	var sheets: Node3D = Node3D.new()
	sheets.name = "PressSheets"
	sheets.position = Vector3(4.55, 0.875, 0.0)
	b.root.add_child(sheets)
	var press_lamp: OmniLight3D = b.omni(Vector3(0.0, 3.3, 0.0), z, 0.0, 6.0, "PressLamp", 2700.0)
	b.refs["press_rollers"] = rollers
	b.refs["press_lamp"] = press_lamp
	b.refs["press_sheets"] = sheets
	# stacked bundles at the belt end
	for i: int in 3:
		s.cbox(z, "newsprint", Vector3(6.25, 0.14 + i * 0.26, 1.3), Vector3(0.7, 0.24, 0.5), 0.02, i == 0)
	s.collider(z, Vector3(6.25, 0.4, 1.3), Vector3(0.7, 0.8, 0.5))
	# ---- the Editor's Desk with six pneumatic tubes
	s.cbox(z, "oak", Vector3(-4.55, 0.74, 3.55), Vector3(2.2, 0.06, 0.9), 0.012, false)
	s.cbox(z, "green_leather", Vector3(-4.55, 0.775, 3.55), Vector3(1.7, 0.008, 0.62), 0.002, false)
	for px: float in [-5.4, -3.7]:
		s.cbox(z, "oak", Vector3(px, 0.36, 3.55), Vector3(0.5, 0.72, 0.84), 0.015, false)
		for dy: float in [0.15, 0.37, 0.58]:
			s.cbox(z, "brass", Vector3(px, dy, 3.12), Vector3(0.1, 0.02, 0.012), 0.004, false)
	s.cbox(z, "oak", Vector3(-4.55, 0.4, 3.9), Vector3(1.0, 0.7, 0.04), 0.01, false)
	s.collider(z, Vector3(-4.55, 0.4, 3.55), Vector3(2.2, 0.8, 0.9))
	# desk props: banker's lamp, typewriter, phone, a stack of proofs
	s.kit(z, "brass").cyl(0, 0.05, 0.02, 12, Color.WHITE, Transform3D(Basis.IDENTITY, Vector3(-5.3, 0.79, 3.6)), 0.003)
	s.cbox(z, "tube_green", Vector3(-5.3, 1.04, 3.6), Vector3(0.22, 0.08, 0.1), 0.02, false)
	s.cbox(z, "steel_dark", Vector3(-4.6, 0.84, 3.5), Vector3(0.34, 0.1, 0.28), 0.02, false)
	s.cbox(z, "cream", Vector3(-4.6, 0.93, 3.46), Vector3(0.2, 0.002, 0.16), 0.0, false)
	s.cbox(z, "ink", Vector3(-3.8, 0.82, 3.7), Vector3(0.22, 0.07, 0.17), 0.02, false)
	s.cbox(z, "newsprint", Vector3(-3.9, 0.82, 3.35), Vector3(0.3, 0.08, 0.22), 0.004, false)
	# swivel chair behind the desk
	s.cbox(z, "green_leather", Vector3(-4.55, 0.48, 4.15), Vector3(0.5, 0.1, 0.5), 0.03, false)
	s.cbox(z, "green_leather", Vector3(-4.55, 0.85, 4.38), Vector3(0.5, 0.55, 0.1), 0.03, false)
	s.kit(z, "steel_dark").cyl(0, 0.03, 0.4, 8, Color.WHITE, Transform3D(Basis.IDENTITY, Vector3(-4.55, 0.24, 4.15)), 0.0)
	# the six tubes (one per upgrade branch); owned branches light green. TODO asset: pneumatic tube kit with capsules
	var tubes: Dictionary = {}
	for i: int in HqLayout.BRANCH_ORDER.size():
		var br: String = HqLayout.BRANCH_ORDER[i]
		var tx: float = -6.3 + i * 0.7
		var tk: MeshKit = MeshKit.new(1)
		tk.lathe(0, [Vector2(0.075, 0.2), Vector2(0.08, 0.25), Vector2(0.08, 5.85), Vector2(0.075, 5.9)], 14, Color.WHITE, Transform3D.IDENTITY, true)
		var tn: MeshInstance3D = _node("Tube_" + br, tk, [HqMats.get_mat("tube_off")], Vector3(tx, 0.0, 4.72))
		tubes[br] = tn
		var ck: MeshKit = s.kit(z, "brass")
		for ry: float in [0.15, 1.8, 3.6, 5.8]:
			ck.lathe(0, [Vector2(0.11, ry), Vector2(0.11, ry + 0.09)], 14, Color.WHITE, Transform3D(Basis.IDENTITY, Vector3(tx, 0, 4.72)))
		s.kit(z, "steel_dark").lathe(0, [Vector2(0.0, 1.0), Vector2(0.05, 1.0), Vector2(0.05, 1.2), Vector2(0.0, 1.26)], 10, Color.WHITE, Transform3D(Basis.IDENTITY, Vector3(tx, 0, 4.72)))
		var plate: Label3D = _label(String(HqTree.branches()[i]["name"]), Vector3(tx, 1.7, 4.58), 180, 22, 0.0022, HqLayout.PALETTE["cream"])
		plate.autowrap_mode = TextServer.AUTOWRAP_WORD
		plate.width = 220.0
		s.cbox(z, "steel_dark", Vector3(tx, 1.7, 4.62), Vector3(0.24, 0.2, 0.02), 0.004, false)
	b.refs["tubes"] = tubes
	var st_desk: HqStation = HqStation.make("editor_desk", Vector3(-4.55, 0.0, 2.6), 2.4)
	b.root.add_child(st_desk)
	(b.refs["stations"] as Dictionary)["editor_desk"] = st_desk
	# pendant lamps (2900K) and a press lamp
	for p: Vector3 in [Vector3(-4.5, 4.9, -2.2), Vector3(-4.5, 4.9, 1.0), Vector3(4.0, 4.9, 3.4), Vector3(0.0, 4.9, 3.4), Vector3(0.0, 4.9, -2.8), Vector3(4.5, 4.9, -2.8)]:
		_lamp(z, p, 2.4, 8.0)
	b.omni(Vector3(-3.4, 2.5, -4.0), z, 0.9, 5.0, "StairLight")
	b.omni(Vector3(5.5, 2.4, 3.0), z, 0.8, 5.0, "VaultDoorGlow")
	# framed old front pages
	var heads: Array = ["CROWN JEWELS VANISH", "MAYOR LOSES TROUSERS", "VAN SPOTTED, NOBODY SURPRISED"]
	for i: int in 3:
		var fx: float = 1.4 + i * 2.0
		s.cbox("trim", "brass", Vector3(fx, 1.65, -4.97), Vector3(0.82, 1.1, 0.04), 0.01, false)
		s.cbox("trim", "newsprint", Vector3(fx, 1.65, -4.945), Vector3(0.7, 0.98, 0.01), 0.0, false)
		var hl: Label3D = _label(heads[i], Vector3(fx, 1.9, -4.93), 0, 18, 0.0018, HqLayout.PALETTE["ink"])
		hl.autowrap_mode = TextServer.AUTOWRAP_WORD
		hl.width = 300.0
	# doors signs
	_sign("TROPHY VAULT", Vector3(6.93, 2.7, 2.5), -90, 1.4)
	_sign("THE MORGUE", Vector3(-6.93, 2.7, 1.4), 90, 1.1)
	_sign("WARDROBE", Vector3(-6.2, 2.7, -4.97), 0, 1.0)
	_sign("LOADING DOCK", Vector3(0.0, 3.2, 4.97), 180, 1.5)
	# a drying line across the hall
	var dl: DryingLine = DryingLine.new()
	dl.name = "DryingLine"
	dl.position = Vector3(0, 4.7, 2.2)
	b.root.add_child(dl)
	b.refs["drying_line"] = dl
	# the vault door lives on the hall side of the east wall
	var door: HqDoor = HqDoor.new()
	door.name = "VaultDoor"
	door.position = Vector3(6.93, 0.0, 2.5)
	b.root.add_child(door)
	var panel: Node3D = Node3D.new()
	panel.name = "Panel"
	door.add_child(panel)
	var pk: MeshKit = MeshKit.new(2)
	pk.box(0, Vector3(0, 1.3, 0), Vector3(0.1, 2.6, 2.5), 0.02)
	for iy: int in 5:
		for iz: int in 4:
			pk.cyl(1, 0.025, 0.02, 8, Color.WHITE, Transform3D(Basis(Vector3(0, 0, 1), PI * 0.5), Vector3(-0.055, 0.35 + iy * 0.5, -0.9 + iz * 0.6)), 0.0)
	pk.box(1, Vector3(-0.07, 1.2, 0.0), Vector3(0.04, 0.12, 0.8), 0.01) # brass pull
	_node("PanelMesh", pk, [HqMats.get_mat("steel"), HqMats.get_mat("brass")], Vector3.ZERO, panel)
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "Body"
	var cs: CollisionShape3D = CollisionShape3D.new()
	var bx: BoxShape3D = BoxShape3D.new()
	bx.size = Vector3(0.12, 2.6, 2.5)
	cs.shape = bx
	cs.position = Vector3(0, 1.3, 0)
	body.add_child(cs)
	panel.add_child(body)
	door.slide = Vector3(0, 0, 2.6)
	door.setup(panel, body)
	# track above
	s.cbox("hall", "steel_dark", Vector3(6.93, 2.68, 3.8), Vector3(0.12, 0.08, 5.2), 0.01, false)
	b.refs["vault_door"] = door


# --- Trophy Vault ------------------------------------------------------------------------------------------------------

static func _vault() -> void:
	var tr: TrophyRoom = TrophyRoom.new()
	tr.name = "TrophyRoom"
	var c: Vector3 = HqLayout.zone_center("vault")
	tr.position = c
	b.root.add_child(tr)
	b.refs["trophy_room"] = tr
	b.omni(c + Vector3(0.0, 3.8, 0.0), "vault", 0.7, 9.0, "VaultFill")


# --- Morgue ------------------------------------------------------------------------------------------------------------

static func _morgue() -> void:
	var z: String = "morgue"
	var sb: Scrapbook = Scrapbook.new()
	sb.name = "Scrapbook"
	sb.position = Vector3(-11.6, 0.0, 0.0)
	sb.rotation_degrees.y = 90.0
	b.root.add_child(sb)
	b.refs["scrapbook"] = sb
	var st: HqStation = HqStation.make("lectern", Vector3(-10.5, 0.0, 0.0), 2.2)
	b.root.add_child(st)
	(b.refs["stations"] as Dictionary)["lectern"] = st
	# the Fusion Book: a framed wall board of every recipe, found or "???" (west wall, above the newsprint bundles)
	var fb: FusionBookBoard = FusionBookBoard.new()
	fb.name = "FusionBookBoard"
	fb.position = Vector3(-13.29, 2.05, 0.0)
	fb.rotation_degrees.y = 90.0
	b.root.add_child(fb)
	b.refs["fusion_board"] = fb
	# oak filing cabinets (3 x 4 drawers) along the north wall, bound volumes on the south wall shelving
	for i: int in 4:
		var fx: float = -12.5 + i * 0.95
		s.cbox(z, "oak", Vector3(fx, 0.7, -2.15), Vector3(0.85, 1.4, 0.55), 0.015, true)
		for d: int in 4:
			s.cbox(z, "brass", Vector3(fx, 0.2 + d * 0.33, -1.865), Vector3(0.14, 0.03, 0.012), 0.004, false)
			s.cbox(z, "timber_dark", Vector3(fx, 0.2 + d * 0.33, -1.88), Vector3(0.75, 0.3, 0.008), 0.003, false)
	s.cbox(z, "oak", Vector3(-10.4, 1.25, 2.4), Vector3(4.6, 2.5, 0.3), 0.015, true)
	for sh: int in 5:
		s.cbox(z, "oak", Vector3(-10.4, 0.3 + sh * 0.5, 2.22), Vector3(4.5, 0.03, 0.34), 0.004, false)
	var cols: Array = ["green_leather", "velvet_burgundy", "timber_dark", "green_leather", "leather_tan"]
	for sh: int in 4:
		for v: int in 18:
			var bw: float = 0.07 + 0.03 * float((v * 7) % 3)
			s.cbox(z, cols[(v + sh) % cols.size()], Vector3(-12.55 + v * 0.245, 0.5 + sh * 0.5 - 0.0, 2.2), Vector3(bw, 0.34, 0.24), 0.006, false)
	# reading chair and a table of newsprint bundles
	s.cbox(z, "green_leather", Vector3(-8.4, 0.45, -1.2), Vector3(0.7, 0.9, 0.7), 0.06, true)
	s.cbox(z, "oak", Vector3(-8.5, 0.37, 1.3), Vector3(0.9, 0.04, 0.6), 0.01, false)
	for lx: float in [-8.85, -8.15]:
		s.cbox(z, "oak", Vector3(lx, 0.18, 1.3), Vector3(0.05, 0.36, 0.5), 0.005, false)
	s.collider(z, Vector3(-8.5, 0.37, 1.3), Vector3(0.9, 0.74, 0.6))
	for i: int in 4:
		s.cbox(z, "newsprint", Vector3(-12.7, 0.12 + i * 0.22, 0.2), Vector3(0.9, 0.2, 0.6), 0.02, i == 0)
	s.collider(z, Vector3(-12.7, 0.5, 0.2), Vector3(0.9, 1.0, 0.6))
	# hanging cone lamp, 2800K
	b.omni(Vector3(-10.2, 2.9, 0.0), z, 1.5, 5.5, "MorgueLamp")
	s.cbox(z, "steel_dark", Vector3(-10.2, 3.0, 0.0), Vector3(0.012, 0.8, 0.012), 0.0, false)
	s.kit(z, "enamel_green").lathe(0, [Vector2(0.04, 3.0), Vector2(0.05, 2.8), Vector2(0.3, 2.62), Vector2(0.32, 2.6)], 16)
	s.cbox(z, "window_lit", Vector3(-10.2, 2.63, 0.0), Vector3(0.12, 0.06, 0.12), 0.02, false)


# --- Wardrobe ---------------------------------------------------------------------------------------------------------

static func _wardrobe() -> void:
	var z: String = "wardrobe"
	# costume rail on the north wall
	s.cbox(z, "brass", Vector3(-4.5, 1.9, -10.0), Vector3(4.2, 0.03, 0.03), 0.005, false)
	for ux: float in [-6.6, -2.4]:
		s.cbox(z, "brass", Vector3(ux, 0.95, -10.0), Vector3(0.03, 1.9, 0.03), 0.005, false)
	var cols: Array = ["red_velvet", "green_leather", "cream", "brass", "ink", "velvet_burgundy", "leather_tan", "enamel_green", "plywood"]
	for i: int in 9:
		var cx: float = -6.2 + i * 0.45
		s.cbox(z, cols[i], Vector3(cx, 1.3, -10.0), Vector3(0.36, 1.1, 0.14), 0.04, false)
		s.cbox(z, "steel_dark", Vector3(cx, 1.88, -10.0), Vector3(0.04, 0.1, 0.012), 0.002, false)
		s.cbox(z, "steel_dark", Vector3(cx, 1.78, -10.0), Vector3(0.3, 0.012, 0.012), 0.002, false)
	# mirror with a ring of dressing-room bulbs on the east wall
	var mx: float = -2.03
	s.cbox(z, "brass", Vector3(mx, 1.3, -7.8), Vector3(0.05, 2.3, 1.7), 0.015, false)
	s.cbox(z, "mirror", Vector3(mx - 0.03, 1.3, -7.8), Vector3(0.02, 2.1, 1.5), 0.0, false)
	for i: int in 14:
		var t: float = float(i) / 14.0
		var by: float = 0.2 + 2.2 * t
		s.cbox(z, "window_lit", Vector3(mx - 0.04, by, -8.7), Vector3(0.05, 0.07, 0.07), 0.015, false)
		s.cbox(z, "window_lit", Vector3(mx - 0.04, by, -6.9), Vector3(0.05, 0.07, 0.07), 0.015, false)
	b.omni(Vector3(-2.6, 2.2, -7.8), z, 1.1, 4.0, "MirrorBulbs")
	# round podium, folding screen, hat stand, hat shelf
	s.kit(z, "plywood").cyl(0, 0.85, 0.16, 28, Color.WHITE, Transform3D(Basis.IDENTITY, Vector3(-4.6, 0.08, -7.8)), 0.015)
	s.collider(z, Vector3(-4.6, 0.08, -7.8), Vector3(1.6, 0.16, 1.6))
	for i: int in 3:
		s.cbox(z, "red_velvet" if i % 2 == 0 else "velvet_burgundy", Vector3(-6.25 + i * 0.5, 0.9, -6.1 + (0.06 if i == 1 else 0.0)), Vector3(0.48, 1.8, 0.04), 0.01, false)
	s.collider(z, Vector3(-5.75, 0.9, -6.1), Vector3(1.5, 1.8, 0.1))
	s.cbox(z, "brass", Vector3(-3.2, 0.7, -6.2), Vector3(0.03, 1.4, 0.03), 0.004, false)
	s.kit(z, "brass").cyl(0, 0.16, 0.03, 14, Color.WHITE, Transform3D(Basis.IDENTITY, Vector3(-3.2, 0.015, -6.2)), 0.004)
	var hat_anchor: Node3D = Node3D.new()
	hat_anchor.name = "HatStand"
	hat_anchor.position = Vector3(-3.2, 1.4, -6.2)
	b.root.add_child(hat_anchor)
	b.refs["wardrobe_hat_anchor"] = hat_anchor
	for sh: int in 2:
		s.cbox(z, "plywood", Vector3(-6.78, 1.5 + sh * 0.7, -7.6), Vector3(0.4, 0.03, 3.0), 0.004, false)
	var hats: Array = Cosmetics.by_slot("hat")
	for i: int in mini(hats.size(), 8):
		var hm: Node3D = PartsModel.build(hats[i].get("parts", []))
		hm.scale = Vector3.ONE * 0.6
		hm.position = Vector3(-6.75, 1.52 + (i % 2) * 0.7, -9.0 + (i / 2) * 0.72)
		hm.name = "ShelfHat%d" % i
		b.root.add_child(hm)
	b.omni(Vector3(-4.5, 3.0, -7.8), z, 1.9, 6.0, "WardrobeLamp")
	s.cbox(z, "window_lit", Vector3(-4.5, 3.4, -7.8), Vector3(0.5, 0.06, 0.5), 0.02, false)
	var st: HqStation = HqStation.make("wardrobe", Vector3(-3.4, 0.0, -7.8), 2.4)
	b.root.add_child(st)
	(b.refs["stations"] as Dictionary)["wardrobe"] = st


# --- Break Room --------------------------------------------------------------------------------------------------------

static func _break_room() -> void:
	var z: String = "break"
	# chalkboard on the north wall
	s.cbox(z, "oak", Vector3(2.2, 4.5, -4.96), Vector3(2.6, 1.4, 0.05), 0.012, false)
	s.cbox(z, "chalk", Vector3(2.2, 4.5, -4.93), Vector3(2.4, 1.2, 0.02), 0.004, false)
	s.cbox(z, "oak", Vector3(2.2, 3.87, -4.9), Vector3(2.4, 0.04, 0.08), 0.005, false) # chalk ledge
	var cl: Label3D = _label("CREW RECORDS\n(press E)", Vector3(2.2, 4.5, -4.915), 0, 40, 0.0042, Color("e8e4d8"))
	b.refs["chalk_label"] = cl
	var st: HqStation = HqStation.make("chalkboard", Vector3(2.2, 3.0, -4.0), 2.4)
	b.root.add_child(st)
	(b.refs["stations"] as Dictionary)["chalkboard"] = st
	# corkboard on the east wall with 12 photo slots (the last 12 photos)
	s.cbox(z, "oak", Vector3(6.95, 4.4, -3.0), Vector3(0.05, 1.3, 2.0), 0.01, false)
	s.cbox(z, "cardboard", Vector3(6.925, 4.4, -3.0), Vector3(0.02, 1.15, 1.85), 0.0, false)
	var cork: Node3D = Node3D.new()
	cork.name = "Corkboard"
	cork.position = Vector3(6.91, 4.4, -3.0)
	cork.rotation_degrees.y = -90.0
	b.root.add_child(cork)
	var slots: Array = []
	for i: int in 12:
		var q: MeshInstance3D = MeshInstance3D.new()
		q.name = "Photo%d" % i
		var pm: PlaneMesh = PlaneMesh.new()
		pm.size = Vector2(0.38, 0.26)
		pm.orientation = PlaneMesh.FACE_Z
		q.mesh = pm
		q.position = Vector3(-0.66 + (i % 4) * 0.44, 0.34 - (i / 4) * 0.34, 0.0)
		q.rotation_degrees.z = float((i * 37) % 9) - 4.0
		var pmat: StandardMaterial3D = StandardMaterial3D.new()
		pmat.albedo_color = Color(0.9, 0.86, 0.76)
		q.material_override = pmat
		cork.add_child(q)
		slots.append(q)
	b.refs["cork_slots"] = slots
	# shelf: mugs (one per player) and the radio
	s.cbox(z, "oak", Vector3(5.5, 4.05, -4.8), Vector3(3.0, 0.04, 0.34), 0.008, false)
	for bx: float in [4.15, 6.85]:
		s.cbox(z, "steel_dark", Vector3(bx, 3.98, -4.86), Vector3(0.04, 0.12, 0.2), 0.004, false)
	var mugs: Node3D = Node3D.new()
	mugs.name = "MugShelf"
	mugs.position = Vector3(4.45, 4.07, -4.8)
	b.root.add_child(mugs)
	b.refs["mug_shelf"] = mugs
	var rk: MeshKit = MeshKit.new(3)
	rk.box(0, Vector3(0, 0.14, 0), Vector3(0.5, 0.28, 0.2), 0.03) # radio body, TODO asset: models/hq_radio.glb
	rk.box(1, Vector3(-0.12, 0.14, 0.101), Vector3(0.22, 0.2, 0.01), 0.004) # speaker grille
	rk.cyl(2, 0.05, 0.02, 12, Color.WHITE, Transform3D(Basis(Vector3(1, 0, 0), PI * 0.5), Vector3(0.14, 0.15, 0.105)), 0.002)
	var radio: MeshInstance3D = _node("Radio", rk, [HqMats.get_mat("leather_tan"), HqMats.get_mat("steel_dark"), HqMats.get_mat("brass")], Vector3(6.35, 4.07, -4.8))
	b.refs["radio"] = radio
	# sofa (tan leather) facing the chalkboard, coffee table, a slate-topped counter
	s.cbox(z, "leather_tan", Vector3(3.2, 3.25, -1.7), Vector3(2.0, 0.5, 0.9), 0.07, true)
	s.cbox(z, "leather_tan", Vector3(3.2, 3.7, -1.35), Vector3(2.0, 0.5, 0.22), 0.07, false)
	for ax: float in [2.12, 4.28]:
		s.cbox(z, "leather_tan", Vector3(ax, 3.45, -1.7), Vector3(0.2, 0.55, 0.9), 0.06, false)
	s.cbox(z, "slate", Vector3(3.2, 3.38, -2.7), Vector3(1.1, 0.05, 0.6), 0.01, false)
	for lx: float in [2.7, 3.7]:
		for lz: float in [-2.9, -2.5]:
			s.cbox(z, "timber_dark", Vector3(lx, 3.19, lz), Vector3(0.05, 0.38, 0.05), 0.004, false)
	s.collider(z, Vector3(3.2, 3.2, -2.7), Vector3(1.1, 0.4, 0.6))
	s.cbox(z, "slate", Vector3(6.3, 3.5, -2.4), Vector3(0.8, 1.0, 1.9), 0.015, true)
	s.cbox(z, "steel", Vector3(6.3, 4.02, -2.4), Vector3(0.82, 0.04, 1.92), 0.01, false)
	b.omni(Vector3(3.0, 5.3, -3.0), z, 1.7, 6.5, "BreakLamp")
	for lx: float in [1.5, 4.5]:
		s.cbox(z, "window_lit", Vector3(lx, 5.85, -3.0), Vector3(0.12, 0.06, 1.2), 0.012, false)


# --- Roof --------------------------------------------------------------------------------------------------------------------

static func _roof() -> void:
	var z: String = "roof"
	var y: float = 4.3
	# neon masthead sign on a steel frame
	for px: float in [-2.75, 2.75]:
		s.cbox(z, "galvanised", Vector3(px, y + 1.4, 10.55), Vector3(0.1, 2.8, 0.1), 0.01, false)
	s.cbox(z, "ink", Vector3(0.0, y + 2.1, 10.55), Vector3(5.7, 1.5, 0.12), 0.02, false)
	for e: Array in [[0.0, 2.85, 5.5, 0.04], [0.0, 1.35, 5.5, 0.04], [-2.75, 2.1, 0.04, 1.5], [2.75, 2.1, 0.04, 1.5]]:
		s.cbox(z, "neon_red", Vector3(float(e[0]), y + float(e[1]), 10.47), Vector3(float(e[2]), float(e[3]), 0.04), 0.01, false)
	var mast: Label3D = _label("THE DAILY CAPER", Vector3(0.0, y + 2.3, 10.47), 180, 110, 0.0105, Color("ff4a3c"))
	mast.name = "NeonMasthead"
	var sub: Label3D = _label("ALL THE NEWS WE CAN NICK", Vector3(0.0, y + 1.65, 10.47), 180, 48, 0.0085, Color("57f2ff"))
	sub.name = "NeonSub"
	var nl: OmniLight3D = b.omni(Vector3(0.0, y + 2.4, 9.2), z, 2.6, 8.0, "NeonGlow", 2000.0)
	nl.light_color = Color("ff5a45")
	b.omni(Vector3(0.0, y + 3.5, 7.0), z, 0.9, 9.0, "RoofLamp")
	# stair bulkhead, HVAC, vent stack, water tank
	s.cbox(z, "brick", Vector3(3.2, y + 0.5, 10.3), Vector3(1.4, 1.0, 1.5), 0.02, true)
	s.cbox(z, "galvanised", Vector3(-2.6, y + 0.4, 6.3), Vector3(1.4, 0.8, 0.9), 0.03, true)
	for i: int in 4:
		s.cbox(z, "steel_dark", Vector3(-2.6 + (i - 1.5) * 0.3, y + 0.81, 6.3), Vector3(0.22, 0.02, 0.8), 0.0, false)
	s.kit(z, "galvanised").cyl(0, 0.18, 1.4, 14, Color.WHITE, Transform3D(Basis.IDENTITY, Vector3(1.0, y + 0.7, 6.1)), 0.01)
	s.collider(z, Vector3(1.0, y + 0.7, 6.1), Vector3(0.4, 1.4, 0.4))
	s.cbox(z, "oak", Vector3(0.0, y + 0.35, 8.6), Vector3(1.8, 0.05, 0.5), 0.01, false) # a bench for the view
	for lx: float in [-0.8, 0.8]:
		s.cbox(z, "oak", Vector3(lx, y + 0.17, 8.6), Vector3(0.06, 0.34, 0.44), 0.005, false)
	s.collider(z, Vector3(0.0, y + 0.3, 8.6), Vector3(1.8, 0.6, 0.5))


# --- signs, skyline, delighters --------------------------------------------------------------------------------------------

static func _signs() -> void:
	# the lit "THE DAILY CAPER" nameplate over the dock door, inside the hall
	pass


static func _skyline() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 1938
	var kk: MeshKit = s.kit("ext", "sky")
	var kw: MeshKit = s.kit("ext", "window_lit")
	for i: int in 46:
		var ang: float = -PI * 0.5 + PI * float(i) / 45.0 # an arc to the south, east and west of the roof
		var dist: float = 38.0 + rng.randf() * 22.0
		var cx: float = sin(ang) * dist * 1.3
		var cz: float = 8.0 + cos(ang) * dist
		var w: float = 5.0 + rng.randf() * 7.0
		var d: float = 5.0 + rng.randf() * 6.0
		var h: float = 14.0 + rng.randf() * 40.0
		kk.box(0, Vector3(cx, h * 0.5 - 0.6, cz), Vector3(w, h, d), 0.1)
		if i % 3 == 0:
			kk.box(0, Vector3(cx, h + 1.0, cz), Vector3(w * 0.5, 2.0, d * 0.5), 0.05)
		var face_z: float = cz - d * 0.5 - 0.02
		for r: int in int(h / 3.0):
			for c: int in int(w / 1.6):
				if rng.randf() < 0.33:
					kw.box(0, Vector3(cx - w * 0.5 + 0.8 + c * 1.6, 2.0 + r * 3.0, face_z), Vector3(0.7, 1.0, 0.05), 0.0)


static func _delighters() -> void:
	var d: Delighters = Delighters.new()
	d.name = "Delighters"
	b.root.add_child(d)
	d.bind(b.refs.get("press_rollers", []), b.refs.get("press_lamp") as OmniLight3D, b.refs.get("press_sheets") as Node3D)
	d.mug_shelf = b.refs.get("mug_shelf") as Node3D
	b.refs["delight"] = d
	d.set_pigeon_hat("")
	d.pigeon.position = Vector3(2.2, 5.25, 5.12)
	d.pigeon.rotation_degrees.y = 200.0
