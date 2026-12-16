class_name KnockoutOverlay
extends ScaledLayer
## Knocked-out and caught feedback for the local player (UX_DIRECTION 3.14). Lives BELOW the HUD (layer 2) so the grey-out only
## touches the world: 60% desaturation, a dark-red vignette, a centre card "KNOCKED OUT" with "Teammates see you" and the
## quick-chat shortcut. The arrow to the nearest teammate is WaypointLayer's (it switches to a teammate target while you are down).
## Caught (in the cells): cell bars wipe in from the top, then settle.

var _grey: ColorRect
var _grey_mat: ShaderMaterial
var _vig: ColorRect
var _vig_mat: ShaderMaterial
var _card: Control
var _bars: Control
var _down: bool = false
var _caged: bool = false
var _local: Player
var demo_down: bool = false
var demo_caged: bool = false


func _ready() -> void:
	layer = 2
	make_root()
	_grey = ColorRect.new()
	_grey.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_grey.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_grey_mat = ShaderMaterial.new()
	_grey_mat.shader = preload("res://ui_theme/shaders/desaturate.gdshader")
	_grey.material = _grey_mat
	_grey.visible = false
	root.add_child(_grey)
	_vig = ColorRect.new()
	_vig.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vig_mat = ShaderMaterial.new()
	_vig_mat.shader = preload("res://ui_theme/shaders/vignette.gdshader")
	_vig_mat.set_shader_parameter(&"tint", Color(0.45, 0.02, 0.06))
	_vig.material = _vig_mat
	_vig.visible = false
	root.add_child(_vig)
	_build_card()
	_bars = Control.new()
	_bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bars.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bars.draw.connect(_draw_bars)
	_bars.visible = false
	root.add_child(_bars)


func _build_card() -> void:
	_card = Control.new()
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.visible = false
	root.add_child(_card)
	var panel: PanelContainer = Comic.panel(&"ComicCream")
	_card.add_child(panel)
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	panel.add_child(v)
	var title: Label = Comic.label(v, "KNOCKED OUT", &"MomentTitle")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var sub: Label = Comic.label(v, "TEAMMATES SEE YOU", &"HudChipInk")
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	row.add_child(KeyCap.make(&"quick_chat", 22))
	row.add_child(KeyCap.make(&"", 22))
	(row.get_child(1) as KeyCap).set_text_glyph("6")
	Comic.label(row, "HELP, REVIVE ME!", &"HudChipInk")
	_card.set_meta(&"panel", panel)


func _process(_delta: float) -> void:
	if _local == null or not is_instance_valid(_local):
		_local = PromptHud.find_local_player(get_tree())
	var down: bool = demo_down or (_local != null and _local.knocked_out)
	var caged: bool = demo_caged or (_local != null and _local.caged)
	if down != _down:
		_down = down
		_set_down(down)
	if caged != _caged:
		_caged = caged
		_set_caged(caged)
	if _down:
		var panel: Control = _card.get_meta(&"panel")
		_card.size = panel.size
		_card.position = Vector2((canvas_size().x - panel.size.x) * 0.5, canvas_size().y * 0.14)


func _set_down(on: bool) -> void:
	_grey.visible = on
	_vig.visible = on
	_card.visible = on
	var tw: Tween = create_tween().set_parallel(true)
	# tween_method, not tween_property: headless runs have no compiled shader, so "shader_parameter/..." is not a property there.
	var g0: float = float(_grey_mat.get_shader_parameter(&"amount")) if _grey_mat.get_shader_parameter(&"amount") != null else 0.0
	var v0: float = float(_vig_mat.get_shader_parameter(&"strength")) if _vig_mat.get_shader_parameter(&"strength") != null else 0.0
	tw.tween_method(func(v: float) -> void: _grey_mat.set_shader_parameter(&"amount", v), g0, 0.6 if on else 0.0, 0.0 if Comic.reduce_motion() else 0.35)
	tw.tween_method(func(v: float) -> void: _vig_mat.set_shader_parameter(&"strength", v), v0, 0.75 if on else 0.0, 0.35)
	if on:
		_set_down_deferred.call_deferred()
	else:
		tw.chain().tween_callback(func() -> void:
			_grey.visible = _down
			_vig.visible = _down)


func _set_down_deferred() -> void:
	Comic.slam(_card)


func _set_caged(on: bool) -> void:
	_bars.visible = on
	if on and not Comic.reduce_motion():
		_bars.modulate.a = 1.0
		_bars.position.y = -canvas_size().y
		var tw: Tween = create_tween()
		tw.tween_property(_bars, "position:y", 0.0, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_interval(0.6)
		tw.tween_property(_bars, "modulate:a", 0.35, 0.4)
	else:
		_bars.position.y = 0.0


func _draw_bars() -> void:
	var cs: Vector2 = canvas_size()
	var n: int = 9
	var gap: float = cs.x / float(n)
	for i: int in n:
		var x: float = gap * (float(i) + 0.5)
		_bars.draw_rect(Rect2(x - 12, 0, 24, cs.y), Comic.INK)
		_bars.draw_rect(Rect2(x - 7, 0, 14, cs.y), Color("9aa3c2"))
	_bars.draw_rect(Rect2(0, 0, cs.x, 22), Comic.INK)
	_bars.draw_rect(Rect2(0, cs.y - 22, cs.x, 22), Comic.INK)
