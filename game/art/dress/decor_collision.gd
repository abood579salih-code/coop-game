class_name DecorCollision
extends RefCounted
## Simple box collision for set dressing (cars, benches, bins, hydrants, bollards, lamp poles, tree trunks, display cases,
## plinths, stanchions, statues, potted plants) on its own physics layer, so players cannot walk through them.
## Layer 5 "decor" (value 16): players add it to their mask (player.gd, one line); guard sight rays use mask 1 and the guards'
## own bodies mask 1, so decor never blocks guard vision or patrols. Built identically on every peer, headless included:
## the dressers run their placement code in both modes (`visuals` false = no meshes, no materials) and call note().
## Boxes are grouped per 24 m chunk and per footstep surface, and carry the `surface` meta the footstep code reads.

const LAYER_DECOR: int = 16 ## physics layer 5 (bit value) used by every decor body
const CHUNK: float = 24.0

## true when the dressers should build meshes (windowed, art on); false = placement only (collision still built)
static var visuals: bool = true
static var _notes: Array[Dictionary] = []
## Test hook (tests/test_vehicle_overlap.gd): when true every note() call, collision or not, is kept in `recorded`.
static var record: bool = false
static var recorded: Array[Dictionary] = []

## kind -> {surface, boxes: Array[[center, size]]} in the prop's local space (origin at the feet). `car` and `statue` depend on variant.
const SHAPES: Dictionary = {
	"bench": {"surface": "wood", "boxes": [[Vector3(0, 0.45, -0.05), Vector3(1.8, 0.9, 0.78)]]},
	"museum_bench": {"surface": "soft", "boxes": [[Vector3(0, 0.27, 0), Vector3(2.0, 0.54, 0.7)]]},
	"trash_bin": {"surface": "metal", "boxes": [[Vector3(0, 0.53, 0), Vector3(0.7, 1.06, 0.7)]]},
	"hydrant": {"surface": "metal", "boxes": [[Vector3(0, 0.4, 0), Vector3(0.5, 0.8, 0.5)]]},
	"bollard": {"surface": "metal", "boxes": [[Vector3(0, 0.5, 0), Vector3(0.3, 1.0, 0.3)]]},
	"streetlamp": {"surface": "metal", "boxes": [[Vector3(0, 3.0, 0), Vector3(0.32, 6.0, 0.32)]]},
	"tree": {"surface": "wood", "boxes": [[Vector3(0, 1.75, 0), Vector3(0.5, 3.5, 0.5)]]},
	"display_case": {"surface": "concrete", "boxes": [[Vector3(0, 0.95, 0), Vector3(1.28, 1.9, 1.28)]]},
	"plinth": {"surface": "concrete", "boxes": [[Vector3(0, 0.55, 0), Vector3(1.1, 1.1, 1.1)]]},
	"stanchion": {"surface": "metal", "boxes": [[Vector3(0, 0.52, 0), Vector3(0.5, 1.04, 0.5)]]},
	"phone_booth": {"surface": "metal", "boxes": [[Vector3(0, 1.3, 0), Vector3(1.1, 2.6, 1.1)]]},
	"potted_plant": {"surface": "concrete", "boxes": [[Vector3(0, 0.45, 0), Vector3(0.7, 0.9, 0.7)]]},
}

static var _hits: Dictionary = {} ## chunk+surface key -> {surface, shapes: Array[[Transform3D, Vector3]]}


static func begin(with_visuals: bool) -> void:
	visuals = with_visuals
	_notes.clear()
	_hits.clear()


## Called for every placed prop (PropBatcher.add and the MultiMesh sites). Unknown kinds are ignored.
static func note(kind: String, variant: int, xf: Transform3D) -> void:
	if record:
		recorded.append({"kind": kind, "variant": variant, "xf": xf})
	var boxes: Array = []
	var surface: String = "concrete"
	var asset_boxes: Array = EnvAssets.collision(kind, variant)
	if not asset_boxes.is_empty(): # a delivered glb brings its own boxes (meta.json); same on every peer
		boxes = asset_boxes
		surface = EnvAssets.footstep(kind, variant)
	elif kind == "car":
		var van: bool = variant >= 10
		var delivery: bool = variant >= 20
		surface = "metal"
		# car forward is +X: length along X
		boxes = [[Vector3(0, 0.75, 0), Vector3(4.9, 1.9, 1.95)]] if van else [[Vector3(0, 0.75, 0), Vector3(4.4, 1.5, 1.85)]]
		if delivery:
			boxes = [[Vector3(0, 1.2, 0), Vector3(5.4, 2.4, 2.0)]]
	elif kind == "statue":
		if variant != 0:
			return # the 10.5 m atrium statue keeps its own gameplay collision
		surface = "concrete"
		boxes = [[Vector3(0, 5.25, 0), Vector3(6.0, 10.5, 6.0)]] # local to the unscaled mesh; xf scale shrinks it
	elif SHAPES.has(kind):
		var d: Dictionary = SHAPES[kind]
		surface = d["surface"]
		boxes = d["boxes"]
	else:
		return
	var key: String = "%d_%d_%s" % [floori(xf.origin.x / CHUNK), floori(xf.origin.z / CHUNK), surface]
	if not _hits.has(key):
		_hits[key] = {"surface": surface, "shapes": []}
	var yaw_basis: Basis = xf.basis.orthonormalized()
	var sc: Vector3 = xf.basis.get_scale()
	for b: Array in boxes:
		var c: Vector3 = b[0]
		var sz: Vector3 = b[1]
		var local_yaw: Basis = Basis(Vector3.UP, float(b[2])) if b.size() > 2 else Basis.IDENTITY
		(_hits[key]["shapes"] as Array).append([Transform3D(yaw_basis * local_yaw, xf.origin + xf.basis * c), Vector3(sz.x * sc.x, sz.y * sc.y, sz.z * sc.z)])
	_notes.append({"kind": kind, "pos": xf.origin})


## Creates the collision bodies under `parent` (a "DecorCollision" Node3D). Safe to call with no notes.
static func build(parent: Node3D) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "DecorCollision"
	parent.add_child(root)
	for key: String in _hits:
		var h: Dictionary = _hits[key]
		var body: StaticBody3D = StaticBody3D.new()
		body.name = "Decor_" + key
		body.collision_layer = LAYER_DECOR
		body.collision_mask = 0
		body.set_meta(&"surface", StringName(h["surface"]))
		body.add_to_group(&"decor")
		root.add_child(body)
		for s: Array in h["shapes"]:
			var cs: CollisionShape3D = CollisionShape3D.new()
			var bs: BoxShape3D = BoxShape3D.new()
			bs.size = s[1]
			cs.shape = bs
			cs.transform = s[0]
			body.add_child(cs)
	_hits.clear()
	_notes.clear()
	return root
