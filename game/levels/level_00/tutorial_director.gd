class_name TutorialDirector
extends Node
## Orientation Day in 8 steps (docs/UX_DIRECTION.md section 4). Every peer runs this locally and derives its OWN
## progress from the replicated world (its own position, the replicated level flags, its own power slots), so steps 1 to
## 5 are per player: a teammate opening the door teaches you nothing. Each step drives the shared Objectives node: one
## goal line, one waypoint target, one hint chip. Brenda stays as colour over the PA (captions) and never carries the
## instruction. The host only helps with BUDDY (a co-op pair that is stuck at the high-five gets him after a while).
## Steps: 1 walk 10 m, 2 hop the barrier, 3 sprint through the boom gate, 4 badge in (hold E), 5 slip past Trevor to the lab,
## 6 take a sample and shrink into the vent, 7 high-five for a fusion (BUDDY when solo), 8 grab the Mug and get out.

const BUDDY_HELP_AFTER: float = 45.0
const WALK_DONE_M: float = 10.0 ## matches the design (docs/levels JSON)
const SPRINT_SPEED_MIN: float = 7.0 ## m/s on the ground: a real sprint is 8, a jog 5 (guards hear a sprint from about 7.5)
const SPRINT_DONE_S: float = 0.6 ## of real sprinting for the chip to tick and the step to count
## Lost-player rescue ladder (docs/design/reviews/LEVEL_00_REVIEW.md section e): seconds without progress on a step.
const RESCUE_NUDGE: float = 10.0 ## chip comes back, waypoint pulses
const RESCUE_PLAIN: float = 25.0 ## one plain instruction line from Brenda
const RESCUE_ROUTE: float = 45.0 ## a gold trail along the floor to the target, and the step helps (sprint is waived)
const HELP_ROUTE_HOLD_S: float = 1.0 ## hold the help_route key (H) this long: the gold route trail shows (sprint is NOT waived)
const HELP_ROUTE_SHOW_S: float = 15.0 ## ... and stays this long
const PROGRESS_M: float = 3.0 ## getting this much closer to the waypoint counts as progress
const SPRINT_STEP: int = 2
const HINT_NEAR_BARRIER: float = 7.0
const HINT_NEAR_BADGE: float = 9.0
const HINT_DONE_LINGER: float = 0.6 ## the tick shows this long, then the chip leaves
## room id -> the connection to head for next ("*" = anywhere else)
const SNEAK_CHAIN: Dictionary = {"carpark": "front_door", "reception": "d_rec_sneak", "sneak": "d_sneak_trust", "trust": "d_trust_lab", "*": "d_trust_lab"}
const LAB_CHAIN: Dictionary = {"carpark": "front_door", "reception": "d_rec_sneak", "sneak": "d_sneak_trust", "trust": "d_trust_lab", "gym": "d_lab_gym", "*": "d_lab_gym"}
const MUG_CHAIN: Dictionary = {"carpark": "front_door", "reception": "d_rec_sneak", "sneak": "d_sneak_trust", "trust": "d_trust_lab", "lab": "d_lab_gym",
	"gym": "d_gym_heavy", "heavy": "shutter", "stairwell": "mug", "crafts": "d_gym_crafts", "*": "d_gym_heavy"}
const FIRE_CHAIN: Dictionary = {"office": "stairs_office", "stairwell": "fire_exit", "heavy": "shutter", "gym": "d_gym_heavy", "*": "fire_exit"}
const HELD_HINTS: Array[StringName] = [&"move_forward", &"crouch"] ## done while held, not just on the press (sprint needs real speed, see _sprint_s)
const STEP_IDS: Array[String] = ["walk", "jump", "sprint", "badge", "sneak", "sample_vent", "fusion", "mug_getaway"]

## Brenda's lines are colour only: no input names, nothing that contradicts what the goal line asks.
const BRENDA: Array[String] = [
	"Welcome, new henchmen. Please walk like you have somewhere to be.",
	"Barriers are a hero's best friend. We have a gate. The gate is broken.",
	"The boom gate runs on a timer. So does your contract.",
	"Badges are for staff. You are staff. Wait until it believes you.",
	"That is Trevor. Trevor is new. Trevor sees in a cone. Do not tell Trevor.",
	"Free samples! One per henchman. Please do not eat them.",
	"Two heroes, one handshake. HR calls it a fusion. HR calls everything something.",
	"That is the boss's mug. It is wired to a party horn. Please do not lift it.",
]

