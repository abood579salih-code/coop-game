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
## HUD_STYLE_V2 section 2 additions.
const INK_2: Color = Color("1b2244") ## tracks, empty slot face, cooldown face, inactive alarm segment
const CREAM_SHADE: Color = Color("e0cf9f") ## key cap lip, pressed cream
const GOLD_DEEP: Color = Color("b98500") ## lip and pressed state of gold parts
const RED_DEEP: Color = Color("9c1f2b") ## face of any red plate that carries cream text
## Type scale (HUD_STYLE_V2 section 3). Nothing smaller than T_MIN exists.
const T_TITLE: int = 64
const T_HEAD: int = 40
const T_CAPTION: int = 32
const T_OBJECTIVE: int = 28
const T_PROMPT: int = 26
const T_LABEL: int = 22
const T_MIN: int = 20
## Plate geometry: the spot-colour plate sits this far right and down of the face, out of register until it snaps in.
const PLATE_OFFSET: Vector2 = Vector2(6, 6)
const PLATE_SKEW: float = 0.14
const HALFTONE: Shader = preload("res://ui_theme/shaders/halftone.gdshader")
const RING: Shader = preload("res://ui_theme/shaders/ring.gdshader")
const HALFTONE_FADE: Shader = preload("res://ui_theme/shaders/halftone_fade.gdshader")
const HOLD_RING: Shader = preload("res://ui_theme/shaders/hold_ring.gdshader")
const SLOT_WIPE: Shader = preload("res://ui_theme/shaders/slot_wipe.gdshader")
const EDGE_HALFTONE: Shader = preload("res://ui_theme/shaders/edge_halftone.gdshader")
const ICON_DIR: String = "res://ui_theme/icons/"

static var _ht_light: ShaderMaterial
static var _ht_dark: ShaderMaterial
static var _icons: Dictionary = {}
static var _fade_mats: Dictionary = {} ## size class (Vector2i) -> shared halftone_fade material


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

# --- plates (HUD_STYLE_V2 section 4) ----------------------------------------------------------------------------------

## Face stylebox for a plate kind (PlateInk, PlateCream, PlateGold, PlateDanger). accent is the stripe / offset colour.
static func plate_style(face: StringName, accent: Color) -> StyleBoxFlat:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.skew = Vector2(-PLATE_SKEW, 0.0) ## Godot's negative x skew leans the top edge to the right
	s.anti_aliasing = true
	s.anti_aliasing_size = 1.0
	s.shadow_size = 0
	s.corner_detail = 1
	match face:
		&"PlateCream":
			s.bg_color = CREAM
			s.set_border_width_all(3)
			s.border_color = INK
			s.corner_radius_bottom_right = 14
			_margins(s, 18, 8, 18, 10)
		&"PlateGold":
			s.bg_color = GOLD
			s.set_border_width_all(3)
			s.border_color = INK
			_margins(s, 14, 6, 14, 8)
		&"PlateDanger":
			s.bg_color = RED_DEEP
			s.border_width_left = 8
			s.border_color = RED
			s.corner_radius_bottom_right = 14
			_margins(s, 24, 6, 22, 8)
		_: # PlateInk
			s.bg_color = Color(INK, 0.96)
			s.border_width_left = 8
			s.border_color = accent
			s.corner_radius_bottom_right = 14
			_margins(s, 24, 8, 22, 10)
	return s


static func _margins(s: StyleBoxFlat, l: float, t: float, r: float, b: float) -> void:
	s.content_margin_left = l
	s.content_margin_top = t
	s.content_margin_right = r
	s.content_margin_bottom = b


