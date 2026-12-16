class_name DressProfiles
extends RefCounted
## Per-level rules that tell SurfaceDresser which material goes where. Static dictionary of inner classes:
## Level01Profile (museum + Gala Street, uses the Zones/Rooms metadata), SliceProfile (street + lair boxes by name),
## GenericProfile (labs, test level: gray-box colour -> neutral PBR).

const KEEP: String = "=" ## leave this body untouched


static func make(level_name: String, world: Node3D) -> RefCounted:
	match level_name:
		"level_01":
			return Level01Profile.new(world)
		"slice":
			return SliceProfile.new(world)
		"level_00":
			return Level00Profile.new(world)
	return GenericProfile.new(world)


## All StaticBody3D under the named containers (Geometry, Props, Gates) of the world.
static func collect_bodies(world: Node, containers: Array[String]) -> Array[StaticBody3D]:
	var out: Array[StaticBody3D] = []
	for cn: String in containers:
		var n: Node = world.find_child(cn, true, false)
		if n != null:
			_walk(n, out)
	return out


static func _walk(n: Node, out: Array[StaticBody3D]) -> void:
	if n is StaticBody3D:
		out.append(n)
	else:
		for c: Node in n.get_children():
			_walk(c, out)


static func _style(key: String, mat: String, dado: String = "", crown: String = "", extra: Dictionary = {}) -> Dictionary:
	var d: Dictionary = {"key": key, "mat": mat, "dado": dado, "crown": crown}
	d.merge(extra)
	return d


class BaseProfile extends RefCounted:
	func fallback_mat(_body: StaticBody3D, mi: MeshInstance3D) -> String:
		var cn: String = ArtMats.color_name_of(mi.material_override if mi.material_override != null else mi.get_active_material(0))
		var m: String = ArtMats.graybox_name(cn)
		return DressProfiles.KEEP if m == "=" else m

	func keep_mat(_body: StaticBody3D) -> String:
		return ""

	func wall_style(_probe: Vector3, _n: Vector3, _body: StaticBody3D, _y0: float) -> Dictionary:
		return DressProfiles._style("c", "concrete")

	func top_mat(_body: StaticBody3D, _probe: Vector3) -> String:
		return "concrete_dark"

	func ceiling_mat(_body: StaticBody3D, _probe: Vector3) -> String:
		return "plaster"


class GenericProfile extends BaseProfile:
	func _init(_w: Node3D) -> void:
		pass

	func keep_mat(body: StaticBody3D) -> String:
		for c: Node in body.get_children():
			if c is MeshInstance3D:
				return fallback_mat(body, c)
		return DressProfiles.KEEP


