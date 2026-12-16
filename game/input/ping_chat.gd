class_name PingChat
extends Node
## Ping and quick chat for every player (the Big Guy suit keeps its own versions for its Hat and Head roles).
##  - Ping (MMB): marks what you look at for the whole crew. Guards show red "GUARD", things you can use show their
##    name, teammates show their name, anything else "HERE". One ping per player, 8 s, follows moving targets.
##  - Quick chat (T): hold T for a radial wheel, release over a wedge to say it (number keys 1-6 still work). The line shows in the
##    feed on the left (max 3) and as a speech bubble over the speaker. All drawing is PingOverlay (game/ui/hud/).
## Lives at the same node path on every peer (ControlsLayer adds it), so plain RPCs reach everyone.

## Emitted on every peer for each ping / chat line (levels such as the tutorial listen to react to them).
signal ping_placed(peer: int, pos: Vector3, kind: StringName)
signal chat_said(peer: int, idx: int)

const PING_LIFE: float = 8.0
const PING_COOLDOWN_MS: int = 400
const CHAT_COOLDOWN_MS: int = 700
const CHAT_OPEN_TIME: float = 4.0
const FEED_TIME: float = 7.0
const LINES: Array[String] = ["Over here!", "Go go go!", "Wait for me!", "Guard!", "High-five me!", "Help, revive me!"]
const NUMBER_KEYS: Array[int] = [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6]

const WHEEL_TAP_TIME: float = 0.18 ## a tap of T (shorter than this, no selection) leaves the wheel open until a number or T

var chat_open: bool = false
var _chat_left: float = 0.0
var _wheel_held: bool = false
var _wheel_opened_at: int = 0
var _last_ping: Dictionary = {} ## peer -> msec (sender side and receiver side rate limit)
var _last_chat: Dictionary = {}
var _markers: Dictionary = {} ## peer -> {follow: Node3D, left, text, kind, pos: Vector3}
var _overlay: PingOverlay


func _ready() -> void:
	_overlay = PingOverlay.new()
	_overlay.name = "Overlay"
	_overlay.chat = self
	add_child(_overlay)


func _process(delta: float) -> void:
	if chat_open and not _wheel_held:
		_chat_left -= delta
		if _chat_left <= 0.0:
			close_chat()
	for peer: int in _markers.keys():
		var m: Dictionary = _markers[peer]
		m["left"] = float(m["left"]) - delta
		if float(m["left"]) <= 0.0:
			_set_pinging(peer, false)
			_markers.erase(peer)
			continue
		var follow: Node3D = m["follow"]
		if follow != null and is_instance_valid(follow):
			m["pos"] = follow.global_position + Vector3.UP * 2.4


## What PingOverlay draws: peer -> {pos, kind, color, left, life, text}.
func marker_data() -> Dictionary:
	return _markers


func _set_pinging(peer: int, on: bool) -> void:
	for n: Node in get_tree().get_nodes_in_group(&"players"):
		if n is Player and (n as Player).peer_id == peer:
			n.set_meta(&"pinging", on)


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and chat_open and _wheel_held:
		_overlay.wheel.nudge((event as InputEventMouseMotion).relative)
		get_viewport().set_input_as_handled()
		return
	if _gate_blocked() or event is InputEventMouseMotion or event.is_echo():
		return
	var me: Player = PromptHud.find_local_player(get_tree())
	if me == null or me.suit != null:
		return
	if DisplayServer.get_name() != "headless" and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if _wheel_held and event.is_action_released(&"quick_chat"):
		_release_wheel()
		return
	if not event.is_pressed():
		return
	if chat_open and event is InputEventKey:
		var idx: int = NUMBER_KEYS.find((event as InputEventKey).physical_keycode)
		if idx >= 0:
			get_viewport().set_input_as_handled()
			say(idx)
			return
	if event.is_action_pressed(&"quick_chat"):
		if chat_open:
			close_chat()
		else:
			open_chat(true)
	elif event.is_action_pressed(&"ping"):
		ping_from_camera(me)


## True while a menu holds input. The wheel's own hold does not count, so T and the mouse still reach us while it is open.
func _gate_blocked() -> bool:
	if not InputGate.blocked():
		return false
	return not (InputGate._holders.size() == 1 and InputGate._holders.has(&"chat_wheel"))


## Open the wheel. held = opened by pressing T (release picks); false = opened by code (tests): number keys / say() work.
func open_chat(held: bool = false) -> void:
	chat_open = true
	_chat_left = CHAT_OPEN_TIME
	_wheel_held = held
	_wheel_opened_at = Time.get_ticks_msec()
	if held:
		InputGate.hold(&"chat_wheel") # the camera stays put while you pick with the mouse
	_overlay.wheel.open(LINES, Bindings.glyph(&"quick_chat"))
	Sfx.play(&"ui_open", -8.0)


func _release_wheel() -> void:
	_wheel_held = false
	InputGate.release(&"chat_wheel")
	var sel: int = _overlay.wheel.selected
	if sel >= 0:
		say(sel)
	elif Time.get_ticks_msec() - _wheel_opened_at > int(WHEEL_TAP_TIME * 1000.0):
		close_chat()
	else:
		_chat_left = CHAT_OPEN_TIME # a quick tap keeps it open for the number keys


