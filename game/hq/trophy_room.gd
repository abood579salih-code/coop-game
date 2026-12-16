class_name TrophyRoom
extends Node3D
## The Trophy Vault contents (docs/design/HQ_BRIEF.md "Trophy Vault"). Local origin = vault floor centre.
## Placement by rarity: common + uncommon on timber shelves (0.6 m bays, both long walls, a 2700K strip per shelf),
## rare + epic on waist-high plinths in two rows down the middle (one narrow spotlight each), legendary in glass
## cases on a 0.3 m dais at the far end (spotlight + turntable, 10 s per turn). Empty slots: chalk outline and a
## "NOT YET NICKED" tag. Filled: brass plaque with name, date, crew. reveal(trophy_id) runs the crate sequence.

signal bell_rang ## press bell sting (TODO asset: audio/press_bell.ogg, hook in hq.gd)
signal flashbulb_fired
signal reveal_finished(trophy_id: String)
signal crate_opened(trophy_id: String)

const SHELF_RARITIES: Array[String] = ["common", "uncommon"]
const PLINTH_RARITIES: Array[String] = ["rare", "epic"]
const CASE_RARITIES: Array[String] = ["legendary"]
const TURN_SECONDS: float = 10.0
const SLIDE_SECONDS: float = 2.0
const DIM_LEVEL: float = 0.3
const SHELF_Y: float = 1.05
const PLINTH_Y: float = 0.95
const CASE_Y: float = 1.05 ## dais 0.3 + pedestal 0.75
const ZONE: String = "vault"

var slots: Dictionary = {} ## slot id -> {tier, rarity, id, earned, pos, holder, spot, tag, plaque, model, row}
var crate: Node3D
var crate_station: HqStation
var _rows: Array = []
var _profile: Dictionary = {}
var _crate_id: String = ""
var _spinners: Array[Node3D] = []
var _busy: bool = false


static func tier_of(rarity: String) -> String:
	if rarity in CASE_RARITIES:
		return "case"
	if rarity in PLINTH_RARITIES:
		return "plinth"
	return "shelf"


## Pure placement plan: [{slot, id, rarity, tier, pos (local to the vault centre, item base), earned}] in room order.
static func plan(rows: Array) -> Array:
	var out: Array = []
	var n_shelf: int = 0
	var n_plinth: int = 0
	var n_case: int = 0
	for r: Dictionary in rows:
		var tier: String = tier_of(String(r["rarity"]))
		var pos: Vector3
		match tier:
			"shelf":
				var wall: int = n_shelf % 2
				var idx: int = n_shelf / 2
				pos = Vector3(-4.2 + float(idx * 2) * 0.6, SHELF_Y, -3.55 if wall == 0 else 3.55)
				n_shelf += 1
			"plinth":
				var row: int = n_plinth % 2
				var col: int = n_plinth / 2
				pos = Vector3(-3.9 + float(col), PLINTH_Y, -1.3 if row == 0 else 1.3)
				n_plinth += 1
			_:
				pos = Vector3(4.4, CASE_Y, -3.15 + float(n_case) * 0.9)
				n_case += 1
		out.append({"slot": r["slot"], "id": r["id"], "rarity": r["rarity"], "tier": tier, "pos": pos, "earned": bool(r["earned"])})
	return out


## Crate sequence timeline: [{t, what, dur}] in seconds. Pure, so tests can check the timings.
static func reveal_timeline(rarity: String) -> Array:
	var tl: Array = [
		{"t": 0.0, "what": "lid_pop", "dur": 0.35},
		{"t": 0.0, "what": "straw", "dur": 0.6},
		{"t": 0.0, "what": "dim", "dur": 0.5},
		{"t": 0.6, "what": "light_snap", "dur": 0.0},
		{"t": 0.7, "what": "bell", "dur": 0.0},
		{"t": 0.7, "what": "slide", "dur": SLIDE_SECONDS},
	]
	if rarity == "legendary":
		tl.append({"t": 0.7, "what": "flashbulb", "dur": 0.15})
		tl.append({"t": 0.7 + SLIDE_SECONDS, "what": "confetti", "dur": 3.0})
	tl.append({"t": 0.7 + SLIDE_SECONDS + 0.7, "what": "restore", "dur": 0.6})
	return tl


