class_name Scrapbook
extends Node3D
## The Morgue ledger: a bound 60 x 45 cm book on a slanted lectern under a green banker's lamp. A/D flips one page in
## 0.4 s; holding riffles. Right page = the issue's front page (PageArt.front), left page = typed slip with date and crew.
## Pages come from Meta.scrapbook() (oldest first); the book opens on the newest.

signal page_changed(index: int)
signal rustle ## paper rustle hook (TODO asset: audio/paper_rustle.ogg)

const TURN_SECONDS: float = 0.4
const RIFFLE_DELAY: float = 0.45
const RIFFLE_INTERVAL: float = 0.12
const BOOK_W: float = 0.60
const BOOK_D: float = 0.45
const TILT_DEG: float = 20.0

var pages: Array = []
var index: int = 0
var turning: bool = false

var _vp_left: SubViewport
var _vp_right: SubViewport
var _vp_turn_front: SubViewport
var _vp_turn_back: SubViewport
var _leaf: Node3D
var _book: Node3D
var _hold_dir: int = 0
var _hold_t: float = 0.0
var _riffle_t: float = 0.0


## Page index after pressing `dir` (-1 older, +1 newer), clamped to the book.
static func clamp_index(i: int, count: int) -> int:
	if count <= 0:
		return 0
	return clampi(i, 0, count - 1)


static func step_index(i: int, dir: int, count: int) -> int:
	return clamp_index(i + dir, count)


## Riffle: how many flips to make this frame while `dir` is held. Returns [flips, new_hold_time].
static func riffle_steps(held: float, delta: float, riffle_t: float) -> Array:
	var t: float = held + delta
	if t < RIFFLE_DELAY:
		return [0, t, riffle_t]
	var acc: float = riffle_t + delta
	var flips: int = 0
	while acc >= RIFFLE_INTERVAL:
		acc -= RIFFLE_INTERVAL
		flips += 1
	return [flips, t, acc]


func _ready() -> void:
	_build()
	_refresh_static()


func _build() -> void:
	_vp_left = _viewport("VpLeft")
	_vp_right = _viewport("VpRight")
	_vp_turn_front = _viewport("VpTurnFront")
	_vp_turn_back = _viewport("VpTurnBack")
	# lectern: slanted top 0.95..1.15 m, carved oak, brass lip, on a pedestal
	var k: MeshKit = MeshKit.new(3)
	k.box(0, Vector3(0, 0.45, 0), Vector3(0.55, 0.9, 0.42), 0.02) # pedestal
	k.box(0, Vector3(0, 0.03, 0), Vector3(0.8, 0.06, 0.6), 0.015) # foot
	var tilt: Transform3D = Transform3D(Basis(Vector3(1, 0, 0), deg_to_rad(TILT_DEG)), Vector3(0, 1.0, 0.0))
	k.box(0, Vector3.ZERO, Vector3(0.9, 0.05, 0.7), 0.012, Color.WHITE, tilt)
	k.box(1, Vector3(0, 0.0, 0.36), Vector3(0.9, 0.035, 0.03), 0.008, Color.WHITE, tilt) # brass lip
	k.box(2, Vector3(0, 0.0, -0.0), Vector3(0.88, 0.052, 0.68), 0.006, Color.WHITE, tilt)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "Lectern"
	mi.mesh = k.build([HqMats.get_mat("oak"), HqMats.get_mat("brass"), HqMats.get_mat("green_leather")])
	add_child(mi)
	var body: StaticBody3D = StaticBody3D.new()
	var cs: CollisionShape3D = CollisionShape3D.new()
	var bs: BoxShape3D = BoxShape3D.new()
	bs.size = Vector3(0.8, 1.1, 0.6)
	cs.shape = bs
	cs.position = Vector3(0, 0.55, 0)
	body.add_child(cs)
	add_child(body)
	# the ledger lies on the slanted top (local y up, z toward the reader)
	_book = Node3D.new()
	_book.name = "Ledger"
	_book.position = Vector3(0, 1.0 + 0.05, 0.0)
	_book.rotation = Vector3(deg_to_rad(TILT_DEG), 0, 0)
	add_child(_book)
	var kb: MeshKit = MeshKit.new(2)
	kb.box(0, Vector3(0, 0.012, 0), Vector3(BOOK_W + 0.03, 0.024, BOOK_D + 0.03), 0.006) # green leather cover
	kb.box(1, Vector3(-0.15, 0.03, 0), Vector3(0.29, 0.02, 0.44), 0.003) # page blocks
	kb.box(1, Vector3(0.15, 0.03, 0), Vector3(0.29, 0.02, 0.44), 0.003)
	kb.box(0, Vector3(0, 0.026, 0), Vector3(0.02, 0.03, BOOK_D + 0.02), 0.004) # spine
	var bm: MeshInstance3D = MeshInstance3D.new()
	bm.name = "LedgerBody"
	bm.mesh = kb.build([HqMats.get_mat("green_leather"), HqMats.get_mat("newsprint")])
	_book.add_child(bm)
	_book.add_child(_page_plane("PageLeft", Vector3(-0.15, 0.0405, 0), _vp_left))
	_book.add_child(_page_plane("PageRight", Vector3(0.15, 0.0405, 0), _vp_right))
	# the turning leaf: pivot on the spine
	_leaf = Node3D.new()
	_leaf.name = "Leaf"
	_leaf.position = Vector3(0, 0.043, 0)
	_leaf.visible = false
	_book.add_child(_leaf)
	_leaf.add_child(_page_plane("LeafFront", Vector3(0.15, 0.0, 0), _vp_turn_front))
	var back: MeshInstance3D = _page_plane("LeafBack", Vector3(0.15, -0.002, 0), _vp_turn_back)
	back.rotation = Vector3(0, 0, PI)
	_leaf.add_child(back)
	# banker's lamp: green glass shade on a brass stem, 2800K
	var kl: MeshKit = MeshKit.new(2)
	kl.cyl(0, 0.07, 0.03, 16, Color.WHITE, Transform3D(Basis.IDENTITY, Vector3(0.62, 1.0, 0.0)), 0.006)
	kl.cyl(0, 0.012, 0.3, 8, Color.WHITE, Transform3D(Basis.IDENTITY, Vector3(0.62, 1.16, 0.0)), 0.0)
	kl.box(1, Vector3(0.62, 1.37, 0.0), Vector3(0.36, 0.1, 0.14), 0.03)
	var lamp: MeshInstance3D = MeshInstance3D.new()
	lamp.name = "BankersLamp"
	lamp.mesh = kl.build([HqMats.get_mat("brass"), HqMats.get_mat("tube_green")])
	add_child(lamp)
	var o: OmniLight3D = OmniLight3D.new()
	o.name = "LampLight"
	o.position = Vector3(0.62, 1.3, 0.05)
	o.light_color = HqLayout.kelvin(2800.0)
	o.light_energy = 1.6
	o.omni_range = 3.2
	o.set_meta("base_energy", 1.6)
	o.set_meta("hq_zone", "morgue")
	o.add_to_group(&"hq_light")
	add_child(o)


