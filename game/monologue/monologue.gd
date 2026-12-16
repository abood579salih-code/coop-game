class_name Monologue
extends Node
## THE MONOLOGUE. A caught hero is "on stage" while the villain rants; flattery keeps him talking.
## Host-authoritative: the host owns the Patience meter and validates picks (the caught player's client sends
## them by RPC); every peer receives state by RPC and shows MonologueStage (caught hero) or MonologueStrip (others).
## Offline (no peer) everything runs locally through the same RPCs, so the preview and tests need no special case.
## See README.md for the hooks the main thread needs to wire (start on catch, guard distraction, rescue prop).

signal started(peer_id: int, villain_id: String)
signal ended(peer_id: int, reason: String) ## reason: patience | rescued | stopped | refused | busy
signal distracted_changed(on: bool)
signal refused(peer_id: int)
signal view_changed ## any displayed value changed (UI redraws)
signal picked(kind: int, delta: float) ## a pick resolved (MonologueMeter.Kind), for SFX / pops

enum Phase { IDLE, PICKING, REACT }

const DISTRACT_RADIUS: float = 20.0 ## metres around the stage inside which guards are distracted
const SYNC_INTERVAL: float = 0.2

## Called on the host when the caught hero's monologue fails (patience out, villain immune, or busy):
## func(peer_id: int, reason: String) -> void. Default: knock the hero out (player.knock_out()).
var outcome: Callable = Callable()
var auto_ui: bool = true ## build the stage/strip CanvasLayers ourselves (preview turns this off)
var stage_position: Vector3 = Vector3.INF ## where guards get distracted around; INF = look up the caught player
var rng: RandomNumberGenerator = RandomNumberGenerator.new()

# --- view state (identical on every peer) ---
var active: bool = false
var peer_id: int = 0
var villain_id: String = ""
var villain_name: String = ""
var banner: String = ""
var silent: bool = false
var patience: float = 0.0 ## 0..100
var phase: Phase = Phase.IDLE
var speech: String = ""
var options: Array[String] = []
var round_id: int = 0
var round_left: float = 0.0
var reaction: String = ""
var last_kind: int = -1
var last_slot: int = -1

# --- host state ---
var _meter: MonologueMeter = MonologueMeter.new()
var _villain: Dictionary = {}
var _deck: Array[int] = []
var _speech_idx: int = 0
var _slot_kinds: Array[int] = []
var _slot_looks: Array[bool] = []
var _react_left: float = 0.0
var _sync_left: float = 0.0
var _ui: Node = null


func _ready() -> void:
	rng.randomize()
	var net: Node = get_node_or_null("/root/Net")
	if net != null and net.has_signal("player_joined"):
		net.connect("player_joined", _on_player_joined)


# --- public API ---------------------------------------------------------------------------------

## Host only. Starts a monologue for `peer_id`. `traits` are the villain's rolled traits ("insomniac", "vain").
## Returns true when a monologue began; false when refused (Insomniac), busy, or unknown villain, in which case
## the outcome callback has already been invoked (straight to capture).
func start(p_peer_id: int, p_villain_id: String, traits: Array = []) -> bool:
	if not multiplayer.is_server():
		push_warning("Monologue.start is host-only")
		return false
	var v: Dictionary = MonologueData.villain(p_villain_id)
	if v.is_empty():
		push_warning("Monologue: unknown villain '%s'" % p_villain_id)
		_run_outcome(p_peer_id, "refused")
		return false
	var all_traits: Array = traits.duplicate()
	for t: Variant in v.get("default_traits", []):
		if not all_traits.has(t):
			all_traits.append(t)
	if MonologueData.is_immune(all_traits):
		refused.emit(p_peer_id)
		ended.emit(p_peer_id, "refused")
		_run_outcome(p_peer_id, "refused")
		return false
	if active:
		ended.emit(p_peer_id, "busy")
		_run_outcome(p_peer_id, "busy")
		return false
	_villain = v
	_meter = MonologueMeter.new()
	_meter.looks_multiplier = MonologueData.looks_multiplier(all_traits)
	_deck.clear()
	_speech_idx = 0
	phase = Phase.IDLE
	_net_start.rpc(p_peer_id, p_villain_id, str(v.get("name", "")), str(v.get("banner", v.get("name", ""))),
			bool(v.get("silent", false)), _meter.patience)
	_begin_round()
	return true


