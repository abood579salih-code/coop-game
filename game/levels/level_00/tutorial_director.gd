class_name TutorialDirector
extends Node
## Walks tutorial_steps[] from the level JSON. Host checks every step each tick (a step is done for the whole team
## when any one hero does it); the current step is the one after the furthest step done, so steps skipped by a
## clever team (the optional cone, a ping nobody needed) never block anyone. Each new step plays Brenda's line once;
## after NUDGE_AFTER seconds stuck she repeats the key hint. One-off lines ("asides") cover the comedy beats.
## All of Brenda's text is placeholder HR-tape copy for the voice/story pass.

const NUDGE_AFTER: float = 25.0

## Placeholder lines (story pass can replace them). Keys are used by Level00 and TutorialComms.
const ASIDES: Dictionary = {
	"intercom_0": ["Intercom", "Agreed."],
	"intercom_1": ["Intercom", "Apology accepted, come in."],
	"intercom_2": ["Intercom", "Don't we all."],
	"intercom_3": ["Intercom", "Over where? Fine. Come in."],
	"pie": ["Brenda", "That was the wrong lever. The pie is a learning experience."],
	"timeout": ["Brenda", "Caught! Please wait in the Time-Out Corner. It is on the honour system."],
	"wrong_pair": ["Brenda", "Wrong samples. That is why we do not high-five."],
	"failure": ["Brenda", "And that is what failure feels like. From the top."],
	"buddy": ["Brenda", "This is BUDDY. BUDDY is a simulated hero. Please do not high-five BUDDY."],
	"t5": ["Brenda", "The ceiling tiles are part of the exercise."],
	"t10": ["Brenda", "The stairs are now a slide. Up is no longer an option."],
	"t15": ["Coach Carl", "Still jogging! Nobody tell me anything!"],
	"t22": ["Brenda", "Reception is sagging. The rope is free. So is everyone in it."],
	"won": ["Brenda", "Congratulations on completing Henchman Orientation. Your certificate is in the post."],
}

var level: Level00
var steps: Array = []
var done: Array[bool] = []
var current: int = 0
var hud: TutorialHud

var _stuck: float = 0.0
var _nudged: bool = false
var _getaway_seen: bool = false


func _ready() -> void:
	steps = level.data.get("tutorial_steps", [])
	done.resize(steps.size())
	done.fill(false)
	hud = TutorialHud.new()
	hud.name = "TutorialHud"
	add_child(hud)
	Game.phase_changed.connect(_on_phase)
	_show_current()


## Host, every Level00 tick.
func host_tick(dt: float) -> void:
	var changed: bool = false
	for i: int in steps.size():
		if not done[i] and _check(String(steps[i]["id"])):
			done[i] = true
			changed = true
			Log.event("tutorial_step", {"n": i + 1, "id": String(steps[i]["id"])})
	var next: int = 0
	for i: int in steps.size():
		if done[i]:
			next = i + 1
	if changed or next != current:
		_stuck = 0.0
		_nudged = false
		_set_state.rpc(_mask(), next)
		return
	_stuck += dt
	if not _nudged and _stuck >= NUDGE_AFTER and current < steps.size():
		_nudged = true
		_nudge.rpc(current)


func _check(id: String) -> bool:
	var ps: Array[Player] = level.players()
	match id:
		"move":
			for p: Player in ps:
				if level.spawn_distance(p) >= 10.0:
					return true
		"plant":
			return level.flag("planted")
		"jump":
			var bar: Node3D = level.get_node_or_null("Nav/Props/Barrier_0") as Node3D
			for p: Player in ps:
				if bar != null and p.global_position.x < bar.global_position.x - 1.0:
					return true
		"sprint":
			return level.flag("boom_up_for_good")
		"quick_chat":
			return level.flag("gate:front_door")
		"stealth":
			return level.anyone_in("trust") != null
		"ping":
			return level.flag("pinged_trevor")
		"split_info":
			return level.flag("gate:d_trust_lab")
		"pickup":
			for p: Player in ps:
				if p.power_slots.has(&"shrink") or p.power_slots.has(&"stretch") or p.power_slots[0] != &"" or p.power_slots[1] != &"":
					return true
		"shrink":
			return level.flag("vent")
		"stretch":
			return level.flag("handle")
		"fusion":
			return level.flag("buzzer")
		"doodle":
			return level.flag("doug_away")
		"swap":
			return level.flag("art")
		"grow":
			return level.flag("shutter_lifted")
		"phase":
			return level.anyone_in("stairwell") != null
		"prize":
			return _getaway_seen
		"getaway":
			return Game.phase == Game.Phase.WON
	return false


func _mask() -> int:
	var m: int = 0
	for i: int in done.size():
		if done[i]:
			m |= 1 << i
	return m


func sync_to(peer_id: int) -> void:
	_set_state.rpc_id(peer_id, _mask(), current)


@rpc("authority", "call_local", "reliable")
func _set_state(mask: int, cur: int) -> void:
	for i: int in done.size():
		done[i] = (mask & (1 << i)) != 0
	var fresh: bool = cur != current
	current = cur
	if fresh:
		_show_current()
	hud.set_progress(done.count(true), steps.size())


@rpc("authority", "call_local", "reliable")
func _nudge(idx: int) -> void:
	if idx < steps.size():
		hud.aside("Brenda", "Still there? %s." % String(steps[idx].get("input", "")))


func _show_current() -> void:
	if hud == null:
		return
	if current >= steps.size():
		hud.show_step(steps.size(), steps.size(), "Orientation complete", "", "")
		return
	var s: Dictionary = steps[current]
	var line: String = String(s.get("brenda", ""))
	if level.solo() and s.has("solo"):
		line += "\n(" + String(s["solo"]) + ")"
	hud.show_step(current + 1, steps.size(), String(s.get("teaches", "")), line, String(s.get("input", "")))
	if String(s.get("id", "")) == "fusion" and level.flag("buddy_active"):
		hud.aside(ASIDES["buddy"][0], ASIDES["buddy"][1])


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