## What Brenda says when a player has been stuck on a step for RESCUE_PLAIN seconds: plain, no jokes (step id -> line).
const PLAIN: Dictionary = {
	"walk": "Walk toward the gold marker. The STAFF door is at the far end of the car park.",
	"jump": "Run at the barrier and press jump.",
	"sprint": "Hold sprint the whole way down the lane.",
	"badge": "Stand at the gold reader and hold the button.",
	"sneak": "Wait until he walks away. Then go behind the crates.",
	"sample_vent": "Take the sample. Press your power key. Walk to the small vent.",
	"fusion": "Stand next to BUDDY and press high-five.",
	"fusion_team": "Take a SHRINK and a STRETCH sample, stand next to a teammate and both press high-five.",
	"mug_getaway": "Go up the stairs. The Mug is on the desk. Then carry it down and out the fire exit.",
}

## Aside lines (story pass done 2026-12-16). Keys are used by Level00 and TutorialComms.
const ASIDES: Dictionary = {
	"timeout": ["Brenda", "Caught! Time-Out Corner, please. It runs on the honour system. Mostly honour."],
	"wrong_pair": ["Brenda", "Wrong samples. That is why HR bans high-fives. Mostly."],
	"failure": ["Brenda", "And that is what failure feels like. Lovely. From the top."],
	"buddy": ["Brenda", "This is BUDDY. BUDDY is a simulated hero. He has feelings. They are simulated."],
	"override": ["Brenda", "Fire exit unlocked. I did not do that. Please do not tell the boss."],
	"boom_help": ["Brenda", "The gate is feeling generous today. Do not get used to it."],
	"nudge": ["Brenda", "Still with us? The gold marker is the shiny one."],
	"t5": ["Brenda", "Those falling ceiling tiles are part of the exercise. Probably."],
	"t10": ["Brenda", "The stairs are now a slide. Up is no longer on the menu."],
	"t15": ["Coach Carl", "Still jogging! Nobody tell me where to! I am committed!"],
	"t22": ["Brenda", "Reception is sagging. The rope is free. Everyone in it is also free."],
	"won": ["Brenda", "Congratulations, you finished Orientation. Your certificate is in the post. It is not."],
}

var level: Level00
var hud: TutorialHud
var done: Array[bool] = []
var current: int = 0 ## this peer's local step, 0 based; STEP_IDS.size() = finished

var _objectives: Objectives
var _start_pos: Vector3 = Vector3.ZERO
var _have_start: bool = false
var _stuck: float = 0.0 ## seconds on this step without getting closer to the waypoint (the rescue ladder's clock)
var _best_dist: float = -1.0
var _rescue_tier: int = 0
var _trail: MeshInstance3D = null
var _sprint_goal_s: float = 0.0 ## seconds the sprint goal line has been on this screen (reported to the host once, for the boom gate)
var _sprint_goal_sent: bool = false
var _help_held_s: float = 0.0
var _route_until: float = -1.0 ## _clock time the manual route trail hides again
var _sprint_s: float = 0.0 ## seconds of real sprinting in a row during the sprint step
var _sprinted: bool = false ## latched once _sprint_s reached SPRINT_DONE_S in the sprint step
var _sprint_assist: bool = false ## rescue tier 3: the step counts without a sprint (nobody is stuck)
var _getaway_seen: bool = false
var _hint_key: String = ""
var _hint_done_at: float = -1.0
var _hinted_done: Dictionary = {} ## hint key -> true: a chip that was ticked never comes back
var _clock: float = 0.0
var _help_clock: float = 0.0
var _last_room: String = "carpark"


func _ready() -> void:
	done.resize(STEP_IDS.size())
	done.fill(false)
	hud = TutorialHud.new()
	hud.name = "TutorialHud"
	add_child(hud)
	_objectives = level.objectives
	Game.phase_changed.connect(_on_phase)
	_enter_step.call_deferred()


## Host, every Level00 tick: BUDDY comes to a pair that cannot find a partner for the fusion.
func host_tick(dt: float) -> void:
	if level.flag("vent") and not level.flag("buzzer") and not level.flag("buddy_active"):
		_help_clock += dt
		if _help_clock >= BUDDY_HELP_AFTER:
			level.set_flag("buddy_summoned")
	else:
		_help_clock = 0.0


