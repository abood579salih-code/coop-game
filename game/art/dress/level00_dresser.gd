class_name Level00Dresser
extends RefCounted
## Set dressing for level_00 "Orientation Day" on top of SurfaceDresser/Level00Profile: door leaves (raised panels, lever
## or push bar) on the Gate_ doors, recessed ceiling light panels, floor inlay borders and contact shadows under props.
## Visual only: adds MeshInstance3D / decal quads, never touches collision, names or groups of existing nodes.

const DOOR_TYPES: Array[String] = ["door", "front_door", "fire_exit"]


static func apply(world: Node3D) -> void:
	var root: Node3D = Node3D.new()
	root.name = "ArtDressing"
	world.add_child(root)
	var rooms: Dictionary = _rooms(world)
	_doors(world)
	_ceiling_lights(root, rooms)
	_floor_borders(rooms)
	_contact_shadows(world)
	TimeoutDresser.apply(world, root)


static func _rooms(world: Node) -> Dictionary:
	var out: Dictionary = {}
	var zr: Node = world.find_child("Rooms", true, false)
	if zr == null:
		return out
	for a: Node in zr.get_children():
		var cs: CollisionShape3D = a.get_node_or_null("Shape") as CollisionShape3D
		if cs == null or not cs.shape is BoxShape3D:
			continue
		var sz: Vector3 = (cs.shape as BoxShape3D).size
		var c: Vector3 = cs.global_position
		out[String(a.get_meta("id", ""))] = AABB(c - sz * 0.5, sz)
	return out


## Raised panels + hardware baked into one child mesh per door body (a handful of doors, so no batching needed).
static func _doors(world: Node) -> void:
	for g: Node in world.get_tree().get_nodes_in_group(&"gate"):
		if not (g is StaticBody3D) or not world.is_ancestor_of(g):
			continue
		var t: String = String(g.get_meta("gate_type", ""))
		if t not in DOOR_TYPES:
			continue
		var mi: MeshInstance3D = null
		for c: Node in g.get_children():
			if c is MeshInstance3D:
				mi = c
				break
		var bm: BoxMesh = mi.mesh as BoxMesh if mi != null else null
		if bm == null:
			continue
		var sz: Vector3 = bm.size
		var along_x: bool = sz.x > sz.z
		var w: float = sz.x if along_x else sz.z
		var th: float = (sz.z if along_x else sz.x) * 0.5
		var k: MeshKit = MeshKit.new(2) # 0 = leaf panels, 1 = brass
		for side: int in [-1, 1]:
			var f: float = (th + 0.012) * side
			for pn: Array in [[0.62, 0.95], [-0.62, 0.95], [0.0, 0.0]]:
				if pn[1] == 0.0:
					continue
				var size: Vector3 = Vector3(w - 0.5, pn[1], 0.03) if along_x else Vector3(0.03, pn[1], w - 0.5)
				k.box(0, mi.position + (Vector3(0, pn[0], f) if along_x else Vector3(f, pn[0], 0)), size, 0.01)
			var hx: float = w * 0.5 - 0.3
			if t == "door":
				var plate: Vector3 = Vector3(0.06, 0.2, 0.02) if along_x else Vector3(0.02, 0.2, 0.06)
				var pc: Vector3 = Vector3(hx, -0.05, f + 0.012 * side) if along_x else Vector3(f + 0.012 * side, -0.05, hx)
				k.box(1, mi.position + pc, plate, 0.004)
				var lever: Vector3 = Vector3(0.18, 0.025, 0.03) if along_x else Vector3(0.03, 0.025, 0.18)
				var lc: Vector3 = Vector3(hx - 0.07, -0.1, f + 0.03 * side) if along_x else Vector3(f + 0.03 * side, -0.1, hx - 0.07)
				k.box(1, mi.position + lc, lever, 0.008)
			else: # push bar across the leaf
				var bar: Vector3 = Vector3(w - 0.7, 0.05, 0.05) if along_x else Vector3(0.05, 0.05, w - 0.7)
				var bc: Vector3 = Vector3(0, -0.1, f + 0.04 * side) if along_x else Vector3(f + 0.04 * side, -0.1, 0)
				k.box(1, mi.position + bc, bar, 0.01)
		var det: MeshInstance3D = MeshInstance3D.new()
		det.name = "DoorDetail"
		det.mesh = k.build([mi.material_override if mi.material_override != null else ArtMats.get_mat("painted_navy"), ArtMats.get_mat("brass")])
		det.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.add_child(det)