static func timeline_length(rarity: String) -> float:
	var end: float = 0.0
	for e: Dictionary in reveal_timeline(rarity):
		end = maxf(end, float(e["t"]) + float(e["dur"]))
	return end


## Build the room. rows = Meta.trophy_room(); profile = Meta.profile() (dates and crew for the plaques);
## pending = trophy ids whose crate is still sealed (shown as empty until reveal()).
func populate(rows: Array, profile: Dictionary = {}, pending: Array = []) -> void:
	for ch: Node in get_children():
		ch.queue_free()
	slots.clear()
	_spinners.clear()
	_rows = rows
	_profile = profile
	_build_fixtures()
	var placed: Array = plan(rows)
	for i: int in placed.size():
		_add_slot(placed[i], rows[i], pending)


func slot_count() -> int:
	return slots.size()


func count_by_rarity() -> Dictionary:
	var d: Dictionary = {}
	for k: String in slots:
		var r: String = String(slots[k]["rarity"])
		d[r] = int(d.get(r, 0)) + 1
	return d


func count_by_tier() -> Dictionary:
	var d: Dictionary = {}
	for k: String in slots:
		var t: String = String(slots[k]["tier"])
		d[t] = int(d.get(t, 0)) + 1
	return d


# --- fixtures -----------------------------------------------------------------------------------------------------

func _mi(mesh: Mesh, mat: String, parent: Node3D = null) -> MeshInstance3D:
	var m: MeshInstance3D = MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = HqMats.get_mat(mat)
	(parent if parent != null else self).add_child(m)
	return m


func _kitmesh(mat: String, fn: Callable) -> MeshInstance3D:
	var k: MeshKit = MeshKit.new(1)
	fn.call(k)
	return _mi(k.build(), mat)


func _col(parent: Node3D, center: Vector3, size: Vector3) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	var cs: CollisionShape3D = CollisionShape3D.new()
	var bs: BoxShape3D = BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = center
	body.add_child(cs)
	parent.add_child(body)


func _build_fixtures() -> void:
	# shelving on both long walls: uprights every 0.6 m, two boards, a back panel, a strip light under the upper board
	for wall: int in 2:
		var zs: float = -1.0 if wall == 0 else 1.0
		var zb: float = zs * 3.82
		_kitmesh("timber_dark", func(k: MeshKit) -> void:
			k.box(0, Vector3(-0.6, 1.1, zs * 3.96), Vector3(8.4, 2.3, 0.04), 0.0) # back
			for bi: int in 15:
				k.box(0, Vector3(-4.5 + bi * 0.6, 1.1, zb), Vector3(0.04, 2.1, 0.36), 0.008)
			k.box(0, Vector3(-0.6, SHELF_Y - 0.02, zs * 3.78), Vector3(8.4, 0.04, 0.4), 0.01) # item board
			k.box(0, Vector3(-0.6, 1.75, zs * 3.78), Vector3(8.4, 0.04, 0.4), 0.01) # upper board (paper rolls)
			k.box(0, Vector3(-0.6, 0.12, zs * 3.78), Vector3(8.4, 0.24, 0.4), 0.01)) # plinth
		_kitmesh("brass", func(k: MeshKit) -> void:
			k.box(0, Vector3(-0.6, SHELF_Y - 0.04, zs * 3.585), Vector3(8.4, 0.02, 0.012), 0.004)) # brass lip
		# old paper rolls on the upper board (the vault used to be the paper-roll store)
		_kitmesh("newsprint", func(k: MeshKit) -> void:
			for ri: int in 14:
				k.cyl(0, 0.13, 0.3, 14, Color.WHITE, Transform3D(Basis(Vector3(1, 0, 0), PI * 0.5), Vector3(-4.2 + ri * 0.6, 1.9, zs * 3.8)), 0.01))
		var strip: MeshInstance3D = _kitmesh("window_lit", func(k: MeshKit) -> void:
			k.box(0, Vector3(-0.6, 1.71, zs * 3.62), Vector3(8.2, 0.02, 0.03), 0.0))
		strip.name = "ShelfStrip%d" % wall
		for lx: float in [-2.6, 1.6]:
			var o: OmniLight3D = _light_o(Vector3(lx, 1.6, zs * 3.2), 1.4, 3.6)
			o.name = "StripLight%d_%d" % [wall, int(lx * 10)]
		_col(self, Vector3(-0.6, 1.0, zs * 3.8), Vector3(8.4, 2.0, 0.4))
	# dais at the far end: 0.3 high, the full width
	_kitmesh("timber_dark", func(k: MeshKit) -> void:
		k.box(0, Vector3(4.4, 0.15, 0.0), Vector3(1.3, 0.3, 7.6), 0.02))
	_kitmesh("brass", func(k: MeshKit) -> void:
		k.box(0, Vector3(3.76, 0.31, 0.0), Vector3(0.03, 0.02, 7.6), 0.005))
	_col(self, Vector3(4.4, 0.15, 0.0), Vector3(1.3, 0.3, 7.6))
	# burgundy velvet runner from the door to the cases
	_kitmesh("velvet_burgundy", func(k: MeshKit) -> void:
		k.box(0, Vector3(-0.5, 0.012, 0.0), Vector3(8.2, 0.024, 1.0), 0.008))


