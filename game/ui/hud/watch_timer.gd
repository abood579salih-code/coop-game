class_name WatchTimer
extends Control
## Top-right collapse timer (HUD_STYLE_V2 5.6): an ink plate with a watch icon and M:SS in Bowlby One 64, an exit icon when an
## escape is planted. Shown only in GETAWAY. Under 20 s the plate turns red-deep with a red offset plate and the digits punch every
## second.

const WARN_SECONDS: float = 20.0
const ICON: float = 44.0
const HEIGHT: float = 72.0

var _plate: Control
var _time: Label
var _holder: Control
var _exit: TextureRect
var _total: float = 0.0
var _last_sec: int = -1
var _danger: bool = false
## Demo hook: {left, total, exit}
var demo: Dictionary = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plate = Comic.plate(&"PlateInk", Comic.CREAM)
	add_child(_plate)
	var h: HBoxContainer = HBoxContainer.new()
	h.add_theme_constant_override(&"separation", 14)
	Comic.plate_content(_plate).add_child(h)
	var watch: TextureRect = _tex(ICON)
	watch.texture = Comic.icon("timer")
	h.add_child(watch)
	_time = Comic.label(null, "0:00", &"TNumeral64")
	var font: Font = _time.get_theme_font(&"font")
	_holder = Control.new() # Bowlby's line is taller than the plate: the label overflows its holder, centred
	_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_holder.custom_minimum_size = Vector2(font.get_string_size("0:00", HORIZONTAL_ALIGNMENT_LEFT, -1, Comic.T_TITLE).x + 8.0, HEIGHT - 18.0)
	h.add_child(_holder)
	_holder.add_child(_time)
	_time.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	_time.grow_vertical = Control.GROW_DIRECTION_BOTH
	_exit = _tex(36.0)
	_exit.texture = Comic.icon("exit")
	h.add_child(_exit)
	visible = false


func _tex(px: float) -> TextureRect:
	var t: TextureRect = TextureRect.new()
	t.custom_minimum_size = Vector2(px, px)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


static func format_time(seconds: float) -> String:
	var s: int = maxi(ceili(seconds), 0)
	return "%d:%02d" % [s / 60, s % 60]


func _process(_delta: float) -> void:
	var on: bool = (Game.phase == Game.Phase.GETAWAY) or not demo.is_empty()
	if not on:
		visible = false
		_total = 0.0
		_last_sec = -1
		return
	var left: float = float(demo.get("left", Game.collapse_time_left))
	if _total <= 0.0 or left > _total:
		_total = float(demo.get("total", maxf(left, 1.0)))
	if not visible:
		visible = true
		Comic.pop_in(_plate)
	var plant: String = String(demo.get("exit", Game.planted_escape))
	_exit.visible = plant != ""
	_time.text = format_time(left)
	_set_danger(left < WARN_SECONDS)
	var sec: int = maxi(ceili(left), 0)
	if sec != _last_sec:
		_last_sec = sec
		if _danger:
			Comic.punch(_plate)
	_plate.size = Vector2.ZERO # shrinks back when the exit icon goes away
	size = _plate.custom_minimum_size


func _set_danger(on: bool) -> void:
	if on == _danger:
		return
	_danger = on
	var sb: StyleBoxFlat = Comic.plate_face(_plate).get_theme_stylebox(&"panel") as StyleBoxFlat
	sb.bg_color = Comic.RED_DEEP if on else Color(Comic.INK, 0.96)
	sb.border_color = Comic.RED if on else Comic.CREAM
	Comic.plate_set_accent(_plate, Comic.RED if on else Comic.CREAM)
