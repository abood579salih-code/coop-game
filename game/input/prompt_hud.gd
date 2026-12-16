class_name PromptHud
extends ScaledLayer
## On-screen prompts that always show the CURRENT key (they follow rebinding), in the MISPRINT HUD style (HUD_STYLE_V2 5.3-5.5, 5.8):
##  - ONE prompt at a time: key cap + verb plate anchored 64 px above a gold pip on the object (centred at (960, 760) when
##    the prompt has no object), a hold ring around the key cap for hold actions, a red reason strip when blocked
##  - power slots bottom right: two cream stickers with radial cooldown wipe, ready sheen, fusion banner
##  - target preview for aimed powers (Stretch, Swap: who you would hit; Doodle: whether a wall is in reach)
##  - toasts (one at a time, queue of 3) for pickups and for a press that does nothing
## Reads game state only; never changes it.

const REFRESH: float = 1.0 / 15.0
const TOAST_HOLD: float = 2.2
const TOAST_QUEUE: int = 3
const RING: float = 76.0 ## hold ring diameter in px
const VERB_H: float = 44.0
const REASON_H: float = 36.0
const SPRINT_TOAST_GAP: float = 1.5 ## min seconds between sprint-blocked toasts
const SPRINT_BLOCKED_TEXT: Dictionary = {
	&"carrying": "Can't sprint while carrying",
	&"crouching": "Stand up to sprint",
	&"big_guy_suit": "The suit is too heavy to sprint",
	&"tutorial_gate": "Sprinting unlocks later in training",
}
const AIMED: Dictionary = {&"stretch": [12.0, &"stretchable"], &"swap": [25.0, &"swappable"]}
const BAND: Vector2 = Vector2(960, 760) ## where prompts with no object sit
const CAPTION_GAP: float = 24.0 ## minimum clearance between the prompt and the caption's top edge
const GROUP: StringName = &"prompt_hud"
const PIP_RISE: float = 64.0 ## cap centre is this far above the pip

var _local: Player
var _accum: float = 0.0
var _crosshair: Crosshair
var _target: Control
var _target_cap: KeyCap
var _target_text: Label
var _group: Control ## cap + verb plate + reason strip + ring; scaled about the pip
var _pip: Pip
var _verb_plate: Control
var _verb_text: Label
var _noun_text: Label
var _reason_plate: Control
var _reason_text: Label
var _prompt_ring: ColorRect
var _prompt_cap: KeyCap
var _status: Control
var _status_text: Label
var _toast: Control
var _toast_icon: Panel
var _toast_body: Control
var _toast_text: Label
var _toast_left: float = 0.0
var _toast_gap: float = 0.0
var _toast_queue: Array[Dictionary] = []
var _toast_showing: bool = false
var _demo_toast: String = ""
var _last_sprint_toast: float = -100.0
var _banner: Control
var _banner_cap: KeyCap
var _banner_text: Label
var _slot_box: HBoxContainer
var _tiles: Array[PowerTile] = []
var _hold: float = -1.0
var _hold_text: String = ""
var _hold_done: bool = false
var _ring_tween: Tween
var _prompt_key: String = ""
var _prompt_shown: bool = false
var _reason_shown: bool = false
var _reason_min_until: float = 0.0
var _pnode: Node3D ## object the prompt is anchored on (null: band)
var _pok: bool = true
var _delta: float = 0.0
## Screenshot hook (HudDemo): {"slots": [{id, cd, cd_total, active, active_left, fusion_name}...], "interact": {action, text, ok},
## "hold": 0..1, "hold_text", "toast", "status", "banner", "aim": {text, ok}}. Empty in a real run.
var demo: Dictionary = {}