func _viewport(n: String) -> SubViewport:
	var vp: SubViewport = SubViewport.new()
	vp.name = n
	vp.size = PageArt.SIZE
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	vp.disable_3d = true
	add_child(vp)
	return vp


func _page_plane(n: String, pos: Vector3, vp: SubViewport) -> MeshInstance3D:
	var pm: PlaneMesh = PlaneMesh.new()
	pm.size = Vector2(0.295, 0.445)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = n
	mi.mesh = pm
	mi.position = pos
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_texture = vp.get_texture()
	mat.roughness = 0.95
	mat.cull_mode = BaseMaterial3D.CULL_BACK
	mi.material_override = mat
	return mi


func _fill(vp: SubViewport, ctrl: Control) -> void:
	for c: Node in vp.get_children():
		c.queue_free()
	vp.add_child(ctrl)
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE


func set_pages(p: Array, start_newest: bool = true) -> void:
	pages = p
	index = clamp_index(pages.size() - 1 if start_newest else 0, pages.size())
	if _vp_left != null:
		_refresh_static()
	page_changed.emit(index)


func page_at(i: int) -> Dictionary:
	return pages[i] if i >= 0 and i < pages.size() else {}


func _refresh_static() -> void:
	_fill(_vp_right, PageArt.front(page_at(index)))
	_fill(_vp_left, PageArt.slip(page_at(index), index, pages.size()))


## Flip one page. Returns false when already at the end of the book or mid-turn.
func turn(dir: int) -> bool:
	if turning:
		return false
	var target: int = step_index(index, dir, pages.size())
	if target == index or _vp_left == null:
		return false
	turning = true
	rustle.emit()
	var old: int = index
	var count: int = pages.size()
	if dir > 0:
		_fill(_vp_turn_front, PageArt.front(page_at(old)))
		_fill(_vp_turn_back, PageArt.slip(page_at(target), target, count))
		_fill(_vp_right, PageArt.front(page_at(target)))
		_leaf.rotation = Vector3.ZERO
	else:
		_fill(_vp_turn_back, PageArt.slip(page_at(old), old, count))
		_fill(_vp_turn_front, PageArt.front(page_at(target)))
		_fill(_vp_left, PageArt.slip(page_at(target), target, count))
		_leaf.rotation = Vector3(0, 0, PI)
	_leaf.visible = true
	index = target
	var end_rot: float = PI if dir > 0 else 0.0
	var tw: Tween = create_tween()
	tw.tween_property(_leaf, "rotation:z", end_rot, TURN_SECONDS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(_turn_done)
	page_changed.emit(index)
	return true


func _turn_done() -> void:
	_leaf.visible = false
	turning = false
	_refresh_static()


## Call every frame while the book is being read with -1 (A), +1 (D) or 0 (nothing held).
func tick_keys(dir: int, delta: float) -> void:
	if dir == 0:
		_hold_dir = 0
		_hold_t = 0.0
		_riffle_t = 0.0
		return
	if dir != _hold_dir:
		_hold_dir = dir
		_hold_t = 0.0
		_riffle_t = 0.0
		turn(dir)
		return
	var r: Array = riffle_steps(_hold_t, delta, _riffle_t)
	_hold_t = r[1]
	_riffle_t = r[2]
	if int(r[0]) > 0 and not turning:
		turn(dir)


## Where a reading camera should sit (world space) to see both pages from above and in front.
func reading_camera() -> Transform3D:
	var from: Vector3 = _book.global_position + _book.global_transform.basis * Vector3(0.0, 0.62, 0.34)
	return Transform3D(Basis.IDENTITY, from).looking_at(_book.global_position, _book.global_transform.basis * Vector3(0, 0, -1))
