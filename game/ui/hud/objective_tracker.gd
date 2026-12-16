class_name ObjectiveTracker
extends Control
## Top-left objective (HUD_STYLE_V2 5.1): a gold icon block and one ink plate with the objective line (target noun in gold) and
## the distance. Always visible. A done objective gets a green tick and a cream strike, then the next one pops in. Optional line
## sits under it (one only). The tutorial hint is a prompt-band plate at y = 760. Reads Objectives (stream B writes it).

const MAX_TEXT_W: float = 560.0
const ICON_BLOCK: float = 64.0
const PLATE_H: float = 64.0
const OPT_H: float = 36.0
const OPT_POS: Vector2 = Vector2(96.0, 72.0) ## from the safe-area corner: (160, 120) on the design canvas
const BAND_Y: float = 760.0
const CAPTION_GAP: float = 24.0
const DONE_SWAP: float = 0.9
const TICK_TIME: float = 0.6
const DONE_LINGER: float = 1.5
const HINT_DONE_LINGER: float = 0.9
const GOLD_HEX: String = "#f5b800"
const SKIP_WORDS: Array[String] = ["THE", "A", "AN", "TO", "BACK", "ALL", "YOUR", "SOME", "UP", "OUT", "OPEN"]

var _icon_block: Control
var _icon: TextureRect
var _cur: Dictionary = {} ## {plate, rt, dist, strike, width, text}
var _old: Array[Control] = []
var _hint: Control
var _hint_caps: HBoxContainer
var _hint_label: Label
var _hint_tick: TextureRect
var _hint_state: String = "" ## "" hidden | "active" | "done"
var _hint_done_left: float = 0.0
var _hint_words: String = ""
var _hint_action: StringName = &""
var _objectives: Objectives
var _shown_primary: String = ""
var _pending: String = ""
var _swap_left: float = -1.0
var _opt_rows: Dictionary = {} ## id -> {row, label, check, done_left, text, done}
var _opt_box: Control
var _clock: float = 0.0
var _local: Player
var _origin: Vector2 = Vector2.ZERO
## Screenshot/demo hook: lets the gallery feed state without a level. {primary, target(Node3D), optional: {}, hint_action, hint_words}
var demo: Dictionary = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_icon_block = Comic.plate(&"PlateGold", Comic.INK)
	_set_margins(_icon_block, 12, 12, 12, 12)
	_icon = _tex(40.0)
	_icon.texture = Comic.icon("walkie")
	_icon.self_modulate = Comic.INK
	Comic.plate_content(_icon_block).add_child(_icon)
	add_child(_icon_block)
	_icon_block.visible = false
	_opt_box = Control.new()
	_opt_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_opt_box)
	_build_hint()
	_layout()
	Game.phase_changed.connect(func(_p: Game.Phase) -> void: _sync())


func _tex(px: float) -> TextureRect:
	var t: TextureRect = TextureRect.new()
	t.custom_minimum_size = Vector2(px, px)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


static func _set_margins(p: Control, l: int, t: int, r: int, b: int) -> void:
	var c: MarginContainer = Comic.plate_content(p)
	c.add_theme_constant_override(&"margin_left", l)
	c.add_theme_constant_override(&"margin_top", t)
	c.add_theme_constant_override(&"margin_right", r)
	c.add_theme_constant_override(&"margin_bottom", b)


func _layout() -> void:
	_origin = HudSettings.safe_rect(size).position
	_icon_block.position = _origin
	_opt_box.position = _origin + OPT_POS
	if _cur.has("plate"):
		(_cur["plate"] as Control).position = _origin + Vector2(ICON_BLOCK + 8.0, 0.0)
	if _hint != null:
		var y: float = BAND_Y
		for n: Node in get_tree().get_nodes_in_group(&"caption_box"):
			var cb: CaptionBox = n as CaptionBox
			if cb != null and cb.is_showing():
				y = minf(y, cb.top_y() - CAPTION_GAP - _hint.size.y)
		_hint.position = Vector2((size.x - _hint.size.x) * 0.5, y)
		_apply_hint_priority()


## One prompt at a time: the hint band hides while the interact prompt / danger reason is up and returns after.
## True when the hint should be suppressed (testable without nodes).
static func hint_suppressed(prompt_active: bool) -> bool:
	return prompt_active


