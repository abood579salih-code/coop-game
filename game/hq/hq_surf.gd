class_name HqSurf
extends RefCounted
## Accumulates HQ geometry: one MeshKit per (zone, material) and one StaticBody3D of box colliders per zone.
## Everything is built from chamfered boxes, lathes and tubes (MeshKit), never bare primitive meshes.

var root: Node3D
var _kits: Dictionary = {} ## "zone|mat" -> MeshKit
var _bodies: Dictionary = {} ## zone -> StaticBody3D
var boxes_collided: int = 0
var tris_boxes: int = 0


func _init(parent: Node3D) -> void:
	root = Node3D.new()
	root.name = "HqGeometry"
	parent.add_child(root)


func kit(zone: String, mat: String) -> MeshKit:
	var key: String = zone + "|" + mat
	if not _kits.has(key):
		_kits[key] = MeshKit.new(1)
	return _kits[key]


func body(zone: String) -> StaticBody3D:
	if not _bodies.has(zone):
		var b: StaticBody3D = StaticBody3D.new()
		b.name = "Col_" + zone
		root.add_child(b)
		_bodies[zone] = b
	return _bodies[zone]


## Chamfered visual box. `a` and `b` are the min and max corners.
func box(zone: String, mat: String, a: Vector3, b: Vector3, bevel: float = 0.015, collide: bool = false) -> void:
	var size: Vector3 = (b - a).abs()
	if size.x <= 0.0005 or size.y <= 0.0005 or size.z <= 0.0005:
		return
	var c: Vector3 = (a + b) * 0.5
	kit(zone, mat).box(0, c, size, bevel)
	tris_boxes += 1
	if collide:
		collider(zone, c, size)


func collider(zone: String, center: Vector3, size: Vector3, basis: Basis = Basis.IDENTITY) -> void:
	var cs: CollisionShape3D = CollisionShape3D.new()
	var sh: BoxShape3D = BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	cs.transform = Transform3D(basis, center)
	body(zone).add_child(cs)
	boxes_collided += 1


## Centre + size convenience.
func cbox(zone: String, mat: String, center: Vector3, size: Vector3, bevel: float = 0.015, collide: bool = false) -> void:
	box(zone, mat, center - size * 0.5, center + size * 0.5, bevel, collide)


func finish() -> void:
	for key: String in _kits:
		var parts: PackedStringArray = key.split("|")
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.name = "%s_%s" % [parts[0], parts[1]]
		mi.mesh = (_kits[key] as MeshKit).build([HqMats.get_mat(parts[1])])
		mi.set_meta("hq_zone", parts[0])
		root.add_child(mi)