## Host only. Ends the monologue now. reason "rescued" and "stopped" do NOT run the outcome (the hero walks free).
func stop(reason: String = "stopped") -> void:
	if not multiplayer.is_server() or not active:
		return
	_finish(reason)


## Host only. A teammate freed the caught hero (call from the rescue prop). Returns true if it ended a monologue.
func rescue(_by_peer: int = 0) -> bool:
	if not multiplayer.is_server() or not active:
		return false
	_finish("rescued")
	return true


## Guards should ignore heroes while this is true (anywhere).
func is_distracted() -> bool:
	return active


## True when a guard standing at `pos` is close enough to the stage to be distracted.
func distracted_near(pos: Vector3) -> bool:
	if not active:
		return false
	var c: Vector3 = _stage_center()
	return c == Vector3.INF or c.distance_to(pos) <= DISTRACT_RADIUS


## Caught player's client: pick option `slot` (0..2). The host validates the sender and the round.
func submit_pick(slot: int) -> void:
	if not active or phase != Phase.PICKING or slot < 0 or slot >= options.size():
		return
	_srv_pick.rpc_id(1, round_id, slot)


## Seconds left in the current pick window (0 outside PICKING).
func pick_fraction() -> float:
	return clampf(round_left / MonologueMeter.CHOICE_TIME, 0.0, 1.0) if phase == Phase.PICKING else 0.0


# --- host loop ---------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if not active:
		return
	if round_left > 0.0:
		round_left = maxf(round_left - delta, 0.0)
	if not multiplayer.is_server():
		return
	if not _meter.tick(delta):
		patience = 0.0
		_finish("patience")
		return
	patience = _meter.patience
	_sync_left -= delta
	if _sync_left <= 0.0:
		_sync_left = SYNC_INTERVAL
		_net_sync.rpc(patience)
	match phase:
		Phase.PICKING:
			if round_left <= 0.0:
				_resolve(-1)
		Phase.REACT:
			_react_left -= delta
			if _react_left <= 0.0:
				_begin_round()


func _begin_round() -> void:
	var sets: Array = _villain.get("choices", [])
	if sets.is_empty():
		_finish("stopped")
		return
	if _deck.is_empty():
		for i: int in sets.size():
			_deck.append(i)
		_deck.shuffle()  # global RNG is fine for ordering; seedable via seed() in tests
	var set_idx: int = _deck.pop_back()
	var cs: Dictionary = sets[set_idx]
	var kinds: Array[int] = [MonologueMeter.Kind.GREAT, MonologueMeter.Kind.OKAY, MonologueMeter.Kind.BAD]
	_shuffle_with_rng(kinds)
	_slot_kinds = kinds
	_slot_looks.clear()
	var texts: Array = []
	for k: int in kinds:
		texts.append(str(cs.get(["great", "okay", "bad"][k], "...")))
		_slot_looks.append(bool(cs.get("looks", false)))
	var lines: Array = _villain.get("speech", [])
	var line: String = str(lines[_speech_idx % lines.size()]) if not lines.is_empty() else ""
	_speech_idx += 1
	_net_round.rpc(round_id + 1, line, texts, MonologueMeter.CHOICE_TIME)


