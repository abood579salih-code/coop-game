class_name StoryKit
extends RefCounted
## Small helpers on top of MeshKit for the story props: feet-based boxes and cylinders, a seven-slot material layout.

const M: int = 0 ## matte vertex colour (cloth, wood, cardboard, plastic)
const P: int = 1 ## painted / bare metal (vertex_paint)
const SCR: int = 2 ## cool screen glow
const WARM: int = 3 ## warm bulb
const RED: int = 4 ## red lamp
const GRN: int = 5 ## green exit lamp
const GLS: int = 6 ## glass

static var _mats: Array = []


static func kit() -> MeshKit:
	return MeshKit.new(7)


static func finish(k: MeshKit) -> ArrayMesh:
	if _mats.is_empty():
		_mats = [ArtMats.get_mat("canvas"), ArtMats.get_mat("vertex_paint"), ArtMats.get_mat("light_strip_cool"), ArtMats.get_mat("lamp_warm"),
			ArtMats.get_mat("light_strip_red"), ArtMats.get_mat("neon_green"), ArtMats.get_mat("glass")]
	return k.build(_mats)


## Box standing on y (feet-based): centre x,z; base y; size.
static func blk(k: MeshKit, slot: int, x: float, y: float, z: float, sx: float, sy: float, sz: float, col: Color, bevel: float = 0.012) -> void:
	k.box(slot, Vector3(x, y + sy * 0.5, z), Vector3(sx, sy, sz), bevel, col)


## Box rotated about Y around its own centre.
static func blky(k: MeshKit, slot: int, x: float, y: float, z: float, sx: float, sy: float, sz: float, yaw: float, col: Color, bevel: float = 0.01) -> void:
	k.box(slot, Vector3(0, sy * 0.5, 0), Vector3(sx, sy, sz), bevel, col, Transform3D(Basis(Vector3.UP, yaw), Vector3(x, y, z)))


## Box with an arbitrary basis (leaning, tilted), centred at c.
static func blkt(k: MeshKit, slot: int, c: Vector3, size: Vector3, basis: Basis, col: Color, bevel: float = 0.008) -> void:
	k.box(slot, Vector3.ZERO, size, bevel, col, Transform3D(basis, c))


static func cy(k: MeshKit, slot: int, x: float, y: float, z: float, r: float, h: float, col: Color, segs: int = 12, bevel: float = 0.0) -> void:
	k.cyl(slot, r, h, segs, col, Transform3D(Basis.IDENTITY, Vector3(x, y, z)), bevel)


## Cylinder lying along local X (rotated about Z), centred at c.
static func cyx(k: MeshKit, slot: int, c: Vector3, r: float, len: float, col: Color, segs: int = 12) -> void:
	k.cyl(slot, r, len, segs, col, Transform3D(Basis(Vector3.BACK, PI * 0.5), c + Vector3(len * 0.5, 0, 0)))


## Cylinder lying along local Z, centred at c.
static func cyz(k: MeshKit, slot: int, c: Vector3, r: float, len: float, col: Color, segs: int = 12) -> void:
	k.cyl(slot, r, len, segs, col, Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), c + Vector3(0, 0, len * 0.5)))


static func ball(k: MeshKit, slot: int, c: Vector3, r: Vector3, col: Color, noise: float = 0.0, seed_v: float = 1.0) -> void:
	k.blob(slot, c, r, seed_v, noise, col.darkened(0.25), col, 6, 10)


static func sph(k: MeshKit, slot: int, c: Vector3, r: float, col: Color) -> void:
	k.blob(slot, c, Vector3(r, r, r), 1.0, 0.0, col.darkened(0.2), col, 6, 10)


## Bush / shrub: a few lumpy green blobs, base at y.
static func bush(k: MeshKit, slot: int, x: float, y: float, z: float, r: float, seed_v: float, lo: Color = Color("1c4a22"), hi: Color = Color("3f8a38")) -> void:
	for i: int in 3:
		var a: float = seed_v * 2.1 + float(i) * 2.1
		var off: Vector3 = Vector3(cos(a) * r * 0.45, r * (0.62 + 0.14 * float(i % 2)), sin(a) * r * 0.45)
		k.blob(slot, Vector3(x, y, z) + off, Vector3(r * 0.62, r * 0.55, r * 0.62), seed_v + float(i), 0.22, lo, hi, 5, 8)
	k.blob(slot, Vector3(x, y + r * 0.78, z), Vector3(r * 0.6, r * 0.5, r * 0.6), seed_v + 7.0, 0.2, lo, hi, 5, 8)


## Flat quad lying on the floor/table (face up) from (x0,z0) to (x1,z1) at height y.
static func flat(k: MeshKit, slot: int, x0: float, z0: float, x1: float, z1: float, y: float, col: Color) -> void:
	k.quad(slot, Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1), col, Vector3.UP)


## Vertical quad facing +Z at z, spanning x0..x1 and y0..y1.
static func face(k: MeshKit, slot: int, x0: float, y0: float, x1: float, y1: float, z: float, col: Color) -> void:
	k.quad(slot, Vector3(x0, y0, z), Vector3(x1, y0, z), Vector3(x1, y1, z), Vector3(x0, y1, z), col, Vector3.BACK)


static func col_of(i: int, palette: Array[Color]) -> Color:
	return palette[absi(i) % palette.size()]


const BRIGHT: Array[Color] = [Color("d93a3a"), Color("2f6fd6"), Color("f0c020"), Color("3aa86a"), Color("e86aa8"), Color("8a52c8"), Color("f08a1c")]
const WOOD: Color = Color("8a5a34")
const WOOD_D: Color = Color("5a3a22")
const WOOD_L: Color = Color("c49a62")
const CREAM: Color = Color("e9dfc6")
const GOLD: Color = Color("d6a21e")
const NAVY: Color = Color("1d2b57")
const STEEL: Color = Color("8e98a6")
const STEEL_D: Color = Color("4a5160")
const CARD: Color = Color("b9894f")
const CARD_D: Color = Color("8f6638")
