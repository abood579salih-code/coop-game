class_name RunStatsWatcher
extends Node
## Optional. Attach to a level root (host only) and it feeds a RunStats from things it can observe without touching other code:
##   Game.phase_changed (WON -> extracted for every upright player), Game.alarm_level_changed (not attributable: hook),
##   Player.landed (hard landing -> falls), Player.carried_id (prize_carry_s, prize_dropped), positions (distance_m,
##   longest_unseen_s), any node with player_spotted / player_caught signals (GuardManager -> times_spotted / times_caught),
##   any node with `roles` + `occupants_changed` (BigGuy -> big_guy_*_s).
## NOT observable (use the one-line hooks in README.md): fusions_ok, fusions_failed, revives_given, suit_collapses,
##   powers_used, doodles, alarm_raised, mime_tipped, monologue_saves, pet_time_s.
## Usage:  var w := RunStatsWatcher.new(); level_root.add_child(w); w.attach(run_stats)

const HARD_LANDING_SPEED: float = 11.0 ## m/s downwards; a normal jump lands at about 6-8
const MAX_STEP_M: float = 4.0 ## per frame; bigger jumps are teleports/warps and are not counted as distance
const CARRY_ID: StringName = &"vault_prize"
const PHASE_CAPER: int = 1 ## Game.Phase values, copied so this file compiles without the Game autoload
const PHASE_GETAWAY: int = 2
const PHASE_WON: int = 3

var stats: RunStats
var _last_pos: Dictionary = {} ## peer -> Vector3
var _unseen: Dictionary = {} ## peer -> seconds since last spotted
var _carrying: Dictionary = {} ## peer -> bool
var _wired: Dictionary = {} ## instance id -> true
var _scan_left: float = 0.0
var _bigguy: Node


func attach(run_stats: RunStats) -> void:
	stats = run_stats
	var game: Node = get_node_or_null("/root/Game")
	if game != null:
		game.connect("phase_changed", _on_phase)


func _process(delta: float) -> void:
	if stats == null or not _is_host():
		return
	_scan_left -= delta
	if _scan_left <= 0.0:
		_scan_left = 1.0
		_rescan()
	var game: Node = get_node_or_null("/root/Game")
	var counting: bool = game != null and int(game.get("phase")) in [PHASE_CAPER, PHASE_GETAWAY]
	for n: Node in get_tree().get_nodes_in_group(&"players"):
		var p: Player = n as Player
		if p == null:
			continue
		stats.register_peer(p.peer_id)
		if not counting:
			_last_pos[p.peer_id] = p.global_position
			continue
		var prev: Vector3 = _last_pos.get(p.peer_id, p.global_position)
		var step: float = Vector2(p.global_position.x - prev.x, p.global_position.z - prev.z).length()
		if step < MAX_STEP_M:
			stats.add(p.peer_id, &"distance_m", step)
		_last_pos[p.peer_id] = p.global_position
		_unseen[p.peer_id] = float(_unseen.get(p.peer_id, 0.0)) + delta
		stats.set_max(p.peer_id, &"longest_unseen_s", float(_unseen[p.peer_id]))
		var holding: bool = p.carried_id == CARRY_ID
		if holding:
			stats.add(p.peer_id, &"prize_carry_s", delta)
		elif bool(_carrying.get(p.peer_id, false)):
			stats.add(p.peer_id, &"prize_dropped")
		_carrying[p.peer_id] = holding
	_tick_big_guy(delta)


func _is_host() -> bool:
	var net: Node = get_node_or_null("/root/Net")
	return net == null or not bool(net.get("is_online")) or multiplayer.is_server()


func _on_phase(phase: int) -> void:
	if stats == null or not _is_host():
		return
	if phase == PHASE_WON:
		for n: Node in get_tree().get_nodes_in_group(&"players"):
			var p: Player = n as Player
			if p != null and not p.knocked_out:
				stats.add(p.peer_id, &"extracted")


func _rescan() -> void:
	for n: Node in get_tree().get_nodes_in_group(&"players"):
		var p: Player = n as Player
		if p != null and not _wired.has(p.get_instance_id()):
			_wired[p.get_instance_id()] = true
			p.landed.connect(_on_landed.bind(p))
	_find_signals(get_tree().current_scene if get_tree().current_scene != null else get_parent())


func _find_signals(node: Node) -> void:
	if node == null:
		return
	if node.has_signal("player_spotted") and not _wired.has(node.get_instance_id()):
		_wired[node.get_instance_id()] = true
		node.connect("player_spotted", _on_spotted)
		node.connect("player_caught", _on_caught)
	if node.has_signal("occupants_changed") and "roles" in node:
		_bigguy = node
	for c: Node in node.get_children():
		_find_signals(c)


func _on_landed(fall_speed: float, p: Player) -> void:
	if absf(fall_speed) >= HARD_LANDING_SPEED and stats != null and _is_host():
		stats.add(p.peer_id, &"falls")


func _on_spotted(_guard_id: Variant, peer_id: int) -> void:
	if stats != null:
		stats.add(peer_id, &"times_spotted")
		_unseen[peer_id] = 0.0


func _on_caught(_guard_id: Variant, peer_id: int) -> void:
	if stats != null:
		stats.add(peer_id, &"times_caught")


func _tick_big_guy(delta: float) -> void:
	if _bigguy == null or not is_instance_valid(_bigguy):
		return
	var roles: Dictionary = _bigguy.get("roles")
	for peer: int in roles:
		for role: StringName in roles[peer]:
			var stat: StringName = StringName("big_guy_%s_s" % role)
			if RunStats.STAT_NAMES.has(stat):
				stats.add(peer, stat, delta)