func _shuffle_with_rng(a: Array[int]) -> void:
	for i: int in range(a.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var t: int = a[i]
		a[i] = a[j]
		a[j] = t


## slot -1 = timed out.
func _resolve(slot: int) -> void:
	var kind: int = MonologueMeter.Kind.TIMEOUT if slot < 0 else _slot_kinds[slot]
	var looks: bool = false if slot < 0 else _slot_looks[slot]
	var delta: float = _meter.apply_pick(kind as MonologueMeter.Kind, looks)
	var key: String = ["great", "okay", "bad", "timeout"][kind]
	var pool: Array = (_villain.get("reactions", {}) as Dictionary).get(key, [])
	var line: String = str(pool[rng.randi() % pool.size()]) if not pool.is_empty() else ""
	_react_left = MonologueMeter.REACT_TIME
	_net_result.rpc(round_id, slot, kind, delta, line, _meter.patience)
	if _meter.is_out():
		_finish("patience")


func _finish(reason: String) -> void:
	var pid: int = peer_id
	var pool: Array = _villain.get("finale", [])
	var line: String = ""
	if reason == "patience" and not pool.is_empty():
		line = str(pool[rng.randi() % pool.size()])
	_net_end.rpc(reason, line)
	if reason == "patience":
		_run_outcome(pid, reason)


func _run_outcome(pid: int, reason: String) -> void:
	if outcome.is_valid():
		outcome.call(pid, reason)
	else:
		_default_outcome(pid)


func _default_outcome(pid: int) -> void:
	for n: Node in get_tree().get_nodes_in_group(&"players"):
		if n.has_method("knock_out") and int(n.get("peer_id")) == pid:
			n.call("knock_out")


func _stage_center() -> Vector3:
	if stage_position != Vector3.INF:
		return stage_position
	for n: Node in get_tree().get_nodes_in_group(&"players"):
		var n3: Node3D = n as Node3D
		if n3 != null and int(n.get("peer_id")) == peer_id:
			return n3.global_position
	return Vector3.INF


func _on_player_joined(joined: int, _info: Dictionary) -> void:
	if active and multiplayer.is_server() and joined != 1:
		_net_start.rpc_id(joined, peer_id, villain_id, villain_name, banner, silent, patience)


# --- RPCs (host -> everyone) ---------------------------------------------------------------------

@rpc("authority", "call_local", "reliable")
func _net_start(p_peer: int, p_villain: String, p_name: String, p_banner: String, p_silent: bool, p_patience: float) -> void:
	active = true
	peer_id = p_peer
	villain_id = p_villain
	villain_name = p_name
	banner = p_banner
	silent = p_silent
	patience = p_patience
	phase = Phase.IDLE
	speech = ""
	options = []
	reaction = ""
	last_kind = -1
	round_left = 0.0
	if auto_ui:
		_build_ui()
	started.emit(p_peer, p_villain)
	distracted_changed.emit(true)
	view_changed.emit()


@rpc("authority", "call_local", "reliable")
func _net_round(p_round: int, p_speech: String, p_options: Array, p_time: float) -> void:
	round_id = p_round
	phase = Phase.PICKING
	speech = p_speech
	options.clear()
	for o: Variant in p_options:
		options.append(str(o))
	round_left = p_time
	reaction = ""
	last_kind = -1
	last_slot = -1
	view_changed.emit()


@rpc("authority", "call_local", "reliable")
func _net_result(p_round: int, p_slot: int, p_kind: int, p_delta: float, p_line: String, p_patience: float) -> void:
	if p_round != round_id:
		return
	phase = Phase.REACT
	last_kind = p_kind
	last_slot = p_slot
	reaction = p_line
	patience = p_patience
	round_left = 0.0
	picked.emit(p_kind, p_delta)
	view_changed.emit()


@rpc("authority", "call_local", "unreliable")
func _net_sync(p_patience: float) -> void:
	if not multiplayer.is_server():
		patience = p_patience
		view_changed.emit()


@rpc("authority", "call_local", "reliable")
func _net_end(p_reason: String, p_line: String) -> void:
	if not active:
		return
	var pid: int = peer_id
	active = false
	phase = Phase.IDLE
	if not p_line.is_empty():
		speech = p_line
	options = []
	if p_reason == "patience":
		patience = 0.0
	ended.emit(pid, p_reason)
	distracted_changed.emit(false)
	view_changed.emit()
	if _ui != null:
		var ui: Node = _ui
		_ui = null
		get_tree().create_timer(1.6 if p_reason == "patience" else 0.0).timeout.connect(ui.queue_free)


# --- RPC (caught client -> host) -------------------------------------------------------------------

@rpc("any_peer", "call_local", "reliable")
func _srv_pick(p_round: int, slot: int) -> void:
	if not multiplayer.is_server() or not active or phase != Phase.PICKING or p_round != round_id:
		return
	var sender: int = multiplayer.get_remote_sender_id()
	if sender == 0:
		sender = 1
	if sender != peer_id or slot < 0 or slot >= _slot_kinds.size():
		return
	_resolve(slot)


func _build_ui() -> void:
	if _ui != null:
		_ui.queue_free()
	var local: int = multiplayer.get_unique_id()
	if local == peer_id:
		var st: MonologueStage = MonologueStage.new()
		st.bind(self)
		_ui = st
	else:
		var sp: MonologueStrip = MonologueStrip.new()
		sp.bind(self)
		_ui = sp
	add_child(_ui)