func _light_o(pos: Vector3, energy: float, rng: float) -> OmniLight3D:
	var l: OmniLight3D = OmniLight3D.new()
	l.position = pos
	l.light_color = HqLayout.kelvin(2700.0)
	l.light_energy = energy
	l.omni_range = rng
	l.shadow_enabled = false
	l.set_meta("base_energy", energy)
	l.set_meta("hq_zone", ZONE)
	l.add_to_group(&"hq_light")
	add_child(l)
	return l


func _light_s(pos: Vector3, energy: float, angle: float, on: bool) -> SpotLight3D:
	var l: SpotLight3D = SpotLight3D.new()
	l.light_color = HqLayout.kelvin(2700.0)
	l.light_energy = energy if on else 0.0
	l.spot_range = 4.5
	l.spot_angle = angle
	l.shadow_enabled = false
	l.set_meta("base_energy", energy)
	l.set_meta("hq_zone", ZONE)
	l.add_to_group(&"hq_light")
	add_child(l)
	l.look_at_from_position(pos, pos + Vector3(0, -1, 0), Vector3.FORWARD)
	return l


func _add_slot(pl: Dictionary, row: Dictionary, pending: Array) -> void:
	var tier: String = String(pl["tier"])
	var pos: Vector3 = pl["pos"]
	var holder: Node3D = Node3D.new()
	holder.name = "Slot_" + String(pl["slot"])
	holder.position = pos
	add_child(holder)
	var filled: bool = bool(pl["earned"]) and not (String(pl["id"]) in pending)
	var spot: SpotLight3D = null
	match tier:
		"plinth":
			var k: MeshKit = MeshKit.new(1)
			k.box(0, Vector3(0, -PLINTH_Y * 0.5, 0), Vector3(0.5, PLINTH_Y, 0.5), 0.02)
			k.box(0, Vector3(0, -PLINTH_Y + 0.03, 0), Vector3(0.58, 0.06, 0.58), 0.015)
			k.box(0, Vector3(0, -0.025, 0), Vector3(0.56, 0.05, 0.56), 0.015)
			_mi(k.build(), "oak", holder)
			_col(holder, Vector3(0, -PLINTH_Y * 0.5, 0), Vector3(0.5, PLINTH_Y, 0.5))
			spot = _light_s(pos + Vector3(0, 2.4, 0), 3.2, 14.0, filled)
		"case":
			var kc: MeshKit = MeshKit.new(1)
			kc.box(0, Vector3(0, -0.375, 0), Vector3(0.7, 0.75, 0.7), 0.02)
			kc.box(0, Vector3(0, -0.72, 0), Vector3(0.76, 0.06, 0.76), 0.015)
			_mi(kc.build(), "timber_dark", holder)
			var kg: MeshKit = MeshKit.new(1)
			kg.box(0, Vector3(0, 0.46, 0), Vector3(0.72, 0.92, 0.72), 0.006)
			_mi(kg.build(), "glass", holder)
			var kb: MeshKit = MeshKit.new(1)
			kb.box(0, Vector3(0, 0.92, 0), Vector3(0.76, 0.04, 0.76), 0.01)
			kb.box(0, Vector3(0, 0.0, 0), Vector3(0.76, 0.04, 0.76), 0.01)
			_mi(kb.build(), "brass", holder)
			_col(holder, Vector3(0, -0.2, 0), Vector3(0.7, 1.9, 0.7))
			spot = _light_s(pos + Vector3(0, 2.6, 0), 4.5, 18.0, filled)
	var model: Node3D = null
	var turntable: Node3D = Node3D.new()
	turntable.name = "Turntable"
	holder.add_child(turntable)
	if tier == "case":
		var kt: MeshKit = MeshKit.new(1)
		kt.cyl(0, 0.26, 0.03, 20, Color.WHITE, Transform3D(Basis.IDENTITY, Vector3(0, 0.015, 0)), 0.004)
		_mi(kt.build(), "brass", turntable)
		_spinners.append(turntable)
	if filled:
		model = _make_model(String(pl["id"]), tier)
		turntable.add_child(model)
		model.position.y = 0.03 if tier == "case" else 0.0
	var tag: Node3D = _tag(tier, pos, holder)
	tag.visible = not filled
	var plaque: Node3D = _plaque(tier, row, holder)
	plaque.visible = filled
	if not filled:
		_chalk_outline(holder, tier)
	slots[String(pl["slot"])] = {"tier": tier, "rarity": pl["rarity"], "id": pl["id"], "earned": filled, "pos": pos, "holder": holder,
		"spot": spot, "tag": tag, "plaque": plaque, "model": model, "turntable": turntable, "row": row}