func _process(delta: float) -> void:
	_clock += delta
	var me: Player = level.comms.local_player() if level.comms != null else null
	if me == null or _objectives == null:
		return
	if not _have_start:
		_have_start = true
		_start_pos = me.global_position
	_track_sprint(me, delta)
	var before: int = current
	_advance(me)
	if current != before:
		_enter_step()
	_drive(me)
	_rescue(me, delta)
	_track_sprint_goal_seen(me, delta)
	if feed_help_hold(InputMap.has_action(&"help_route") and Input.is_action_pressed(&"help_route"), delta):
		_route_until = _clock + HELP_ROUTE_SHOW_S
		_show_trail(me) # same gold trail as rescue tier 3, but nothing is waived
		Log.event("help_route", {"peer": me.peer_id, "step": STEP_IDS[current] if current < STEP_IDS.size() else ""})
	elif _route_until >= 0.0 and _clock >= _route_until and _rescue_tier < 3:
		_route_until = -1.0
		_clear_trail()


## Hold-H bookkeeping: true once on the frame the key has been held HELP_ROUTE_HOLD_S (it must be released and held again for the next).
func feed_help_hold(pressed: bool, delta: float) -> bool:
	if not pressed:
		_help_held_s = 0.0
		return false
	var before: float = _help_held_s
	_help_held_s += delta
	return before < HELP_ROUTE_HOLD_S and _help_held_s >= HELP_ROUTE_HOLD_S


func help_route_active() -> bool:
	return _route_until >= 0.0 and _clock < _route_until


## While this hero's goal line is "sprint through the boom gate", count how long it has been on screen; after
## SPRINT_GOAL_SEEN_S tell the host once (its boom gate waits for that before starting the open window).
func _track_sprint_goal_seen(me: Player, delta: float) -> void:
	if _sprint_goal_sent:
		return
	if current == SPRINT_STEP and not _through_gate(me.global_position):
		_sprint_goal_s += delta
		if _sprint_goal_s >= Level00.SPRINT_GOAL_SEEN_S:
			_sprint_goal_sent = true
			level.note_sprint_goal_seen.rpc_id(1, me.peer_id)
	else:
		_sprint_goal_s = 0.0


# --- progress (local) ----------------------------------------------------------------

## Latches every step this player has finished; the current step is the one after the furthest done.
func _advance(me: Player) -> void:
	for i: int in STEP_IDS.size():
		if i > SPRINT_STEP and not done[SPRINT_STEP]:
			break # nothing after the sprint lesson counts until it has been done (or the rescue ladder waived it)
		if not done[i] and _check(STEP_IDS[i], me):
			done[i] = true
			Log.event("tutorial_step", {"n": i + 1, "id": STEP_IDS[i], "peer": me.peer_id})
	var next: int = 0
	for i: int in STEP_IDS.size():
		if done[i]:
			next = i + 1
	current = next


func _check(id: String, me: Player) -> bool:
	var pos: Vector3 = me.global_position
	match id:
		"walk":
			return Vector2(pos.x - _start_pos.x, pos.z - _start_pos.z).length() >= WALK_DONE_M
		"jump":
			var bar: Node3D = level.get_node_or_null("Nav/Props/Barrier_0") as Node3D
			return bar != null and pos.x < bar.global_position.x - 1.0
		"sprint":
			return _through_gate(pos) and (_sprinted or _sprint_assist)
		"badge":
			return pos.z < Level00.CARPARK_Z - 0.5 or level.flag("badge:%d" % me.peer_id)
		"sneak":
			return _in_room("lab", pos) or level.flag("vent")
		"sample_vent":
			return level.flag("vent")
		"fusion":
			return level.flag("buzzer")
		"mug_getaway":
			return Game.phase == Game.Phase.WON
	return false


func _through_gate(pos: Vector3) -> bool:
	var gate: Node3D = level.get_node_or_null("Gates/Gate_boom_gate") as Node3D
	return gate != null and (pos.x < gate.global_position.x - 1.0 or pos.z < Level00.CARPARK_Z - 0.5)


## Real sprinting only: ground speed above SPRINT_SPEED_MIN, counted in a row during the sprint step.
func _track_sprint(me: Player, delta: float) -> void:
	if current != SPRINT_STEP or _sprinted:
		return
	var speed: float = Vector2(me.velocity.x, me.velocity.z).length()
	if speed >= SPRINT_SPEED_MIN and me.is_on_floor():
		_sprint_s += delta
		if _sprint_s >= SPRINT_DONE_S:
			_sprinted = true
	else:
		_sprint_s = 0.0


