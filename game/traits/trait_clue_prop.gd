class_name TraitClueProp
extends Node3D
## Drop-in marker for a clue prop/sound in a level. Level code spawns it ONLY when its trait is rolled (see README), then
## calls `notice(peer_id)` when a player gets close / interacts / hears it; it reports the clue once per prop.
## Put it as a parent of the prop mesh or sound so `notice` can be triggered from the prop's own Area3D signal.

@export var trait_id: StringName = &""
@export var clue_id: StringName = &""
@export var journal_path: NodePath = ^"/root/Main/JournalState" ## adjust to wherever the level adds JournalState

var reported: bool = false


## Host side. Safe to call repeatedly. `journal` can be passed to skip the path lookup.
func notice(peer_id: int = 1, journal: JournalState = null) -> void:
	if reported:
		return
	var j: JournalState = journal if journal != null else get_node_or_null(journal_path) as JournalState
	if j == null:
		return
	reported = true
	j.report_clue(trait_id, clue_id, peer_id)