func _apply_hint_priority() -> void:
	var busy: bool = false
	for n: Node in get_tree().get_nodes_in_group(&"prompt_hud"):
		if n.has_method(&"is_prompt_active") and bool(n.call(&"is_prompt_active")):
			busy = true
	var want: bool = _hint_state != "" and not hint_suppressed(busy)
	if want != _hint.visible:
		_hint.visible = want
		if want:
			Comic.pop_in(_hint)


# --- markup ---------------------------------------------------------------------------------------------------------

## "Reach the staff door" -> "REACH THE [color=#f5b800]STAFF DOOR[/color]". Text that already carries bbcode is left alone.
static func markup(text: String) -> String:
	var up: String = text.to_upper()
	if up.contains("["):
		return up
	var words: PackedStringArray = up.split(" ", false)
	if words.size() < 2:
		return up
	var i: int = 1
	while i < words.size() - 1 and words[i] in SKIP_WORDS:
		i += 1
	var head: String = " ".join(words.slice(0, i))
	var noun: String = " ".join(words.slice(i))
	return "%s [color=%s]%s[/color]" % [head, GOLD_HEX, noun]


static func plain(text: String) -> String:
	return text.to_upper() if not text.contains("[") else text.to_upper().replace("[COLOR=" + GOLD_HEX.to_upper() + "]", "").replace("[/COLOR]", "")


func _make_text_plate(text: String) -> Dictionary:
	var p: Control = Comic.plate(&"PlateInk", Comic.GOLD)
	_set_margins(p, 24, 8, 22, 10)
	var h: HBoxContainer = HBoxContainer.new()
	h.add_theme_constant_override(&"separation", 14)
	h.custom_minimum_size.y = PLATE_H - 18.0
	Comic.plate_content(p).add_child(h)
	var rt: RichTextLabel = RichTextLabel.new()
	rt.bbcode_enabled = true
	rt.fit_content = false
	rt.scroll_active = false
	rt.autowrap_mode = TextServer.AUTOWRAP_OFF
	rt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var font: Font = ThemeDB.get_project_theme().get_font(&"font", &"TObjective")
	rt.add_theme_font_override(&"normal_font", font)
	rt.add_theme_font_size_override(&"normal_font_size", Comic.T_OBJECTIVE)
	rt.add_theme_color_override(&"default_color", Comic.CREAM)
	rt.text = markup(text)
	var w: float = minf(font.get_string_size(plain(text), HORIZONTAL_ALIGNMENT_LEFT, -1, Comic.T_OBJECTIVE).x + 6.0, MAX_TEXT_W)
	rt.custom_minimum_size = Vector2(w, PLATE_H - 18.0)
	rt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(rt)
	var div: ColorRect = ColorRect.new()
	div.color = Comic.CREAM
	div.custom_minimum_size = Vector2(2, 28)
	div.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	div.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(div)
	var dist: Label = Comic.label(h, "", &"TLabel")
	dist.add_theme_color_override(&"font_color", Comic.GOLD)
	dist.custom_minimum_size.x = font.get_string_size("000 M", HORIZONTAL_ALIGNMENT_LEFT, -1, Comic.T_LABEL).x
	dist.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	dist.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var strike: ColorRect = ColorRect.new()
	strike.color = Comic.CREAM
	strike.visible = false
	strike.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(strike)
	add_child(p)
	p.position = _origin + Vector2(ICON_BLOCK + 8.0, 0.0)
	return {"plate": p, "rt": rt, "dist": dist, "strike": strike, "width": w, "text": text}


# --- hint (tutorial prompt band) ------------------------------------------------------------------------------------

func _build_hint() -> void:
	_hint = Comic.plate(&"PlateInk", Comic.GOLD)
	_hint.visible = false
	add_child(_hint)
	var h: HBoxContainer = HBoxContainer.new()
	h.add_theme_constant_override(&"separation", 12)
	Comic.plate_content(_hint).add_child(h)
	_hint_caps = HBoxContainer.new()
	_hint_caps.add_theme_constant_override(&"separation", 6)
	h.add_child(_hint_caps)
	_hint_label = Comic.label(h, "", &"TPrompt")
	_hint_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hint_tick = _tex(32.0)
	_hint_tick.texture = Comic.icon("ready_check")
	_hint_tick.visible = false
	h.add_child(_hint_tick)


