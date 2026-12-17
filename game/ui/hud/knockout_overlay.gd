class_name KnockoutOverlay
extends ScaledLayer
## Knocked-out and caught feedback for the local player (HUD_STYLE_V2 5.10). Lives BELOW the HUD (layer 2) so it only touches the
## world: the world desaturates to 0.4 through the WorldEnvironment adjustment (no screen-reading shader), an ink edge halftone
## vignette holds at 0.8, and a cream KNOCKED OUT card with a red offset plate slams in at (960, 300). The arrow to the nearest
## teammate is WaypointLayer's. Caught (in the cells): cell bars wipe in from the top, then settle.

const CARD_CENTER: Vector2 = Vector2(960.0, 300.0)
const DOWN_AMOUNT: float = 0.8
const DOWN_SATURATION: float = 0.4
const EASE_TIME: float = 0.35

var _vig: ColorRect
var _vig_mat: ShaderMaterial
var _card: Control
var _bars: Control
var _down: bool = false
var _caged: bool = false
var _amount: float = 0.0 ## vignette amount, eased in _process (no tweened shader parameters: headless has none)
var _sat: float = 1.0 ## world saturation, eased the same way
var _env: Environment
var _env_was: Array = [] ## [adjustment_enabled, adjustment_saturation] before we touched it
var _local: Player
var _bars_tw: Tween
var demo_down: bool = false
var demo_caged: bool = false


func _ready() -> void:
	layer = 2
	make_root()
	_vig = ColorRect.new()
	_vig.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vig_mat = Comic.edge_halftone_material(Comic.INK)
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


func _exit_tree() -> void:
	if _bars_tw != null and _bars_tw.is_valid():
		_bars_tw.kill()
	_restore_env()


func _build_card() -> void:
	_card = Comic.plate(&"PlateCream", Comic.RED)
	_card.visible = false
	root.add_child(_card)
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	Comic.plate_content(_card).add_child(v)
	var title: Label = Comic.label(v, "KNOCKED OUT", &"TTitle")
	title.add_theme_color_override(&"font_color", Comic.INK)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	row.add_child(KeyCap.make(&"quick_chat", 24))
	row.add_child(KeyCap.make(&"", 24))
	(row.get_child(1) as KeyCap).set_text_glyph("6")
	var sub: Label = Comic.label(row, "HELP, REVIVE ME!", &"TLabel")
	sub.add_theme_color_override(&"font_color", Comic.INK)


func _process(delta: float) -> void:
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
	var rate: float = delta / (0.001 if Comic.reduce_motion() else EASE_TIME)
	_amount = move_toward(_amount, DOWN_AMOUNT if _down else 0.0, rate * DOWN_AMOUNT)
	_sat = move_toward(_sat, DOWN_SATURATION if _down else 1.0, rate * (1.0 - DOWN_SATURATION))
	_vig.visible = _amount > 0.001
	if _vig.visible:
		_vig_mat.set_shader_parameter(&"amount", _amount)
	_apply_env()
	if _down:
		_card.size = Vector2.ZERO
		_card.position = CARD_CENTER - _card.size * 0.5


func _set_down(on: bool) -> void:
	_card.visible = on
	if on:
		_set_down_deferred.call_deferred()


func _set_down_deferred() -> void:
	if not is_inside_tree() or _card == null:
		return
	Comic.slam(_card)


## World desaturation: WorldEnvironment.adjustment_saturation, restored when we get up.
func _apply_env() -> void:
	if _env == null:
		if _sat >= 1.0:
			return
		var we: WorldEnvironment = _find_world_env()
		if we == null or we.environment == null:
			return
		_env = we.environment
		_env_was = [_env.adjustment_enabled, _env.adjustment_saturation]
		_env.adjustment_enabled = true
	_env.adjustment_saturation = _sat
	if _sat >= 1.0:
		_restore_env()


func _restore_env() -> void:
	if _env != null and not _env_was.is_empty():
		_env.adjustment_enabled = _env_was[0]
		_env.adjustment_saturation = _env_was[1]
	_env = null
	_env_was = []


func _find_world_env() -> WorldEnvironment:
	var scene: Node = get_tree().current_scene
	if scene == null:
		return null
	var found: Array[Node] = scene.find_children("*", "WorldEnvironment", true, false)
	return null if found.is_empty() else found[0] as WorldEnvironment


func _set_caged(on: bool) -> void:
	_bars.visible = on
	if on and not Comic.reduce_motion():
		_bars.modulate.a = 1.0
		_bars.position.y = -canvas_size().y
		if _bars_tw != null and _bars_tw.is_valid():
			_bars_tw.kill()
		var tw: Tween = create_tween()
		_bars_tw = tw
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