func _make_model(trophy_id: String, tier: String) -> Node3D:
	var it: Dictionary = Trophies.item(trophy_id)
	var m: Node3D = PartsModel.build(it.get("parts", []))
	var target: float = {"shelf": 0.42, "plinth": 0.55, "case": 0.72}[tier]
	var ext: float = PartsModel.extent(m)
	if ext > target and ext > 0.0:
		m.scale = Vector3.ONE * (target / ext)
	return m


func _chalk_outline(holder: Node3D, tier: String) -> void:
	var half: float = 0.17 if tier == "shelf" else 0.2
	var k: MeshKit = MeshKit.new(1)
	var y: float = 0.004
	for e: Array in [[0.0, -half, half * 2, 0.012], [0.0, half, half * 2, 0.012], [-half, 0.0, 0.012, half * 2], [half, 0.0, 0.012, half * 2]]:
		k.box(0, Vector3(float(e[0]), y, float(e[1])), Vector3(float(e[2]), 0.006, float(e[3])), 0.0)
	var mi: MeshInstance3D = _mi(k.build(), "newsprint", holder)
	mi.name = "ChalkOutline"


func _tag(tier: String, _pos: Vector3, holder: Node3D) -> Node3D:
	var t: Node3D = Node3D.new()
	t.name = "NotYetNicked"
	var card: MeshKit = MeshKit.new(1)
	card.box(0, Vector3.ZERO, Vector3(0.2, 0.07, 0.006), 0.002)
	var cm: MeshInstance3D = _mi(card.build(), "cream", t)
	cm.name = "Card"
	var lb: Label3D = Label3D.new()
	lb.text = "NOT YET NICKED"
	lb.font_size = 22
	lb.pixel_size = 0.0008
	lb.modulate = HqLayout.PALETTE["ink"]
	lb.outline_size = 0
	lb.position = Vector3(0, 0, 0.005)
	t.add_child(lb)
	var zface: float = 0.0
	if tier == "shelf":
		zface = 0.0
	holder.add_child(t)
	t.position = Vector3(0, -0.04 if tier != "shelf" else 0.04, 0.0)
	match tier:
		"shelf":
			t.position = Vector3(0, 0.05, 0.12)
			t.rotation_degrees.x = -20
		"plinth":
			t.position = Vector3(0, -0.12, 0.262)
		"case":
			t.position = Vector3(0, -0.2, 0.362)
	_face_room(holder, t)
	return t


