class_name Clive
extends Interactable
## Clive Mudge, the Package (JSON package). Placeholder body: a hi-vis capsule with a name and a speech line.
## HELD (strapped in the Dental Suite) -> cut the strap -> FOLLOWING the hero who freed him (2 m/s, along the guard
## grid so he uses doors) -> STASHED in a locker on request -> FOLLOWING again when fetched. Rules from the JSON:
## +1 noise every 10 s while he follows (chatter), trips on a lean of 8 degrees or more (+6), will not touch acid,
## climbs a ladder slowly (20 s) when his hero changes floor, and on rescue tells the team the trait and the first
## food. Carrying him and the winch basket are not built yet. Host runs him; clients get state + 10 Hz position.

enum State { HELD, FOLLOWING, STASHED, CLIMBING, CAPTURED, SAVED }

const SPEED: float = 2.0
const KEEP: float = 2.2 ## stays this far behind his hero
const SNAP_INTERVAL: float = 0.1
const STASH_RANGE: float = 3.5

var level: Level03
var data: Dictionary = {}
var nav: GuardNav
var floor_ys: Array[float] = []
var stashes: Array[Vector3] = []
var ladders: Array[Dictionary] = [] ## ways between floors: {a: Vector3 (low end), b: Vector3 (high end), time: float}
var state: State = State.HELD
var leader: int = 0

var _path: PackedVector3Array = PackedVector3Array()
var _repath: float = 0.0
var _chatter: float = 0.0
var _line_t: float = 0.0
var _line_i: int = 0
var _climb_left: float = 0.0
var _climb_to: Vector3
var _tripped: bool = false
var _snap: float = 0.0
var _net_pos: Vector3
var _label: Label3D
var _speech: Label3D
var _body: MeshInstance3D


func _ready() -> void:
	super()
	interact_range = 2.5
	_net_pos = global_position
	_body = MeshInstance3D.new()
	var cap: CapsuleMesh = CapsuleMesh.new()
	cap.radius = 0.33
	cap.height = 1.6
	_body.mesh = cap
	_body.position.y = 0.8
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color("d4ff3a")
	_body.material_override = mat
	add_child(_body)
	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.pixel_size = 0.006
	_label.position.y = 1.95
	_label.text = "CLIVE"
	add_child(_label)
	_speech = Label3D.new()
	_speech.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_speech.pixel_size = 0.005
	_speech.position.y = 2.3
	_speech.width = 500.0
	_speech.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_speech.modulate = Color("fff3b0")
	add_child(_speech)
	_speech.text = "This is not the proper procedure."
	_refresh_prompt()


func _is_host() -> bool:
	return not Net.is_online or multiplayer.is_server()


func can_interact(player: Node3D) -> bool:
	var p: Player = player as Player
	return p != null and not p.knocked_out and state in [State.HELD, State.FOLLOWING, State.STASHED]


func interact(player: Node3D) -> void:
	var p: Player = player as Player
	match state:
		State.HELD:
			leader = p.peer_id
			_set_state.rpc(State.FOLLOWING, p.peer_id)
			Log.event("clive_freed", {"by": p.peer_id})
			level.clive_freed()
		State.STASHED:
			_set_state.rpc(State.FOLLOWING, p.peer_id)
			Log.event("clive_fetched", {"by": p.peer_id})
		State.FOLLOWING:
			var locker: Vector3 = _nearest_stash()
			if locker != Vector3.INF:
				global_position = locker
				_set_state.rpc(State.STASHED, 0)
				Log.event("clive_stashed", {"by": p.peer_id})
			else:
				_set_state.rpc(State.FOLLOWING, p.peer_id) # "I'll follow YOU then, colleague."


func say(text: String) -> void:
	_say.rpc(text)


@rpc("authority", "call_local", "reliable")
func _say(text: String) -> void:
	_speech.text = text
	_line_t = 0.0


@rpc("authority", "call_local", "reliable")
func _set_state(s: int, who: int) -> void:
	state = s as State
	leader = who
	visible = state != State.CAPTURED
	_refresh_prompt()


func _refresh_prompt() -> void:
	match state:
		State.HELD:
			prompt = "Cut Clive's strap"
		State.STASHED:
			prompt = "Fetch Clive from the locker"
		_:
			prompt = "Stash Clive in the locker" if _nearest_stash() != Vector3.INF else "Clive: follow me"


