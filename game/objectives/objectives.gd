class_name Objectives
extends Node
## Shared objective contract (docs/UX_DIRECTION.md section 7). Stream B (onboarding) writes objectives;
## stream A (HUD) reads and draws them. One instance per level, found via Objectives.of(tree).
## Local-only presentation state: each peer derives the same objectives from replicated game state.
##
## Reader API (stream A): primary_text, primary_target (Node3D or null), optional {id: {text, done}}, hint_action,
## hint_words, signals changed / hint_changed / primary_completed(old_text) (fires when the primary text is replaced by
## a different one, so the tracker can play its "done" stamp), hint_done (the chip should tick green).
## Every change also writes Log.event("objective", ...) so tests can follow it without any UI.

signal changed
signal hint_changed
signal primary_completed(old_text: String)
signal hint_done(action: StringName)

var primary_text: String = ""
var primary_target: Node3D = null
## id -> {"text": String, "done": bool}; insertion order = display order
var optional: Dictionary = {}
var hint_action: StringName = &""
var hint_words: String = ""
var hint_is_done: bool = false
## Short word shown under the waypoint distance ("UPSTAIRS", "DOWNSTAIRS", ""): set when the waypoint is routed to a stair.
var primary_note: String = ""
## Lost-player rescue ladder (0 = none, 1 = nudge, 2 = stronger, 3 = route shown): the waypoint pulses from tier 1 on.
var rescue_tier: int = 0


static func of(tree: SceneTree) -> Objectives:
	return tree.get_first_node_in_group(&"objectives") as Objectives


func _ready() -> void:
	add_to_group(&"objectives")


## Replaces the primary line. Same text again only moves the target (no signal spam, no completion stamp).
func set_primary(text: String, target: Node3D = null) -> void:
	var text_changed: bool = text != primary_text
	var old: String = primary_text
	if not text_changed and target == primary_target:
		return
	primary_text = text
	primary_target = target
	if text_changed:
		Log.event("objective", {"primary": text, "target": String(target.name) if target != null else ""})
		if old != "":
			primary_completed.emit(old)
	changed.emit()


## Waypoint note ("UPSTAIRS" and so on). Only a change is announced.
func set_note(note: String) -> void:
	if note == primary_note:
		return
	primary_note = note
	changed.emit()


## Rescue tier 0..3 (see TutorialDirector). Only a change is announced.
func set_rescue_tier(tier: int) -> void:
	if tier == rescue_tier:
		return
	rescue_tier = tier
	Log.event("objective_rescue", {"tier": tier})
	changed.emit()


func set_optional(id: String, text: String, done: bool) -> void:
	var cur: Dictionary = optional.get(id, {})
	if not cur.is_empty() and cur["text"] == text and bool(cur["done"]) == done:
		return
	optional[id] = {"text": text, "done": done}
	Log.event("objective_optional", {"id": id, "text": text, "done": done})
	changed.emit()


func remove_optional(id: String) -> void:
	if optional.erase(id):
		changed.emit()


func clear_optionals() -> void:
	if not optional.is_empty():
		optional.clear()
		changed.emit()


## One hint chip: `action` is the input action name (the HUD draws its real key glyph), `words` is 3 to 5 words.
func hint(action: StringName, words: String) -> void:
	if action == hint_action and words == hint_words and not hint_is_done:
		return
	hint_action = action
	hint_words = words
	hint_is_done = false
	Log.event("objective_hint", {"action": String(action), "words": words})
	hint_changed.emit()


## The hinted action was done: the chip ticks green (the caller clears it a moment later).
func finish_hint() -> void:
	if hint_action == &"" or hint_is_done:
		return
	hint_is_done = true
	hint_done.emit(hint_action)
	hint_changed.emit()


func clear_hint() -> void:
	if hint_action == &"" and hint_words == "":
		return
	hint_action = &""
	hint_words = ""
	hint_is_done = false
	hint_changed.emit()
