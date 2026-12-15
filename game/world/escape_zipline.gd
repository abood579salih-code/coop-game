class_name EscapeZipline
extends EscapeRide
## Interact on the lair roof (once a zipline was planted and the vault is robbed) to slide down the line to extraction.


static func create(node_name: String, from: Vector3, to: Vector3) -> EscapeZipline:
	var z: EscapeZipline = EscapeZipline.new()
	z.name = node_name
	z.kind = "zipline"
	z.ride_from = from
	z.ride_to = to
	z.ride_time = 3.5
	z.hump = 2.5
	return z


func _ready() -> void:
	super()
	prompt = "Ride the zipline"
	interact_range = 3.0
	var post: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = Vector3(0.3, 2.0, 0.3)
	post.mesh = bm
	post.position.y = 1.0
	post.material_override = Mats.get_mat("orange")
	add_child(post)