func _ready() -> void:
	layer = 5
	add_to_group(GROUP)
	Bindings.ensure_loaded()
	HudSettings.ensure_loaded()
	make_root()
	_crosshair = Crosshair.new()
	_crosshair.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_crosshair)

	_target = _plate(&"PlateInk", Comic.GOLD)
	_target.visible = false
	root.add_child(_target)
	var th: HBoxContainer = HBoxContainer.new()
	th.add_theme_constant_override(&"separation", 10)
	Comic.plate_content(_target).add_child(th)
	_target_cap = KeyCap.make(&"power_1", 20)
	th.add_child(_target_cap)
	_target_text = Comic.label(th, "", &"TPrompt")
	_target_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	_pip = Pip.new()
	_pip.visible = false
	_pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_pip)
	_group = Control.new()
	_group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_group)
	_prompt_ring = ColorRect.new()
	_prompt_ring.size = Vector2(RING, RING)
	_prompt_ring.material = Comic.hold_ring_material()
	_prompt_ring.visible = false
	_prompt_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_group.add_child(_prompt_ring)
	_verb_plate = _plate(&"PlateInk", Comic.GOLD)
	_verb_plate.visible = false
	_group.add_child(_verb_plate)
	var vh: HBoxContainer = HBoxContainer.new()
	vh.add_theme_constant_override(&"separation", 10)
	Comic.plate_content(_verb_plate).add_child(vh)
	_verb_text = Comic.label(vh, "", &"TPrompt")
	_noun_text = Comic.label(vh, "", &"TPrompt")
	_noun_text.add_theme_color_override(&"font_color", Comic.GOLD)
	_reason_plate = _plate(&"PlateDanger", Comic.RED)
	_reason_plate.visible = false
	_group.add_child(_reason_plate)
	_reason_text = Comic.label(Comic.plate_content(_reason_plate), "", &"TLabel")
	_reason_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_prompt_cap = KeyCap.make(&"interact", 24)
	_prompt_cap.visible = false
	_group.add_child(_prompt_cap)
	_prompt_ring.pivot_offset = Vector2(RING, RING) * 0.5

	_status = _plate(&"PlateDanger", Comic.RED)
	_status.visible = false
	root.add_child(_status)
	_status_text = Comic.label(Comic.plate_content(_status), "", &"TPrompt")
	_status_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	_toast = Control.new()
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.visible = false
	root.add_child(_toast)
	_toast_icon = Panel.new()
	_toast_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_icon.size = Vector2(48, 48)
	_toast.add_child(_toast_icon)
	var ti: TextureRect = TextureRect.new()
	ti.texture = Comic.icon("diamond")
	ti.modulate = Comic.INK
	ti.position = Vector2(10, 10)
	ti.size = Vector2(28, 28)
	ti.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ti.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ti.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_icon.add_child(ti)
	_toast_body = _plate(&"PlateCream", Comic.INK)
	_toast.add_child(_toast_body)
	_toast_text = Comic.label(Comic.plate_content(_toast_body), "", &"TPrompt")
	_toast_text.add_theme_color_override(&"font_color", Comic.INK)
	_toast_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	_slot_box = HBoxContainer.new()
	_slot_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_slot_box.add_theme_constant_override(&"separation", 16)
	root.add_child(_slot_box)
	_banner = _plate(&"PlateGold", Comic.INK)
	_banner.visible = false
	root.add_child(_banner)
	var bh: HBoxContainer = HBoxContainer.new()
	bh.add_theme_constant_override(&"separation", 10)
	Comic.plate_content(_banner).add_child(bh)
	_banner_cap = KeyCap.make(&"power_1", 20)
	bh.add_child(_banner_cap)
	_banner_text = Comic.label(bh, "", &"TPrompt")
	_banner_text.add_theme_color_override(&"font_color", Comic.INK)
	_banner_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	for i: int in Player.SLOT_COUNT:
		var tile: PowerTile = PowerTile.make(_slot_action(i), -3.0 if i == 0 else 2.0)
		_slot_box.add_child(tile)
		_tiles.append(tile)
		tile.picked_up.connect(func(n: String) -> void: toast("%s taken" % n))
	_layout()
	_hide_all()


## A plate with its vertical content margins removed so a fixed height centres the text (spec heights 36 to 48).
func _plate(face: StringName, accent: Color) -> Control:
	var p: Control = Comic.plate(face, accent)
	var c: MarginContainer = Comic.plate_content(p)
	c.add_theme_constant_override(&"margin_top", 0)
	c.add_theme_constant_override(&"margin_bottom", 0)
	return p


func _fit(p: Control, height: float) -> Vector2:
	var m: Vector2 = Comic.plate_content(p).get_combined_minimum_size()
	p.size = Vector2(m.x, height)
	return p.size


func _on_rescaled() -> void:
	if _slot_box != null:
		_layout()


func _layout() -> void:
	var r: Rect2 = safe_rect()
	var w: float = PowerTile.SIZE * Player.SLOT_COUNT + 16.0 * (Player.SLOT_COUNT - 1)
	_slot_box.position = Vector2(r.end.x - w, r.end.y - PowerTile.SIZE)
	_crosshair.position = canvas_size() * 0.5 - Vector2(16, 16)
	_crosshair.size = Vector2(32, 32)


func _process(delta: float) -> void:
	_delta = delta
	_tick_toast(delta)
	if _group != null and _prompt_shown:
		_place_prompt()
	_accum += delta
	if _accum < REFRESH:
		return
	_accum = 0.0
	if _local == null or not is_instance_valid(_local):
		_local = find_local_player(get_tree())
		if _local != null and not _local.sprint_blocked.is_connected(show_sprint_blocked):
			_local.sprint_blocked.connect(show_sprint_blocked)
	refresh()


