class_name RunStats
extends Node
## Per-peer counters for one run. Host-authoritative: add/set_max do nothing on a client (clients call `report` instead).
## Keys are stat names (see STAT_NAMES); values are floats. Create ONE per run on the level root, named "RunStats"
## (the name matters: the any_peer `report` RPC is addressed by node path).

## Every stat the awards data knows about. Unknown names are accepted by add/set_max but ignored by `report`.
const STAT_NAMES: Array[StringName] = [
	&"prize_dropped", &"prize_carry_s", &"falls", &"fusions_ok", &"fusions_failed", &"times_spotted", &"times_caught",
	&"revives_given", &"big_guy_legs_s", &"big_guy_head_s", &"big_guy_arms_s", &"big_guy_hat_s", &"suit_collapses",
	&"powers_used", &"doodles", &"distance_m", &"alarm_raised", &"mime_tipped", &"extracted", &"longest_unseen_s",
	&"monologue_saves", &"pet_time_s",
]
const MAX_REPORT_AMOUNT: float = 100.0 ## clamp for client reports so one bad client cannot swamp a stat

const GROUP: StringName = &"run_stats"

var _stats: Dictionary = {} ## peer_id (int) -> {StringName: float}


func _ready() -> void:
	add_to_group(GROUP)


## The level's RunStats, or null when this scene has none (most labs). Lets Player / powers count a stat without a reference.
static func of(tree: SceneTree) -> RunStats:
	if tree == null:
		return null
	return tree.get_first_node_in_group(GROUP) as RunStats


## Host (or offline) only. Adds `amount` to `stat` for `peer_id`.
func add(peer_id: int, stat: StringName, amount: float = 1.0) -> void:
	if not _may_write():
		return
	var d: Dictionary = _peer(peer_id)
	d[stat] = float(d.get(stat, 0.0)) + amount


## Host (or offline) only. Keeps the largest value ever seen (for streaks like longest_unseen_s).
func set_max(peer_id: int, stat: StringName, value: float) -> void:
	if not _may_write():
		return
	var d: Dictionary = _peer(peer_id)
	d[stat] = maxf(float(d.get(stat, 0.0)), value)


func get_stat(peer_id: int, stat: StringName) -> float:
	return float((_stats.get(peer_id, {}) as Dictionary).get(stat, 0.0))


## Makes sure a peer appears in the snapshot even with no events (so they still get a participation award).
func register_peer(peer_id: int) -> void:
	if _may_write():
		_peer(peer_id)


## {peer_id: {"stat_name": float}} with String keys, safe to JSON-encode or send over an RPC.
func snapshot() -> Dictionary:
	var out: Dictionary = {}
	for peer: int in _stats:
		var d: Dictionary = {}
		for stat: StringName in _stats[peer]:
			d[String(stat)] = float(_stats[peer][stat])
		out[peer] = d
	return out


func reset() -> void:
	_stats.clear()


## Any peer: "I did this, count it" (e.g. doodles, a client-side stat). Counted for the sender, only for known stats.
@rpc("any_peer", "call_local", "reliable")
func report(stat: StringName, amount: float = 1.0) -> void:
	if not multiplayer.is_server() or not STAT_NAMES.has(stat):
		return
	var sender: int = multiplayer.get_remote_sender_id()
	add(1 if sender == 0 else sender, stat, clampf(amount, 0.0, MAX_REPORT_AMOUNT))


func _may_write() -> bool:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree ## Net is looked up by name so this compiles without autoloads (unit tests)
	var net: Node = null if tree == null else tree.root.get_node_or_null("Net")
	return net == null or not bool(net.get("is_online")) or multiplayer.is_server()


func _peer(peer_id: int) -> Dictionary:
	if not _stats.has(peer_id):
		_stats[peer_id] = {}
	return _stats[peer_id]
