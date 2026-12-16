class_name AwardsShow
extends CanvasLayer
## The Caper Awards ceremony. One card per player slides in, holds ~3 s, slides out. Any key or click skips the card.
## Host: add this node (name it "AwardsShow", same path on every peer), then call host_run(stats.snapshot()).
## The host picks the awards and sends the results to everyone by RPC, so all peers see the same show.
## Offline / tests / previews: start_local(results). Emits `finished` after the last card (or when skipped through).

signal finished

const THEME: Theme = preload("res://ui_theme/capers_theme.tres")
const BANGERS: Font = preload("res://ui_theme/fonts/Bangers-Regular.ttf")
const NAVY: Color = Color("0f1a3a")
const CREAM: Color = Color("fff4d6")
const CARD_SIZE: Vector2 = Vector2(860.0, 430.0)
const T_IN: float = 0.5
const T_HOLD: float = 2.2
const T_OUT: float = 0.35
const SKIP_OUT: float = 0.15 ## a skipped card still leaves quickly instead of popping

var card_seconds: float = T_IN + T_HOLD + T_OUT ## ~3 s per card
var _results: Array[Dictionary] = []
var _idx: int = -1
var _t: float = 0.0
var _out_start: float = T_IN + T_HOLD
var _running: bool = false
var _skipped: bool = false

var _root: Control
var _dim: ColorRect
var _card: PanelContainer
var _ribbon: PanelContainer
var _kicker: Label
var _name_label: Label
var _title_label: Label
var _blurb_label: Label
var _counter: Label
var _hint: Label


func _ready() -> void:
	layer = 80
	_ensure_built()


func _ensure_built() -> void:
	if _root == null:
		_build()
		_root.visible = false


## The results the show is (or was) presenting. Format: [{peer_id, name, color_index, award_id, title, blurb, value}].
func get_results() -> Array[Dictionary]:
	return _results


## Host only: pick awards from `snapshot` (RunStats.snapshot()) and show them on every peer.
func host_run(snapshot: Dictionary, rng_seed: int = -1) -> void:
	var online: bool = _net_online()
	if online and not multiplayer.is_server():
		push_warning("AwardsShow.host_run is host-only")
		return
	var seed_value: int = rng_seed if rng_seed >= 0 else int(Time.get_ticks_usec())
	var res: Array[Dictionary] = AwardPicker.pick(snapshot, players_for(snapshot), AwardPicker.load_awards(), seed_value)
	var log: Node = _autoload("Log")
	if log != null:
		log.call("event", "awards", {"results": res.map(func(r: Dictionary) -> String: return "%s:%s" % [r["peer_id"], r["award_id"]])})
	if online:
		_play.rpc(res)
	else:
		start_local(res)


## Player list [{peer_id, name, color_index}] from the Net registry, plus anyone who only appears in the snapshot.
static func players_for(snapshot: Dictionary) -> Array:
	var out: Array = []
	var seen: Dictionary = {}
	var net: Node = _autoload("Net")
	if net != null:
		for id: int in (net.get("players") as Dictionary):
			out.append({"peer_id": id, "name": net.call("get_player_name", id), "color_index": net.call("get_color_index", id)})
			seen[id] = true
	for key: Variant in snapshot:
		if not seen.has(int(key)):
			out.append({"peer_id": int(key), "name": "Player %d" % (out.size() + 1), "color_index": out.size()})
			seen[int(key)] = true
	return out


## Autoloads are fetched by path so this script also compiles in headless unit tests.
static func _autoload(autoload_name: String) -> Node:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	return null if tree == null else tree.root.get_node_or_null(autoload_name)


static func _net_online() -> bool:
	var net: Node = _autoload("Net")
	return net != null and bool(net.get("is_online"))


@rpc("authority", "call_local", "reliable")
func _play(results: Array) -> void:
	var typed: Array[Dictionary] = []
	for r: Variant in results:
		typed.append(r as Dictionary)
	start_local(typed)


## Play the show for `results` on this peer only.
func start_local(results: Array[Dictionary]) -> void:
	_results = results
	_idx = -1
	if results.is_empty():
		finished.emit()
		return
	_ensure_built()
	_running = true
	_root.visible = true
	_next_card()


func skip() -> void:
	if not _running or _skipped:
		return
	_skipped = true
	_out_start = maxf(_t, T_IN)
	_t = _out_start


func is_running() -> bool:
	return _running


func _input(event: InputEvent) -> void:
	if not _running:
		return
	var k: InputEventKey = event as InputEventKey
	var m: InputEventMouseButton = event as InputEventMouseButton
	if (k != null and k.pressed and not k.echo) or (m != null and m.pressed):
		skip()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not _running:
		return
	_t += delta
	var size: Vector2 = _root.size
	var centre: Vector2 = (size - CARD_SIZE) * 0.5
	var x: float = centre.x
	if _t < T_IN:
		var k: float = _t / T_IN
		x = lerpf(-CARD_SIZE.x - 40.0, centre.x, _ease_out_back(k))
	elif _t > _out_start:
		var k2: float = clampf((_t - _out_start) / _out_len(), 0.0, 1.0)
		x = lerpf(centre.x, size.x + 40.0, k2 * k2)
		if k2 >= 1.0:
			_next_card()
			return
	_card.position = Vector2(x, centre.y)
	_card.rotation = deg_to_rad(-2.0 + 2.0 * clampf(_t / T_IN, 0.0, 1.0))
	_card.pivot_offset = CARD_SIZE * 0.5