## One full update. Public so tests can call it without waiting for frames.
func refresh() -> void:
	if not demo.is_empty():
		_refresh_demo()
		return
	if _local == null or not is_instance_valid(_local) or not _local.is_inside_tree():
		_hide_all()
		return
	root.visible = true
	var in_suit: bool = _local.suit != null
	_slot_box.visible = not in_suit
	if in_suit: # the Big Guy suit has its own role UI
		_show_prompt({})
		_status.visible = false
		_banner.visible = false
		_crosshair.visible = false
		_target.visible = false
		return
	_crosshair.visible = true
	_refresh_status()
	_refresh_prompt()
	_refresh_slots()
	_refresh_target()


func _refresh_demo() -> void:
	root.visible = true
	_crosshair.visible = true
	_slot_box.visible = demo.has("slots")
	var inter: Dictionary = demo.get("interact", {})
	if demo.has("hold"):
		_hold = float(demo["hold"])
		_hold_text = String(demo.get("hold_text", ""))
	_show_prompt(inter)
	_set_status(String(demo.get("status", "")))
	if demo.has("toast") and String(demo["toast"]) != _demo_toast:
		_demo_toast = String(demo["toast"])
		_show_toast({"text": _demo_toast, "danger": false})
		_toast_left = 9999.0
	var banner: String = String(demo.get("banner", ""))
	_set_banner(banner.rstrip("0123456789 "), &"power_1")
	var slots: Array = demo.get("slots", [])
	for i: int in mini(slots.size(), _tiles.size()):
		_tiles[i].set_data(slots[i], _slot_action(i), REFRESH)
	var aim: Dictionary = demo.get("aim", {})
	_target.visible = not aim.is_empty()
	if not aim.is_empty():
		_target_text.text = String(aim["text"]).to_upper()
		_target.position = canvas_size() * 0.5 + Vector2(60, -150)
		_fit(_target, VERB_H)
		_crosshair.set_ok(bool(aim.get("ok", true)))
	else:
		_crosshair.set_ok(false)


# --- pieces ----------------------------------------------------------------------

## True while the interact prompt, a blocked-reason strip or a status plate is up. The tutorial hint band yields to it
## (priority: danger reason > interact prompt > hint), so only one prompt is ever on screen.
func is_prompt_active() -> bool:
	return _prompt_shown or _reason_shown or (_status != null and _status.visible)


## Highest y a prompt may reach so it clears a showing caption by CAPTION_GAP (canvas coordinates; 99999 when none).
func _caption_limit() -> float:
	for n: Node in get_tree().get_nodes_in_group(&"caption_box"):
		var cb: CaptionBox = n as CaptionBox
		if cb != null and cb.is_showing():
			return cb.top_y() - CAPTION_GAP
	return 99999.0


func _set_status(text: String) -> void:
	var was: bool = _status.visible
	_status.visible = text != ""
	_status_text.text = text.to_upper()
	if _status.visible:
		var sz: Vector2 = _fit(_status, VERB_H)
		_status.position = Vector2(BAND.x - sz.x * 0.5, minf(BAND.y - sz.y * 0.5, _caption_limit() - sz.y))
		if not was:
			Comic.pop_in(_status)
			Comic.jitter(_status)
	elif was:
		Comic.jitter_stop(_status)


func _refresh_status() -> void:
	var text: String = ""
	if _local.caged:
		text = "In the cells: a teammate has to open the bars"
	elif _local.knocked_out:
		text = "Knocked out: a teammate can revive you"
	_set_status(text)
	var pc: PowerController = _local.powers
	if pc.fusion_def != null:
		var who: String = _partner_name()
		_set_banner("%s  %s" % [pc.fusion_def.display_name.to_upper(), who.to_upper()], &"power_1" if pc.fusion_slot <= 0 else &"power_2")
	else:
		_set_banner("", &"power_1")


func _set_banner(text: String, action: StringName) -> void:
	var was: bool = _banner.visible
	_banner.visible = text != ""
	if not _banner.visible:
		return
	_banner_text.text = text
	_banner_cap.set_action(action)
	var sz: Vector2 = _fit(_banner, 48.0)
	var r: Rect2 = safe_rect()
	_banner.position = Vector2(r.end.x - sz.x, 904.0 - sz.y)
	# A caption is centred and up to 1040 px wide; when one is showing, lift the banner above it instead of under it.
	for n: Node in get_tree().root.find_children("*", "CaptionBox", true, false):
		var cb: CaptionBox = n as CaptionBox
		if cb != null and cb.is_showing():
			_banner.position.y = minf(_banner.position.y, cb.top_y() - sz.y - 10.0)
	if not was:
		Comic.pop_in(_banner)


