class_name PingOverlay
extends ScaledLayer
## Everything PingChat shows on screen (HUD_STYLE_V2 5.9, 5.7): ping diamonds pinned to world points (edge-clamped like waypoints,
## filled with the pinger's colour, a ring that drains over the ping's life), speech bubbles over speakers, and the quick-chat wheel.
## Chat lines go to the crew strip as a balloon on the speaker's row (the left-edge feed is gone). Pure presentation: PingChat
## owns the data and the networking.

const CHAT_TIME: float = 4.0
const INSET: float = 64.0

var chat: PingChat
var wheel: QuickChatWheel
var _marker_nodes: Dictionary = {} ## peer -> PingMarker
var _bubbles: Array[Dictionary] = [] ## {panel, peer, left}
var _chat_ages: Array[float] = [] ## age of each recent quick-chat line, for feed_count()


func _ready() -> void:
	layer = 35 # above the caption box (30) so a ping label is never hidden under a caption
	make_root()
	wheel = QuickChatWheel.new()
	root.add_child(wheel)
	_layout()


func _on_rescaled() -> void:
	if wheel != null:
		_layout()


func _layout() -> void:
	wheel.position = canvas_size() * 0.5 - wheel.size * 0.5


func _process(delta: float) -> void:
	_sync_markers()
	_tick_chat(delta)
	_tick_bubbles(delta)


# --- ping markers ---------------------------------------------------------------------------------------------------

func _sync_markers() -> void:
	if chat == null:
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	var data: Dictionary = chat.marker_data()
	for peer: Variant in _marker_nodes.keys():
		if not data.has(peer):
			(_marker_nodes[peer] as Node).queue_free()
			_marker_nodes.erase(peer)
	if cam == null:
		return
	var me: Player = PromptHud.find_local_player(get_tree())
	var placed: Array[Vector2] = []
	var keys: Array = data.keys()
	keys.sort()
	for peer: Variant in keys:
		var d: Dictionary = data[peer]
		var m: PingMarker = _marker_nodes.get(peer)
		if m == null:
			m = PingMarker.new()
			root.add_child(m)
			_marker_nodes[peer] = m
			Comic.pop_in(m)
		var world: Vector3 = d["pos"]
		var behind: bool = cam.is_position_behind(world)
		var sp: Vector2 = to_canvas(cam.unproject_position(world))
		var c: Vector2 = canvas_size() * 0.5
		var safe: Rect2 = safe_rect()
		var pos: Vector2 = sp
		if behind or not safe.has_point(sp):
			var dir: Vector2 = sp - c
			if behind:
				dir = -dir
			if dir.length() < 1.0:
				dir = Vector2.DOWN
			var rx: float = safe.size.x * 0.5 - INSET
			var ry: float = safe.size.y * 0.5 - INSET
			pos = c + dir * (1.0 / sqrt(pow(dir.x / rx, 2.0) + pow(dir.y / ry, 2.0)))
		pos = _separate(pos, placed)
		placed.append(pos)
		m.setup(d, pos, me.global_position.distance_to(world) if me != null else 0.0)


## Pushes a marker down (or up near the bottom edge) until its sticker + label box clears every marker already placed.
func _separate(pos: Vector2, placed: Array[Vector2]) -> Vector2:
	var step: float = PingMarker.SIZE + 40.0 # sticker + its distance label
	var dir: float = -1.0 if pos.y > canvas_size().y - 260.0 else 1.0
	for _i: int in 8:
		var clash: bool = false
		for o: Vector2 in placed:
			if absf(o.x - pos.x) < 200.0 and absf(o.y - pos.y) < step:
				clash = true
				break
		if not clash:
			break
		pos.y += dir * step
	return pos


# --- chat and bubbles ----------------------------------------------------------------------------------------------

## A quick-chat line: a balloon on the speaker's row in the crew strip (CrewStrip.say).
func add_feed_line(who: String, text: String, color: Color) -> void:
	_chat_ages.append(0.0)
	var strip: CrewStrip = get_tree().get_first_node_in_group(&"crew_strip") as CrewStrip
	if strip != null:
		strip.say(who, text, color)


## Lines still on screen (a balloon lasts CHAT_TIME seconds).
func feed_count() -> int:
	return _chat_ages.size()


func _tick_chat(delta: float) -> void:
	for i: int in range(_chat_ages.size() - 1, -1, -1):
		_chat_ages[i] += delta
		if _chat_ages[i] >= CHAT_TIME:
			_chat_ages.remove_at(i)


