class_name HqLayout
extends RefCounted
## "The Daily Caper" floor plan (docs/design/HQ_BRIEF.md). Pure data and maths, no autoloads.
## x east, z south (the dock is south of the hall), y up, 1 unit = 1 m. Rects are CLEAR interiors; the 0.3 m walls sit
## in the gaps between them. Walls are two 0.15 m skins so each room gets its own material on its own side.

const WALL: float = 0.3
const SKIN: float = 0.15
const SLAB: float = 0.3
const DOOR_H: float = 2.4

## zone -> {pos: min corner (y = floor), size: clear size (y = ceiling height), kelvin: light colour temperature}
const ZONES: Dictionary = {
	"hall": {"pos": Vector3(-7, 0, -5), "size": Vector3(14, 6, 10), "kelvin": 2900},
	"dock": {"pos": Vector3(-4, 0, 5.3), "size": Vector3(8, 4, 6), "kelvin": 3000},
	"vault": {"pos": Vector3(7.3, 0, -4), "size": Vector3(10, 4.5, 8), "kelvin": 2700},
	"morgue": {"pos": Vector3(-13.3, 0, -2.5), "size": Vector3(6, 3.5, 5), "kelvin": 2800},
	"wardrobe": {"pos": Vector3(-7, 0, -10.3), "size": Vector3(5, 3.5, 5), "kelvin": 2900},
	"break": {"pos": Vector3(-1, 3, -5), "size": Vector3(8, 3, 4), "kelvin": 3000},
	"roof": {"pos": Vector3(-3, 4.3, 5.3), "size": Vector3(6, 3, 6), "kelvin": 3000},
}
const BRANCH_ORDER: Array[String] = ["heromobile", "roster", "gadget_wall", "informant_prep", "rogues_gallery", "fusion_lab"]
const PALETTE: Dictionary = {
	"cream": Color("F2E6D0"), "ink": Color("1C1B1A"), "red": Color("D8322A"),
	"green": Color("2F5D50"), "brass": Color("B8893B"),
}


static func zone_pos(z: String) -> Vector3:
	return ZONES[z]["pos"]


static func zone_size(z: String) -> Vector3:
	return ZONES[z]["size"]


static func zone_box(z: String) -> AABB:
	return AABB(zone_pos(z), zone_size(z))


static func zone_center(z: String) -> Vector3:
	var b: AABB = zone_box(z)
	return Vector3(b.position.x + b.size.x * 0.5, b.position.y, b.position.z + b.size.z * 0.5)


## Which zone a point is in ("" outside every room). Used by photo mode, lights and the doorway checks.
static func zone_at(p: Vector3) -> String:
	for z: String in ["break", "roof", "hall", "dock", "vault", "morgue", "wardrobe"]:
		var b: AABB = zone_box(z)
		if p.x >= b.position.x and p.x <= b.end.x and p.z >= b.position.z and p.z <= b.end.z and p.y >= b.position.y - 0.5 and p.y <= b.end.y + 0.5:
			return z
	return ""


## Spawn points: the crew steps out of the van on the Loading Dock.
static func spawn_points() -> Array[Vector3]:
	return [Vector3(0.3, 0.2, 7.2), Vector3(-0.4, 0.2, 7.0), Vector3(-1.1, 0.2, 7.2), Vector3(-1.8, 0.2, 7.0)]


## Colour of a black body at `kelvin` (Tanner Helland fit), for the 2700 to 3000 K practicals.
static func kelvin(k: float) -> Color:
	var t: float = k / 100.0
	var r: float = 255.0 if t <= 66.0 else clampf(329.698727446 * pow(t - 60.0, -0.1332047592), 0.0, 255.0)
	var g: float = clampf(99.4708025861 * log(t) - 161.1195681661, 0.0, 255.0) if t <= 66.0 else clampf(288.1221695283 * pow(t - 60.0, -0.0755148492), 0.0, 255.0)
	var b: float = 255.0 if t >= 66.0 else (0.0 if t <= 19.0 else clampf(138.5177312231 * log(t - 10.0) - 305.0447927307, 0.0, 255.0))
	return Color(r / 255.0, g / 255.0, b / 255.0)
