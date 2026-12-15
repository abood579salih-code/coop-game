class_name PingChat
extends Node
## Ping and quick chat for every player (the Big Guy suit keeps its own versions for its Hat and Head roles).
##  - Ping (MMB): marks what you look at for the whole crew. Guards show red "GUARD", things you can use show their
##    name, teammates show their name, anything else "HERE". One ping per player, 8 s, follows moving targets.
##  - Quick chat (T): opens a list; 1-6 says a line to the crew (feed on the left + bubble over your head).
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

var chat_open: bool = false
var _chat_left: float = 0.0
var _last_ping: Dictionary = {} ## peer -> msec (sender side and receiver side rate limit)
var _last_chat: Dictionary = {}
var _markers: Dictionary = {} ## peer -> {node: Label3D, follow: Node3D, left: float}
var _layer: CanvasLayer
var _feed: VBoxContainer
var _wheel: PanelContainer
var _wheel_label: Label


func _ready() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 6
	add_child(_layer)
	_feed = VBoxContainer.new()
	_feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_feed.add_theme_constant_override("separation", 4)
	_layer.add_child(_feed)
	_feed.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	_feed.position += Vector2(16, -40)
	_wheel = PanelContainer.new()
	_wheel.theme_type_variation = &"HudPanel"
	_wheel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_wheel)
	_wheel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	_wheel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_wheel.position.x -= 24
	_wheel_label = Label.new()
	_wheel_label.theme_type_variation = &"HudLabel"
	_wheel.add_child(_wheel_label)
	_wheel.visible = false


func _process(delta: float) -> void:
	if chat_open:
		_chat_left -= delta
		if _chat_left <= 0.0:
			close_chat()
	for peer: int in _markers.keys():
		var m: Dictionary = _markers[peer]
		m["left"] = float(m["left"]) - delta
		var node: Label3D = m["node"]
		if float(m["left"]) <= 0.0 or not is_instance_valid(node):
			if is_instance_valid(node):
				node.queue_free()
			_markers.erase(peer)
			continue
		var follow: Node3D = m["follow"]
		if follow != null and is_instance_valid(follow):
			node.global_position = follow.global_position + Vector3.UP * 2.4
		var me: Player = PromptHud.find_local_player(get_tree())
		if me != null:
			node.text = "%s\n%d m" % [String(m["text"]), roundi(me.global_position.distance_to(node.global_position))]
		node.modulate.a = clampf(float(m["left"]), 0.0, 1.0)
	for c: Node in _feed.get_children():
		var age: float = float(c.get_meta(&"age", 0.0)) + delta
		c.set_meta(&"age", age)
		(c as CanvasItem).modulate.a = clampf(FEED_TIME - age, 0.0, 1.0)
		if age >= FEED_TIME:
			c.queue_free()


func _input(event: InputEvent) -> void:
	if InputGate.blocked() or not event.is_pressed() or event.is_echo() or event is InputEventMouseMotion:
		return
	var me: Player = PromptHud.find_local_player(get_tree())
	if me == null or me.suit != null:
		return
	if DisplayServer.get_name() != "headless" and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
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
			open_chat()
	elif event.is_action_pressed(&"ping"):
		ping_from_camera(me)


func open_chat() -> void:
	chat_open = true
	_chat_left = CHAT_OPEN_TIME
	var lines: PackedStringArray = ["QUICK CHAT"]
	for i: int in LINES.size():
		lines.append("%d  %s" % [i + 1, LINES[i]])
	lines.append("%s close" % Bindings.glyph(&"quick_chat"))
	_wheel_label.text = "\n".join(lines)
	_wheel.visible = true
	Sfx.play(&"ui_open", -8.0)


func close_chat() -> void:
	chat_open = false
	_wheel.visible = false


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
	if _markers.has(peer) and is_instance_valid(_markers[peer]["node"]):
		(_markers[peer]["node"] as Node).queue_free()
	var l: Label3D = Label3D.new()
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.fixed_size = true
	l.pixel_size = 0.0016
	l.font_size = 26
	l.outline_size = 8
	l.render_priority = 10
	l.modulate = _ping_color(kind, peer)
	var root: Node = get_tree().current_scene if get_tree().current_scene != null else get_tree().root
	root.add_child(l)
	l.global_position = pos + Vector3.UP * 0.6
	var f: Node3D = get_node_or_null(follow) as Node3D if not follow.is_empty() else null
	_markers[peer] = {"node": l, "follow": f, "left": PING_LIFE, "text": text}
	l.text = text
	Sfx.play(&"ui_confirm", -6.0)
	Log.event("ping", {"by": peer, "kind": String(kind), "text": text})
	ping_placed.emit(peer, pos, kind)


@rpc("any_peer", "call_local", "reliable")
func _chat(peer: int, idx: int) -> void:
	var sender: int = multiplayer.get_remote_sender_id()
	if (sender != 0 and sender != peer) or idx < 0 or idx >= LINES.size():
		return
	var color: Color = _peer_color(peer)
	var row: Label = Label.new()
	row.theme_type_variation = &"HudLabel"
	row.text = "%s: %s" % [Net.get_player_name(peer), LINES[idx]]
	row.add_theme_color_override("font_color", color.lightened(0.3))
	row.set_meta(&"age", 0.0)
	_feed.add_child(row)
	while _feed.get_child_count() > 5:
		_feed.get_child(0).free()
	for n: Node in get_tree().get_nodes_in_group(&"players"):
		var p: Player = n as Player
		if p != null and p.peer_id == peer:
			var old: Node = p.get_node_or_null("ChatBubble")
			if old != null:
				old.free()
			var b: Label3D = Label3D.new()
			b.name = "ChatBubble"
			b.text = LINES[idx]
			b.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			b.fixed_size = true
			b.pixel_size = 0.0015
			b.font_size = 24
			b.outline_size = 8
			b.position = Vector3(0, 2.6 * p.body_scale, 0)
			p.add_child(b)
			get_tree().create_timer(3.0).timeout.connect(func() -> void:
				if is_instance_valid(b):
					b.queue_free())
	Sfx.play(&"ui_click", -6.0)
	Log.event("quick_chat", {"by": peer, "line": idx})
	chat_said.emit(peer, idx)


func marker_count() -> int:
	return _markers.size()


func feed_count() -> int:
	return _feed.get_child_count()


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