## The objectives node of the current level (null in labs without one).
func _obj() -> Objectives:
	if _objectives == null or not is_instance_valid(_objectives):
		_objectives = Objectives.of(get_tree())
		if _objectives != null:
			_objectives.changed.connect(_sync)
			_objectives.hint_changed.connect(_sync_hint)
	return _objectives


func _state() -> Dictionary:
	if not demo.is_empty():
		return demo
	var o: Objectives = _obj()
	if o == null:
		return {}
	return {"primary": o.primary_text, "target": o.primary_target, "optional": o.optional, "hint_action": o.hint_action, "hint_words": o.hint_words}


func _process(delta: float) -> void:
	_clock += delta
	if _swap_left >= 0.0:
		_swap_left -= delta
		if _swap_left <= 0.0:
			_swap_left = -1.0
			_swap_to(_pending)
	if _hint_state == "done":
		_hint_done_left -= delta
		if _hint_done_left <= 0.0:
			_hint_state = ""
			Comic.fade_out(_hint)
	_expire_optionals(delta)
	_layout()
	if _clock >= 0.15:
		_clock = 0.0
		if _obj() != null or not demo.is_empty():
			_sync()
		_update_distance()


func _update_distance() -> void:
	if _cur.is_empty() or _swap_left >= 0.0:
		return
	var dist: Label = _cur["dist"]
	var tv: Variant = _state().get("target")
	if tv == null or not is_instance_valid(tv): # the target may have been freed (a level change); never cast a freed object
		dist.text = ""
		return
	var tgt: Node3D = tv as Node3D
	if tgt == null or not tgt.is_inside_tree():
		dist.text = ""
		return
	if _local == null or not is_instance_valid(_local):
		_local = PromptHud.find_local_player(get_tree())
	if _local == null:
		dist.text = ""
		return
	dist.text = "%d M" % roundi(_local.global_position.distance_to(tgt.global_position))


# --- primary line ---------------------------------------------------------------------------------------------------

## Rebuild what changed. Cheap: runs on `changed` and every 0.15 s.
func _sync() -> void:
	var st: Dictionary = _state()
	var text: String = String(st.get("primary", ""))
	if _swap_left >= 0.0:
		_pending = text
	elif text != _shown_primary:
		var ended: bool = Game.phase in [Game.Phase.WON, Game.Phase.LOST]
		if _shown_primary != "" and not _cur.is_empty() and not ended:
			_pending = text
			_complete_primary()
		else:
			_swap_to(text)
	_sync_optionals(st.get("optional", {}) as Dictionary)
	_sync_hint_state(st)


## Tick replaces the walkie, a cream strike draws across the line, then the next objective swaps in.
func _complete_primary() -> void:
	_swap_left = DONE_SWAP
	Sfx.play(&"ui_confirm", -6.0)
	Comic.punch(_icon_block)
	_icon.texture = Comic.icon("ready_check")
	_icon.self_modulate = Color.WHITE
	get_tree().create_timer(TICK_TIME).timeout.connect(_restore_icon)
	var strike: ColorRect = _cur["strike"]
	var p: Control = _cur["plate"]
	(_cur["dist"] as Label).text = ""
	strike.visible = true
	strike.position = Vector2(26.0, p.size.y * 0.5 - 1.5)
	strike.size = Vector2(0.0, 3.0)
	var tw: Tween = strike.create_tween()
	tw.tween_property(strike, "size:x", float(_cur["width"]), 0.0 if Comic.reduce_motion() else 0.18)


func _restore_icon() -> void:
	if is_instance_valid(_icon):
		_icon.texture = Comic.icon("walkie")
		_icon.self_modulate = Comic.INK


func _swap_to(text: String) -> void:
	_shown_primary = text
	if not _cur.is_empty():
		var old: Control = _cur["plate"]
		_cur = {}
		Comic.fade_out(old)
		get_tree().create_timer(0.4).timeout.connect(old.queue_free)
	var had_icon: bool = _icon_block.visible
	_icon_block.visible = text != ""
	if text == "":
		return
	_cur = _make_text_plate(text)
	Comic.pop_in(_cur["plate"])
	if not had_icon:
		Comic.pop_in(_icon_block)
	else:
		Comic.punch(_icon_block)
	_update_distance()


# --- optional line --------------------------------------------------------------------------------------------------

