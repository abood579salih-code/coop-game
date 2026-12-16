class_name Delighters
extends Node3D
## The brief's five delighters:
##  1. press_run(10 s) when the crew returns from a heist (rollers spin, newsprint stream, press lamp)
##  2. a roof pigeon wearing the host's most recently unlocked hat
##  3. radio_sting("WIN"|"BUSTED") in the Break Room (cheer / sad trombone)  [audio TODO]
##  4. one mug per player on the shelf with tally marks for heists played together
##  5. bunting and a cake on the anniversary of the crew's first heist
## Missing assets (all TODO): audio/press_run_loop.ogg, audio/radio_cheer_sting.ogg, audio/radio_sad_trombone.ogg,
## audio/press_bell.ogg, models/pigeon.glb (+ idle, peck, flap clips), models/hq_mug.glb, models/hq_cake.glb.

signal radio_sting_played(kind: String) ## "cheer" or "sad_trombone"; main hooks this to Sfx
signal press_started
signal press_stopped

const PRESS_SECONDS: float = 10.0
const MUG_COLOURS: Array[Color] = [Color("d8322a"), Color("e0a800"), Color("3a70e0"), Color("3fa070")]

var press_running: bool = false
var rollers: Array[Node3D] = []
var press_lamp: OmniLight3D
var sheets_root: Node3D
var pigeon: Node3D
var pigeon_hat_id: String = ""
var bunting: Node3D
var cake: Node3D
var mug_shelf: Node3D
var radio: Node3D
var _press_t: float = 0.0
var _sheets: Array[Node3D] = []
var _mugs: Array[Node3D] = []


## Mug tally marks for `runs` heists: groups of four strokes and a slash, e.g. 7 -> "||||/ ||"
static func tally_text(runs: int) -> String:
	var out: String = ""
	var fives: int = runs / 5
	for i: int in fives:
		out += "||||/ "
	out += "|".repeat(runs % 5)
	return out.strip_edges()


## One mug per player name, at most 4, sorted by most heists together.
static func mug_plan(crew_runs: Dictionary) -> Array:
	var rows: Array = []
	for n: String in crew_runs:
		rows.append({"name": n, "runs": int(crew_runs[n])})
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["runs"]) > int(b["runs"]))
	return rows.slice(0, 4)


func bind(press_rollers: Array, lamp: OmniLight3D, sheets_parent: Node3D) -> void:
	for r: Variant in press_rollers:
		rollers.append(r as Node3D)
	press_lamp = lamp
	sheets_root = sheets_parent


# --- 1. the press -----------------------------------------------------------------------------------------------------

func press_run(seconds: float = PRESS_SECONDS) -> void:
	press_running = true
	_press_t = seconds
	press_started.emit()


func _process(delta: float) -> void:
	if press_running:
		_press_t -= delta
		for r: Node3D in rollers:
			r.rotate_object_local(Vector3.UP, delta * 9.0)
		if press_lamp != null:
			press_lamp.light_energy = 2.2 + 1.2 * absf(sin(_press_t * 14.0))
		_stream_sheets(delta)
		if _press_t <= 0.0:
			press_running = false
			if press_lamp != null:
				press_lamp.light_energy = 0.0
			press_stopped.emit()
	elif not _sheets.is_empty():
		_stream_sheets(delta)
	if pigeon != null:
		pigeon.rotation.y += delta * 0.0
		var bob: float = sin(Time.get_ticks_msec() * 0.004) * 0.01
		pigeon.get_child(0).position.y = bob if pigeon.get_child_count() > 0 else 0.0


func _stream_sheets(delta: float) -> void:
	if sheets_root == null:
		return
	if press_running and _sheets.size() < 14 and fmod(_press_t, 0.55) < delta:
		var m: MeshInstance3D = MeshInstance3D.new()
		var k: MeshKit = MeshKit.new(1)
		k.box(0, Vector3.ZERO, Vector3(0.34, 0.012, 0.24), 0.002)
		m.mesh = k.build([HqMats.get_mat("paper")])
		m.position = Vector3(-1.4, 0.0, 0.0)
		sheets_root.add_child(m)
		_sheets.append(m)
	for s: Node3D in _sheets.duplicate():
		s.position.x += delta * 1.1
		s.position.y = 0.004 * sin(s.position.x * 6.0)
		if s.position.x > 1.4:
			_sheets.erase(s)
			s.queue_free()


# --- 2. pigeon -----------------------------------------------------------------------------------------------------------

## Build the pigeon on the parapet with a hat from the cosmetics catalog (hat id, or "" for none).
func set_pigeon_hat(hat_id: String, flair: Color = Color("f5b800")) -> void:
	if pigeon == null:
		pigeon = Node3D.new()
		pigeon.name = "RoofPigeon"
		add_child(pigeon)
		var body: Node3D = Node3D.new()
		body.name = "Body"
		pigeon.add_child(body)
		var k: MeshKit = MeshKit.new(3)
		k.blob(0, Vector3(0, 0.12, 0), Vector3(0.1, 0.09, 0.15), 1.0, 0.04, Color("8b929c"), Color("a9b0ba"))
		k.blob(0, Vector3(0, 0.22, 0.1), Vector3(0.05, 0.05, 0.05), 2.0, 0.02, Color("6b7380"), Color("8b929c"))
		k.cyl(1, 0.008, 0.07, 6, Color.WHITE, Transform3D(Basis.IDENTITY, Vector3(0.025, 0.035, 0.0)))
		k.cyl(1, 0.008, 0.07, 6, Color.WHITE, Transform3D(Basis.IDENTITY, Vector3(-0.025, 0.035, 0.0)))
		k.limb(2, Vector3(0, 0.22, 0.14), Vector3(0, 0.215, 0.18), 0.012, 0.004, 5, Color.WHITE)
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = k.build([HqMats.get_mat("steel"), HqMats.get_mat("red"), HqMats.get_mat("brass")]) # TODO asset: models/pigeon.glb
		body.add_child(mi)
	var old: Node = pigeon.get_node_or_null("Hat")
	if old != null:
		old.queue_free()
	pigeon_hat_id = hat_id
	var it: Dictionary = Cosmetics.item(hat_id)
	if it.is_empty():
		return
	var hat: Node3D = PartsModel.build(it.get("parts", []), flair)
	hat.name = "Hat"
	hat.scale = Vector3.ONE * 0.38
	hat.position = Vector3(0, 0.26, 0.1)
	pigeon.add_child(hat)


