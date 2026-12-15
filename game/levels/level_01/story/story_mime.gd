class_name StoryMime
extends Interactable
## The Mime's hidden cameo (docs/story/STORY.md): a living-statue busker on Gala Street, hat on the pavement. Any hero can
## tip the hat. The host validates (Interactable) and tells the director, which replicates the tip to every peer
## (bow + coin sound + caption) and saves the per-level flag on each machine.

signal tip_requested(peer_id: int) ## host only
signal noticed ## local player came close the first time

const NOTICE_RANGE: float = 5.0
const SAVE_PATH: String = "user://capers_story.cfg"

var tipped: bool = false
var _body: Node3D
var _noticed: bool = false
var _accum: float = 0.0


func _ready() -> void:
	super()
	interact_range = 2.6
	var white: StandardMaterial3D = StandardMaterial3D.new()
	white.albedo_color = Color("e9e6df")
	var black: StandardMaterial3D = StandardMaterial3D.new()
	black.albedo_color = Color("16161c")
	var crate: MeshInstance3D = MeshInstance3D.new()
	var cb: BoxMesh = BoxMesh.new()
	cb.size = Vector3(0.9, 0.5, 0.9)
	crate.mesh = cb
	crate.position.y = 0.25
	crate.material_override = Mats.get_mat("orange")
	add_child(crate)
	var col: StaticBody3D = StaticBody3D.new()
	var cs: CollisionShape3D = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = Vector3(0.9, 2.3, 0.9)
	cs.shape = shape
	cs.position.y = 1.15
	col.add_child(cs)
	add_child(col)
	_body = Node3D.new()
	_body.position.y = 0.5
	add_child(_body)
	var torso: MeshInstance3D = MeshInstance3D.new()
	var cap: CapsuleMesh = CapsuleMesh.new()
	cap.radius = 0.28
	cap.height = 1.3
	torso.mesh = cap
	torso.position.y = 0.65
	torso.material_override = white
	_body.add_child(torso)
	for i: int in 3: # stripes
		var s: MeshInstance3D = MeshInstance3D.new()
		var cy: CylinderMesh = CylinderMesh.new()
		cy.top_radius = 0.29
		cy.bottom_radius = 0.29
		cy.height = 0.07
		s.mesh = cy
		s.position.y = 0.55 + float(i) * 0.2
		s.material_override = black
		_body.add_child(s)
	var head: MeshInstance3D = MeshInstance3D.new()
	var hs: SphereMesh = SphereMesh.new()
	hs.radius = 0.2
	hs.height = 0.4
	head.mesh = hs
	head.position.y = 1.5
	head.material_override = white
	_body.add_child(head)
	var beret: MeshInstance3D = MeshInstance3D.new()
	var bc: CylinderMesh = CylinderMesh.new()
	bc.top_radius = 0.17
	bc.bottom_radius = 0.22
	bc.height = 0.08
	beret.mesh = bc
	beret.position = Vector3(0.04, 1.68, 0.0)
	beret.rotation.z = -0.25
	beret.material_override = black
	_body.add_child(beret)
	var hat: MeshInstance3D = MeshInstance3D.new() # upturned on the pavement, in front of the crate
	var hc: CylinderMesh = CylinderMesh.new()
	hc.top_radius = 0.2
	hc.bottom_radius = 0.16
	hc.height = 0.14
	hat.mesh = hc
	hat.position = Vector3(0.0, 0.07, 0.85)
	hat.material_override = black
	add_child(hat)
	if prompt == "Interact":
		prompt = "Tip the busker"


func can_interact(_player: Node3D) -> bool:
	return true


func interact(player: Node3D) -> void:
	var p: Player = player as Player
	tip_requested.emit(p.peer_id if p != null else 1)


## Every peer: the visible reaction. `first` = the first tip of the run.
func play_tip(first: bool) -> void:
	tipped = true
	if not is_inside_tree():
		return
	var tw: Tween = create_tween()
	tw.tween_property(_body, "rotation:x", 0.7 if first else 0.35, 0.5).set_trans(Tween.TRANS_SINE)
	tw.tween_interval(0.8 if first else 0.3)
	tw.tween_property(_body, "rotation:x", 0.0, 0.6).set_trans(Tween.TRANS_SINE)
	StoryAudio.play_at(self, StoryAudio.COIN, global_position + Vector3(0.0, 0.1, 0.85))


func _process(delta: float) -> void:
	if _noticed:
		return
	_accum += delta
	if _accum < 0.3:
		return
	_accum = 0.0
	var me: Node3D = StoryPlaque.local_player(get_tree())
	if me != null and me.global_position.distance_to(global_position) <= NOTICE_RANGE:
		_noticed = true
		noticed.emit()


## Per-machine saved flag "mime/<level>" (true once tipped on this machine in any run).
static func save_tipped(level_id: String, path: String = SAVE_PATH) -> void:
	var cfg: ConfigFile = ConfigFile.new()
	cfg.load(path) # missing file is fine
	cfg.set_value("mime", level_id, true)
	cfg.save(path)


static func was_tipped(level_id: String, path: String = SAVE_PATH) -> bool:
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(path) != OK:
		return false
	return bool(cfg.get_value("mime", level_id, false))