func _out_len() -> float:
	return SKIP_OUT if _skipped else T_OUT


func _next_card() -> void:
	_idx += 1
	if _idx >= _results.size():
		_running = false
		_root.visible = false
		finished.emit()
		return
	_t = 0.0
	_skipped = false
	_out_start = T_IN + T_HOLD
	_show_result(_results[_idx])
	Sfx.play(&"pickup", 0.0, 0.9 + 0.08 * _idx)
	if _idx == _results.size() - 1:
		Sfx.play(&"ui_confirm", -3.0, 1.2)


func _show_result(r: Dictionary) -> void:
	var col: Color = player_color(int(r.get("color_index", 0)))
	var ink: Color = NAVY if col.get_luminance() > 0.45 else Color.WHITE
	_card.add_theme_stylebox_override("panel", _box(CREAM, col, 10, 22))
	_ribbon.add_theme_stylebox_override("panel", _box(col, NAVY, 5, 12, false))
	_name_label.text = String(r.get("name", "?")).to_upper()
	_name_label.add_theme_color_override("font_color", ink)
	_name_label.add_theme_color_override("font_outline_color", NAVY if ink == Color.WHITE else col)
	_title_label.text = String(r.get("title", ""))
	_title_label.add_theme_color_override("font_color", col.darkened(0.25) if col.get_luminance() > 0.45 else col)
	_blurb_label.text = String(r.get("blurb", ""))
	_counter.text = "%d / %d" % [_idx + 1, _results.size()]
	_kicker.text = "AND THE AWARD GOES TO..." if _idx < _results.size() - 1 else "AND FINALLY..."
	var long_title: bool = _title_label.text.length() > 16
	_title_label.add_theme_font_size_override("font_size", 78 if long_title else 100)


static func player_color(color_index: int) -> Color:
	return Mats.PALETTE[Mats.PLAYER_COLORS[color_index % Mats.PLAYER_COLORS.size()]] as Color


static func _ease_out_back(k: float) -> float:
	var c1: float = 1.4
	var c3: float = c1 + 1.0
	return 1.0 + c3 * pow(k - 1.0, 3.0) + c1 * pow(k - 1.0, 2.0)


static func _box(fill: Color, border: Color, border_w: int, radius: int, shadow: bool = true) -> StyleBoxFlat:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = border
	s.set_border_width_all(border_w)
	s.set_corner_radius_all(radius)
	s.shadow_color = Color(0, 0, 0, 0.45 if shadow else 0.0)
	s.shadow_size = 18 if shadow else 0
	s.shadow_offset = Vector2(8, 10)
	s.content_margin_left = 36
	s.content_margin_right = 36
	s.content_margin_top = 16
	s.content_margin_bottom = 20
	return s


func _label(parent: Control, size_px: int, color: Color, align: HorizontalAlignment, use_bangers: bool) -> Label:
	var l: Label = Label.new()
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", color)
	if use_bangers:
		l.add_theme_font_override("font", BANGERS)
	parent.add_child(l)
	return l


func _build() -> void:
	_root = Control.new()
	_root.theme = THEME
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_dim = ColorRect.new()
	_dim.color = Color(NAVY, 0.88)
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_dim)
	var head: Label = _label(_root, 44, Color("f5b800"), HORIZONTAL_ALIGNMENT_CENTER, true)
	head.text = "THE CAPER AWARDS"
	head.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	head.offset_top = 28.0
	head.offset_bottom = 90.0
	head.add_theme_color_override("font_outline_color", Color("e63946"))
	head.add_theme_constant_override("outline_size", 10)

	_card = PanelContainer.new()
	_card.custom_minimum_size = CARD_SIZE
	_card.size = CARD_SIZE
	_root.add_child(_card)
	var col: VBoxContainer = VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	_card.add_child(col)
	_kicker = _label(col, 22, NAVY, HORIZONTAL_ALIGNMENT_CENTER, true)
	_ribbon = PanelContainer.new()
	col.add_child(_ribbon)
	_name_label = _label(_ribbon, 46, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, true)
	_name_label.add_theme_constant_override("outline_size", 6)
	_title_label = _label(col, 100, NAVY, HORIZONTAL_ALIGNMENT_CENTER, true)
	_title_label.add_theme_constant_override("outline_size", 0)
	_title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_blurb_label = _label(col, 26, NAVY, HORIZONTAL_ALIGNMENT_CENTER, false)
	_blurb_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_blurb_label.custom_minimum_size = Vector2(0, 76)
	var foot: HBoxContainer = HBoxContainer.new()
	col.add_child(foot)
	_counter = _label(foot, 18, NAVY.lightened(0.3), HORIZONTAL_ALIGNMENT_LEFT, false)
	_counter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hint = _label(foot, 18, NAVY.lightened(0.3), HORIZONTAL_ALIGNMENT_RIGHT, false)
	_hint.text = "any key to skip"