func _refresh_prompt() -> void:
	var r: Dictionary = interact_hint(_local)
	if r.is_empty():
		r = high_five_hint(_local)
		if not r.is_empty():
			r["action"] = &"high_five"
	_show_prompt(r)


## Splits "Take Stretch" into verb and noun (first word, rest) unless the hint carries its own.
static func split_prompt(r: Dictionary, holding_text: String) -> Array[String]:
	if r.has("verb") and holding_text == "":
		return [String(r["verb"]).to_upper(), String(r.get("noun", "")).to_upper()]
	var t: String = (holding_text if holding_text != "" else String(r.get("text", ""))).strip_edges().to_upper()
	var sp: int = t.find(" ")
	if sp < 0:
		return [t, ""]
	return [t.substr(0, sp), t.substr(sp + 1)]


## Shows exactly one prompt: the hold ring state beats the interact prompt, which beats everything else.
func _show_prompt(r: Dictionary) -> void:
	var holding: bool = _hold >= 0.0
	var show: bool = holding or not r.is_empty()
	var ok: bool = bool(r.get("ok", true))
	var action: StringName = StringName(r.get("action", &"interact"))
	if holding and r.is_empty():
		action = &"interact"
	var now: float = Time.get_ticks_msec() / 1000.0
	var reason: String = String(r.get("reason", "")).to_upper() if not ok else ""
	if show and not _prompt_shown:
		_prompt_shown = true
		_group.visible = true
		_prompt_cap.visible = true
		Comic.pop_in(_prompt_cap)
		Comic.pop_in(_verb_plate)
		Sfx.play(&"ui_hover", -10.0)
	elif not show and _prompt_shown:
		_prompt_shown = false
		Comic.fade_out(_verb_plate)
		Comic.fade_out(_prompt_cap)
		if _reason_shown:
			_reason_shown = false
			Comic.fade_out(_reason_plate)
	_update_ring(holding and show)
	if not show:
		_pip.visible = false
		_prompt_key = ""
		_pnode = null
		return
	_prompt_cap.set_action(action)
	var was_blocked: bool = _prompt_cap.blocked
	_prompt_cap.set_blocked(not ok)
	var words: Array[String] = split_prompt(r, _hold_text if holding else "")
	_verb_text.text = words[0]
	_noun_text.text = words[1]
	_noun_text.visible = words[1] != ""
	_verb_text.add_theme_color_override(&"font_color", Comic.CREAM)
	# Reason strip: shown while the block is true, at least 1.2 s.
	if reason != "":
		_reason_text.text = reason
		if not _reason_shown:
			_reason_shown = true
			_reason_min_until = now + 1.2
			Comic.pop_in(_reason_plate)
			if not was_blocked:
				_shake_group()
	elif _reason_shown and now >= _reason_min_until:
		_reason_shown = false
		Comic.fade_out(_reason_plate)
	_prompt_key = "%s|%s" % [r.get("text", ""), ok]
	_pnode = r.get("node") as Node3D
	_pok = ok
	_layout_group()
	_place_prompt()


func _layout_group() -> void:
	var cap_sz: Vector2 = _prompt_cap.custom_minimum_size
	_prompt_cap.size = cap_sz
	_prompt_cap.position = Vector2.ZERO
	var vs: Vector2 = _fit(_verb_plate, VERB_H)
	_verb_plate.position = Vector2(cap_sz.x + 8.0, (cap_sz.y - VERB_H) * 0.5)
	var rs: Vector2 = _fit(_reason_plate, REASON_H)
	_reason_plate.position = _verb_plate.position + Vector2(0.0, VERB_H + 6.0)
	_group.size = Vector2(cap_sz.x + 8.0 + maxf(vs.x, rs.x), cap_sz.y + VERB_H)
	_prompt_ring.position = cap_sz * 0.5 - Vector2(RING, RING) * 0.5
	_prompt_ring.pivot_offset = Vector2(RING, RING) * 0.5


func _shake_group() -> void:
	if Comic.reduce_motion():
		return
	var base: float = _prompt_cap.position.x
	var tw: Tween = create_tween()
	for i: int in 2:
		tw.tween_property(_prompt_cap, "position:x", base + 4.0, 0.03)
		tw.tween_property(_prompt_cap, "position:x", base - 4.0, 0.03)
	tw.tween_property(_prompt_cap, "position:x", base, 0.0)


