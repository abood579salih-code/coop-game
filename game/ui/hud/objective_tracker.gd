class_name ObjectiveTracker
extends VBoxContainer
## Top-left objective "walkie" (UX_DIRECTION 3.1): header chip, ONE gold primary line, up to two cream optional lines, the
## distance to the primary target, and under it the tutorial hint chip (3.11). Reads Objectives (stream B writes it).
## A completed line shows a strike and tick for 1.5 s, then leaves.

const MAX_PRIMARY_W: float = 450.0
const MAX_OPTIONAL: int = 2
const DONE_LINGER: float = 1.5
const HINT_DONE_LINGER: float = 0.9

var _panel: PanelContainer
var _body: VBoxContainer
var _primary_row: HBoxContainer
var _primary: Label
var _primary_strike: ColorRect
var _distance: Label
var _opt_box: VBoxContainer
var _hint: PanelContainer
var _hint_caps: HBoxContainer
var _hint_label: Label
var _hint_tick: TextureRect
var _hint_state: String = "" ## "" hidden | "active" | "done"
var _hint_done_left: float = 0.0
var _hint_words: String = ""
var _hint_action: StringName = &""
var _objectives: Objectives
var _shown_primary: String = ""
var _leaving_primary: String = ""
var _leave_left: float = 0.0
var _opt_rows: Dictionary = {} ## id -> {row, label, strike, tick, done_at: float, text, done}
var _clock: float = 0.0
var _local: Player
## Screenshot/demo hook: lets the gallery feed state without a level. {primary, target(Node3D), optional: {}, hint_action, hint_words}
var demo: Dictionary = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 10)
	_panel = Comic.panel(&"ComicNavy")
	_panel.visible = false
	add_child(_panel)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 6)
	_panel.add_child(_body)
	var head: HBoxContainer = HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	_body.add_child(head)
	var wk: TextureRect = TextureRect.new()
	wk.texture = Comic.icon("walkie")
	wk.custom_minimum_size = Vector2(30, 30)
	wk.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	wk.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	wk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(wk)
	var chip: Label = Comic.label(head, "OBJECTIVE", &"HudChip")
	chip.modulate = Color(Comic.CREAM, 0.8)
	_primary_row = HBoxContainer.new()
	_primary_row.add_theme_constant_override("separation", 14)
	_body.add_child(_primary_row)
	_primary = Comic.label(_primary_row, "", &"HudObjective")
	_primary.clip_text = true
	_primary.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_primary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_primary_strike = _strike(_primary)
	_distance = Comic.label(_primary_row, "", &"HudDistance")
	_distance.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_opt_box = VBoxContainer.new()
	_opt_box.add_theme_constant_override("separation", 2)
	_body.add_child(_opt_box)
	_build_hint()
	Game.phase_changed.connect(func(_p: Game.Phase) -> void: _sync())


func _build_hint() -> void:
	_hint = Comic.panel(&"ComicTight")
	_hint.visible = false
	_hint.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	add_child(_hint)
	var h: HBoxContainer = HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	_hint.add_child(h)
	_hint_caps = HBoxContainer.new()
	_hint_caps.add_theme_constant_override("separation", 6)
	h.add_child(_hint_caps)
	_hint_label = Comic.label(h, "", &"HudHint")
	_hint_tick = TextureRect.new()
	_hint_tick.custom_minimum_size = Vector2(26, 26)
	_hint_tick.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_hint_tick.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_hint_tick.texture = Comic.icon("ready_check")
	_hint_tick.visible = false
	_hint_tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(_hint_tick)


func _strike(over: Control) -> ColorRect:
	var r: ColorRect = ColorRect.new()
	r.color = Comic.INK
	r.visible = false
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	over.add_child(r)
	return r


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
	if _leave_left > 0.0:
		_leave_left -= delta
		if _leave_left <= 0.0:
			_leaving_primary = ""
			_sync()
	if _hint_state == "done":
		_hint_done_left -= delta
		if _hint_done_left <= 0.0:
			_hint_state = ""
			Comic.fade_out(_hint)
	_expire_optionals()
	if _clock >= 0.15:
		_clock = 0.0
		if _obj() != null or not demo.is_empty():
			_sync()
		_update_distance()


func _update_distance() -> void:
	var st: Dictionary = _state()
	var tv: Variant = st.get("target")
	if tv == null or not is_instance_valid(tv): # the target may have been freed (a level change); never cast a freed object
		_distance.text = ""
		return
	var tgt: Node3D = tv as Node3D
	if tgt == null or not tgt.is_inside_tree():
		_distance.text = ""
		return
	if _local == null or not is_instance_valid(_local):
		_local = PromptHud.find_local_player(get_tree())
	if _local == null:
		_distance.text = ""
		return
	_distance.text = "%d m" % roundi(_local.global_position.distance_to(tgt.global_position))