func _sync_optionals(opts: Dictionary) -> void:
	for id: Variant in opts:
		var d: Dictionary = opts[id] as Dictionary
		var key: String = str(id)
		if not _opt_rows.has(key):
			if bool(d.get("done", false)) or not _opt_rows.is_empty():
				continue # already done when first seen (joined late), or the one line is taken
			_opt_rows[key] = _make_opt_row()
			_opt_box.add_child(_opt_rows[key]["row"])
			Comic.pop_in(_opt_rows[key]["row"])
		var r: Dictionary = _opt_rows[key]
		var txt: String = String(d.get("text", ""))
		var done: bool = bool(d.get("done", false))
		if txt != r["text"]:
			r["text"] = txt
			(r["label"] as Label).text = txt.to_upper()
			(r["row"] as Control).size = Vector2.ZERO
		if done and not r["done"]:
			r["done"] = true
			r["done_left"] = DONE_LINGER
			(r["check"] as Control).queue_redraw()
			Sfx.play(&"ui_confirm", -9.0)
			Comic.punch(r["row"])
	for key: String in _opt_rows.keys():
		if not opts.has(key) and not _opt_rows[key]["done"]:
			_drop_opt(key)


func _make_opt_row() -> Dictionary:
	var row: Control = Comic.plate(&"PlateInk", Comic.CREAM)
	_set_margins(row, 20, 4, 18, 6)
	var h: HBoxContainer = HBoxContainer.new()
	h.add_theme_constant_override(&"separation", 10)
	h.custom_minimum_size.y = OPT_H - 10.0
	Comic.plate_content(row).add_child(h)
	var d: Dictionary = {"row": row, "text": "", "done": false, "done_left": 0.0}
	var check: Control = Control.new()
	check.custom_minimum_size = Vector2(16, 16)
	check.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	check.mouse_filter = Control.MOUSE_FILTER_IGNORE
	check.draw.connect(func() -> void:
		check.draw_rect(Rect2(Vector2.ZERO, check.size), Comic.INK)
		check.draw_rect(Rect2(Vector2(2, 2), check.size - Vector2(4, 4)), Comic.CREAM)
		if d["done"]:
			check.draw_polyline(PackedVector2Array([Vector2(3, 8), Vector2(7, 12), Vector2(13, 3)]), Comic.INK, 3.0))
	h.add_child(check)
	d["check"] = check
	d["label"] = Comic.label(h, "", &"TLabel")
	(d["label"] as Label).vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return d


func _expire_optionals(delta: float) -> void:
	for key: String in _opt_rows.keys():
		var r: Dictionary = _opt_rows[key]
		if r["done"]:
			r["done_left"] = float(r["done_left"]) - delta
			if float(r["done_left"]) <= 0.0:
				_drop_opt(key)


func _drop_opt(key: String) -> void:
	var r: Dictionary = _opt_rows[key]
	_opt_rows.erase(key)
	var row: Control = r["row"]
	Comic.fade_out(row)
	get_tree().create_timer(0.4).timeout.connect(row.queue_free)


# --- hint -----------------------------------------------------------------------------------------------------------

func _sync_hint() -> void:
	_sync_hint_state(_state())


func _sync_hint_state(st: Dictionary) -> void:
	var action: StringName = StringName(st.get("hint_action", &""))
	var words: String = String(st.get("hint_words", ""))
	if action == &"" and words == "":
		if _hint_state == "active":
			_hint_state = "done" ## the hint clearing means the player did it: green tick, then away
			_hint_done_left = HINT_DONE_LINGER
			_hint_tick.visible = true
			Comic.punch(_hint)
			Sfx.play(&"ui_confirm", -8.0)
		return
	if _hint_state == "active" and action == _hint_action and words == _hint_words:
		_refresh_caps()
		return
	_hint_state = "active"
	_hint_action = action
	_hint_words = words
	_hint_tick.visible = false
	_hint_label.text = words.to_upper()
	_hint.size = Vector2.ZERO
	_hint.visible = true
	_refresh_caps()
	Comic.pop_in(_hint)


func _refresh_caps() -> void:
	var cap: KeyCap = _hint_caps.get_child(0) as KeyCap if _hint_caps.get_child_count() > 0 else null
	if _hint_action == &"":
		if cap != null:
			cap.queue_free()
		return
	if cap == null:
		cap = KeyCap.make(_hint_action, 24)
		_hint_caps.add_child(cap)
	cap.set_action(_hint_action)