## Anchors the group on the object (called every frame): cap centre 64 px above a gold pip on the object, centred on it,
## clamped to the safe area, scale 0.8 at 6 m rising to 1.0 at 2 m. No object: the same group centred on the y = 760 band.
func _place_prompt() -> void:
	var cap_sz: Vector2 = _prompt_cap.size
	var w: float = _group.size.x
	var node: Node3D = _pnode
	var cam: Camera3D = get_viewport().get_camera_3d()
	if node != null and is_instance_valid(node) and cam != null and _local != null:
		var world: Vector3 = node.global_position + Vector3.UP * 1.1
		if not cam.is_position_behind(world):
			var pip: Vector2 = to_canvas(cam.unproject_position(world))
			var dist: float = _local.global_position.distance_to(node.global_position)
			var s: float = lerpf(1.0, 0.8, clampf((dist - 2.0) / 4.0, 0.0, 1.0))
			var r: Rect2 = safe_rect()
			var gp: Vector2 = pip
			gp.x = clampf(gp.x, r.position.x + w * 0.5 * s, r.end.x - w * 0.5 * s)
			gp.y = clampf(gp.y, r.position.y + (PIP_RISE + cap_sz.y * 0.5) * s, r.end.y - 8.0)
			var local_pip: Vector2 = Vector2(w * 0.5, cap_sz.y * 0.5 + PIP_RISE)
			_group.pivot_offset = local_pip
			_group.scale = Vector2(s, s)
			_group.position = gp - local_pip
			_lift_clear_of_caption(local_pip, s)
			_pip.position = pip - _pip.size * 0.5
			_pip.visible = true
			return
	_pip.visible = false
	_group.pivot_offset = Vector2.ZERO
	_group.scale = Vector2.ONE
	_group.position = BAND - Vector2(w * 0.5, cap_sz.y * 0.5)
	_lift_clear_of_caption(Vector2.ZERO, 1.0)


## Shifts the group up so its scaled bottom edge sits at least CAPTION_GAP above a showing caption.
func _lift_clear_of_caption(pivot: Vector2, s: float) -> void:
	var bottom: float = _group.position.y + pivot.y + (_group.size.y - pivot.y) * s
	var over: float = bottom - _caption_limit()
	if over > 0.0:
		_group.position.y -= over


## Hold ring: fills clockwise with the hold; early release drains in 150 ms; completion flashes, grows 1.25 and fades in 160 ms.
func _update_ring(holding: bool) -> void:
	var tweening: bool = _ring_tween != null and _ring_tween.is_valid()
	if holding and not _hold_done and not tweening:
		_prompt_ring.visible = true
		_prompt_ring.scale = Vector2.ONE
		_prompt_ring.modulate.a = 1.0
		_set_ring(clampf(_hold, 0.0, 1.0), 0.0)
	elif not holding and not tweening:
		_prompt_ring.visible = false


func _set_ring(progress: float, flash: float) -> void:
	var m: ShaderMaterial = _prompt_ring.material as ShaderMaterial
	m.set_shader_parameter(&"progress", progress)
	m.set_shader_parameter(&"flash", flash)


func _ring_complete() -> void:
	_hold_done = true
	if _ring_tween != null and _ring_tween.is_valid():
		_ring_tween.kill()
	_prompt_cap.success()
	_prompt_ring.visible = true
	_set_ring(1.0, 0.0)
	if Comic.reduce_motion():
		_prompt_ring.visible = false
		return
	_ring_tween = create_tween()
	_ring_tween.tween_method(func(v: float) -> void: _set_ring(1.0, v), 0.0, 1.0, 0.04)
	_ring_tween.tween_method(func(v: float) -> void: _set_ring(1.0, v), 1.0, 0.0, 0.04)
	_ring_tween.tween_property(_prompt_ring, "scale", Vector2(1.25, 1.25), 0.16)
	_ring_tween.parallel().tween_property(_prompt_ring, "modulate:a", 0.0, 0.16)
	_ring_tween.tween_callback(func() -> void: _prompt_ring.visible = false)


func _ring_drain(from_progress: float) -> void:
	if not _prompt_ring.visible or _hold_done:
		return
	var from: float = clampf(from_progress, 0.0, 1.0)
	if _ring_tween != null and _ring_tween.is_valid():
		_ring_tween.kill()
	_ring_tween = create_tween()
	_ring_tween.tween_method(func(v: float) -> void: _set_ring(v, 0.0), from, 0.0, 0.15)
	_ring_tween.tween_callback(func() -> void: _prompt_ring.visible = false)