class Level01Profile extends BaseProfile:
	const BUILDING: Rect2 = Rect2(0, 0, 80, 40)
	const INTERIOR: Dictionary = {
		"gallery": {"mat": "wallpaper", "dado": "wood", "crown": "plaster", "floor": "marble", "ceil": "plaster"},
		"dock": {"mat": "concrete", "dado": "", "crown": "", "floor": "concrete", "ceil": "concrete_dark"},
		"atrium": {"mat": "plaster", "dado": "wood", "crown": "plaster", "floor": "marble", "ceil": "plaster"},
		"giftshop": {"mat": "wallpaper_navy", "dado": "wood", "crown": "plaster", "floor": "terrazzo", "ceil": "plaster"},
		"cells": {"mat": "concrete_dark", "dado": "", "crown": "", "floor": "concrete_dark", "ceil": "concrete_dark"},
		"lobby": {"mat": "plaster", "dado": "wood", "crown": "plaster", "floor": "terrazzo", "ceil": "plaster"},
		"security": {"mat": "plaster_dark", "dado": "", "crown": "", "floor": "carpet", "ceil": "plaster_dark"},
		"anteroom": {"mat": "steel_hall", "dado": "", "crown": "", "floor": "steel_floor", "ceil": "steel_dark"},
		"mezzanine": {"mat": "wallpaper", "dado": "wood", "crown": "plaster", "floor": "carpet_red", "ceil": "plaster"},
		"vault": {"mat": "steel_hall", "dado": "", "crown": "", "floor": "steel_floor", "ceil": "steel_dark"},
	}
	const ARCH: Dictionary = {"arch": true}
	const BAYED: Array[String] = ["gallery", "atrium", "lobby", "mezzanine"]
	var rooms: Array[Dictionary] = []

	func _init(world: Node3D) -> void:
		var zr: Node = world.find_child("Rooms", true, false)
		if zr == null:
			return
		for a: Node in zr.get_children():
			if a is Area3D:
				var cs: CollisionShape3D = a.get_node_or_null("Shape") as CollisionShape3D
				if cs == null or not cs.shape is BoxShape3D:
					continue
				var sz: Vector3 = (cs.shape as BoxShape3D).size
				var c: Vector3 = cs.global_position
				rooms.append({"id": String(a.get_meta("id", "")), "outdoor": bool(a.get_meta("outdoor", false)),
					"box": AABB(c - sz * 0.5, sz)})

	func room_at(p: Vector3) -> Dictionary:
		for r: Dictionary in rooms:
			if (r["id"] != "roof") and (r["box"] as AABB).has_point(p):
				return r
		return {}

	func keep_mat(body: StaticBody3D) -> String:
		var n: String = String(body.name)
		if body.is_in_group(&"gate"):
			return _gate_mat(body)
		for g: StringName in body.get_groups():
			if String(g).begins_with("collapse_floor"):
				return "plaster_dark" if n.begins_with("Roof_") else top_mat(body, Vector3.ZERO)
		if body.is_in_group(&"statue"):
			return {"Plinth": "marble_black", "Body": "marble_white", "Head": "marble_white", "Crown": "brass",
				"ArmL": "marble_white", "ArmR": "marble_white"}.get(n, "marble_white")
		if n.begins_with("Pedestal_"):
			return "marble_black"
		if n.begins_with("Rail_"):
			return "brass"
		if n.begins_with("Stairs_"):
			return "carpet_red"
		if n == "NewsBox":
			return "painted_blue"
		if n == "LaundryVan":
			return "painted_white"
		if n == "LobbyDesk":
			return "wood"
		if n == "Monitors":
			return DressProfiles.KEEP
		if n.begins_with("GiftShelf"):
			return "wood"
		if n.begins_with("FireEscape"):
			return "painted_dark"
		if n.begins_with("Partition"):
			return "wood"
		return ""

	func _gate_mat(body: StaticBody3D) -> String:
		var t: String = String(body.get_meta("gate_type", ""))
		match t:
			"skylight", "window", "display_case":
				return "glass"
			"vault_door":
				return "steel"
			"cell_door":
				return "steel_dark"
			"turnstile":
				return "brass"
		return "painted_dark"

	func _outside(p: Vector3) -> bool:
		return not BUILDING.has_point(Vector2(p.x, p.z))

	func wall_style(probe: Vector3, n: Vector3, body: StaticBody3D, _y0: float) -> Dictionary:
		var bn: String = String(body.name) if body != null else ""
		if bn.begins_with("RoofEdge"):
			return DressProfiles._style("roofedge", "concrete", "", "", ARCH)
		if bn.begins_with("Parapet"):
			return DressProfiles._style("ext", "brick", "", "", ARCH)
		var r: Dictionary = room_at(probe)
		var step: float = 0.7
		while r.is_empty() and step < 3.0:
			r = room_at(probe + n * step)
			step += 1.0
		if r.is_empty():
			if _outside(probe):
				return DressProfiles._style("ext", "brick", "", "", ARCH)
			return DressProfiles._style("c", "concrete", "", "", ARCH)
		if r["outdoor"]:
			return DressProfiles._style("ext", "brick", "", "", ARCH)
		var s: Dictionary = INTERIOR.get(r["id"], INTERIOR["gallery"])
		var extra: Dictionary = {"arch": true, "pilasters": r["id"] in BAYED}
		return DressProfiles._style(String(r["id"]), s["mat"], s["dado"], s["crown"], extra)

	func top_mat(body: StaticBody3D, _probe: Vector3) -> String:
		var n: String = String(body.name)
		if n.begins_with("Floor_"):
			var key: String = n.substr(6)
			if key.begins_with("street"):
				return "-" # the road surface is drawn by StreetDresser (cambered); the flat top face is skipped
			if key.begins_with("back_alley"):
				return "concrete_dark"
			if key.begins_with("base"):
				return "concrete_dark"
			if key.begins_with("threshold"):
				return "marble"
			if key.begins_with("terrace"):
				return "sidewalk"
			for rid: String in INTERIOR:
				if key.begins_with(rid):
					return INTERIOR[rid]["floor"]
			return "marble"
		if n.begins_with("Roof_"):
			return "gravel"
		if n.begins_with("Parapet") or n.begins_with("RoofEdge"):
			return "concrete"
		return "concrete_dark"

	func ceiling_mat(_body: StaticBody3D, probe: Vector3) -> String:
		var r: Dictionary = room_at(probe)
		if r.is_empty() or r["outdoor"]:
			return "plaster_dark"
		return INTERIOR.get(r["id"], INTERIOR["gallery"])["ceil"]


