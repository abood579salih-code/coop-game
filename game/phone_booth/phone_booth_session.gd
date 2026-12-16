class_name PhoneBoothSession
extends Node
## The Phone Booth checkpoint, host-authoritative. Same node path on every peer (e.g. "PhoneBoothSession").
## Host: open(peers, seed, options). Everyone: request_* (clients RPC the host, host validates, state is broadcast).
## Offline (no Net.is_online) it behaves as a host-only session, which is what tests and the preview use.
##
## Results (signal `closed`, also get_results()), one per peer in peer_id order, plain JSON types:
##   [{peer_id: int, perk_id: String ("" if the table had no perk to offer), power_levels: {power_id: level 1..3},
##     cursed: [power_id, ...], juice_left: int}]
## The session never applies anything; the caller reads the results and applies them.

signal opened
signal state_changed ## any peer's state changed (pick, lock, juice, levels, cursed)
signal closed(results: Array)

const DEFAULT_SECONDS: float = 20.0
const CLOSE_GRACE: float = 0.8 ## once everyone is locked in, linger this long so the ticks are seen

var duration: float = DEFAULT_SECONDS
var close_grace: float = CLOSE_GRACE
var auto_pick_on_timeout: bool = true ## true: the booth picks card 1 for AFK players; false: perk_id ""
var time_left: float = 0.0
var is_open: bool = false
var offers: Dictionary = {} ## peer_id -> Array[String] perk ids
## Public per-peer state, identical on every peer: {pick: int (-1 none), locked: bool, juice: int,
## levels: {power_id: level}, cursed: Array[String], base_levels: {power_id: level}}
var states: Dictionary = {}

var _deck: PerkDeck
var _powers: Dictionary = {}
var _wallets: Dictionary = {} ## host only: peer_id -> JuiceWallet
var _spent_levels: Dictionary = {} ## host only: peer_id -> {power_id: [cost per level taken this visit]}
var _results: Array = []
var _all_locked_for: float = -1.0
var _finished: bool = false


func _ready() -> void:
	_ensure_data()
	if _online():
		multiplayer.peer_disconnected.connect(_on_peer_disconnected)


func _ensure_data() -> void:
	if _deck == null:
		_deck = PerkDeck.from_data()
		_powers = BoothData.load_powers()


func perk(id: String) -> Dictionary:
	_ensure_data()
	return _deck.get_perk(id)


func power(id: String) -> Dictionary:
	_ensure_data()
	return _powers.get(id, {}) as Dictionary


func get_results() -> Array:
	return _results


func peers() -> Array:
	var ids: Array = states.keys()
	ids.sort()
	return ids


func state_of(peer: int) -> Dictionary:
	return states.get(peer, {}) as Dictionary


func local_peer() -> int:
	return multiplayer.get_unique_id() if _online() else 1


func all_locked() -> bool:
	if states.is_empty():
		return false
	for s: Variant in states.values():
		if not bool((s as Dictionary)["locked"]):
			return false
	return true


# --- host: open --------------------------------------------------------------

## Host only. `options`: {juice: {peer: int}, owned: {peer: [perk ids]}, powers: {peer: {power_id: level}},
## seconds: float}. Missing entries default to 0 Juice / nothing owned / no powers.
func open(peer_ids: Array, rng_seed: int, options: Dictionary = {}) -> void:
	if _online() and not multiplayer.is_server():
		push_warning("PhoneBoothSession.open is host-only")
		return
	_ensure_data()
	var ids: Array = peer_ids.duplicate()
	ids.sort()
	var owned: Dictionary = options.get("owned", {}) as Dictionary
	var juice: Dictionary = options.get("juice", {}) as Dictionary
	var held: Dictionary = options.get("powers", {}) as Dictionary
	var seconds: float = float(options.get("seconds", duration))
	var table: Dictionary = _deck.offer_table(ids, rng_seed, owned)
	var payload: Dictionary = {"offers": table, "seconds": seconds, "peers": {}}
	_wallets.clear()
	_spent_levels.clear()
	for p: Variant in ids:
		var start_juice: int = maxi(int(juice.get(p, 0)), 0)
		_wallets[p] = JuiceWallet.new(start_juice)
		_spent_levels[p] = {}
		var levels: Dictionary = {}
		for pid: Variant in (held.get(p, {}) as Dictionary):
			if _powers.has(pid):
				levels[String(pid)] = clampi(int((held[p] as Dictionary)[pid]), 1, BoothData.MAX_LEVEL)
		(payload["peers"] as Dictionary)[p] = {"juice": start_juice, "levels": levels}
	_begin(payload)  # host-side replica of what clients get
	if _online():
		_rpc_open.rpc(payload)  # clients (call_local would double up on the host)


