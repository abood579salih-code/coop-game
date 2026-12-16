class_name Level01Boundary
extends RefCounted
## Invisible perimeter for level_01. The greybox floor ends at x 0..84, z -4..56 (street south edge, back alley north and east
## edges) with nothing beyond, so explore bots and players who stepped past the kerb fell into the void (y below -1.5).
## Four thin walls just outside the floor edge keep everyone on the map; they sit outside every route, door, exit and spawn,
## add no mesh, and are built identically on every peer (headless included). Layer 1 (world), same as the floor.

const X0: float = 0.0
const X1: float = 84.0
const Z0: float = -4.0
const Z1: float = 56.0
const THICK: float = 2.0
const BOTTOM: float = -3.0
const TOP: float = 18.0


static func apply(world: Node3D) -> void:
	var old: Node = world.get_node_or_null("Boundary")
	if old != null:
		old.free()
	var root: Node3D = Node3D.new()
	root.name = "Boundary"
	world.add_child(root)
	var h: float = TOP - BOTTOM
	var cy: float = (TOP + BOTTOM) * 0.5
	var w: float = X1 - X0 + THICK * 2.0
	var d: float = Z1 - Z0
	_wall(root, "North", Vector3((X0 + X1) * 0.5, cy, Z0 - THICK * 0.5), Vector3(w, h, THICK))
	_wall(root, "South", Vector3((X0 + X1) * 0.5, cy, Z1 + THICK * 0.5), Vector3(w, h, THICK))
	_wall(root, "West", Vector3(X0 - THICK * 0.5, cy, (Z0 + Z1) * 0.5), Vector3(THICK, h, d))
	_wall(root, "East", Vector3(X1 + THICK * 0.5, cy, (Z0 + Z1) * 0.5), Vector3(THICK, h, d))


static func _wall(parent: Node3D, wall_name: String, center: Vector3, size: Vector3) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = wall_name
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = center
	body.set_meta(&"surface", &"concrete")
	var cs: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	cs.shape = box
	body.add_child(cs)
	parent.add_child(body)