class SliceProfile extends BaseProfile:
	const LAIR: AABB = AABB(Vector3(-16, -2, -30), Vector3(32, 14, 30))

	func _init(_w: Node3D) -> void:
		pass

	func keep_mat(body: StaticBody3D) -> String:
		var n: String = String(body.name)
		if body.is_in_group(&"phaseable"):
			return "painted_purple"
		if n.begins_with("OppRamp") or n.begins_with("Ramp"):
			return "painted_gold"
		if n.begins_with("StreetCrate"):
			return "painted_orange"
		return ""

	func _inside(p: Vector3) -> bool:
		return LAIR.has_point(p)

	func wall_style(probe: Vector3, _n: Vector3, body: StaticBody3D, y0: float) -> Dictionary:
		var bn: String = String(body.name) if body != null else ""
		if bn == "DoorLintel":
			return DressProfiles._style("lintel", "brass")
		if bn == "Basement":
			return DressProfiles._style("b", "concrete_dark")
		if not _inside(probe):
			return DressProfiles._style("ext", "brick")
		if probe.y >= 4.8:
			if probe.z < -10.0:
				return DressProfiles._style("vault", "steel")
			return DressProfiles._style("landing", "wallpaper", "wood", "plaster")
		if probe.z > -10.0:
			return DressProfiles._style("hall", "wallpaper", "wood", "plaster")
		if probe.z > -20.0:
			return DressProfiles._style("corr", "plaster", "wood", "plaster")
		return DressProfiles._style("back", "concrete")

	func top_mat(body: StaticBody3D, _probe: Vector3) -> String:
		var n: String = String(body.name)
		match n:
			"Street":
				return "asphalt"
			"F1_Hall":
				return "marble"
			"F1_Mid":
				return "terrazzo"
			"F1_Back":
				return "concrete_dark"
			"F2_Landing":
				return "carpet_red"
			"OppBuilding", "Roof_Back", "Roof_Front":
				return "gravel"
		if n.begins_with("F2_"):
			return "steel_dark"
		return "concrete_dark"

	func ceiling_mat(_body: StaticBody3D, probe: Vector3) -> String:
		if probe.y > 4.0 and probe.z < -10.0:
			return "steel_dark"
		return "plaster"


