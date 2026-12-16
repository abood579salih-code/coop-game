class_name DoorKit
extends RefCounted
## Visual doors for the gameplay gate slabs (visual children only: the gate body, its collision, groups and meta are
## untouched, and because the children hang under the gate they hide with it when it opens).
## front_door / turnstile  -> panelled hardwood leaves: raised stile-and-rail frame, three raised panels per leaf, brass kick
##                            plate, lever handle on a backplate, push plate, three barrel hinges, astragal on double doors.
## shutter                 -> roller shutter: ribbed slats, bottom bar, side guides, lock plate, hood box.
## Everything of one gate is a single 3-surface mesh (leaf wood, panel wood, brass) with the shared ArtMats materials, so a
## dressed gate costs three draws. The vault door, cell bars, windows and cases are left to their own code.

const SLOT_LEAF: int = 0
const SLOT_PANEL: int = 1
const SLOT_BRASS: int = 2


static func apply(world: Node3D) -> void:
	if not DecorCollision.visuals:
		return
	for g: Node in world.get_tree().get_nodes_in_group("gate"):
		if not (g is StaticBody3D and world.is_ancestor_of(g)):
			continue
		var t: String = String(g.get_meta("gate_type", ""))
		if t == "front_door" or t == "turnstile" or t == "shutter":
			_dress(g as StaticBody3D, t)


static func _dress(body: StaticBody3D, type: String) -> void:
	var mi: MeshInstance3D = null
	for c: Node in body.get_children():
		if c is MeshInstance3D:
			mi = c
			break
	if mi == null or not mi.mesh is BoxMesh:
		return
	var size: Vector3 = (mi.mesh as BoxMesh).size
	var ew: bool = size.x > size.z # wall runs east-west: width along x, thickness along z
	var width: float = size.x if ew else size.z
	var thick: float = size.z if ew else size.x
	var k: MeshKit = MeshKit.new(3)
	# local helper: box at (u along the width, y up, w across the thickness)
	var bx: Callable = func(slot: int, u: float, y: float, w: float, du: float, dy: float, dw: float, bev: float) -> void:
		var c: Vector3 = Vector3(u, y, w) if ew else Vector3(w, y, u)
		var s: Vector3 = Vector3(du, dy, dw) if ew else Vector3(dw, dy, du)
		k.box(slot, c + mi.position, s, bev)
	var bottom: float = -size.y * 0.5
	if type == "shutter":
		_shutter(bx, width, size.y, thick, bottom)
		mi.material_override = ArtMats.get_mat("painted_gray")
	else:
		var leaves: int = 2 if type == "front_door" else 1
		_leaves(bx, width, size.y, thick, bottom, leaves)
		mi.material_override = ArtMats.get_mat("door_wood")
	var dd: MeshInstance3D = MeshInstance3D.new()
	dd.name = "DoorDress"
	dd.mesh = k.build([ArtMats.get_mat("door_wood"), ArtMats.get_mat("door_panel"), ArtMats.get_mat("brass")])
	dd.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dd.visibility_range_end = 70.0
	body.add_child(dd)


static func _leaves(bx: Callable, width: float, h: float, thick: float, bottom: float, leaves: int) -> void:
	var lw: float = width / float(leaves)
	var half: float = thick * 0.5
	var s: float = h / 3.0 # layout is drawn for a 3 m door
	for face: int in 2:
		var sg: float = 1.0 if face == 0 else -1.0
		var wf: float = sg * half # the slab's face plane
		for li: int in leaves:
			var uc: float = -width * 0.5 + lw * (li + 0.5)
			var inner: float = lw * 0.5 - 0.1 # inside the stiles
			# raised frame: stiles and rails 2.5 cm proud
			bx.call(SLOT_LEAF, uc - lw * 0.5 + 0.09, bottom + h * 0.5, wf + sg * 0.0125, 0.18, h - 0.1, 0.025, 0.006)
			bx.call(SLOT_LEAF, uc + lw * 0.5 - 0.09, bottom + h * 0.5, wf + sg * 0.0125, 0.18, h - 0.1, 0.025, 0.006)
			for ry: float in [0.34, 1.26, 2.02, 2.94]: # rails: bottom, lock rail, frieze rail, top
				bx.call(SLOT_LEAF, uc, bottom + ry * s, wf + sg * 0.0125, lw - 0.2, 0.17, 0.025, 0.006)
			# three raised panels, a deeper bevel so they catch the light
			for pr: Array in [[0.43, 1.17], [1.35, 1.93], [2.11, 2.85]]:
				var y0: float = bottom + float(pr[0]) * s
				var y1: float = bottom + float(pr[1]) * s
				bx.call(SLOT_PANEL, uc, (y0 + y1) * 0.5, wf + sg * 0.012, inner * 2.0 - 0.18, y1 - y0, 0.024, 0.014)
			# brass kick plate and push plate
			bx.call(SLOT_BRASS, uc, bottom + 0.17 * s, wf + sg * 0.03, lw - 0.3, 0.26, 0.012, 0.0)
			var es: float = 1.0 if (leaves == 1 or li == 0) else -1.0 # handle edge: the meeting edge of a pair
			var hx: float = uc + es * (lw * 0.5 - 0.17)
			bx.call(SLOT_BRASS, hx, bottom + 1.0, wf + sg * 0.03, 0.07, 0.26, 0.012, 0.003) # backplate
			bx.call(SLOT_BRASS, hx, bottom + 1.06, wf + sg * 0.062, 0.03, 0.03, 0.05, 0.005) # rose / spindle boss
			bx.call(SLOT_BRASS, hx - es * 0.06, bottom + 1.06, wf + sg * 0.088, 0.17, 0.022, 0.022, 0.006) # lever
			bx.call(SLOT_BRASS, uc, bottom + 1.55 * s, wf + sg * 0.03, 0.3, 0.14, 0.01, 0.002) # signage plate
			# three barrel hinges on the outer edge
			var ex: float = uc + (lw * 0.5 - 0.005) * (-1.0 if li == 0 else 1.0)
			for hy: float in [0.35, 1.5, 2.65]:
				bx.call(SLOT_BRASS, ex, bottom + hy * s, wf + sg * 0.012, 0.03, 0.12, 0.03, 0.008)
		if leaves == 2:
			bx.call(SLOT_BRASS, 0.0, bottom + h * 0.5, wf + sg * 0.032, 0.035, h - 0.2, 0.012, 0.004) # astragal


static func _shutter(bx: Callable, width: float, h: float, thick: float, bottom: float) -> void:
	var half: float = thick * 0.5
	for face: int in 2:
		var sg: float = 1.0 if face == 0 else -1.0
		var wf: float = sg * half
		var y: float = bottom + 0.3
		while y < bottom + h - 0.25:
			bx.call(SLOT_LEAF, 0.0, y, wf + sg * 0.012, width - 0.3, 0.05, 0.024, 0.012)
			y += 0.11
		bx.call(SLOT_PANEL, 0.0, bottom + 0.11, wf + sg * 0.025, width - 0.1, 0.2, 0.05, 0.01) # bottom bar
		for e: float in [-1.0, 1.0]:
			bx.call(SLOT_PANEL, e * (width * 0.5 - 0.07), bottom + h * 0.5, wf + sg * 0.03, 0.14, h, 0.06, 0.01) # guides
		bx.call(SLOT_BRASS, 0.0, bottom + 0.62, wf + sg * 0.062, 0.14, 0.1, 0.012, 0.003) # lock plate
		bx.call(SLOT_PANEL, 0.0, bottom + h - 0.16, wf + sg * 0.07, width, 0.32, 0.14, 0.02) # hood / roller box