func _slot_data(i: int) -> Dictionary:
	var pc: PowerController = _local.powers
	var cds: Dictionary = pc.get("_cd") if pc.get("_cd") is Dictionary else {}
	if pc.fusion_behavior != null and pc.fusion_slot == i and pc.fusion_behavior.is_actor():
		var fcd: float = float(pc.get("_fusion_cd"))
		return {"id": &"", "fusion_name": pc.fusion_def.display_name, "name": pc.fusion_def.display_name, "cd": fcd, "cd_total": maxf(fcd, 6.0), "active": fcd <= 0.0, "active_left": 0.0}
	var id: StringName = _local.power_slots[i]
	if id == &"":
		return {"id": &""}
	var def: PowerDef = PowerRegistry.get_def(id)
	var b: PowerBehavior = pc.behaviors.get(id)
	var cd: float = float(cds.get(id, 0.0))
	var d: Dictionary = {"id": id, "name": def.display_name if def != null else String(id), "cd": cd, "cd_total": def.cooldown if def != null else cd}
	if b != null and b.active:
		d["active"] = true
		d["active_left"] = maxf(b.time_left, 0.0)
		d["cd"] = 0.0
	return d


func _refresh_slots() -> void:
	for i: int in _tiles.size():
		_tiles[i].set_data(_slot_data(i), _slot_action(i), REFRESH)


func _refresh_target() -> void:
	var r: Dictionary = aim_preview(_local)
	_crosshair.set_ok((not r.is_empty() and bool(r["ok"])) or (_pnode != null and _pok))
	if r.is_empty() or not r.has("pos"):
		_target.visible = false
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	var pos: Vector3 = r["pos"]
	if cam == null or cam.is_position_behind(pos):
		_target.visible = false
		return
	_target_cap.set_action(&"power_1" if int(r.get("slot", 0)) == 0 else &"power_2")
	_target_text.text = String(r["text"]).to_upper()
	var sz: Vector2 = _fit(_target, VERB_H)
	_target.visible = true
	_target.position = to_canvas(cam.unproject_position(pos)) - Vector2(sz.x * 0.5, 0)


# --- pure helpers (tested) ----------------------------------------------------------

static func find_local_player(tree: SceneTree) -> Player:
	for n: Node in tree.get_nodes_in_group(&"players"):
		var p: Player = n as Player
		if p != null and p.is_multiplayer_authority() and p.input_source != null:
			return p
	return null


## What the interact key would do right now. Same pick as Player._find_interactable (nearest in range and usable).
## Returns {"action", "text", "ok"} or {}. ok=false means "you're next to it but can't use it" with a reason.
static func interact_hint(p: Player) -> Dictionary:
	if p.knocked_out or p.caged:
		return {}
	var best: Interactable = null
	var best_d: float = INF
	var blocked: Interactable = null
	var blocked_d: float = INF
	for n: Node in p.get_tree().get_nodes_in_group(Interactable.GROUP):
		var it: Interactable = n as Interactable
		if it == null or not it.in_range(p):
			continue
		var d: float = it.global_position.distance_squared_to(p.global_position)
		if it.can_interact(p):
			if d < best_d:
				best_d = d
				best = it
		elif it is PowerPedestal and d < blocked_d: # only canisters explain why they are greyed out
			blocked_d = d
			blocked = it
	if best != null:
		return {"action": &"interact", "text": friendly_prompt(best), "ok": true, "node": best}
	if blocked is PowerPedestal and not p.power_slots.has(&"") and not p.power_slots.has((blocked as PowerPedestal).power_id):
		return {"action": &"drop_power", "text": "Hands full: drop a power to take %s" % friendly_prompt(blocked).trim_prefix("Take "), "ok": false, "node": blocked, "verb": "Drop a power", "reason": "Hands full"}
	return {}


static func friendly_prompt(it: Interactable) -> String:
	var t: String = it.prompt.strip_edges()
	if t == "" or t == "Interact":
		if it is EscapeRide:
			return "Ride out"
		return "Use"
	return t


## High-five hint for the nearest teammate inside fusion range. {"text", "ok", "peer"} or {}.
static func high_five_hint(p: Player) -> Dictionary:
	if p.knocked_out or p.suit != null or p.powers.fusion_def != null:
		return {}
	var best: Player = null
	var best_d: float = INF
	for n: Node in p.get_tree().get_nodes_in_group(&"players"):
		var q: Player = n as Player
		if q == null or q == p or q.knocked_out or q.suit != null or q.powers == null or q.powers.fusion_def != null:
			continue
		var d: float = q.global_position.distance_to(p.global_position)
		if d <= FusionSystem.RANGE * maxf(p.body_scale, q.body_scale) and d < best_d:
			best_d = d
			best = q
	if best == null:
		return {}
	var mine: int = p.power_slots.size() - p.power_slots.count(&"")
	var theirs: int = best.power_slots.size() - best.power_slots.count(&"")
	if mine == 0 or theirs == 0:
		return {}
	var m: Dictionary = FusionSystem.match_recipe(p.power_slots, best.power_slots, FusionSystem.defs())
	if m.is_empty():
		return {"text": "High-five %s? No fusion with these powers: you'd both fall over" % best.display_name, "ok": false, "peer": best.peer_id, "verb": "High-five", "noun": best.display_name, "reason": "No fusion with these"}
	var d: FusionDef = m["def"] as FusionDef
	return {"text": "HIGH-FIVE %s together:  %s!" % [best.display_name.to_upper(), d.display_name.to_upper()], "ok": true, "peer": best.peer_id, "verb": "High-five", "noun": best.display_name}


