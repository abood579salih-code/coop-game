class_name DryingLine
extends Node3D
## A washing line across the Press Hall with the newest front page pegged to it (brief: "Newest page also hangs
## pegged on a drying line"). Page art is PageArt.front rendered into a SubViewport.

var _vp: SubViewport
var _page_mi: MeshInstance3D
var span: float = 12.0
var drop: float = 0.18


func _ready() -> void:
	_build()


func _build() -> void:
	var k: MeshKit = MeshKit.new(2)
	var n: int = 24
	var prev: Vector3 = Vector3(-span * 0.5, 0, 0)
	for i: int in range(1, n + 1):
		var t: float = float(i) / n
		var p: Vector3 = Vector3(-span * 0.5 + span * t, -4.0 * drop * t * (1.0 - t), 0)
		var d: Vector3 = p - prev
		k.limb(0, prev, p, 0.006, 0.006, 5, Color.WHITE)
		prev = p
	for x: float in [-span * 0.5, span * 0.5]: # cleats
		k.box(1, Vector3(x, 0, 0), Vector3(0.1, 0.1, 0.1), 0.01)
	var line: MeshInstance3D = MeshInstance3D.new()
	line.name = "Line"
	line.mesh = k.build([HqMats.get_mat("cream"), HqMats.get_mat("steel_dark")])
	add_child(line)
	_vp = SubViewport.new()
	_vp.size = PageArt.SIZE
	_vp.disable_3d = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_vp)
	var pm: PlaneMesh = PlaneMesh.new()
	pm.size = Vector2(0.5, 0.75)
	pm.orientation = PlaneMesh.FACE_Z
	_page_mi = MeshInstance3D.new()
	_page_mi.name = "NewestPage"
	_page_mi.mesh = pm
	_page_mi.position = Vector3(0.6, -drop * 0.9 - 0.375, 0.0)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_texture = _vp.get_texture()
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.95
	_page_mi.material_override = mat
	add_child(_page_mi)
	var pk: MeshKit = MeshKit.new(1)
	for dx: float in [-0.2, 0.2]:
		pk.box(0, Vector3(0.6 + dx, -drop * 0.9 + 0.01, 0.0), Vector3(0.04, 0.09, 0.03), 0.004)
	var pegs: MeshInstance3D = MeshInstance3D.new()
	pegs.name = "Pegs"
	pegs.mesh = pk.build([HqMats.get_mat("oak")])
	add_child(pegs)
	set_page({})


func set_page(page: Dictionary) -> void:
	if _vp == null:
		return
	for c: Node in _vp.get_children():
		c.queue_free()
	_vp.add_child(PageArt.front(page))
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