func _nearest_stash() -> Vector3:
	for s: Vector3 in stashes:
		if s.distance_to(global_position) <= STASH_RANGE:
			return s
	return Vector3.INF


func _physics_process(delta: float) -> void:
	_line_t += delta
	if not _is_host():
		global_position = global_position.lerp(_net_pos, minf(1.0, delta * 10.0))
		return
	if state == State.FOLLOWING:
		_follow(delta)
		_chatter += delta
		if _chatter >= 10.0:
			_chatter = 0.0
			level.gerald.add_noise(1.0, global_position, "clive_chatter")
			var opinions: Array = data.get("opinions", [])
			if not opinions.is_empty():
				_line_i = (_line_i + 1) % opinions.size()
				say(str(opinions[_line_i]))
		var lean: float = level.gerald.model.lean_deg
		if lean >= float(data.get("clumsy", {}).get("trip_on_lean_deg", 8)) and not _tripped:
			_tripped = true
			level.gerald.add_noise(float(data.get("clumsy", {}).get("trip_noise", 6)), global_position, "clive_trip")
			say("WHOA. I want it noted that I tripped.")
		elif lean < 4.0:
			_tripped = false
	elif state == State.CLIMBING:
		_climb_left -= delta
		if _climb_left <= 0.0:
			global_position = _climb_to
			state = State.FOLLOWING
			say("Loose rung, third from the top. You're welcome.")
	if state != State.CAPTURED and level.acid != null and Game.phase == Game.Phase.GETAWAY and level.acid.y > global_position.y + 0.3:
		_set_state.rpc(State.CAPTURED, 0)
		Log.event("clive_captured", {})
	_snap += delta
	if _snap >= SNAP_INTERVAL and Net.is_online:
		_snap = 0.0
		_rpc_pos.rpc(global_position)


@rpc("authority", "call_remote", "unreliable_ordered")
func _rpc_pos(pos: Vector3) -> void:
	_net_pos = pos


func _leader_node() -> Player:
	for n: Node in get_tree().get_nodes_in_group(&"players"):
		var p: Player = n as Player
		if p != null and p.peer_id == leader:
			return p
	return null


func _follow(delta: float) -> void:
	var p: Player = _leader_node()
	if p == null:
		return
	var target: Vector3 = p.global_position
	if absf(target.y - global_position.y) > 2.5:
		# His hero changed floor: walk to the nearest way between the two floors (ladder, stairs, gangway), then
		# take it slowly and pop out at the other end.
		var best: Dictionary = {}
		var best_d: float = INF
		var here_end: Vector3
		var there_end: Vector3
		for l: Dictionary in ladders:
			for flip: bool in [false, true]:
				var here: Vector3 = l["b"] if flip else l["a"]
				var there: Vector3 = l["a"] if flip else l["b"]
				if absf(here.y - global_position.y) > 1.5 or absf(there.y - target.y) > absf(here.y - target.y):
					continue
				var d: float = Vector2(here.x - global_position.x, here.z - global_position.z).length()
				if d < best_d:
					best_d = d
					best = l
					here_end = here
					there_end = there
		if best.is_empty():
			return
		if best_d < 1.2:
			state = State.CLIMBING
			_climb_left = float(best["time"])
			_climb_to = there_end
			say("Ladders. Wonderful. Nobody look." if float(best["time"]) > 5.0 else "Mind the gap, colleague.")
			return
		target = here_end
	elif Vector2(target.x - global_position.x, target.z - global_position.z).length() < KEEP:
		return
	_repath -= delta
	if _repath <= 0.0 or _path.is_empty():
		_repath = 0.5
		_path = nav.path(global_position, target) if nav != null else PackedVector3Array([target])
	if _path.is_empty():
		return
	var next: Vector3 = _path[0]
	var to: Vector3 = Vector3(next.x - global_position.x, 0.0, next.z - global_position.z)
	if to.length() < 0.3:
		_path.remove_at(0)
		return
	var step: Vector3 = to.normalized() * minf(SPEED * delta, to.length())
	if level.acid != null and level.acid.pool.has_point(global_position + step + Vector3(0, -0.5, 0)):
		return # will not touch acid
	global_position += step
	global_position.y = _snap_floor(global_position.y)


## Clive walks on the floor heights of the level (the ramps are hero-only for him).
func _snap_floor(yv: float) -> float:
	var best: float = yv
	var best_d: float = INF
	for fy: float in floor_ys:
		if absf(fy - yv) < best_d:
			best_d = absf(fy - yv)
			best = fy
	return best