## What an aimed power in either slot would hit right now: {"text", "ok", "pos"?} or {}.
static func aim_preview(p: Player) -> Dictionary:
	if p.knocked_out or p.powers == null:
		return {}
	var aim: Dictionary = p.powers.make_aim()
	for i: int in p.power_slots.size():
		var id: StringName = p.power_slots[i]
		if AIMED.has(id):
			var spec: Array = AIMED[id]
			var t: Node3D = PowerBehavior.pick_target(p, aim, float(spec[0]), spec[1])
			if t != null:
				var who: String = (t as Player).display_name if t is Player else "it"
				return {"text": "%s %s" % [String(id).to_upper(), who.to_upper()], "ok": true, "slot": i, "pos": t.global_position + Vector3.UP * 2.2}
		elif id == &"doodle":
			var h: Dictionary = DoodleBehavior.find_wall(p, aim)
			if not h.is_empty():
				var what: String = "ladder" if float(aim.get("pitch", 0.0)) > DoodleBehavior.LADDER_PITCH else "door (look up for a ladder)"
				return {"text": "DOODLE A %s" % what.to_upper(), "ok": true, "slot": i, "pos": h["pos"]}
	return {}


## Why a press of `action` will do nothing, or "" if it will do something. Called before the player handles it.
static func blocked_reason(p: Player, action: StringName) -> String:
	if p == null or p.knocked_out or p.suit != null:
		return ""
	if action == &"drop_power":
		return "Nothing to drop" if p.power_slots.count(&"") == p.power_slots.size() else ""
	var slot: int = 0 if action == &"power_1" else (1 if action == &"power_2" else -1)
	if slot < 0:
		return ""
	var pc: PowerController = p.powers
	if pc.fusion_behavior != null and pc.fusion_slot == slot and pc.fusion_behavior.is_actor():
		return "Fusion recharging" if float(pc.get("_fusion_cd")) > 0.0 else ""
	var id: StringName = p.power_slots[slot]
	if id == &"":
		return "Slot %d is empty: grab a power canister" % (slot + 1)
	var b: PowerBehavior = pc.behaviors.get(id)
	if b != null and b.active:
		return ""
	var cds: Dictionary = pc.get("_cd") if pc.get("_cd") is Dictionary else {}
	var cd: float = float(cds.get(id, 0.0))
	if cd > 0.0:
		var def: PowerDef = PowerRegistry.get_def(id)
		return "%s recharging: %.1fs" % [def.display_name if def != null else String(id), cd]
	return ""


## Hold-to-interact feedback (revive, cell bars, window smash): a gold ring around the key cap that fills clockwise.
## frac < 0 hides it (an early release drains it in 150 ms); frac >= 1 plays the completion beat. `text` is what is being held for ("Revive Brenda").
func set_hold_progress(frac: float, text: String = "") -> void:
	var prev: float = _hold
	_hold = frac
	_hold_text = text
	if _prompt_ring == null:
		return
	if frac < 0.0:
		if prev >= 0.0 and prev < 1.0:
			_ring_drain(prev)
		_hold_done = false
	elif frac >= 1.0 and not _hold_done:
		_ring_complete()


## Queue a toast (one at a time, 3 deep: older ones are dropped, never stacked). danger: a refusal, drawn on a red plate.
func toast(text: String, danger: bool = false) -> void:
	if _toast == null or text == "":
		return
	if _toast_showing and _toast_text.text == text.to_upper():
		_toast_left = TOAST_HOLD
		return
	for q: Dictionary in _toast_queue:
		if String(q["text"]) == text:
			return
	_toast_queue.append({"text": text, "danger": danger})
	while _toast_queue.size() > TOAST_QUEUE:
		_toast_queue.pop_front()


func _tick_toast(delta: float) -> void:
	if _toast == null:
		return
	if _toast_showing:
		_toast_left -= delta
		if _toast_left <= 0.0:
			_toast_showing = false
			_toast_gap = 0.18
			Comic.fade_out(_toast_body)
			Comic.fade_out(_toast)
			_toast_icon.visible = false
		return
	_toast_gap -= delta
	if _toast_gap <= 0.0 and not _toast_queue.is_empty():
		_show_toast(_toast_queue.pop_front())