## Level 00 "Orientation Day": a corporate henchman-training annex. Reuses Level01Profile's room lookup (Zones/Rooms
## metadata) with its own room table: painted plaster + wood dado, carpet / terrazzo / lino floors, hard concrete bays.
class Level00Profile extends Level01Profile:
	const ROOMS00: Dictionary = {
		"reception": {"mat": "plaster", "dado": "wood", "crown": "plaster", "floor": "carpet", "ceil": "plaster"},
		"sneak": {"mat": "plaster", "dado": "wood", "crown": "plaster", "floor": "terrazzo", "ceil": "plaster"},
		"trust": {"mat": "wallpaper_navy", "dado": "wood", "crown": "plaster", "floor": "carpet", "ceil": "plaster"},
		"lab": {"mat": "plaster", "dado": "", "crown": "plaster", "floor": "terrazzo", "ceil": "plaster"},
		"gym": {"mat": "plaster", "dado": "wood", "crown": "plaster", "floor": "wood", "ceil": "plaster_dark"},
		"crafts": {"mat": "plaster", "dado": "wood", "crown": "plaster", "floor": "terrazzo", "ceil": "plaster"},
		"heavy": {"mat": "concrete", "dado": "", "crown": "", "floor": "concrete", "ceil": "concrete_dark"},
		"stairwell": {"mat": "concrete_dark", "dado": "", "crown": "", "floor": "concrete_dark", "ceil": "concrete_dark"},
		"office": {"mat": "wallpaper", "dado": "wood", "crown": "plaster", "floor": "carpet_red", "ceil": "plaster"},
	}
	const PROP_MATS: Dictionary = {
		"Crate": "#c8a26b", "Cutout": "#c8a26b", "BossDesk": "wood", "MonitorStand": "painted_dark",
		"WaterCooler": "painted_blue", "Scoreboard": "=", "BuzzerPlate": "painted_dark",
	}

	func keep_mat(body: StaticBody3D) -> String:
		var n: String = String(body.name)
		if body.is_in_group(&"gate"):
			match String(body.get_meta("gate_type", "")):
				"door", "front_door":
					return "painted_navy"
				"fire_exit":
					return "painted_green"
				"shutter":
					return "steel"
				"timed_gate":
					return "painted_red"
				"cage", "window":
					return "glass"
			return "painted_dark"
		for k: String in PROP_MATS:
			if n.begins_with(k):
				return PROP_MATS[k]
		for pre: String in ["Barrier_", "ParkedCar_", "Horse_", "Poster_", "Rail_", "Stairs_", "Fence_", "Vent", "OfficeWindow", "Stairs"]:
			if n.begins_with(pre):
				if pre == "Fence_":
					return "steel_dark"
				if pre == "Rail_":
					return "brass"
				if pre == "Stairs_":
					return "carpet"
				if pre == "Vent":
					return "" # merged like a wall
				return fallback_mat(body, _mesh_of(body)) if _mesh_of(body) != null else DressProfiles.KEEP
		return ""

	func _mesh_of(body: Node) -> MeshInstance3D:
		for c: Node in body.get_children():
			if c is MeshInstance3D:
				return c
		return null

	func wall_style(probe: Vector3, n: Vector3, body: StaticBody3D, _y0: float) -> Dictionary:
		var r: Dictionary = room_at(probe)
		var step: float = 0.7
		while r.is_empty() and step < 3.0:
			r = room_at(probe + n * step)
			step += 1.0
		if r.is_empty() or r["outdoor"]:
			# car park side of the annex: painted render with a plain cornice; anything unknown stays concrete
			if r.is_empty() or String(body.name if body != null else "").begins_with("Fence"):
				return DressProfiles._style("c", "concrete", "", "", ARCH)
			return DressProfiles._style("ext", "brick", "", "", ARCH)
		var s: Dictionary = ROOMS00.get(r["id"], ROOMS00["reception"])
		return DressProfiles._style(String(r["id"]), s["mat"], s["dado"], s["crown"], {"arch": true, "pilasters": false})

	func top_mat(body: StaticBody3D, _probe: Vector3) -> String:
		var n: String = String(body.name)
		if n.begins_with("Floor_"):
			var key: String = n.substr(6)
			if key.begins_with("carpark"):
				return "asphalt"
			if key.begins_with("base"):
				return "concrete_dark"
			for rid: String in ROOMS00:
				if key.begins_with(rid):
					return ROOMS00[rid]["floor"]
			return "carpet_red" if key.begins_with("office") else "concrete_dark"
		return "concrete_dark"

	func ceiling_mat(_body: StaticBody3D, probe: Vector3) -> String:
		var r: Dictionary = room_at(probe)
		if r.is_empty() or r["outdoor"]:
			return "plaster_dark"
		return ROOMS00.get(r["id"], ROOMS00["reception"])["ceil"]
