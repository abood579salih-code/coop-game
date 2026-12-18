class_name StealthEvents
extends Node
## Host-to-all event lines. Added to the level as a node named "StealthEvents" (same path on every peer), so the RPC resolves.
## Host calls announce(text); every peer, host included, shows it on the EventBanner.

const NODE_NAME: String = "StealthEvents"


func _ready() -> void:
	add_to_group(&"stealth_events")


## Host: show `text` on every peer's banner.
@rpc("authority", "call_local", "reliable")
func announce(text: String, hold: bool = false) -> void:
	EventBanner.post(text, hold)


## Host: drop the held line on every peer.
@rpc("authority", "call_local", "reliable")
func clear_hold() -> void:
	var b: EventBanner = EventBanner.instance()
	if b != null:
		b.clear()


## Host-side helper for world objects: announce through the level's node, or fall back to a local line.
static func say(tree: SceneTree, text: String, hold: bool = false) -> void:
	var n: StealthEvents = tree.get_first_node_in_group(&"stealth_events") as StealthEvents if tree != null else null
	if n != null and n.is_inside_tree() and n.multiplayer.is_server():
		n.announce.rpc(text, hold)
	else:
		EventBanner.post(text, hold)