func close_chat() -> void:
	chat_open = false
	if _wheel_held:
		_wheel_held = false
		InputGate.release(&"chat_wheel")
	if _overlay != null:
		_overlay.wheel.close()


## Local player says line `idx` to everyone.
func say(idx: int) -> void:
	close_chat()
	if idx < 0 or idx >= LINES.size() or not _allow(_last_chat, Net.local_id(), CHAT_COOLDOWN_MS):
		return
	_chat.rpc(Net.local_id(), idx)


## Ray from the local camera; pings what it hits. Returns false when nothing was in reach.
func ping_from_camera(me: Player) -> bool:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return false
	var from: Vector3 = cam.global_position
	var dir: Vector3 = -cam.global_transform.basis.z
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, from + dir * 120.0)
	q.exclude = [me.get_rid()]
	var hit: Dictionary = me.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return false
	return ping_at(me, hit["position"], hit["collider"] as Node)


## Works out what was pinged and sends it. Public for tests and bots.
func ping_at(me: Player, pos: Vector3, collider: Node) -> bool:
	if not _allow(_last_ping, me.peer_id, PING_COOLDOWN_MS):
		return false
	var info: Dictionary = describe(get_tree(), pos, collider, me)
	var follow_path: NodePath = (info["follow"] as Node).get_path() if info["follow"] != null else NodePath()
	_ping.rpc(me.peer_id, pos, String(info["text"]), StringName(info["kind"]), follow_path)
	return true


## What a ping at `pos` means: {"text", "kind" (guard|item|mate|spot), "follow" (Node3D or null)}.
static func describe(tree: SceneTree, pos: Vector3, collider: Node, me: Player) -> Dictionary:
	var n: Node = collider
	while n != null:
		if n is GuardAgent:
			return {"text": "GUARD", "kind": &"guard", "follow": n}
		if n is Player and n != me:
			return {"text": (n as Player).display_name, "kind": &"mate", "follow": n}
		if n is Interactable:
			return {"text": _item_name(n as Interactable), "kind": &"item", "follow": null}
		n = n.get_parent()
	var best: Interactable = null
	var best_d: float = 2.0
	for c: Node in tree.get_nodes_in_group(Interactable.GROUP):
		var it: Interactable = c as Interactable
		if it != null and it.global_position.distance_to(pos) < best_d:
			best_d = it.global_position.distance_to(pos)
			best = it
	if best != null:
		return {"text": _item_name(best), "kind": &"item", "follow": null}
	return {"text": "HERE", "kind": &"spot", "follow": null}


static func _item_name(it: Interactable) -> String:
	if it is PowerPedestal:
		var def: PowerDef = PowerRegistry.get_def((it as PowerPedestal).power_id)
		return "%s CANISTER" % (def.display_name if def != null else String((it as PowerPedestal).power_id)).to_upper()
	if it is VaultPrize:
		return "PRIZE"
	return PromptHud.friendly_prompt(it).to_upper()


@rpc("any_peer", "call_local", "reliable")
func _ping(peer: int, pos: Vector3, text: String, kind: StringName, follow: NodePath) -> void:
	var sender: int = multiplayer.get_remote_sender_id()
	if sender != 0 and sender != peer:
		return
	var f: Node3D = get_node_or_null(follow) as Node3D if not follow.is_empty() else null
	_markers[peer] = {"follow": f, "left": PING_LIFE, "life": PING_LIFE, "text": text, "kind": kind, "pos": pos + Vector3.UP * 0.6, "color": _peer_color(peer)}
	_set_pinging(peer, true)
	Sfx.play(&"ping", -4.0, 0.9 + 0.1 * float(["spot", "item", "mate", "guard"].find(String(kind))))
	Log.event("ping", {"by": peer, "kind": String(kind), "text": text})
	ping_placed.emit(peer, pos, kind)


@rpc("any_peer", "call_local", "reliable")
func _chat(peer: int, idx: int) -> void:
	var sender: int = multiplayer.get_remote_sender_id()
	if (sender != 0 and sender != peer) or idx < 0 or idx >= LINES.size():
		return
	var color: Color = _peer_color(peer)
	_overlay.add_feed_line(Net.get_player_name(peer), LINES[idx], color)
	_overlay.add_bubble(peer, LINES[idx], color)
	Sfx.play(&"ui_click", -6.0)
	Log.event("quick_chat", {"by": peer, "line": idx})
	chat_said.emit(peer, idx)


func marker_count() -> int:
	return _markers.size()


func feed_count() -> int:
	return _overlay.feed_count()


static func _allow(table: Dictionary, peer: int, cooldown_ms: int) -> bool:
	var now: int = Time.get_ticks_msec()
	if now - int(table.get(peer, -100000)) < cooldown_ms:
		return false
	table[peer] = now
	return true


static func _peer_color(peer: int) -> Color:
	return Mats.PALETTE[Mats.PLAYER_COLORS[Net.get_color_index(peer) % Mats.PLAYER_COLORS.size()]]


static func _ping_color(kind: StringName, peer: int) -> Color:
	match kind:
		&"guard": return Color(1.0, 0.3, 0.25)
		&"item": return Color(1.0, 0.85, 0.2)
	return _peer_color(peer).lightened(0.25)
