class_name Comic
extends RefCounted
## Shared look-and-motion helpers for every HUD piece (docs/UX_DIRECTION.md section 2): palette, comic panels with the
## halftone dot grid, and the motion vocabulary (pop in, fade out, punch, slam). Static only; no state besides two cached materials.

const INK: Color = Color("0a0f24")
const NAVY: Color = Color("0f1a3a")
const CREAM: Color = Color("fff4d6")
const GOLD: Color = Color("f5b800")
const RED: Color = Color("e63946")
const GREEN: Color = Color("6bd968")
const GREY: Color = Color("8d96b5")
const HALFTONE: Shader = preload("res://ui_theme/shaders/halftone.gdshader")
const RING: Shader = preload("res://ui_theme/shaders/ring.gdshader")
const ICON_DIR: String = "res://ui_theme/icons/"

static var _ht_light: ShaderMaterial
static var _ht_dark: ShaderMaterial
static var _icons: Dictionary = {}


static func icon(name: String) -> Texture2D:
	if not _icons.has(name):
		var path: String = ICON_DIR + name + ".svg"
		_icons[name] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _icons[name]


## A comic caption box. kind: ComicNavy, ComicCream, ComicChip (gold, skewed header), ComicDanger, ComicTight.
## Navy and ink-heavy kinds get light dots, cream and gold get dark dots.
static func panel(kind: StringName = &"ComicNavy") -> PanelContainer:
	var p: PanelContainer = PanelContainer.new()
	p.theme_type_variation = kind
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.material = halftone(kind == &"ComicCream" or kind == &"ComicChip")
	return p


static func halftone(dark_dots: bool) -> ShaderMaterial:
	if _ht_light == null:
		_ht_light = ShaderMaterial.new()
		_ht_light.shader = HALFTONE
		_ht_dark = ShaderMaterial.new()
		_ht_dark.shader = HALFTONE
		_ht_dark.set_shader_parameter(&"dot_color", Color(0.04, 0.06, 0.14, 0.10))
	return _ht_dark if dark_dots else _ht_light


static func label(parent: Node, text: String, variation: StringName) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.theme_type_variation = variation
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if parent != null:
		parent.add_child(l)
	return l


static func ring_material(fill: Color = GOLD) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = RING
	m.set_shader_parameter(&"fill_color", fill)
	return m


# --- motion ---------------------------------------------------------------------------------------------------------

static func reduce_motion() -> bool:
	return HudSettings.reduce_motion


static func _center_pivot(c: Control) -> void:
	c.pivot_offset = c.size * 0.5


## Appear: 160 ms, scale 0.85 to 1 with TRANS_BACK / EASE_OUT (fade only under reduce motion).
static func pop_in(c: Control) -> void:
	if c == null or not c.is_inside_tree():
		return
	var tw: Tween = c.create_tween().set_parallel(true)
	c.modulate.a = 0.0
	tw.tween_property(c, "modulate:a", 1.0, 0.12)
	if not reduce_motion():
		_center_pivot(c)
		c.scale = Vector2(0.85, 0.85)
		tw.tween_property(c, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Disappear: 100 ms fade, EASE_IN, then hide.
static func fade_out(c: Control) -> void:
	if c == null or not c.is_inside_tree() or not c.visible:
		return
	var tw: Tween = c.create_tween()
	tw.tween_property(c, "modulate:a", 0.0, 0.1).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void: c.visible = false)


## Value change: 220 ms punch to 1.12 and back.
static func punch(c: Control) -> void:
	if c == null or not c.is_inside_tree() or reduce_motion():
		return
	_center_pivot(c)
	var tw: Tween = c.create_tween()
	tw.tween_property(c, "scale", Vector2(1.12, 1.12), 0.09).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "scale", Vector2.ONE, 0.13).set_ease(Tween.EASE_IN_OUT)


## Stamps and moment cards: scale 1.6 to 1 in 90 ms.
static func slam(c: Control) -> void:
	if c == null or not c.is_inside_tree():
		return
	c.modulate.a = 1.0
	if reduce_motion():
		return
	_center_pivot(c)
	c.scale = Vector2(1.6, 1.6)
	c.create_tween().tween_property(c, "scale", Vector2.ONE, 0.09).set_ease(Tween.EASE_OUT)


## Looping pulse for an active danger state, 1 Hz. Returns 0..1.
static func pulse01(time_s: float) -> float:
	return 0.5 + 0.5 * sin(time_s * TAU)
