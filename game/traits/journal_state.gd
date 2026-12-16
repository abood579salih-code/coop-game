class_name JournalState
extends Node
## The team's shared Villain Journal. Host-authoritative: every change is made on the host and the whole (tiny) state is
## pushed to everyone, so late joiners just receive the same snapshot. Create ONE per run on the level root, named
## "JournalState" (same node path on every peer; the any_peer request RPCs are addressed by path).
##
## Clues are keyed "trait.clue". Players mark a clue seen (`request_mark`), or the game reports it (`report_clue`, "verified").
## Deduction: `deduction()` narrows the six traits to the ones still possible.

signal changed
signal clue_reported(trait_id: StringName, clue_id: StringName, peer_id: int, is_new: bool) ## drives the HUD toast
signal trait_confirmed(trait_id: StringName)
signal guess_wrong(trait_id: StringName) ## the team confirmed a trait the villain does not have (host truth known)

var villain_id: StringName = &""
var trait_count: int = 1 ## how many traits this villain has tonight (shown as "2 TRAITS TONIGHT")
var clues: Dictionary = {} ## "trait.clue" -> {"trait": String, "peers": Array[int], "verified": bool}
var confirmed: Array[StringName] = []
var tipped: Array[StringName] = [] ## confirmed by the informant, free
var ruled_out: Array[StringName] = [] ## manually ruled out by the team, or by a wrong confirm

var _truth: Array[StringName] = [] ## HOST ONLY, never sent: the real traits (lets confirm_trait say yes/no)
var _got_first_snapshot: bool = false


func _ready() -> void:
	if _online():
		if multiplayer.is_server():
			multiplayer.peer_connected.connect(func(id: int) -> void: _apply_snapshot.rpc_id(id, snapshot()))
		else:
			_request_snapshot_when_connected()


## A client whose level is built while the join handshake is still finishing (NetGuard's level_required) has no peer 1 yet:
## calling rpc_id(1) then is an engine error. Wait (bounded) until the host is in the peer list.
func _request_snapshot_when_connected() -> void:
	var frames: int = 0
	while is_inside_tree() and not multiplayer.get_peers().has(1) and frames < 600:
		frames += 1
		await get_tree().process_frame
	if is_inside_tree() and multiplayer.get_peers().has(1):
		_req_snapshot.rpc_id(1)


# --- host API -----------------------------------------------------------------------------------------------------

## Host: start of a run. `real_traits` stays host-only. Offline/solo works the same.
func setup(villain: StringName, real_traits: Array[StringName]) -> void:
	if not _is_authority():
		return
	villain_id = villain
	_truth = real_traits.duplicate()
	trait_count = maxi(1, real_traits.size())
	clues.clear()
	confirmed.clear()
	tipped.clear()
	ruled_out.clear()
	_commit()


## Host: the informant's free reveal. Marks the trait confirmed ("the informant swears").
func reveal_free(trait_id: StringName) -> void:
	if not _is_authority() or not TraitClues.trait_ids().has(trait_id) or confirmed.has(trait_id):
		return
	tipped.append(trait_id)
	_confirm(trait_id)
	_commit()


## Host (or any game code on the host): the game saw a player notice a clue. Verified = it really exists tonight.
## Returns true if the clue was new to the journal.
func report_clue(trait_id: StringName, clue_id: StringName, peer_id: int = 1) -> bool:
	return _mark(trait_id, clue_id, peer_id, true)


## Host (or offline): a player's own check mark. Same as `request_mark` from a client.
func mark_clue(trait_id: StringName, clue_id: StringName, peer_id: int = 1) -> bool:
	return _mark(trait_id, clue_id, peer_id, false)


## The team commits to a trait. Host validates against the real traits if it knows them: wrong guess rules it out and
## `guess_wrong` fires. Returns true if now confirmed.
func confirm_trait(trait_id: StringName) -> bool:
	if not _is_authority():
		return false
	if not TraitClues.trait_ids().has(trait_id) or confirmed.has(trait_id):
		return confirmed.has(trait_id)
	if not _truth.is_empty() and not _truth.has(trait_id):
		if not ruled_out.has(trait_id):
			ruled_out.append(trait_id)
		guess_wrong.emit(trait_id)
		_commit()
		return false
	_confirm(trait_id)
	_commit()
	return true