## A speech bubble over a speaker's head for 3 s.
func add_bubble(peer: int, text: String, color: Color) -> void:
	for b: Dictionary in _bubbles:
		if int(b["peer"]) == peer:
			(b["panel"] as Node).queue_free()
			_bubbles.erase(b)
			break
	var panel: Control = Comic.plate(&"PlateCream", color)
	var l: Label = Comic.label(Comic.plate_content(panel), text.to_upper(), &"TLabel")
	l.add_theme_color_override(&"font_color", Comic.INK)
	root.add_child(panel)
	Comic.pop_in(panel)
	_bubbles.append({"panel": panel, "peer": peer, "left": 3.0, "color": color})


## Cached "players" group (refreshed at most every 0.25 s; entries may have been freed since, so callers skip invalid ones).
var _pl_cache: Array[Node] = []
var _pl_at_msec: int = -1000


func _cached_players() -> Array[Node]:
	var now: int = Time.get_ticks_msec()
	if now - _pl_at_msec >= 250 or _pl_cache.is_empty():
		_pl_cache = get_tree().get_nodes_in_group(&"players")
		_pl_at_msec = now
	return _pl_cache


func _tick_bubbles(delta: float) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	for b: Dictionary in _bubbles.duplicate():
		b["left"] = float(b["left"]) - delta
		var panel: Control = b["panel"]
		if float(b["left"]) <= 0.0 or not is_instance_valid(panel):
			if is_instance_valid(panel):
				panel.queue_free()
			_bubbles.erase(b)
			continue
		var head: Vector3 = Vector3.INF
		for n: Node in _cached_players():
			if not is_instance_valid(n):
				continue
			var p: Player = n as Player
			if p != null and p.peer_id == int(b["peer"]):
				head = p.global_position + Vector3.UP * (2.7 * p.body_scale)
		if cam == null or head == Vector3.INF or cam.is_position_behind(head):
			panel.visible = false
			continue
		panel.visible = true
		panel.position = to_canvas(cam.unproject_position(head)) - Vector2(panel.size.x * 0.5, panel.size.y)


## One ping sticker on screen.
class PingMarker extends Control:
	const SIZE: float = 64.0
	const R: float = 20.0 ## half-diagonal of the 36 px diamond
	var kind: StringName = &"spot"
	var color: Color = Comic.CREAM
	var life: float = 1.0 ## 1 .. 0
	var text: String = ""
	var dist: float = 0.0
	var _ring: ColorRect
	var _ring_mat: ShaderMaterial
	var _icon: TextureRect
	var _plate: Control
	var _label: Label
	var _shown_text: String = ""

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size = Vector2(SIZE, SIZE)
		pivot_offset = size * 0.5
		_ring = ColorRect.new()
		_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_ring.size = Vector2(SIZE + 12.0, SIZE + 12.0)
		_ring.position = Vector2(-6, -6)
		_ring_mat = Comic.hold_ring_material(color)
		_ring.material = _ring_mat
		add_child(_ring)
		_icon = TextureRect.new()
		_icon.size = Vector2(22, 22)
		_icon.position = size * 0.5 - _icon.size * 0.5
		_icon.self_modulate = Comic.INK
		_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_icon)
		_plate = Comic.plate(&"PlateInk", Comic.GOLD)
		var c: MarginContainer = Comic.plate_content(_plate)
		c.add_theme_constant_override(&"margin_top", 2)
		c.add_theme_constant_override(&"margin_bottom", 4)
		_label = Comic.label(c, "", &"TLabel")
		add_child(_plate)

	func setup(d: Dictionary, pos: Vector2, distance_m: float) -> void:
		position = pos - size * 0.5
		kind = d["kind"]
		color = d["color"]
		life = clampf(float(d["left"]) / maxf(float(d["life"]), 0.01), 0.0, 1.0)
		text = String(d["text"])
		dist = distance_m
		modulate.a = clampf(float(d["left"]), 0.0, 1.0)
		_ring_mat.set_shader_parameter(&"progress", life)
		_ring_mat.set_shader_parameter(&"fill_color", color)
		_icon.texture = Comic.icon({&"guard": "eye", &"item": "diamond", &"mate": "player", &"spot": "ping"}.get(kind, "ping"))
		var label: String = ("%s  %d M" % [text, roundi(dist)]).to_upper()
		if label != _shown_text:
			_shown_text = label
			_label.text = label
			_plate.size = Vector2.ZERO
		Comic.plate_set_accent(_plate, color)
		_plate.position = Vector2((SIZE - _plate.size.x) * 0.5, SIZE + 10.0)
		queue_redraw()

	## The same diamond as the waypoint at 36 px, filled with the pinger's colour: ink outline, cream keyline.
	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var k: float = sqrt(2.0)
		for i: int in 3:
			var r: float = R + [5.0, 3.0, 0.0][i] * k
			var col: Color = [Comic.CREAM, Comic.INK, color][i]
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)]), col)