## Plaques and tags face into the room: shelves on the north wall face +z, south wall -z, plinths and cases face the door side (-x).
func _face_room(holder: Node3D, n: Node3D) -> void:
	var pos: Vector3 = holder.position
	var tier_shelf: bool = absf(pos.z) > 3.0
	if tier_shelf:
		if pos.z > 0.0:
			n.rotation_degrees.y = 180.0
			n.position.z = -n.position.z
	elif pos.x > 4.0:
		n.rotation_degrees.y = -90.0
		var z: float = n.position.z
		n.position = Vector3(-z, n.position.y, 0.0)


func _plaque(tier: String, row: Dictionary, holder: Node3D) -> Node3D:
	var p: Node3D = Node3D.new()
	p.name = "Plaque"
	var k: MeshKit = MeshKit.new(1)
	k.box(0, Vector3.ZERO, Vector3(0.26, 0.1, 0.008), 0.003)
	var bm: MeshInstance3D = _mi(k.build(), "brass", p)
	bm.name = "BrassPlate"
	var lb: Label3D = Label3D.new()
	var d: Dictionary = (_profile.get("trophies", {}) as Dictionary).get(String(row.get("id", "")), {})
	var when: String = ""
	if d.has("first_unix"):
		var dt: Dictionary = Time.get_datetime_dict_from_unix_time(int(d["first_unix"]))
		when = "%02d.%02d.%d" % [dt["day"], dt["month"], dt["year"]]
	var crew: String = ", ".join(PackedStringArray(d.get("crew", [])))
	lb.text = "%s\n%s  %s" % [String(row.get("name", "")), when, crew]
	lb.font_size = 18
	lb.pixel_size = 0.0007
	lb.modulate = HqLayout.PALETTE["ink"]
	lb.outline_size = 0
	lb.position = Vector3(0, 0, 0.006)
	lb.width = 340.0
	lb.autowrap_mode = TextServer.AUTOWRAP_WORD
	p.add_child(lb)
	holder.add_child(p)
	match tier:
		"shelf":
			p.position = Vector3(0, -0.0, 0.2)
			p.rotation_degrees.x = -60
			p.position = Vector3(0, -0.02, 0.215)
		"plinth":
			p.position = Vector3(0, -0.14, 0.26)
		"case":
			p.position = Vector3(0, -0.2, 0.362)
	_face_room(holder, p)
	return p


# --- turntables ------------------------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	for t: Node3D in _spinners:
		t.rotation.y = fposmod(t.rotation.y + TAU / TURN_SECONDS * delta, TAU)


# --- crate + reveal --------------------------------------------------------------------------------------------------

