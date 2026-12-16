class_name GuardSetup
extends Node
## Glue between the guard AI module (ai/guard_manager.gd) and the game: creates one GuardManager under a level on every
## peer and wires it to Game (alarm level, noise, phase), to heroes (spot -> alarm, catch -> knock out) and to the test
## log. This is the ONE guard implementation; levels give it guard defs (hand-made, or GuardData.defs_from_level).
##
## Events logged on every peer: guard_pos (1 Hz, name "Guard_<id>"). Host only: guard_spotted, guard_caught, guard_state.

const GROUP: StringName = &"guard_managers"

var manager: GuardManager
## Highest alarm level a catch can raise to (level 01's table stops at 2 = lockdown, the slice allows 3).
var max_alarm: int = 3

## Guard id -> world position: on GETAWAY these guards walk to their post and stand alert there instead of running to the vault.
var posts: Dictionary = {}

var _log_accum: float = 0.0


## Builds the manager as a child of `level` (same path "GuardAI" everywhere) and a GuardSetup child "GuardLink".
## `getaway_alert` (Vector3.ZERO = none): where every guard runs when the prize is stolen (GETAWAY).
static func install(level: Node3D, defs: Array, nav: GuardNav, getaway_alert: Vector3 = Vector3.ZERO, p_max_alarm: int = 3) -> GuardSetup:
	var mgr: GuardManager = GuardManager.new()
	mgr.name = "GuardAI"
	mgr.add_to_group(GROUP)
	level.add_child(mgr)
	mgr.setup(defs, nav)
	var link: GuardSetup = GuardSetup.new()
	link.name = "GuardLink"
	link.manager = mgr
	link.max_alarm = p_max_alarm
	link._alert = getaway_alert
	level.add_child(link)
	return link


var _alert: Vector3 = Vector3.ZERO


func _ready() -> void:
	manager.bark.connect(_on_bark) # every peer: audio
	var host: bool = manager.is_host()
	if not host:
		return
	Game.alarm_level_changed.connect(func(level: int) -> void: manager.alarm_level = level)
	Game.noise_emitted.connect(func(pos: Vector3, radius: float) -> void:
		manager.emit_noise(pos, radius + 2.0, 0.6)
		Log.event("guard_noise", {"x": snappedf(pos.x, 0.1), "z": snappedf(pos.z, 0.1)}))
	Game.phase_changed.connect(_on_phase)
	manager.player_spotted.connect(_on_spotted)
	manager.player_caught.connect(_on_caught)
	manager.guard_state_changed.connect(func(id: StringName, state: int) -> void:
		Log.event("guard_state", {"name": "Guard_%s" % id, "state": GuardBrain.State.keys()[state]}))


func _physics_process(delta: float) -> void:
	if not Log.enabled:
		return
	_log_accum += delta
	if _log_accum < 1.0:
		return
	_log_accum = 0.0
	for b: GuardBrain in manager.brains:
		Log.event("guard_pos", {"name": "Guard_%s" % b.id, "x": snappedf(b.pos.x, 0.1), "z": snappedf(b.pos.z, 0.1)})


func _on_bark(_guard_id: StringName, bark_id: StringName, _line: String) -> void:
	var id: String = String(bark_id)
	if id.begins_with("spotted"):
		Sfx.play(&"guard_alert")
	elif id in ["huh", "heard", "heard_noise", "lure", "lure_snack", "lure_door"]:
		Sfx.play(&"guard_huh", -6.0)
	elif id == "caught":
		Sfx.play(&"guard_hey")


func _on_spotted(guard_id: StringName, peer_id: int) -> void:
	Log.event("guard_spotted", {"name": "Guard_%s" % guard_id, "id": peer_id})
	Game.stat_add("spotted")
	raise_alarm(1)


func _on_caught(guard_id: StringName, peer_id: int) -> void:
	Log.event("guard_caught", {"name": "Guard_%s" % guard_id, "id": peer_id})
	Game.stat_add("caught")
	Game.alarm_floor = maxi(Game.alarm_floor, DifficultyRules.alarm_floor_after_catch)
	for n: Node in get_tree().get_nodes_in_group(&"players"):
		var p: Player = n as Player
		if p != null and p.peer_id == peer_id:
			if HoldingCells.has_cells(get_tree()):
				if not p.caged and not p.knocked_out:
					p.send_to_cell(HoldingCells.slot_position(get_tree()))
					get_tree().call_group(HoldingCells.BARS_GROUP, &"close_bars")
			else:
				p.knock_out()
	raise_alarm(mini(maxi(Game.alarm_level + 1, 2), max_alarm))


func _on_phase(p: Game.Phase) -> void:
	if p == Game.Phase.GETAWAY and _alert != Vector3.ZERO:
		for b: GuardBrain in manager.brains: # every guard runs to the vault, whatever floor it is on
			if posts.has(b.id):
				var post: Vector3 = posts[b.id]
				b.assign_post(post, 180.0) # face the street: the heroes come from the north
				Log.event("guard_post", {"name": "Guard_%s" % b.id, "x": snappedf(post.x, 0.1), "z": snappedf(post.z, 0.1)})
			elif b.state != GuardBrain.State.CHASE:
				b.last_known = _alert
				b.hear_noise(_alert, 1.0)


## Host: raises Game.alarm_level to at least `level` (never lowers it).
static func raise_alarm(level: int) -> void:
	if Game.alarm_level < level:
		Game.set_alarm_level(level)
		Log.event("alarm_raised", {"level": level})
