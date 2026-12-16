class_name MonologueStrip
extends CanvasLayer
## What teammates see: "THE COLLECTOR IS MONOLOGUING - Patience ███░░░" so they know the clock.

const THEME_PATH: String = "res://ui_theme/capers_theme.tres"
const BLOCKS: int = 10

var _m: Monologue
var _title: Label
var _meter: Label
var _hint: Label
var _panel: PanelContainer


func _init() -> void:
	layer = 25
	name = "MonologueStrip"


func bind(m: Monologue) -> void:
	_m = m
	if is_inside_tree():
		_m.view_changed.connect(_refresh)
		_refresh()


## Pure helper (unit tested): "███░░░░░░░" for a 0..1 fraction.
static func bar_text(fraction: float, blocks: int = BLOCKS) -> String:
	var n: int = clampi(ceili(fraction * blocks - 0.0001), 0, blocks)
	return "█".repeat(n) + "░".repeat(blocks - n)


func _ready() -> void:
	var root: Control = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = load(THEME_PATH) as Theme
	add_child(root)
	_panel = PanelContainer.new()
	_panel.theme_type_variation = &"HudPanel"
	_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.offset_top = 14
	root.add_child(_panel)
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 0)
	_panel.add_child(vb)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	vb.add_child(row)
	_title = Label.new()
	_title.theme_type_variation = &"HudLabel"
	row.add_child(_title)
	_meter = Label.new()
	_meter.theme_type_variation = &"HudLabel"
	row.add_child(_meter)
	_hint = Label.new()
	_hint.theme_type_variation = &"HudSmallLabel"
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_hint)
	if _m != null:
		_m.view_changed.connect(_refresh)
		_refresh()


func _refresh() -> void:
	if _m == null or _title == null:
		return
	var who: String = ""
	var net: Node = get_node_or_null("/root/Net")
	if net != null and net.has_method("get_player_name"):
		who = str(net.call("get_player_name", _m.peer_id))
	var verb: String = "PERFORMING" if _m.silent else "MONOLOGUING"
	_title.text = "%s IS %s" % [_m.banner, verb]
	_meter.text = "Patience  " + bar_text(_m.patience / MonologueMeter.MAX_PATIENCE)
	_hint.text = ("%s is on stage. Finish the heist, or free them at the stage prop!" % who) if who != "" and who != "?" \
			else "A hero is on stage. Finish the heist, or free them at the stage prop!"
	var low: bool = _m.patience < 25.0
	_meter.modulate = Color(1, 0.45, 0.45) if low else Color.WHITE
	_panel.visible = _m.active