# --- 3. radio ---------------------------------------------------------------------------------------------------------------

func radio_sting(outcome: String) -> String:
	var kind: String = "cheer" if outcome == "WIN" else ("sad_trombone" if outcome == "BUSTED" else "")
	if kind != "":
		radio_sting_played.emit(kind) # TODO asset: audio/radio_cheer_sting.ogg, audio/radio_sad_trombone.ogg
	return kind


# --- 4. mugs -------------------------------------------------------------------------------------------------------------------

func set_mugs(crew_runs: Dictionary) -> void:
	for m: Node3D in _mugs:
		m.queue_free()
	_mugs.clear()
	if mug_shelf == null:
		return
	var plan: Array = mug_plan(crew_runs)
	for i: int in plan.size():
		var mug: Node3D = Node3D.new()
		mug.name = "Mug_%s" % String(plan[i]["name"])
		mug.position = Vector3(float(i) * 0.3, 0.0, 0.0)
		var k: MeshKit = MeshKit.new(2)
		k.cyl(0, 0.045, 0.1, 16, Color.WHITE, Transform3D(Basis.IDENTITY, Vector3(0, 0.05, 0)), 0.004)
		k.torus(1, 0.04, 0.008, 12, 6, Color.WHITE, Transform3D(Basis(Vector3(1, 0, 0), PI * 0.5), Vector3(0.05, 0.055, 0)))
		var mat: StandardMaterial3D = HqMats.get_mat("cream").duplicate() as StandardMaterial3D
		mat.albedo_color = MUG_COLOURS[i % MUG_COLOURS.size()]
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = k.build([mat, mat])
		mug.add_child(mi)
		var lb: Label3D = Label3D.new()
		lb.text = "%s\n%s" % [String(plan[i]["name"]), tally_text(int(plan[i]["runs"]))]
		lb.font_size = 20
		lb.pixel_size = 0.0009
		lb.modulate = HqLayout.PALETTE["cream"]
		lb.outline_size = 6
		lb.position = Vector3(0, 0.2, 0.05)
		mug.add_child(lb)
		mug_shelf.add_child(mug)
		_mugs.append(mug)


# --- 5. anniversary --------------------------------------------------------------------------------------------------------------

func set_anniversary(on: bool) -> void:
	if on and bunting == null:
		_build_anniversary()
	if bunting != null:
		bunting.visible = on
	if cake != null:
		cake.visible = on


func _build_anniversary() -> void:
	bunting = Node3D.new()
	bunting.name = "Bunting"
	add_child(bunting)
	var k: MeshKit = MeshKit.new(3)
	var n: int = 28
	var cols: Array = [HqLayout.PALETTE["red"], HqLayout.PALETTE["cream"], HqLayout.PALETTE["green"], HqLayout.PALETTE["brass"]]
	for i: int in n:
		var t: float = (float(i) + 0.5) / n
		var x: float = -6.4 + 12.8 * t
		var y: float = 5.3 - 0.6 * 4.0 * t * (1.0 - t)
		var c: Color = cols[i % cols.size()]
		k.tri(i % 3, Vector3(x - 0.12, y, 0), Vector3(x + 0.12, y, 0), Vector3(x, y - 0.3, 0), c)
		k.tri(i % 3, Vector3(x + 0.12, y, 0), Vector3(x - 0.12, y, 0), Vector3(x, y - 0.3, 0), c)
	var mat: StandardMaterial3D = HqMats.get_mat("bunting").duplicate() as StandardMaterial3D
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = k.build([mat, mat, mat])
	bunting.add_child(mi)
	cake = Node3D.new()
	cake.name = "AnniversaryCake"
	var kc: MeshKit = MeshKit.new(3)
	kc.cyl(0, 0.16, 0.06, 20, Color.WHITE, Transform3D(Basis.IDENTITY, Vector3(0, 0.03, 0)), 0.006)
	kc.cyl(1, 0.14, 0.1, 20, Color.WHITE, Transform3D(Basis.IDENTITY, Vector3(0, 0.11, 0)), 0.006)
	kc.cyl(2, 0.008, 0.07, 6, Color.WHITE, Transform3D(Basis.IDENTITY, Vector3(0, 0.195, 0)))
	var cm: MeshInstance3D = MeshInstance3D.new()
	cm.mesh = kc.build([HqMats.get_mat("cream"), HqMats.get_mat("red"), HqMats.get_mat("window_lit")]) # TODO asset: models/hq_cake.glb
	cake.add_child(cm)
	add_child(cake)