## One slanted face with a spot-colour plate printed out of register behind it and a halftone fade bleeding in from the
## trailing edge. Add your content to plate_content(p). Nodes: Offset (Panel), Face (Panel), Fade (ColorRect), Content.
## Faces PlateInk / PlateCream / PlateGold / PlateDanger; accent colours the offset plate (and the PlateInk stripe).
static func plate(face: StringName = &"PlateInk", accent: Color = GOLD) -> Control:
	var p: Control = Control.new()
	p.name = "Plate"
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.set_meta(&"plate_face", face)
	var off: Panel = Panel.new()
	off.name = "Offset"
	off.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ob: StyleBoxFlat = StyleBoxFlat.new()
	ob.bg_color = accent
	ob.skew = Vector2(-PLATE_SKEW, 0.0)
	ob.anti_aliasing = true
	ob.corner_detail = 1
	if face != &"PlateGold":
		ob.corner_radius_bottom_right = 14
	off.add_theme_stylebox_override(&"panel", ob)
	p.add_child(off)
	off.set_anchors_preset(Control.PRESET_FULL_RECT)
	var fc: Panel = Panel.new()
	fc.name = "Face"
	fc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style: StyleBoxFlat = plate_style(face, accent)
	fc.add_theme_stylebox_override(&"panel", style)
	p.add_child(fc)
	fc.set_anchors_preset(Control.PRESET_FULL_RECT)
	var fade: ColorRect = ColorRect.new()
	fade.name = "Fade"
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade.color = Color.WHITE
	p.add_child(fade)
	fade.anchor_left = 0.6
	fade.anchor_right = 1.0
	fade.anchor_bottom = 1.0
	fade.offset_left = 0.0
	fade.offset_right = 0.0
	fade.offset_top = 0.0
	fade.offset_bottom = 0.0
	var dark_face: bool = face == &"PlateInk" or face == &"PlateDanger"
	fade.set_meta(&"dots", Color(accent, 0.22) if dark_face else Color(INK, 0.10))
	var content: MarginContainer = MarginContainer.new()
	content.name = "Content"
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override(&"margin_left", int(style.content_margin_left))
	content.add_theme_constant_override(&"margin_top", int(style.content_margin_top))
	content.add_theme_constant_override(&"margin_right", int(style.content_margin_right))
	content.add_theme_constant_override(&"margin_bottom", int(style.content_margin_bottom))
	p.add_child(content)
	content.set_anchors_preset(Control.PRESET_FULL_RECT)
	plate_set_offset(p, PLATE_OFFSET)
	# The Plate is a plain Control: its minimum size follows the content, and the Fade follows the plate size.
	content.minimum_size_changed.connect(func() -> void: p.custom_minimum_size = content.get_combined_minimum_size())
	p.resized.connect(func() -> void: _sync_fade(p))
	p.custom_minimum_size = content.get_combined_minimum_size()
	return p


static func plate_content(p: Control) -> MarginContainer:
	return p.get_node("Content") as MarginContainer


static func plate_face(p: Control) -> Panel:
	return p.get_node("Face") as Panel


static func plate_offset_node(p: Control) -> Panel:
	return p.get_node("Offset") as Panel


static func is_plate(c: Control) -> bool:
	return c != null and c.has_meta(&"plate_face") and c.has_node("Offset")


## Move the out-of-register plate: v is its displacement from the face in px, (6, 6) at rest.
static func plate_set_offset(p: Control, v: Vector2) -> void:
	var o: Panel = plate_offset_node(p)
	o.offset_left = v.x
	o.offset_top = v.y
	o.offset_right = v.x
	o.offset_bottom = v.y


static func plate_get_offset(p: Control) -> Vector2:
	var o: Panel = plate_offset_node(p)
	return Vector2(o.offset_left, o.offset_top)


## Recolour the spot-colour plate (state changes: gold ready, red blocked, ink cooldown).
static func plate_set_accent(p: Control, accent: Color) -> void:
	var sb: StyleBox = plate_offset_node(p).get_theme_stylebox(&"panel")
	if sb is StyleBoxFlat:
		(sb as StyleBoxFlat).bg_color = accent


static func _sync_fade(p: Control) -> void:
	var fade: ColorRect = p.get_node_or_null("Fade") as ColorRect
	if fade == null or p.size.x < 8.0:
		return
	var key: Vector2i = Vector2i(roundi(p.size.x * 0.4 / 8.0) * 8, roundi(p.size.y / 8.0) * 8)
	var dots: Color = fade.get_meta(&"dots", Color(GOLD, 0.22))
	var mk: String = "%s:%s" % [key, dots.to_html()]
	if not _fade_mats.has(mk):
		var m: ShaderMaterial = ShaderMaterial.new()
		m.shader = HALFTONE_FADE
		m.set_shader_parameter(&"px_size", Vector2(p.size.x * 0.4, p.size.y))
		m.set_shader_parameter(&"dot_color", dots)
		m.set_shader_parameter(&"slant", PLATE_SKEW)
		_fade_mats[mk] = m
	fade.material = _fade_mats[mk]