@rpc("authority", "call_remote", "reliable")
func _rpc_open(payload: Dictionary) -> void:
	_ensure_data()
	_begin(payload)


func _begin(payload: Dictionary) -> void:
	offers.clear()
	for k: Variant in (payload["offers"] as Dictionary):
		var arr: Array[String] = []
		for id: Variant in (payload["offers"][k] as Array):
			arr.append(String(id))
		offers[int(k)] = arr
	states.clear()
	for k: Variant in (payload["peers"] as Dictionary):
		var info: Dictionary = payload["peers"][k] as Dictionary
		var lv: Dictionary = (info["levels"] as Dictionary).duplicate()
		states[int(k)] = {"pick": -1, "locked": false, "juice": int(info["juice"]), "levels": lv,
			"base_levels": lv.duplicate(), "cursed": [], "swap": 0}
	duration = float(payload["seconds"])
	time_left = duration
	is_open = true
	_finished = false
	_all_locked_for = -1.0
	_results = []
	opened.emit()
	state_changed.emit()


# --- requests (any peer) -----------------------------------------------------

func request_pick(index: int) -> void:
	_request("pick", index, "")


func request_level_power(power_id: String) -> void:
	_request("level", 0, power_id)


func request_unlevel_power(power_id: String) -> void:
	_request("unlevel", 0, power_id)


func request_take_cursed(power_id: String) -> void:
	_request("curse", 0, power_id)


func request_drop_cursed(power_id: String) -> void:
	_request("uncurse", 0, power_id)


## Offer to swap powers with `target` (0 withdraws). The swap happens at close when BOTH heroes name each other.
func request_swap(target: int) -> void:
	_request("swap", target, "")


func request_confirm() -> void:
	_request("confirm", 0, "")


func _request(kind: String, a: int, b: String) -> void:
	if not _online() or multiplayer.is_server():
		_handle(local_peer(), kind, a, b)
	else:
		_rpc_request.rpc_id(1, kind, a, b)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_request(kind: String, a: int, b: String) -> void:
	if _online() and multiplayer.is_server():
		_handle(multiplayer.get_remote_sender_id(), kind, a, b)


func _handle(peer: int, kind: String, a: int, b: String) -> bool:
	match kind:
		"pick": return pick(peer, a)
		"level": return level_power(peer, b)
		"unlevel": return unlevel_power(peer, b)
		"curse": return take_cursed(peer, b)
		"uncurse": return drop_cursed(peer, b)
		"confirm": return confirm(peer)
		"swap": return offer_swap(peer, a)
	return false


# --- host: validated actions -------------------------------------------------

func _editable(peer: int) -> bool:
	return is_open and not _finished and states.has(peer) and not bool(state_of(peer)["locked"])


func pick(peer: int, index: int) -> bool:
	if not _editable(peer) or index < 0 or index >= (offers.get(peer, []) as Array).size():
		return false
	states[peer]["pick"] = index
	_publish(peer)
	return true


func offer_swap(peer: int, target: int) -> bool:
	if not _editable(peer) or (target != 0 and (target == peer or not states.has(target))):
		return false
	states[peer]["swap"] = target
	_publish(peer)
	return true


## Pairs that named each other, as {low_peer: high_peer}.
func swap_pairs() -> Dictionary:
	var out: Dictionary = {}
	for peer: Variant in peers():
		var t: int = int((states[peer] as Dictionary).get("swap", 0))
		if t > int(peer) and states.has(t) and int((states[t] as Dictionary).get("swap", 0)) == int(peer):
			out[int(peer)] = t
	return out


func level_power(peer: int, power_id: String) -> bool:
	if not _editable(peer):
		return false
	var levels: Dictionary = states[peer]["levels"] as Dictionary
	if not levels.has(power_id):
		return false
	var next: int = int(levels[power_id]) + 1
	var cost: int = BoothData.level_cost(power(power_id), next)
	if cost < 0 or not (_wallets[peer] as JuiceWallet).spend(cost):
		return false
	levels[power_id] = next
	_ledger(peer, power_id).append(cost)
	_publish(peer)
	return true


## Undo a level taken THIS visit (never below the level the peer arrived with). Refunds its cost.
func unlevel_power(peer: int, power_id: String) -> bool:
	if not _editable(peer):
		return false
	var ledger: Array = _ledger(peer, power_id)
	if ledger.is_empty():
		return false
	var cost: int = int(ledger.pop_back())
	(_wallets[peer] as JuiceWallet).refund(cost)
	var levels: Dictionary = states[peer]["levels"] as Dictionary
	levels[power_id] = int(levels[power_id]) - 1
	_publish(peer)
	return true