## The Sample Lab and the vent slot just south of it (the vent button sits outside the lab's rect).
func _near_lab(pos: Vector3) -> bool:
	return pos.y < 4.0 and Rect2(33.0, 1.0, 16.0, 15.0).has_point(Vector2(pos.x, pos.z))


func _in_room(room_id: String, pos: Vector3) -> bool:
	return pos.y < 4.0 and level.room_rect(room_id).has_point(Vector2(pos.x, pos.z))


# --- what the player is told ----------------------------------------------------------

func _enter_step() -> void:
	_reset_rescue()
	_sprint_s = 0.0
	if current >= STEP_IDS.size():
		return
	hud.say("Brenda", BRENDA[current])
	if STEP_IDS[current] == "fusion" and level.flag("buddy_active"):
		hud.aside(ASIDES["buddy"][0], ASIDES["buddy"][1])


## Every frame: the goal line, its waypoint target and the single hint chip for the current step.
func _drive(me: Player) -> void:
	var id: String = STEP_IDS[current] if current < STEP_IDS.size() else ""
	var line: String = ""
	var target: Node3D = null
	var hint_action: StringName = &""
	var hint_words: String = ""
	var pos: Vector3 = me.global_position
	match id:
		"walk":
			line = "Reach the STAFF door"
			# the waypoint is the first thing on the way (the barrier): the straight line to the far door cuts the corner of the
			# car park, past the barrier and the boom gate lane
			target = level.get_node_or_null("Nav/Props/Barrier_0") as Node3D
			hint_action = &"move_forward"
			hint_words = "MOVE"
		"jump":
			line = "Hop the barrier"
			target = level.get_node_or_null("Nav/Props/Barrier_0") as Node3D
			if target != null and pos.distance_to(target.global_position) < HINT_NEAR_BARRIER:
				hint_action = &"jump"
				hint_words = "JUMP"
		"sprint":
			if _through_gate(pos): # through without a real sprint (the gate gave up on a jogger): the lesson is still open
				line = "Sprint to the STAFF door"
				target = level.get_node_or_null("BadgeReader") as Node3D
			else:
				line = "Sprint through the boom gate"
				target = level.get_node_or_null("Gates/Gate_boom_gate") as Node3D
			hint_action = &"sprint"
			hint_words = "HOLD TO SPRINT"
		"badge":
			line = "Badge in at the door"
			target = level.get_node_or_null("BadgeReader") as Node3D
			if target != null and pos.distance_to(target.global_position) < HINT_NEAR_BADGE:
				hint_action = &"interact"
				hint_words = "HOLD TO SCAN"
		"sneak":
			line = "Slip past Trevor"
			target = _conn(_next_door(pos, SNEAK_CHAIN))
			if _in_room("sneak", pos):
				hint_action = &"crouch"
				hint_words = "CROUCH TO HIDE"
		"sample_vent":
			if _holds(me, &"shrink"):
				line = "Shrink, then use the vent"
				if not _near_lab(pos):
					target = _conn(_next_door(pos, LAB_CHAIN))
				elif me.body_scale > 0.6: # still full size: the mouth of the vent, then its button once small
					target = level.get_node_or_null("VentMouth") as Node3D
				else:
					target = level.marker("vent_button")
				hint_action = &"power_1" if me.power_slots[0] == &"shrink" else &"power_2"
				hint_words = "SHRINK"
			else:
				line = "Take a free SHRINK sample"
				target = level.get_node_or_null("Dispenser_shrink") as Node3D
				if not _near_lab(pos):
					target = _conn(_next_door(pos, LAB_CHAIN))
				if target != null and pos.distance_to(target.global_position) < HINT_NEAR_BADGE:
					hint_action = &"interact"
					hint_words = "TAKE SAMPLE"
		"fusion":
			var has_sample: bool = _holds(me, &"shrink") or _holds(me, &"stretch")
			var with_buddy: bool = level.solo() or level.flag("buddy_active")
			if not has_sample:
				line = "Take a free sample first"
				target = level.get_node_or_null("Dispenser_stretch") as Node3D
			elif with_buddy:
				line = "High-five BUDDY"
				target = level.buddy
			elif not (_holds(me, &"shrink") and _holds(me, &"stretch")):
				# the Pocket Rocket needs SHRINK + STRETCH between the two partners: say who needs what
				var missing: StringName = &"stretch" if _holds(me, &"shrink") else &"shrink"
				line = "Take a %s sample too: the fusion needs SHRINK + STRETCH" % String(missing).to_upper()
				target = level.get_node_or_null("Dispenser_%s" % missing) as Node3D
			else:
				line = "High-five a teammate (SHRINK + STRETCH)"
				target = level.marker("rocket_pad")
			if has_sample and (with_buddy or (_holds(me, &"shrink") and _holds(me, &"stretch"))):
				hint_action = &"high_five"
				hint_words = "HIGH-FIVE A PARTNER"
		"mug_getaway":
			var prize: VaultPrize = level.prize
			if Game.phase == Game.Phase.GETAWAY:
				line = "Get out before the roof comes down"
				target = _exit_target()
			elif Game.phase == Game.Phase.WON:
				line = "Orientation complete!"
			else:
				line = "Grab the boss's MUG"
				var door: String = "mug" if pos.y > 4.0 else _next_door(pos, MUG_CHAIN)
				target = prize if door == "mug" else _conn(door) # up the stairs the waypoint is the Mug itself
				if pos.y > 4.0 and prize != null and pos.distance_to(prize.global_position) < HINT_NEAR_BADGE:
					hint_action = &"interact"
					hint_words = "TAKE THE MUG"
		_:
			line = "Orientation complete!"
	if Game.phase == Game.Phase.WON:
		line = "Orientation complete!"
		target = null
		hint_action = &""
	_objectives.set_primary(line, target)
	_drive_hint(hint_action, hint_words, id)


