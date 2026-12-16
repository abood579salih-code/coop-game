class_name PingOverlay
extends ScaledLayer
## Everything PingChat shows on screen (UX_DIRECTION 3.8, 3.9): ping stickers pinned to world points (edge-clamped like waypoints,
## a ring in the pinger's colour that drains over the ping's life), speech bubbles over speakers, the left-edge chat feed
## (max 3 lines, 5 s each) and the quick-chat wheel. Pure presentation: PingChat owns the data and the networking.

const FEED_MAX: int = 3
const FEED_TIME: float = 5.0
const INSET: float = 64.0

var chat: PingChat
var wheel: QuickChatWheel
var feed: VBoxContainer
var _marker_nodes: Dictionary = {} ## peer -> PingMarker
var _bubbles: Array[Dictionary] = [] ## {panel, peer, left}


func _ready() -> void:
	layer = 35 # above the caption box (30) so a ping label is never hidden under a caption
	make_root()
	feed = VBoxContainer.new()
	feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	feed.add_theme_constant_override("separation", 8)
	root.add_child(feed)
	wheel = QuickChatWheel.new()
	root.add_child(wheel)
	_layout()


func _on_rescaled() -> void:
	if feed != null:
		_layout()


func _layout() -> void:
	var r: Rect2 = safe_rect()
	feed.position = Vector2(r.position.x, canvas_size().y * 0.5 - 60.0)
	wheel.position = canvas_size() * 0.5 - wheel.size * 0.5


func _process(delta: float) -> void:
	_sync_markers()
	_tick_feed(delta)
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


# --- chat feed and bubbles ------------------------------------------------------------------------------------------

func add_feed_line(who: String, text: String, color: Color) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_meta(&"age", 0.0)
	var tail: Control = Control.new()
	tail.custom_minimum_size = Vector2(16, 20)
	tail.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	tail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tail.draw.connect(func() -> void:
		var tri: PackedVector2Array = PackedVector2Array([Vector2(16, 6), Vector2(16, 26), Vector2(0, 26)])
		tail.draw_colored_polygon(tri, Comic.INK)
		tail.draw_colored_polygon(PackedVector2Array([Vector2(16, 10), Vector2(16, 22), Vector2(5, 22)]), color))
	row.add_child(tail)
	var panel: PanelContainer = Comic.panel(&"ComicCream")
	row.add_child(panel)
	var h: HBoxContainer = HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	panel.add_child(h)
	var nm: Label = Comic.label(h, who.to_upper(), &"HudChipInk")
	nm.add_theme_color_override(&"font_color", color.darkened(0.25))
	Comic.label(h, text, &"HudChipInk")
	feed.add_child(row)
	Comic.pop_in(row)
	while feed.get_child_count() > FEED_MAX:
		feed.get_child(0).free()


func feed_count() -> int:
	return feed.get_child_count()


func _tick_feed(delta: float) -> void:
	for c: Node in feed.get_children():
		var age: float = float(c.get_meta(&"age", 0.0)) + delta
		c.set_meta(&"age", age)
		if age >= FEED_TIME:
			c.queue_free()
		elif age > FEED_TIME - 0.6:
			(c as CanvasItem).modulate.a = (FEED_TIME - age) / 0.6


## A speech bubble over a speaker's head for 3 s.
func add_bubble(peer: int, text: String, color: Color) -> void:
	for b: Dictionary in _bubbles:
		if int(b["peer"]) == peer:
			(b["panel"] as Node).queue_free()
			_bubbles.erase(b)
			break
	var panel: PanelContainer = Comic.panel(&"ComicCream")
	var l: Label = Comic.label(panel, text, &"HudChipInk")
	l.add_theme_color_override(&"font_color", Comic.INK)
	root.add_child(panel)
	Comic.pop_in(panel)
	_bubbles.append({"panel": panel, "peer": peer, "left": 3.0, "color": color})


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
		for n: Node in get_tree().get_nodes_in_group(&"players"):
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
	var kind: StringName = &"spot"
	var color: Color = Comic.CREAM
	var life: float = 1.0 ## 1 .. 0
	var text: String = ""
	var dist: float = 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size = Vector2(SIZE, SIZE)
		pivot_offset = size * 0.5

	func setup(d: Dictionary, pos: Vector2, distance_m: float) -> void:
		position = pos - size * 0.5
		kind = d["kind"]
		color = d["color"]
		life = clampf(float(d["left"]) / maxf(float(d["life"]), 0.01), 0.0, 1.0)
		text = String(d["text"])
		dist = distance_m
		modulate.a = clampf(float(d["left"]), 0.0, 1.0)
		queue_redraw()

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var body: Color = Comic.CREAM
		var icon: Texture2D = null
		match kind:
			&"guard":
				body = Comic.RED
				icon = Comic.icon("eye")
			&"item":
				body = Comic.GOLD
				icon = Comic.icon("diamond")
			&"mate":
				body = color
		draw_circle(c + Vector2(3, 3), 28.0, Comic.INK)
		draw_circle(c, 28.0, Comic.INK)
		draw_circle(c, 24.0, body)
		if icon != null:
			draw_texture_rect(icon, Rect2(c - Vector2(20, 20), Vector2(40, 40)), false)
		elif kind == &"spot":
			draw_polyline(PackedVector2Array([c + Vector2(-10, 4), c + Vector2(0, -8), c + Vector2(10, 4)]), Comic.INK, 6.0)
		else:
			draw_circle(c, 9.0, Comic.INK)
		# the pinger's colour ring drains clockwise over the ping's life
		draw_arc(c, 31.0, -PI * 0.5, -PI * 0.5 + TAU * life, 40, color if kind != &"mate" else Comic.CREAM, 5.0)
		var f: Font = get_theme_font(&"font", &"HudNameplate")
		var label: String = "%s  %d m" % [text, roundi(dist)]
		var ts: Vector2 = f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 22)
		draw_string_outline(f, Vector2(c.x - ts.x * 0.5, SIZE + 18.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 6, Comic.INK)
		draw_string(f, Vector2(c.x - ts.x * 0.5, SIZE + 18.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Comic.CREAM)