## Recessed light panels (frame + emissive lens) on a 6 m grid under each room's ceiling. One mesh for the whole level.
static func _ceiling_lights(root: Node3D, rooms: Dictionary) -> void:
	var k: MeshKit = MeshKit.new(2) # 0 = frame, 1 = lens
	var heights: Dictionary = {"reception": 5.7, "sneak": 5.7, "trust": 5.7, "lab": 5.7, "crafts": 5.7, "heavy": 5.5,
		"stairwell": 5.5, "gym": 12.0, "office": 12.0}
	for id: String in heights:
		if not rooms.has(id):
			continue
		var bb: AABB = rooms[id]
		var y: float = heights[id]
		var nx: int = maxi(int(round(bb.size.x / 6.0)), 1)
		var nz: int = maxi(int(round(bb.size.z / 6.0)), 1)
		if id == "sneak": # long corridor: one row down the middle
			nx = 1
			nz = maxi(int(round(bb.size.z / 5.0)), 1)
		for i: int in nx:
			for j: int in nz:
				var c: Vector3 = Vector3(bb.position.x + (i + 0.5) * bb.size.x / nx, y, bb.position.z + (j + 0.5) * bb.size.z / nz)
				var big: bool = id == "gym" or id == "office"
				var s: Vector2 = Vector2(1.8, 0.7) if big else Vector2(1.2, 0.6)
				k.box(0, c + Vector3(0, -0.03, 0), Vector3(s.x + 0.14, 0.06, s.y + 0.14), 0.01)
				k.box(1, c + Vector3(0, -0.07, 0), Vector3(s.x, 0.02, s.y), 0.0)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "CeilingLights"
	mi.mesh = k.build([ArtMats.get_mat("steel_dark"), ArtMats.get_mat("light_strip_cool")])
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 110.0
	root.add_child(mi)


## Inlay bands on the floors: dark border on lino/terrazzo rooms, court lines in the gym, carpet runner border.
static func _floor_borders(rooms: Dictionary) -> void:
	var bands: Dictionary = {
		"sneak": [0.35, Color(0.12, 0.16, 0.3, 0.55)], "lab": [0.35, Color(0.1, 0.35, 0.4, 0.5)],
		"crafts": [0.35, Color(0.55, 0.2, 0.2, 0.5)], "reception": [0.5, Color(0.1, 0.1, 0.2, 0.45)],
		"trust": [0.5, Color(0.9, 0.7, 0.2, 0.35)], "gym": [0.18, Color(0.95, 0.95, 0.92, 0.8)],
		"office": [0.45, Color(0.1, 0.1, 0.12, 0.4)],
	}
	for id: String in bands:
		if not rooms.has(id):
			continue
		var bb: AABB = rooms[id]
		var inset: float = 0.45
		var w: float = bands[id][0]
		var o: Rect2 = Rect2(bb.position.x + inset, bb.position.z + inset, bb.size.x - 2.0 * inset, bb.size.z - 2.0 * inset)
		DecalKit.ring(o, o.grow(-w), bb.position.y + 0.0, bands[id][1])
		if id == "gym":
			var cx: float = bb.position.x + bb.size.x * 0.5
			DecalKit.solid(Vector3(cx - 0.09, bb.position.y, o.position.y + w), Vector3(cx + 0.09, bb.position.y, o.position.y + w),
				Vector3(cx + 0.09, bb.position.y, o.end.y - w), Vector3(cx - 0.09, bb.position.y, o.end.y - w), bands[id][1])


## Soft AO blobs under the free-standing props (boxes in the Props container).
static func _contact_shadows(world: Node) -> void:
	var props: Node = world.find_child("Props", true, false)
	if props == null:
		return
	for b: Node in props.get_children():
		if not (b is StaticBody3D):
			continue
		var cs: CollisionShape3D = b.get_node_or_null("Shape") as CollisionShape3D
		if cs == null or not cs.shape is BoxShape3D:
			continue
		var sz: Vector3 = (cs.shape as BoxShape3D).size
		var p: Vector3 = cs.global_position
		if p.y - sz.y * 0.5 > 0.2 or p.y > 3.0:
			continue
		DecalKit.ao_blob(Vector3(p.x, p.y - sz.y * 0.5, p.z), Vector2(sz.x + 0.9, sz.z + 0.9), 0.0, 0.5)