func take_cursed(peer: int, power_id: String) -> bool:
	if not _editable(peer) or not (states[peer]["levels"] as Dictionary).has(power_id):
		return false
	if BoothData.cursed(power(power_id)).is_empty():
		return false
	var cursed: Array = states[peer]["cursed"] as Array
	if cursed.has(power_id) or cursed.size() >= BoothData.MAX_CURSED:
		return false
	if not (_wallets[peer] as JuiceWallet).spend(BoothData.CURSED_COST):
		return false
	cursed.append(power_id)
	_publish(peer)
	return true


func drop_cursed(peer: int, power_id: String) -> bool:
	if not _editable(peer):
		return false
	var cursed: Array = states[peer]["cursed"] as Array
	if not cursed.has(power_id):
		return false
	cursed.erase(power_id)
	(_wallets[peer] as JuiceWallet).refund(BoothData.CURSED_COST)
	_publish(peer)
	return true


func confirm(peer: int) -> bool:
	if not _editable(peer):
		return false
	states[peer]["locked"] = true
	_publish(peer)
	return true


## Host only. Advance the countdown (called from _process; tests call it directly).
func tick(delta: float) -> void:
	if not is_open or _finished or (_online() and not multiplayer.is_server()):
		return
	time_left = maxf(time_left - delta, 0.0)
	if all_locked():
		_all_locked_for = maxf(_all_locked_for, 0.0) + delta
		if _all_locked_for >= close_grace:
			_close()
			return
	if time_left <= 0.0:
		_close()


func _process(delta: float) -> void:
	if not is_open or _finished:
		return
	if _online() and not multiplayer.is_server():
		time_left = maxf(time_left - delta, 0.0)  # display only; the host closes the booth
	else:
		tick(delta)


func _on_peer_disconnected(peer: int) -> void:
	if states.has(peer) and multiplayer.is_server():
		states[peer]["locked"] = true
		_publish(peer)


func _ledger(peer: int, power_id: String) -> Array:
	var per: Dictionary = _spent_levels[peer] as Dictionary
	if not per.has(power_id):
		per[power_id] = []
	return per[power_id] as Array


func _publish(peer: int) -> void:
	var st: Dictionary = states[peer] as Dictionary
	st["juice"] = (_wallets[peer] as JuiceWallet).balance
	if _online():
		_rpc_state.rpc(peer, st)  # call_local: the host emits through the same path
	else:
		state_changed.emit()


@rpc("authority", "call_local", "reliable")
func _rpc_state(peer: int, st: Dictionary) -> void:
	if not multiplayer.is_server():
		states[peer] = st
	state_changed.emit()


func _close() -> void:
	if _finished:
		return
	var res: Array = []
	for peer: Variant in peers():
		var st: Dictionary = states[peer] as Dictionary
		var idx: int = int(st["pick"])
		var hand: Array = offers.get(peer, []) as Array
		if idx < 0 and auto_pick_on_timeout and not hand.is_empty():
			idx = 0
		res.append({
			"peer_id": int(peer),
			"perk_id": String(hand[idx]) if idx >= 0 and idx < hand.size() else "",
			"power_levels": (st["levels"] as Dictionary).duplicate(),
			"cursed": (st["cursed"] as Array).duplicate(),
			"juice_left": (_wallets[peer] as JuiceWallet).balance,
		})
	var pairs: Dictionary = swap_pairs()
	for r: Dictionary in res:
		var pid: int = int(r["peer_id"])
		r["swapped_with"] = 0
		for lo: Variant in pairs:
			if pid == int(lo):
				r["swapped_with"] = int(pairs[lo])
			elif pid == int(pairs[lo]):
				r["swapped_with"] = int(lo)
	for lo: Variant in pairs: # the two heroes trade powers: their levels and curses go with the powers
		var a: Dictionary = {}
		var b: Dictionary = {}
		for r: Dictionary in res:
			if int(r["peer_id"]) == int(lo):
				a = r
			elif int(r["peer_id"]) == int(pairs[lo]):
				b = r
		for k: String in ["power_levels", "cursed"]:
			var tmp: Variant = a[k]
			a[k] = b[k]
			b[k] = tmp
	if _online():
		_rpc_closed.rpc(res)
	else:
		_apply_closed(res)


@rpc("authority", "call_local", "reliable")
func _rpc_closed(res: Array) -> void:
	_apply_closed(res)


func _apply_closed(res: Array) -> void:
	_finished = true
	is_open = false
	_results = res
	closed.emit(res)


static func _online() -> bool:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null:
		return false
	var net: Node = tree.root.get_node_or_null("Net")
	return net != null and bool(net.get("is_online"))