## Park a sealed crate on a hand truck at the vault door. The crate station says "E: Crack it open".
func show_crate(trophy_id: String) -> void:
	hide_crate()
	_crate_id = trophy_id
	crate = Node3D.new()
	crate.name = "CrateOnHandTruck"
	crate.position = Vector3(-3.7, 0.0, 2.5)
	crate.rotation_degrees.y = -20.0
	add_child(crate)
	var k: MeshKit = MeshKit.new(2)
	k.box(0, Vector3(0, 0.62, 0), Vector3(0.7, 0.55, 0.55), 0.02)
	k.box(0, Vector3(0, 0.39, 0), Vector3(0.74, 0.04, 0.6), 0.01)
	k.box(0, Vector3(0, 0.84, 0), Vector3(0.74, 0.04, 0.6), 0.01) # lid is its own node below; this is the rim
	k.box(1, Vector3(0, 0.2, -0.34), Vector3(0.62, 0.07, 0.04), 0.01) # hand-truck frame
	k.box(1, Vector3(-0.26, 0.55, -0.34), Vector3(0.04, 1.1, 0.04), 0.008)
	k.box(1, Vector3(0.26, 0.55, -0.34), Vector3(0.04, 1.1, 0.04), 0.008)
	k.box(1, Vector3(0, 1.1, -0.34), Vector3(0.56, 0.04, 0.04), 0.008)
	k.cyl(1, 0.1, 0.05, 14, Color.WHITE, Transform3D(Basis(Vector3(0, 0, 1), PI * 0.5), Vector3(-0.3, 0.1, -0.3)), 0.005)
	k.cyl(1, 0.1, 0.05, 14, Color.WHITE, Transform3D(Basis(Vector3(0, 0, 1), PI * 0.5), Vector3(0.3, 0.1, -0.3)), 0.005)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = k.build([HqMats.get_mat("cardboard"), HqMats.get_mat("steel_dark")])
	crate.add_child(mi)
	var lid: Node3D = Node3D.new()
	lid.name = "Lid"
	lid.position = Vector3(0, 0.9, 0.275)
	crate.add_child(lid)
	var kl: MeshKit = MeshKit.new(1)
	kl.box(0, Vector3(0, 0.0, -0.275), Vector3(0.72, 0.04, 0.58), 0.008)
	_mi(kl.build(), "plywood", lid)
	var lb: Label3D = Label3D.new()
	lb.text = "FRAGILE\nTHIS WAY UP"
	lb.font_size = 26
	lb.pixel_size = 0.0012
	lb.modulate = HqLayout.PALETTE["red"]
	lb.position = Vector3(0, 0.62, 0.285)
	crate.add_child(lb)
	crate_station = HqStation.make("crate", Vector3(0, 0, 0.4))
	crate.add_child(crate_station)
	_col(crate, Vector3(0, 0.5, 0), Vector3(0.8, 1.0, 0.7))


func hide_crate() -> void:
	if crate != null and is_instance_valid(crate):
		crate.queue_free()
	crate = null
	crate_station = null


func pending_crate() -> String:
	return _crate_id if crate != null else ""


## Run the reveal for `trophy_id` (must be in the room rows). Returns the total sequence length in seconds
## (0.0 if the trophy has no slot or a reveal is already running).
func reveal(trophy_id: String) -> float:
	if _busy or not is_inside_tree():
		return 0.0
	var slot_id: String = ""
	for k: String in slots:
		if String(slots[k]["id"]) == trophy_id:
			slot_id = k
	if slot_id == "":
		return 0.0
	_busy = true
	var sl: Dictionary = slots[slot_id]
	var rarity: String = String(sl["rarity"])
	var from: Vector3 = (crate.position + Vector3(0, 1.0, 0)) if crate != null else Vector3(-3.7, 1.0, 2.5)
	var model: Node3D = _make_model(trophy_id, String(sl["tier"]))
	model.name = "RevealProp"
	add_child(model)
	model.position = from
	model.scale *= 0.6
	var target: Vector3 = sl["pos"] + (Vector3(0, 0.03, 0) if sl["tier"] == "case" else Vector3.ZERO)
	var tw: Tween = create_tween()
	for e: Dictionary in reveal_timeline(rarity):
		var t: float = float(e["t"])
		var what: String = String(e["what"])
		tw.parallel().tween_callback(_beat.bind(what, sl, model, target, float(e["dur"]))).set_delay(t)
	var total: float = timeline_length(rarity)
	tw.parallel().tween_callback(_finish_reveal.bind(slot_id, model, trophy_id)).set_delay(total)
	crate_opened.emit(trophy_id)
	return total