func _drive_hint(action: StringName, words: String, step_id: String) -> void:
	var key: String = "%s:%s" % [step_id, action]
	if action == &"" or _hinted_done.has(key):
		if _hint_key != "" and _hint_done_at < 0.0:
			_hint_key = ""
			_objectives.clear_hint()
		elif _hint_key != "" and _clock >= _hint_done_at:
			_hint_key = ""
			_hint_done_at = -1.0
			_objectives.clear_hint()
		return
	if _hint_key != key:
		_hint_key = key
		_hint_done_at = -1.0
		_objectives.hint(action, words)
	var pressed: bool = InputMap.has_action(action) and (Input.is_action_just_pressed(action)
		or (HELD_HINTS.has(action) and Input.is_action_pressed(action)))
	if action == &"sprint":
		pressed = _sprinted # the key alone proves nothing (crouched, frozen, carrying): the chip ticks on real speed
	if _hint_done_at < 0.0 and pressed:
		_hint_done_at = _clock + HINT_DONE_LINGER
		_hinted_done[key] = true
		_objectives.finish_hint()


# --- lost-player rescue ladder ----------------------------------------------------------

func _reset_rescue() -> void:
	_stuck = 0.0
	_best_dist = -1.0
	_set_tier(0)


## Per player, per step: no progress (step unchanged and not 3 m closer to the waypoint) for 10 / 25 / 45 s climbs the ladder.
func _rescue(me: Player, delta: float) -> void:
	if current >= STEP_IDS.size() or Game.phase == Game.Phase.WON:
		_set_tier(0)
		return
	var tgt: Node3D = _objectives.primary_target
	if tgt != null and is_instance_valid(tgt):
		var d: float = Vector3(tgt.global_position.x - me.global_position.x, 0.0, tgt.global_position.z - me.global_position.z).length()
		if _best_dist < 0.0 or d < _best_dist - PROGRESS_M:
			_best_dist = d
			_stuck = 0.0
			_set_tier(0)
	_stuck += delta
	if _stuck >= RESCUE_ROUTE:
		_set_tier(3)
	elif _stuck >= RESCUE_PLAIN:
		_set_tier(2)
	elif _stuck >= RESCUE_NUDGE:
		_set_tier(1)


func _set_tier(tier: int) -> void:
	if tier == _rescue_tier:
		return
	var up: bool = tier > _rescue_tier
	_rescue_tier = tier
	_objectives.set_rescue_tier(tier)
	if tier == 0:
		_clear_trail()
		return
	if not up:
		return
	var id: String = STEP_IDS[current] if current < STEP_IDS.size() else ""
	if tier == 1:
		for k: String in _hinted_done.keys(): # a ticked chip for this step comes back
			if k.begins_with(id + ":"):
				_hinted_done.erase(k)
		_hint_key = ""

	elif tier == 2:
		var key: String = id
		if id == "fusion" and not (level.solo() or level.flag("buddy_active")):
			key = "fusion_team"
		hud.aside("Brenda", String(PLAIN.get(key, ASIDES["nudge"][1])) + " Hold H any time to see the route.")
	elif tier == 3:
		if id == "sprint":
			_sprint_assist = true # never block: the lane's gate is up for good by now; the step counts
		_show_trail(level.comms.local_player())