func _show_toast(t: Dictionary) -> void:
	var danger: bool = bool(t.get("danger", false))
	_toast_text.text = String(t["text"]).to_upper()
	var was: Control = _toast_body
	# Swap the body plate face when the kind changes (cream for news, red for a refusal).
	var face: StringName = &"PlateDanger" if danger else &"PlateCream"
	if StringName(was.get_meta(&"plate_face")) != face:
		var holder: Control = _toast
		var content: Node = Comic.plate_content(was).get_child(0)
		Comic.plate_content(was).remove_child(content)
		holder.remove_child(was)
		was.queue_free()
		_toast_body = _plate(face, Comic.INK if not danger else Comic.RED)
		holder.add_child(_toast_body)
		Comic.plate_content(_toast_body).add_child(content)
		_toast_text.add_theme_color_override(&"font_color", Comic.CREAM if danger else Comic.INK)
	var icon_sb: StyleBoxFlat = Comic.plate_style(&"PlateGold", Comic.INK)
	icon_sb.content_margin_left = 0.0
	_toast_icon.add_theme_stylebox_override(&"panel", icon_sb)
	var bs: Vector2 = _fit(_toast_body, 48.0)
	_toast_icon.visible = true
	_toast_icon.position = Vector2.ZERO
	_toast_body.position = Vector2(48.0 + 6.0, 0.0)
	var total: Vector2 = Vector2(48.0 + 6.0 + bs.x, 48.0)
	_toast.size = total
	_toast.position = Vector2(960.0 - total.x * 0.5, 112.0)
	_toast_showing = true
	_toast_left = TOAST_HOLD
	_toast_body.visible = true
	_toast_body.modulate.a = 1.0
	Comic.slam(_toast)


## One red-strip line for a refused sprint. reason: &"carrying" | &"crouching" | &"big_guy_suit" | &"tutorial_gate".
## Rate-limited to one show per SPRINT_TOAST_GAP. No Player signal exists yet; the movement thread will emit `sprint_blocked(reason)` and connect it here.
func show_sprint_blocked(reason: StringName) -> void:
	var text: String = Player.sprint_block_text(reason)
	if text == "":
		return
	var now: float = Time.get_ticks_msec() / 1000.0
	if now - _last_sprint_toast < SPRINT_TOAST_GAP:
		return
	_last_sprint_toast = now
	toast(text, true)


# --- input feedback ----------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if InputGate.blocked() or event is InputEventMouseMotion or not event.is_pressed() or event.is_echo():
		return
	if DisplayServer.get_name() != "headless" and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return # this click grabs the mouse; the player ignores it too
	for a: StringName in [&"power_1", &"power_2", &"drop_power"]:
		if event.is_action_pressed(a):
			var why: String = blocked_reason(_local, a)
			if why != "":
				toast(why, true)
				Sfx.play(&"ui_error", -8.0)
				var i: int = 0 if a == &"power_1" else (1 if a == &"power_2" else -1)
				if i >= 0 and i < _tiles.size():
					_tiles[i].deny()


# --- building ----------------------------------------------------------------------------

func _hide_all() -> void:
	if root != null:
		root.visible = false


func _partner_name() -> String:
	var pc: PowerController = _local.powers
	var partner: int = pc.fusion_behavior.partner_id if pc.fusion_behavior != null else 0
	return Net.get_player_name(partner) if partner != 0 else "your crew"


static func _slot_action(i: int) -> StringName:
	return &"power_1" if i == 0 else &"power_2"


## The reticle: a 6 px cream dot with a 2 px ink outline; a 14 px gold ring while something can be used or aimed at.
class Crosshair extends Control:
	var _ok: bool = false

	func set_ok(v: bool) -> void:
		if v != _ok:
			_ok = v
			queue_redraw()

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		if _ok:
			draw_arc(c, 7.0, 0.0, TAU, 32, Comic.INK, 5.0, true)
			draw_arc(c, 7.0, 0.0, TAU, 32, Comic.GOLD, 3.0, true)
		draw_circle(c, 5.0, Comic.INK)
		draw_circle(c, 3.0, Comic.CREAM)


## A 12 px gold diamond with a 3 px ink outline: sits on the object's interaction point.
class Pip extends Control:
	func _init() -> void:
		size = Vector2(24, 24)

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var pts: PackedVector2Array = PackedVector2Array([c + Vector2(0, -9), c + Vector2(9, 0), c + Vector2(0, 9), c + Vector2(-9, 0)])
		draw_colored_polygon(pts, Comic.INK)
		var inner: PackedVector2Array = PackedVector2Array([c + Vector2(0, -6), c + Vector2(6, 0), c + Vector2(0, 6), c + Vector2(-6, 0)])
		draw_colored_polygon(inner, Comic.GOLD)
