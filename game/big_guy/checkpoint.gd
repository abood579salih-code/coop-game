class_name Checkpoint
extends Node3D
## A gate guard dummy that asks one question when the suit gets close. The Head picks one of 3 quick-chat lines;
## its suspicion delta applies and the barrier opens. No answer within `answer_time` = suspicion +20, barrier opens anyway.

@export var trigger_radius: float = 6.0
@export var answer_time: float = 14.0
@export var question: String = "Halt! Which department are you from?"
@export var barrier_size: Vector3 = Vector3(8, 4, 0.5)
@export var barrier_offset: Vector3 = Vector3(-1.5, 2.0, -2.0)
@export var timeout_penalty: float = 20.0

var asking: bool = false
var done: bool = false
var _left: float = 0.0
var _offered: Array[int] = []
var _barrier: StaticBody3D
var _label: Label3D


func _ready() -> void:
	var body: MeshInstance3D = MeshInstance3D.new()
	var cm: CapsuleMesh = CapsuleMesh.new()
	cm.radius = 0.45
	cm.height = 2.0
	body.mesh = cm
	body.position.y = 1.0
	body.material_override = Mats.get_mat("red")
	add_child(body)
	_label = Label3D.new()
	_label.text = "Checkpoint"
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.position.y = 2.6
	_label.pixel_size = 0.008
	_label.no_depth_test = true
	add_child(_label)
	_barrier = StaticBody3D.new()
	_barrier.name = "Barrier"
	_barrier.position = barrier_offset
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = barrier_size
	mi.mesh = bm
	mi.material_override = Mats.get_mat("red")
	_barrier.add_child(mi)
	var cs: CollisionShape3D = CollisionShape3D.new()
	var bs: BoxShape3D = BoxShape3D.new()
	bs.size = barrier_size
	cs.shape = bs
	_barrier.add_child(cs)
	add_child(_barrier)


func _physics_process(delta: float) -> void:
	if not multiplayer.is_server() or done:
		return
	var suit: BigGuy = BigGuy.find(self)
	if suit == null or suit.occupants.is_empty() or suit.busted:
		return
	if not asking:
		var d: float = Vector2(suit.global_position.x - global_position.x, suit.global_position.z - global_position.z).length()
		if d < trigger_radius:
			_ask(suit)
		return
	_left -= delta
	if _left <= 0.0:
		suit.host_close_chat()
		suit.add_suspicion(timeout_penalty, "checkpoint_silence")
		Log.event("checkpoint_timeout")
		_finish(false)


func _ask(suit: BigGuy) -> void:
	var lines: Array[Dictionary] = BigGuyLines.all()
	var rng: RandomNumberGenerator = null
	if not Log.enabled: ## tests get the fixed order best / middle / worst
		rng = RandomNumberGenerator.new()
		rng.randomize()
	_offered = BigGuyLines.offer(lines, rng)
	var texts: PackedStringArray = []
	for i: int in _offered:
		texts.append(String(lines[i]["text"]))
	asking = true
	_left = answer_time
	_set_label.rpc("Well?")
	suit.host_offer(self, question, texts)
	suit.say_hint("Checkpoint question! Head: quick chat", answer_time)
	Log.event("checkpoint_ask", {"lines": _offered.map(func(i: int) -> String: return String(lines[i]["id"]))})


## Called by BigGuy.request_chat on the host once the Head committed to line `idx` (of the 3 offered).
func answer(idx: int) -> void:
	if not asking or idx < 0 or idx >= _offered.size():
		return
	var suit: BigGuy = BigGuy.find(self)
	var line: Dictionary = BigGuyLines.all()[_offered[idx]]
	var delta: float = float(line["delta"])
	suit.host_close_chat()
	suit.add_suspicion(delta, "line:%s" % line["id"])
	Log.event("checkpoint_answer", {"line": String(line["id"]), "delta": delta})
	_finish(true)


func _finish(answered: bool) -> void:
	asking = false
	done = true
	_set_label.rpc("Move along." if answered else "...Move along?")
	_open_barrier.rpc()


@rpc("authority", "call_local", "reliable")
func _set_label(text: String) -> void:
	_label.text = text


@rpc("authority", "call_local", "reliable")
func _open_barrier() -> void:
	_barrier.visible = false
	for c: Node in _barrier.get_children():
		if c is CollisionShape3D:
			(c as CollisionShape3D).set_deferred("disabled", true)
	Log.event("checkpoint_open")