static func hold_ring_material(fill: Color = GOLD) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = HOLD_RING
	m.set_shader_parameter(&"fill_color", fill)
	return m


static func slot_wipe_material() -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = SLOT_WIPE
	return m


static func edge_halftone_material(tint: Color = RED) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = EDGE_HALFTONE
	m.set_shader_parameter(&"tint", tint)
	return m


# --- motion ---------------------------------------------------------------------------------------------------------

static func reduce_motion() -> bool:
	return HudSettings.reduce_motion


static func _center_pivot(c: Control) -> void:
	c.pivot_offset = c.size * 0.5


## Shifts a plate's three face layers (Face, Fade, Content) together. They are anchored full-rect or edge-anchored, so
## offsets move them without fighting a parent container, which a position tween would.
static func _shift_layers(p: Control, d: Vector2) -> void:
	for n: String in ["Face", "Fade", "Content"]:
		var c: Control = p.get_node_or_null(n) as Control
		if c == null:
			continue
		var base: Vector4 = c.get_meta(&"base_off", Vector4(c.offset_left, c.offset_top, c.offset_right, c.offset_bottom))
		c.set_meta(&"base_off", base)
		c.offset_left = base.x + d.x
		c.offset_top = base.y + d.y
		c.offset_right = base.z + d.x
		c.offset_bottom = base.w + d.y


## Direction (unit-ish) from a control's centre toward the nearest screen edge: where it slides in from.
static func _edge_dir(c: Control) -> Vector2:
	var vs: Vector2 = c.get_viewport_rect().size
	var ctr: Vector2 = c.get_global_rect().get_center()
	var dl: float = ctr.x
	var dr: float = vs.x - ctr.x
	var dt: float = ctr.y
	var db: float = vs.y - ctr.y
	var m: float = minf(minf(dl, dr), minf(dt, db))
	if m == dl:
		return Vector2.LEFT
	if m == dr:
		return Vector2.RIGHT
	if m == dt:
		return Vector2.UP
	return Vector2.DOWN


static func _kill_motion(c: Control) -> void:
	if c.has_meta(&"motion_tween"):
		var old: Tween = c.get_meta(&"motion_tween") as Tween
		if old != null and old.is_valid():
			old.kill()


static func _own(c: Control, tw: Tween) -> void:
	c.set_meta(&"motion_tween", tw)


## Appear. Plate: face fades in and slides 24 px in from its screen edge (140 ms BACK/OUT) while the offset plate lands
## from (16, 16) to (6, 6) 40 ms later (220 ms CUBIC/OUT): the register snap. Other controls: fade plus scale 0.85 to 1.
## Reduce motion: fade only, offset fixed.
static func pop_in(c: Control) -> void:
	if c == null or not c.is_inside_tree():
		return
	_kill_motion(c)
	var tw: Tween = c.create_tween().set_parallel(true)
	_own(c, tw)
	c.visible = true
	c.modulate.a = 0.0
	tw.tween_property(c, "modulate:a", 1.0, 0.12)
	if is_plate(c):
		plate_set_offset(c, PLATE_OFFSET)
		_shift_layers(c, Vector2.ZERO)
		if reduce_motion():
			return
		var dir: Vector2 = _edge_dir(c)
		_shift_layers(c, dir * 24.0)
		plate_set_offset(c, Vector2(16, 16))
		tw.tween_method(func(t: float) -> void: _shift_layers(c, dir * 24.0 * (1.0 - t)), 0.0, 1.0, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_method(func(v: Vector2) -> void: plate_set_offset(c, v), Vector2(16, 16), PLATE_OFFSET, 0.22).set_delay(0.04).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	elif not reduce_motion():
		_center_pivot(c)
		c.scale = Vector2(0.85, 0.85)
		tw.tween_property(c, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Disappear. Plate: offset tucks to (0, 0) in 60 ms, then the face fades and slides 12 px back toward its edge in 100 ms
## (EASE_IN). Other controls: 100 ms fade. Then hidden.
static func fade_out(c: Control) -> void:
	if c == null or not c.is_inside_tree() or not c.visible:
		return
	_kill_motion(c)
	var tw: Tween = c.create_tween()
	_own(c, tw)
	if is_plate(c) and not reduce_motion():
		var dir: Vector2 = _edge_dir(c)
		tw.tween_method(func(v: Vector2) -> void: plate_set_offset(c, v), plate_get_offset(c), Vector2.ZERO, 0.06)
		tw.tween_property(c, "modulate:a", 0.0, 0.1).set_ease(Tween.EASE_IN)
		tw.parallel().tween_method(func(t: float) -> void: _shift_layers(c, dir * 12.0 * t), 0.0, 1.0, 0.1).set_ease(Tween.EASE_IN)
	else:
		tw.tween_property(c, "modulate:a", 0.0, 0.1).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		c.visible = false
		if is_plate(c):
			_shift_layers(c, Vector2.ZERO)
			plate_set_offset(c, PLATE_OFFSET))


## Value change: scale 1.12 in 90 ms and back in 130 ms; a plate's offset kicks to (10, 10) and back. No-op under reduce motion.
static func punch(c: Control) -> void:
	if c == null or not c.is_inside_tree() or reduce_motion():
		return
	_center_pivot(c)
	var tw: Tween = c.create_tween()
	tw.tween_property(c, "scale", Vector2(1.12, 1.12), 0.09).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "scale", Vector2.ONE, 0.13).set_ease(Tween.EASE_IN_OUT)
	if is_plate(c):
		var kick: Tween = c.create_tween()
		kick.tween_method(func(v: Vector2) -> void: plate_set_offset(c, v), PLATE_OFFSET, Vector2(10, 10), 0.09).set_ease(Tween.EASE_OUT)
		kick.tween_method(func(v: Vector2) -> void: plate_set_offset(c, v), Vector2(10, 10), PLATE_OFFSET, 0.13).set_ease(Tween.EASE_IN_OUT)