func rule_out(trait_id: StringName, value: bool = true) -> void:
	if not _is_authority() or confirmed.has(trait_id):
		return
	if value and not ruled_out.has(trait_id):
		ruled_out.append(trait_id)
	elif not value:
		ruled_out.erase(trait_id)
	_commit()


# --- client API: use these from the UI on any peer ------------------------------------------------------------------

func request_mark(trait_id: StringName, clue_id: StringName) -> void:
	if _is_authority():
		mark_clue(trait_id, clue_id, _local_id())
	else:
		_req_mark.rpc_id(1, trait_id, clue_id)


func request_confirm(trait_id: StringName) -> void:
	if _is_authority():
		confirm_trait(trait_id)
	else:
		_req_confirm.rpc_id(1, trait_id)


func request_rule_out(trait_id: StringName, value: bool) -> void:
	if _is_authority():
		rule_out(trait_id, value)
	else:
		_req_rule_out.rpc_id(1, trait_id, value)


# --- queries (any peer) ---------------------------------------------------------------------------------------------

func is_clue_seen(trait_id: StringName, clue_id: StringName) -> bool:
	return clues.has(TraitClues.key(trait_id, clue_id))


func is_confirmed(trait_id: StringName) -> bool:
	return confirmed.has(trait_id)


## Narrowing. Returns:
## {candidates: [trait ids still possible, best guess first], eliminated: [ids ruled out and why-free], confirmed: [...],
##  scores: {id: float}, solved: bool (all N confirmed)}
## A trait is eliminated by: manual rule-out / wrong confirm, being excluded for this villain, contradicting a confirmed trait
## or one with a verified high-confidence clue, or all N traits already being confirmed.
func deduction() -> Dictionary:
	var scores: Dictionary = {}
	for id: StringName in TraitClues.trait_ids():
		scores[id] = 0.0
	for k: String in clues:
		var e: Dictionary = clues[k]
		var tid: StringName = StringName(e["trait"])
		var clue: Dictionary = TraitClues.get_clue(tid, StringName(String(k).get_slice(".", 1)))
		if not clue.is_empty():
			scores[tid] = float(scores[tid]) + TraitClues.weight(String(clue["confidence"])) * (1.5 if bool(e["verified"]) else 1.0)
	var locked: Array[StringName] = confirmed.duplicate()
	for k: String in clues:
		var e: Dictionary = clues[k]
		var tid: StringName = StringName(e["trait"])
		var clue: Dictionary = TraitClues.get_clue(tid, StringName(String(k).get_slice(".", 1)))
		if bool(e["verified"]) and clue.get("confidence") == "high" and not locked.has(tid):
			locked.append(tid)
	var solved: bool = confirmed.size() >= trait_count
	var eliminated: Array[StringName] = []
	var candidates: Array[StringName] = []
	var excluded: Array[StringName] = TraitClues.excluded_for(villain_id)
	for id: StringName in TraitClues.trait_ids():
		if confirmed.has(id):
			continue
		var out: bool = solved or ruled_out.has(id) or excluded.has(id)
		for l: StringName in locked:
			if l != id and TraitClues.contradicts(id, l):
				out = true
		if out:
			eliminated.append(id)
		else:
			candidates.append(id)
	candidates.sort_custom(func(a: StringName, b: StringName) -> bool: return float(scores[a]) > float(scores[b]))
	return {"candidates": candidates, "eliminated": eliminated, "confirmed": confirmed.duplicate(), "scores": scores, "solved": solved}


## Short funny status line for the journal header.
func status_line() -> String:
	var d: Dictionary = deduction()
	var n: int = (d["candidates"] as Array).size()
	if bool(d["solved"]):
		return "CASE CLOSED! He is exactly as weird as we thought."
	if confirmed.is_empty() and clues.is_empty():
		return "%d TRAIT%s TONIGHT. Look around. Anything weird?" % [trait_count, "" if trait_count == 1 else "S"]
	return "%d TRAIT%s TONIGHT. %d suspect%s left." % [trait_count, "" if trait_count == 1 else "S", n, "" if n == 1 else "s"]


# --- snapshot / sync --------------------------------------------------------------------------------------------------