## Rebuild what changed. Cheap: runs on `changed` and every 0.15 s.
func _sync() -> void:
	var st: Dictionary = _state()
	var text: String = String(st.get("primary", ""))
	if text != _shown_primary:
		var was: String = _shown_primary
		_shown_primary = text
		if was != "" and text != "" and not Game.phase in [Game.Phase.WON, Game.Phase.LOST]:
			_complete_primary(was)
		elif text != "":
			_set_primary(text)
			Comic.pop_in(_panel)
	if _leaving_primary == "":
		_set_primary(text)
	_sync_optionals(st.get("optional", {}) as Dictionary)
	_panel.visible = _shown_primary != "" or _leaving_primary != "" or not _opt_rows.is_empty()
	_sync_hint_state(st)


func _complete_primary(old_text: String) -> void:
	_leaving_primary = old_text
	_leave_left = DONE_LINGER
	_set_primary(old_text, true)
	Sfx.play(&"ui_confirm", -6.0)
	Comic.punch(_panel)


func _set_primary(text: String, done: bool = false) -> void:
	if _primary.text != text:
		_primary.text = text
		var f: Font = _primary.get_theme_font(&"font")
		var w: float = f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, _primary.get_theme_font_size(&"font_size")).x
		_primary.custom_minimum_size.x = minf(w + 4.0, MAX_PRIMARY_W)
		if _leaving_primary == "":
			Comic.punch(_panel)
	_primary.modulate = Color(Comic.CREAM, 0.75) if done else Color.WHITE
	_primary_strike.visible = done
	if done:
		var f2: Font = _primary.get_theme_font(&"font")
		var w2: float = minf(f2.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, _primary.get_theme_font_size(&"font_size")).x, MAX_PRIMARY_W)
		_primary_strike.position = Vector2(0, _primary.size.y * 0.56)
		_primary_strike.size = Vector2(w2, 3)
		_distance.text = ""
	_primary_row.visible = text != ""


func _sync_optionals(opts: Dictionary) -> void:
	var shown: int = 0
	for id: Variant in opts:
		var d: Dictionary = opts[id] as Dictionary
		var key: String = str(id)
		if not _opt_rows.has(key):
			if bool(d.get("done", false)):
				continue # already done when first seen (joined late): never shown
			if shown >= MAX_OPTIONAL:
				continue
			_opt_rows[key] = _make_opt_row()
			_opt_box.add_child(_opt_rows[key]["row"])
			Comic.pop_in(_opt_rows[key]["row"])
		var r: Dictionary = _opt_rows[key]
		var txt: String = String(d.get("text", ""))
		var done: bool = bool(d.get("done", false))
		if txt != r["text"]:
			r["text"] = txt
			(r["label"] as Label).text = txt
			_fit_strike(r)
		if done and not r["done"]:
			r["done"] = true
			r["done_left"] = DONE_LINGER
			(r["tick"] as Control).queue_redraw()
			Sfx.play(&"ui_confirm", -9.0)
			Comic.punch(r["row"])
		(r["strike"] as ColorRect).visible = r["done"]
		(r["label"] as Label).modulate = Color(Comic.CREAM, 0.7) if r["done"] else Color.WHITE
		shown += 1
	for key: String in _opt_rows.keys():
		if not opts.has(key) and not _opt_rows[key]["done"]:
			_drop_opt(key)


func _fit_strike(r: Dictionary) -> void:
	var l: Label = r["label"]
	var w: float = l.get_theme_font(&"font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size(&"font_size")).x
	(r["strike"] as ColorRect).position = Vector2(0, 13)
	(r["strike"] as ColorRect).size = Vector2(w, 2)


func _make_opt_row() -> Dictionary:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var d: Dictionary = {"row": row, "text": "", "done": false, "done_left": 0.0}
	var tick: Control = Control.new()
	tick.custom_minimum_size = Vector2(18, 18)
	tick.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tick.draw.connect(func() -> void:
		tick.draw_rect(Rect2(Vector2.ZERO, tick.size), Comic.INK)
		tick.draw_rect(Rect2(Vector2(3, 3), tick.size - Vector2(6, 6)), Comic.GREEN if d["done"] else Comic.CREAM)
		if d["done"]:
			tick.draw_polyline(PackedVector2Array([Vector2(4, 9), Vector2(8, 13), Vector2(15, 4)]), Comic.INK, 3.0))
	row.add_child(tick)
	d["tick"] = tick
	var l: Label = Comic.label(row, "", &"HudObjectiveOpt")
	d["label"] = l
	d["strike"] = _strike(l)
	return d


func _expire_optionals() -> void:
	for key: String in _opt_rows.keys():
		var r: Dictionary = _opt_rows[key]
		if r["done"]:
			r["done_left"] = float(r["done_left"]) - get_process_delta_time()
			if float(r["done_left"]) <= 0.0:
				_drop_opt(key)


func _drop_opt(key: String) -> void:
	var r: Dictionary = _opt_rows[key]
	_opt_rows.erase(key)
	var row: Control = r["row"]
	var tw: Tween = row.create_tween()
	tw.tween_property(row, "modulate:a", 0.0, 0.1)
	tw.tween_callback(row.queue_free)


# --- hint chip (3.11) -----------------------------------------------------------------------------------------------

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
			_hint_label.modulate = Comic.GREEN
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
	_hint_label.modulate = Color.WHITE
	_hint_label.text = words.to_upper()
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