## Stamps and moment cards: scale 1.6 to 1 in 90 ms (EASE_OUT); a plate's offset flashes cream for one frame and the face
## shakes 4 px for 120 ms. Under reduce motion it only shows the control.
static func slam(c: Control) -> void:
	if c == null or not c.is_inside_tree():
		return
	c.visible = true
	c.modulate.a = 1.0
	if reduce_motion():
		return
	_center_pivot(c)
	c.scale = Vector2(1.6, 1.6)
	c.create_tween().tween_property(c, "scale", Vector2.ONE, 0.09).set_ease(Tween.EASE_OUT)
	if is_plate(c):
		var keep: Color = (plate_offset_node(c).get_theme_stylebox(&"panel") as StyleBoxFlat).bg_color
		plate_set_accent(c, CREAM)
		c.get_tree().process_frame.connect(func() -> void: plate_set_accent(c, keep), CONNECT_ONE_SHOT)
		var sh: Tween = c.create_tween()
		for d: Vector2 in [Vector2(4, 0), Vector2(-4, 2), Vector2(3, -3), Vector2(-2, 2), Vector2.ZERO]:
			sh.tween_callback(_shift_layers.bind(c, d))
			sh.tween_interval(0.024)


## Danger state: the offset plate jumps between (6, 6), (9, 4), (4, 8) every 80 ms until the returned tween is killed
## (call jitter_stop). Returns null under reduce motion or on a non-plate.
static func jitter(c: Control) -> Tween:
	if not is_plate(c) or not c.is_inside_tree() or reduce_motion():
		return null
	jitter_stop(c)
	var tw: Tween = c.create_tween().set_loops()
	for v: Vector2 in [Vector2(6, 6), Vector2(9, 4), Vector2(4, 8)]:
		tw.tween_callback(plate_set_offset.bind(c, v))
		tw.tween_interval(0.08)
	c.set_meta(&"jitter_tween", tw)
	return tw


static func jitter_stop(c: Control) -> void:
	if c != null and c.has_meta(&"jitter_tween"):
		var tw: Tween = c.get_meta(&"jitter_tween") as Tween
		if tw != null and tw.is_valid():
			tw.kill()
		c.remove_meta(&"jitter_tween")
		if is_plate(c):
			plate_set_offset(c, PLATE_OFFSET)


## Looping pulse for an active danger state, 1 Hz. Returns 0..1.
static func pulse01(time_s: float) -> float:
	return 0.5 + 0.5 * sin(time_s * TAU)
