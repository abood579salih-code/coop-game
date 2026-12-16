class_name BoothProps
extends RefCounted
## The Phone Booth prop (PropFactory kind "phone_booth"): a navy-and-gold call box, 1.1 x 1.1 m, 2.5 m tall, origin at the feet,
## the door side faces local +Z. Glass on all four sides, a glowing lamp box on the roof ("bigger on the inside" is the joke:
## the glow inside is brighter than a 1 m box has any right to be). No collision here (DecorCollision.SHAPES has its box).
## Slots: 0 painted navy, 1 glass, 2 lamp (emissive), 3 brass. About 300 triangles.

const W: float = 1.1
const H: float = 2.3


static func build(_variant: int) -> ArrayMesh:
	var k: MeshKit = MeshKit.new(4)
	var h: float = W * 0.5
	k.box(0, Vector3(0, 0.07, 0), Vector3(W + 0.1, 0.14, W + 0.1), 0.02) # plinth
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			k.box(0, Vector3(sx * (h - 0.04), H * 0.5 + 0.07, sz * (h - 0.04)), Vector3(0.09, H, 0.09), 0.012) # corner posts
	k.box(0, Vector3(0, H + 0.12, 0), Vector3(W + 0.08, 0.14, W + 0.08), 0.02) # roof slab
	k.box(0, Vector3(0, H + 0.24, 0), Vector3(W - 0.16, 0.1, W - 0.16), 0.02)
	k.box(3, Vector3(0, H + 0.31, 0), Vector3(W - 0.34, 0.04, W - 0.34), 0.01) # gold cap
	for sx: float in [-1.0, 1.0]:
		k.box(0, Vector3(sx * (h - 0.04), 0.5, 0), Vector3(0.05, 0.7, W - 0.1), 0.01) # side kick panels
	k.box(0, Vector3(0, 0.5, -(h - 0.04)), Vector3(W - 0.1, 0.7, 0.05), 0.01) # back kick panel
	# glass: back + two sides above the kick panels, a door pane in front split by a gold bar
	k.box(1, Vector3(0, 1.45, -(h - 0.05)), Vector3(W - 0.2, 1.55, 0.02))
	for sx: float in [-1.0, 1.0]:
		k.box(1, Vector3(sx * (h - 0.05), 1.45, 0), Vector3(0.02, 1.55, W - 0.2))
	k.box(1, Vector3(0, 1.45, h - 0.05), Vector3(W - 0.3, 1.55, 0.02))
	for y: float in [1.0, 1.45, 1.9]:
		k.box(3, Vector3(0, y, h - 0.04), Vector3(W - 0.16, 0.03, 0.04)) # gold glazing bars (door side)
	k.box(3, Vector3(0.26, 1.2, h + 0.01), Vector3(0.03, 0.2, 0.05), 0.008) # door handle
	# sign box on top of the front: "PHONE" lamp
	k.box(2, Vector3(0, H - 0.1, h + 0.005), Vector3(W - 0.3, 0.2, 0.03))
	# interior: a bright back panel and ceiling lamp, brass receiver on a box
	k.box(2, Vector3(0, 1.4, -(h - 0.09)), Vector3(W - 0.3, 1.1, 0.03))
	k.box(2, Vector3(0, H - 0.1, 0), Vector3(0.4, 0.04, 0.4))
	k.box(3, Vector3(0, 1.3, -(h - 0.15)), Vector3(0.22, 0.3, 0.1), 0.015)
	k.cyl(3, 0.03, 0.22, 8, Color.WHITE, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(0, 1.48, -(h - 0.15))))
	return k.build([ArtMats.paint(Color("12214a"), 0.1, 0.4), ArtMats.get_mat("glass"), _glow(), ArtMats.get_mat("brass")])


static var _glow_mat: StandardMaterial3D

## Cool white-blue glow (dimmer than the warm museum lamps so the booth reads as a lit call box, not a flashbang).
static func _glow() -> StandardMaterial3D:
	if _glow_mat == null:
		_glow_mat = StandardMaterial3D.new()
		_glow_mat.albedo_color = Color(0.75, 0.9, 1.0)
		_glow_mat.emission_enabled = true
		_glow_mat.emission = Color(0.55, 0.8, 1.0)
		_glow_mat.emission_energy_multiplier = 1.1
		_glow_mat.resource_name = "booth_glow"
	return _glow_mat
