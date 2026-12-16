class_name Objectives
extends Node
## Shared objective contract (docs/UX_DIRECTION.md section 7). Stream B (onboarding) writes objectives;
## stream A (HUD) reads and draws them. One instance per level, found via Objectives.of(tree).
## Local-only presentation state: each peer derives the same objectives from replicated game state.

signal changed
signal hint_changed

var primary_text: String = ""
var primary_target: Node3D = null
## id -> {"text": String, "done": bool}
var optional: Dictionary = {}
var hint_action: StringName = &""
var hint_words: String = ""


static func of(tree: SceneTree) -> Objectives:
	return tree.get_first_node_in_group(&"objectives") as Objectives


func _ready() -> void:
	add_to_group(&"objectives")


func set_primary(text: String, target: Node3D = null) -> void:
	primary_text = text
	primary_target = target
	changed.emit()


func set_optional(id: String, text: String, done: bool) -> void:
	optional[id] = {"text": text, "done": done}
	changed.emit()


func hint(action: StringName, words: String) -> void:
	hint_action = action
	hint_words = words
	hint_changed.emit()