## Plain-types snapshot (never includes the host's secret truth).
func snapshot() -> Dictionary:
	return {
		"villain": String(villain_id), "count": trait_count, "clues": clues.duplicate(true),
		"confirmed": confirmed.map(func(s: StringName) -> String: return String(s)),
		"tipped": tipped.map(func(s: StringName) -> String: return String(s)),
		"ruled_out": ruled_out.map(func(s: StringName) -> String: return String(s)),
	}


## Replaces local state with a snapshot. Fires clue_reported/trait_confirmed for anything new, except the very first
## snapshot a peer gets (late joiners should not be spammed with toasts).
func apply_snapshot(s: Dictionary) -> void:
	var old_clues: Dictionary = clues
	var old_conf: Array[StringName] = confirmed
	villain_id = StringName(s.get("villain", ""))
	trait_count = int(s.get("count", 1))
	clues = (s.get("clues", {}) as Dictionary).duplicate(true)
	for k: String in clues:
		var peers: Array[int] = []
		for p: Variant in clues[k]["peers"]:
			peers.append(int(p))
		clues[k]["peers"] = peers
	confirmed = _to_names(s.get("confirmed", []))
	tipped = _to_names(s.get("tipped", []))
	ruled_out = _to_names(s.get("ruled_out", []))
	if _got_first_snapshot:
		for k: String in clues:
			if not old_clues.has(k):
				var peers: Array = clues[k]["peers"]
				clue_reported.emit(StringName(clues[k]["trait"]), StringName(String(k).get_slice(".", 1)), int(peers[0]) if not peers.is_empty() else 1, true)
		for t: StringName in confirmed:
			if not old_conf.has(t):
				trait_confirmed.emit(t)
	_got_first_snapshot = true
	changed.emit()


@rpc("authority", "call_remote", "reliable")
func _apply_snapshot(s: Dictionary) -> void:
	apply_snapshot(s)


@rpc("any_peer", "call_remote", "reliable")
func _req_snapshot() -> void:
	if multiplayer.is_server():
		_apply_snapshot.rpc_id(multiplayer.get_remote_sender_id(), snapshot())


@rpc("any_peer", "call_remote", "reliable")
func _req_mark(trait_id: StringName, clue_id: StringName) -> void:
	if multiplayer.is_server():
		mark_clue(trait_id, clue_id, multiplayer.get_remote_sender_id())


@rpc("any_peer", "call_remote", "reliable")
func _req_confirm(trait_id: StringName) -> void:
	if multiplayer.is_server():
		confirm_trait(trait_id)


@rpc("any_peer", "call_remote", "reliable")
func _req_rule_out(trait_id: StringName, value: bool) -> void:
	if multiplayer.is_server():
		rule_out(trait_id, value)


# --- internals --------------------------------------------------------------------------------------------------------

func _mark(trait_id: StringName, clue_id: StringName, peer_id: int, verified: bool) -> bool:
	if not _is_authority() or TraitClues.get_clue(trait_id, clue_id).is_empty():
		return false
	var k: String = TraitClues.key(trait_id, clue_id)
	var is_new: bool = not clues.has(k)
	if is_new:
		clues[k] = {"trait": String(trait_id), "peers": [peer_id] as Array[int], "verified": verified}
	else:
		var e: Dictionary = clues[k]
		if not (e["peers"] as Array).has(peer_id):
			(e["peers"] as Array).append(peer_id)
		e["verified"] = bool(e["verified"]) or verified
	clue_reported.emit(trait_id, clue_id, peer_id, is_new)
	_commit()
	return is_new


func _confirm(trait_id: StringName) -> void:
	if not confirmed.has(trait_id):
		confirmed.append(trait_id)
		ruled_out.erase(trait_id)
		trait_confirmed.emit(trait_id)


func _commit() -> void:
	changed.emit()
	if _online() and multiplayer.is_server():
		_apply_snapshot.rpc(snapshot())


func _to_names(a: Array) -> Array[StringName]:
	var out: Array[StringName] = []
	for v: Variant in a:
		out.append(StringName(v))
	return out


func _net() -> Node:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree ## looked up by name so this compiles without autoloads (unit tests)
	return null if tree == null else tree.root.get_node_or_null("Net")


func _online() -> bool:
	var n: Node = _net()
	return n != null and bool(n.get("is_online")) and is_inside_tree()


func _is_authority() -> bool:
	return not _online() or multiplayer.is_server()


func _local_id() -> int:
	return multiplayer.get_unique_id() if _online() else 1
