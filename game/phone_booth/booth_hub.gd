class_name BoothHub
extends Node
## Wires the Phone Booth into a level: owns the session, its UI and the BoothLoadout (all with fixed names so node paths match
## on every peer), opens the booth on the host when a hero uses the booth prop, mutes the local hero while the overlay is up,
## and applies the results on every peer. One visit per run. Create with BoothHub.attach(level) on every peer before Net.join.
##
## Host-authoritative: only `host_try_open` (called by PhoneBoothSite.interact, host only) starts a visit; the session validates
## every pick; the results come back on every peer through the session's own `closed` signal.

signal visit_started
signal visit_finished(results: Array)

const NAME: String = "PhoneBoothHub"
const REFUSE_ALARM: String = "The phone is busy. (Alarm!)"
const REFUSE_PHASE: String = "Out of order right now."
const REFUSE_USED: String = "Out of order. Someone ate the coin."
const REFUSE_DOWN: String = "Hero, you are lying down."

var session: PhoneBoothSession
var ui: PhoneBoothUI
var loadout: BoothLoadout
var used: bool = false ## one visit per run (replicated through the session's open/closed on every peer)
var seconds: float = PhoneBoothSession.DEFAULT_SECONDS

var _saved: Dictionary = {} ## local player's real InputSource while muted
var _saved_mouse: Input.MouseMode = Input.MOUSE_MODE_CAPTURED


static func attach(level: Node) -> BoothHub:
	var hub: BoothHub = BoothHub.new()
	hub.name = NAME
	level.add_child(hub)
	return hub


static func of(tree: SceneTree) -> BoothHub:
	var scene: Node = tree.current_scene if tree != null else null
	return scene.get_node_or_null(NAME) as BoothHub if scene != null else null


func _ready() -> void:
	session = PhoneBoothSession.new()
	session.name = "PhoneBoothSession"
	add_child(session)
	loadout = BoothLoadout.new()
	loadout.name = "BoothLoadout"
	add_child(loadout)
	ui = PhoneBoothUI.new()
	ui.name = "PhoneBoothUI"
	add_child(ui)
	ui.bind(session)
	session.opened.connect(_on_opened)
	session.closed.connect(_on_closed)
	if Net.is_online:
		Net.player_joined.connect(_on_player_joined)
	if Log.enabled:
		_install_test_helpers()


## Why the booth cannot be used right now ("" = fine). Host side, also used for the prompt text.
func refusal(player: Node3D) -> String:
	if used or session.is_open:
		return REFUSE_USED
	if Game.phase != Game.Phase.CAPER:
		return REFUSE_PHASE
	if Game.alarm_level > 0:
		return REFUSE_ALARM
	var p: Player = player as Player
	if p != null and (p.knocked_out or p.caged):
		return REFUSE_DOWN
	return ""


## Host only. Opens the booth for every hero in the level. Returns "" on success or the refusal text.
func host_try_open(player: Node3D, rng_seed: int = -1, force: bool = false) -> String:
	if Net.is_online and not multiplayer.is_server():
		return "host only"
	var why: String = refusal(player) if not force else ("" if not (used or session.is_open) else REFUSE_USED)
	if why != "":
		return why
	used = true
	var stats: Dictionary = {}
	var rs: RunStats = RunStats.of(get_tree())
	if rs != null:
		stats = rs.snapshot()
	var peers: Array = []
	var juice: Dictionary = {}
	var owned: Dictionary = {}
	var powers: Dictionary = {}
	for n: Node in get_tree().get_nodes_in_group(&"players"):
		var p: Player = n as Player
		if p == null:
			continue
		peers.append(p.peer_id)
		var held: Dictionary = {}
		for pid: StringName in p.power_slots:
			if pid != &"":
				held[String(pid)] = loadout.level_of(p.peer_id, String(pid))
		powers[p.peer_id] = held
		juice[p.peer_id] = BoothLoadout.start_juice(stats.get(str(p.peer_id), stats.get(p.peer_id, {})) as Dictionary, loadout.perk_of(p.peer_id))
		if Log.enabled:
			juice[p.peer_id] += Cli.get_int("booth-juice", 0) # test helper: enough Juice to also take a cursed power
	Log.event("booth_open", {"by": (player as Player).peer_id if player is Player else 0, "peers": peers.size()})
	session.open(peers, rng_seed if rng_seed >= 0 else Cli.get_int("run-seed", randi()), {"juice": juice, "owned": owned, "powers": powers, "seconds": seconds})
	visit_started.emit()
	return ""