func _show_trail(me: Player) -> void:
	_clear_trail()
	var tgt: Node3D = _objectives.primary_target
	if me == null or tgt == null or DisplayServer.get_name() == "headless":
		return
	var map: RID = me.get_world_3d().navigation_map
	var pts: PackedVector3Array = NavigationServer3D.map_get_path(map, me.global_position, tgt.global_position, true)
	if pts.size() < 2:
		pts = PackedVector3Array([me.global_position, tgt.global_position])
	var im: ImmediateMesh = ImmediateMesh.new()
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i: int in pts.size():
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[mini(i + 1, pts.size() - 1)] if i + 1 < pts.size() else pts[i] + (pts[i] - pts[i - 1])
		var side: Vector3 = (b - a).cross(Vector3.UP).normalized() * 0.22
		im.surface_add_vertex(a + side + Vector3.UP * 0.06)
		im.surface_add_vertex(a - side + Vector3.UP * 0.06)
	im.surface_end()
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.82, 0.2)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_trail = MeshInstance3D.new()
	_trail.mesh = im
	_trail.material_override = mat
	_trail.top_level = true
	level.add_child(_trail)


func _clear_trail() -> void:
	if _trail != null and is_instance_valid(_trail):
		_trail.queue_free()
	_trail = null


func _holds(me: Player, power: StringName) -> bool:
	return me.power_slots.has(power)


func _conn(id: String) -> Node3D:
	return level.get_node_or_null("Markers/Connections/" + id) as Node3D


## The way out is the fire exit (wedged open by the cone, else unlocked by the override). Teammates follow the Mug carrier.
func _exit_target() -> Node3D:
	var carrier: Player = null
	for p: Player in level.players():
		if p.carried_id == VaultPrize.CARRY_ID:
			carrier = p
	var me: Player = level.comms.local_player() if level.comms != null else null
	if carrier != null and carrier != me:
		return carrier
	return _conn(_next_door(me.global_position, FIRE_CHAIN)) if me != null else null


## The door to head for from the room `pos` is in: chain maps room id -> connection marker id. The waypoint always
## points at the next door on the way (never through a wall to something two rooms away).
func _next_door(pos: Vector3, chain: Dictionary) -> String:
	var room: String = "office" if pos.y > 4.0 else _room_at(pos)
	return String(chain.get(room, chain.get("*", "front_door")))


## The ground-floor room `pos` is in; in a doorway (between rects) the room we were last in, so the waypoint never flips back.
func _room_at(pos: Vector3) -> String:
	for r: Dictionary in level.data.get("rooms", []):
		if r.get("floor", "ground") == "ground" and level.room_rect(String(r["id"])).has_point(Vector2(pos.x, pos.z)):
			_last_room = String(r["id"])
			break
	return _last_room


# --- one-off lines, certificate --------------------------------------------------------

## Host: plays a one-off line on every peer.
func aside_all(key: String) -> void:
	_aside.rpc(key)


@rpc("authority", "call_local", "reliable")
func _aside(key: String) -> void:
	var a: Array = ASIDES.get(key, ["Brenda", key])
	hud.aside(String(a[0]), String(a[1]))


func on_flag(_id: String, _value: Variant) -> void:
	pass


## Every peer (Collapse sections fall on every peer): the getaway's scripted beats.
func collapse_event(section: String) -> void:
	if ASIDES.has(section):
		hud.aside(ASIDES[section][0], ASIDES[section][1])


func _on_phase(p: Game.Phase) -> void:
	if p == Game.Phase.GETAWAY:
		_getaway_seen = true
		hud.aside("Brenda", "*party horn*")
	elif p == Game.Phase.WON:
		hud.aside(ASIDES["won"][0], ASIDES["won"][1])
		hud.show_certificate(_names())


func _names() -> Array[String]:
	var out: Array[String] = []
	for p: Player in level.players():
		out.append(misspell(p.display_name))
	return out


## "Certificate of Henchman Orientation": each name spelled slightly wrong (deterministic per name).
static func misspell(n: String) -> String:
	if n.length() < 3:
		return n + "h"
	var i: int = 1 + (n.hash() & 0x7fffffff) % (n.length() - 2)
	var out: String = n.substr(0, i) + n[i + 1] + n[i] + n.substr(i + 2)
	return out if out != n else n.substr(0, i) + n[i] + n.substr(i)