func _beat(what: String, sl: Dictionary, model: Node3D, target: Vector3, dur: float) -> void:
	match what:
		"lid_pop":
			if crate != null:
				var lid: Node3D = crate.get_node_or_null("Lid") as Node3D
				if lid != null:
					var tw: Tween = create_tween().set_parallel()
					tw.tween_property(lid, "position:y", lid.position.y + 0.5, dur).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
					tw.tween_property(lid, "rotation_degrees:x", -70.0, dur)
		"straw":
			_burst("straw", crate.position + Vector3(0, 0.9, 0) if crate != null else Vector3(-3.7, 0.9, 2.5), dur)
		"dim":
			_dim_to(DIM_LEVEL, dur)
		"light_snap":
			var sp: SpotLight3D = sl["spot"] as SpotLight3D
			if sp != null:
				sp.light_energy = float(sp.get_meta("base_energy")) * 1.8
		"bell":
			bell_rang.emit()
		"slide":
			var tw2: Tween = create_tween().set_parallel()
			tw2.tween_property(model, "position", target, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
			tw2.tween_property(model, "scale", Vector3.ONE * (model.scale.x / 0.6), dur)
		"flashbulb":
			flashbulb_fired.emit()
			var fl: OmniLight3D = OmniLight3D.new()
			fl.light_color = Color(1, 1, 0.95)
			fl.light_energy = 12.0
			fl.omni_range = 9.0
			fl.position = Vector3(-1.0, 2.2, 0.0)
			add_child(fl)
			var tf: Tween = create_tween()
			tf.tween_property(fl, "light_energy", 0.0, dur)
			tf.tween_callback(fl.queue_free)
		"confetti":
			_burst("confetti", sl["pos"] + Vector3(0, 1.2, 0), dur)
		"restore":
			_dim_to(1.0, dur)


func _finish_reveal(slot_id: String, model: Node3D, trophy_id: String) -> void:
	var sl: Dictionary = slots[slot_id]
	remove_child(model)
	var tt: Node3D = sl["turntable"]
	tt.add_child(model)
	model.position = Vector3(0, 0.03 if sl["tier"] == "case" else 0.0, 0)
	sl["model"] = model
	sl["earned"] = true
	(sl["tag"] as Node3D).visible = false
	(sl["plaque"] as Node3D).visible = true
	var co: Node = (sl["holder"] as Node3D).get_node_or_null("ChalkOutline")
	if co != null:
		co.queue_free()
	var sp: SpotLight3D = sl["spot"] as SpotLight3D
	if sp != null:
		sp.light_energy = float(sp.get_meta("base_energy"))
	hide_crate()
	_crate_id = ""
	_busy = false
	reveal_finished.emit(trophy_id)


## Scale every vault light to `f` of its base energy over `dur` (the empty slot lights stay off).
func _dim_to(f: float, dur: float) -> void:
	var tw: Tween = create_tween().set_parallel()
	for l: Node in get_children():
		if l is Light3D and (l as Light3D).light_energy > 0.0 and l.has_meta("base_energy"):
			tw.tween_property(l, "light_energy", float(l.get_meta("base_energy")) * f, maxf(dur, 0.01))


func _burst(kind: String, at: Vector3, dur: float) -> void:
	var p: CPUParticles3D = CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.95
	p.emitting = true
	p.position = at
	p.lifetime = maxf(dur, 1.0)
	var qm: QuadMesh = QuadMesh.new()
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	if kind == "straw":
		qm.size = Vector2(0.015, 0.12)
		mat.albedo_color = Color("d9b84a")
		p.amount = 48
		p.direction = Vector3(0, 1, 0)
		p.spread = 50.0
		p.initial_velocity_min = 1.0
		p.initial_velocity_max = 2.4
		p.gravity = Vector3(0, -6, 0)
	else:
		qm.size = Vector2(0.03, 0.09) # shredded newsprint strips
		mat.albedo_color = Color.WHITE
		p.amount = 140
		p.direction = Vector3(0, 1, 0)
		p.spread = 70.0
		p.initial_velocity_min = 2.0
		p.initial_velocity_max = 4.5
		p.gravity = Vector3(0, -2.2, 0)
		p.angle_max = 360.0
		p.color_initial_ramp = _confetti_ramp()
	qm.material = mat
	p.mesh = qm
	add_child(p)
	var kill: Tween = create_tween()
	kill.tween_interval(p.lifetime + 0.5)
	kill.tween_callback(p.queue_free)


func _confetti_ramp() -> Gradient:
	var g: Gradient = Gradient.new()
	g.colors = PackedColorArray([HqLayout.PALETTE["cream"], HqLayout.PALETTE["red"], HqLayout.PALETTE["brass"], HqLayout.PALETTE["ink"]])
	g.offsets = PackedFloat32Array([0.0, 0.35, 0.7, 1.0])
	return g