func _on_opened() -> void:
	used = true
	Log.event("booth_opened", {"offers": session.offers.size()})
	var me: Player = _local_player()
	if me == null or me.knocked_out or _saved.has(me):
		return
	_saved[me] = me.input_source
	me.input_source = MutedInput.new(me.input_source)
	(_saved[me] as InputSource).set_process_input(false)
	_saved_mouse = Input.mouse_mode
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _on_closed(results: Array) -> void:
	for me: Variant in _saved.keys():
		if is_instance_valid(me):
			(me as Player).input_source = _saved[me]
			(_saved[me] as InputSource).set_process_input(true)
	_saved.clear()
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = _saved_mouse
	loadout.apply_results(results)
	_apply_swaps(results)
	visit_finished.emit(results)


## Host only: heroes who named each other trade power slots (power_slots replicates from the host). Levels and curses
## were already traded inside the results, so every peer's loadout agrees.
func _apply_swaps(results: Array) -> void:
	if Net.is_online and not multiplayer.is_server():
		return
	for r: Variant in results:
		var a_id: int = int((r as Dictionary)["peer_id"])
		var b_id: int = int((r as Dictionary).get("swapped_with", 0))
		if b_id <= a_id:
			continue
		var pa: Player = _player_of(a_id)
		var pb: Player = _player_of(b_id)
		if pa == null or pb == null:
			continue
		var sa: Array[StringName] = pa.power_slots.duplicate()
		pa.power_slots = pb.power_slots.duplicate()
		pb.power_slots = sa
		Log.event("booth_swap", {"a": a_id, "b": b_id, "a_slots": pa.power_slots.map(func(x: StringName) -> String: return String(x)),
			"b_slots": pb.power_slots.map(func(x: StringName) -> String: return String(x))})


func _player_of(peer: int) -> Player:
	for n: Node in get_tree().get_nodes_in_group(&"players"):
		var p: Player = n as Player
		if p != null and p.peer_id == peer:
			return p
	return null


func _local_player() -> Player:
	for n: Node in get_tree().get_nodes_in_group(&"players"):
		var p: Player = n as Player
		if p != null and p.is_multiplayer_authority():
			return p
	return null


# --- late joiners ---------------------------------------------------------------

func _on_player_joined(peer: int, _info: Dictionary = {}) -> void:
	if multiplayer.is_server() and peer != 1 and not loadout.entries.is_empty():
		_rpc_sync.rpc_id(peer, loadout.snapshot())


@rpc("authority", "call_remote", "reliable")
func _rpc_sync(results: Array) -> void:
	used = true
	loadout.apply_results(results)


# --- test helpers (only with --test-log) ---------------------------------------------
## --booth-at=SECONDS: the host opens the booth at that time, rules ignored. --booth-auto: every peer plays its own hand:
## picks card (peer id mod 3), levels its first power (Juice permitting), takes the cursed variant of its second, then locks in.

func _install_test_helpers() -> void:
	if Cli.has("booth-at") and (not Net.is_online or multiplayer.is_server()):
		get_tree().create_timer(float(Cli.get_value("booth-at", "5.0"))).timeout.connect(func() -> void:
			var why: String = host_try_open(null, 7, true)
			Log.event("booth_test_open", {"why": why}))
	if Cli.has("booth-auto"):
		session.opened.connect(func() -> void:
			await get_tree().create_timer(0.4).timeout
			var me: int = session.local_peer()
			session.request_pick(me % 3)
			var lv: Array = (session.state_of(me).get("levels", {}) as Dictionary).keys()
			lv.sort()
			if lv.size() > 0:
				session.request_level_power(String(lv[0]))
			if Cli.has("booth-swap"): # offer to swap with the lowest other peer id (both sides do the same, so it is mutual)
				var others: Array = session.peers().filter(func(x: Variant) -> bool: return int(x) != me)
				if not others.is_empty():
					session.request_swap(int(others[0]))
			if lv.size() > 1 and Cli.has("booth-curse"):
				session.request_take_cursed(String(lv[1]))
			await get_tree().create_timer(0.3).timeout
			session.request_confirm())
