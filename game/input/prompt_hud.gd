class_name PromptHud
extends ScaledLayer
## On-screen prompts that always show the CURRENT key (they follow rebinding), in the comic HUD style (UX_DIRECTION 3.3, 3.4):
##  - ONE prompt at a time, 96 px under the crosshair: key cap + verb + noun ("E  TAKE STRETCH"), a small key cap floating on
##    the object within 4 m, a gold hold ring around the key cap for hold actions, a red reason strip when blocked
##  - power slots bottom right: two tilted sticker tiles with the mouse glyph, cooldown wipe, active gold border, fusion banner
##  - target preview for aimed powers (Stretch, Swap: who you would hit; Doodle: whether a wall is in reach)
##  - short feedback when a press does nothing (empty slot, recharging, nothing to drop)
## Reads game state only; never changes it.

const REFRESH: float = 1.0 / 15.0
const TOAST_TIME: float = 1.6
const HOLD_RING: float = 72.0 ## hold ring diameter in px
const SPRINT_TOAST_GAP: float = 1.5 ## min seconds between sprint-blocked toasts
const SPRINT_BLOCKED_TEXT: Dictionary = {
	&"carrying": "Can't sprint while carrying",
	&"crouching": "Stand up to sprint",
	&"big_guy_suit": "The suit is too heavy to sprint",
	&"tutorial_gate": "Sprinting unlocks later in training",
}
const AIMED: Dictionary = {&"stretch": [12.0, &"stretchable"], &"swap": [25.0, &"swappable"]}
const FLOAT_CAP_RANGE: float = 4.0

var _local: Player
var _accum: float = 0.0
var _crosshair: Crosshair
var _target: PanelContainer
var _target_cap: KeyCap
var _target_text: Label
var _prompts: VBoxContainer
var _prompt: PanelContainer
var _prompt_holder: Control
var _prompt_ring: ColorRect
var _prompt_cap: KeyCap
var _prompt_text: Label
var _float_cap: KeyCap
var _status: PanelContainer
var _status_text: Label
var _toast: PanelContainer
var _toast_text: Label
var _toast_left: float = 0.0
var _last_sprint_toast: float = -100.0
var _banner: PanelContainer
var _banner_text: Label
var _slot_box: HBoxContainer
var _tiles: Array[PowerTile] = []
var _hold: float = -1.0
var _hold_text: String = ""
var _prompt_key: String = ""
var _delta: float = 0.0
## Screenshot hook (HudDemo): {"slots": [{id, cd, cd_total, active, active_left, fusion_name}...], "interact": {action, text, ok},
## "hold": 0..1, "hold_text", "toast", "status", "banner", "aim": {text, ok}}. Empty in a real run.
var demo: Dictionary = {}


func _ready() -> void:
	layer = 5
	Bindings.ensure_loaded()
	HudSettings.ensure_loaded()
	make_root()
	_crosshair = Crosshair.new()
	_crosshair.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_crosshair)

	_target = Comic.panel(&"ComicTight")
	_target.visible = false
	root.add_child(_target)
	var th: HBoxContainer = HBoxContainer.new()
	th.add_theme_constant_override("separation", 8)
	_target.add_child(th)
	_target_cap = KeyCap.make(&"power_1", 20)
	th.add_child(_target_cap)
	_target_text = Comic.label(th, "", &"HudHint")
	_float_cap = KeyCap.make(&"interact", 20)
	_float_cap.visible = false
	root.add_child(_float_cap)

	_prompts = VBoxContainer.new()
	_prompts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompts.add_theme_constant_override("separation", 10)
	_prompts.alignment = BoxContainer.ALIGNMENT_BEGIN
	root.add_child(_prompts)
	_prompts.anchor_left = 0.5
	_prompts.anchor_right = 0.5
	_prompts.anchor_top = 0.5
	_prompts.anchor_bottom = 0.5
	_prompts.offset_top = 96.0
	_prompts.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_prompts.grow_vertical = Control.GROW_DIRECTION_END
	_status = Comic.panel(&"ComicDanger")
	_status.visible = false
	_status.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_prompts.add_child(_status)
	_status_text = Comic.label(_status, "", &"HudReason")
	_prompt = Comic.panel(&"ComicTight")
	_prompt.visible = false
	_prompt.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_prompts.add_child(_prompt)
	var ph: HBoxContainer = HBoxContainer.new()
	ph.add_theme_constant_override("separation", 12)
	_prompt.add_child(ph)
	_prompt_holder = Control.new()
	_prompt_holder.custom_minimum_size = Vector2(HOLD_RING, HOLD_RING)
	_prompt_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ph.add_child(_prompt_holder)
	_prompt_ring = ColorRect.new()
	_prompt_ring.size = Vector2(HOLD_RING, HOLD_RING)
	_prompt_ring.material = Comic.ring_material()
	_prompt_ring.material.set_shader_parameter(&"inner", 0.68) # thicker stroke (was 0.74)
	_prompt_ring.visible = false
	_prompt_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt_holder.add_child(_prompt_ring)
	_prompt_cap = KeyCap.make(&"interact", 24)
	_prompt_holder.add_child(_prompt_cap)
	_prompt_cap.set_anchors_and_offsets_preset(Control.PRESET_CENTER) # key cap centred in the ring
	_prompt_cap.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_prompt_cap.grow_vertical = Control.GROW_DIRECTION_BOTH
	_prompt_text = Comic.label(ph, "", &"HudPromptVerb")
	_prompt_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_toast = Comic.panel(&"ComicDanger")
	_toast.visible = false
	_toast.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_prompts.add_child(_toast)
	_toast_text = Comic.label(_toast, "", &"HudReason")

	_slot_box = HBoxContainer.new()
	_slot_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_slot_box.add_theme_constant_override("separation", 22)
	root.add_child(_slot_box)
	_banner = Comic.panel(&"ComicChip")
	_banner.visible = false
	root.add_child(_banner)
	_banner_text = Comic.label(_banner, "", &"HudBanner")
	for i: int in Player.SLOT_COUNT:
		var tile: PowerTile = PowerTile.make(_slot_action(i), -4.0 if i == 0 else 3.0)
		_slot_box.add_child(tile)
		_tiles.append(tile)
	_layout()
	_hide_all()


func _on_rescaled() -> void:
	if _slot_box != null:
		_layout()


func _layout() -> void:
	var r: Rect2 = safe_rect()
	var w: float = PowerTile.SIZE * Player.SLOT_COUNT + 22.0 * (Player.SLOT_COUNT - 1)
	_slot_box.position = Vector2(r.end.x - w, r.end.y - PowerTile.SIZE)
	_crosshair.position = canvas_size() * 0.5 - Vector2(16, 16)
	_crosshair.size = Vector2(32, 32)


func _process(delta: float) -> void:
	_delta = delta
	if _toast_left > 0.0:
		_toast_left -= delta
		if _toast_left <= 0.0:
			Comic.fade_out(_toast)
	_accum += delta
	if _accum < REFRESH:
		return
	_accum = 0.0
	if _local == null or not is_instance_valid(_local):
		_local = find_local_player(get_tree())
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
		_float_cap.visible = false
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
	_status.visible = demo.has("status")
	_status_text.text = String(demo.get("status", ""))
	if demo.has("toast"):
		_toast_text.text = String(demo["toast"])
		_toast.visible = true
	var banner: String = String(demo.get("banner", ""))
	_banner.visible = banner != ""
	_banner_text.text = banner
	var slots: Array = demo.get("slots", [])
	for i: int in mini(slots.size(), _tiles.size()):
		_tiles[i].set_data(slots[i], _slot_action(i), REFRESH)
	_place_banner()
	var aim: Dictionary = demo.get("aim", {})
	_target.visible = not aim.is_empty()
	if not aim.is_empty():
		_target_text.text = String(aim["text"])
		_target.position = canvas_size() * 0.5 + Vector2(60, -150)
		_crosshair.set_ok(bool(aim.get("ok", true)))
	else:
		_crosshair.set_ok(false)


# --- pieces ----------------------------------------------------------------------

func _refresh_status() -> void:
	var text: String = ""
	if _local.caged:
		text = "IN THE CELLS: a teammate has to open the bars"
	elif _local.knocked_out:
		text = "KNOCKED OUT: a teammate can revive you"
	_status.visible = text != ""
	_status_text.text = text
	var pc: PowerController = _local.powers
	if pc.fusion_def != null:
		var who: String = _partner_name()
		_banner_text.text = "FUSION  %s  with %s   %d" % [pc.fusion_def.display_name.to_upper(), who.to_upper(), ceili(pc.fusion_left)]
		_banner.visible = true
	else:
		_banner.visible = false
	_place_banner()


func _place_banner() -> void:
	if _banner.visible:
		var sz: Vector2 = _banner.get_combined_minimum_size()
		_banner.size = sz
		_banner.position = Vector2(_slot_box.position.x + _slot_box.size.x - sz.x, _slot_box.position.y - sz.y - 22.0)
		# A caption is centred and up to 1040 px wide; when one is showing, lift the banner above it instead of under it.
		for n: Node in get_tree().root.find_children("*", "CaptionBox", true, false):
			var cb: CaptionBox = n as CaptionBox
			if cb != null and cb.is_showing():
				_banner.position.y = minf(_banner.position.y, cb.top_y() - sz.y - 10.0)


func _refresh_prompt() -> void:
	var r: Dictionary = interact_hint(_local)
	if r.is_empty():
		r = high_five_hint(_local)
		if not r.is_empty():
			r["action"] = &"high_five"
	_show_prompt(r)


## Shows exactly one prompt: the hold ring state beats the interact prompt, which beats everything else.
func _show_prompt(r: Dictionary) -> void:
	var holding: bool = _hold >= 0.0
	var show: bool = holding or not r.is_empty()
	var key: String = "%s|%s|%s" % [r.get("text", ""), r.get("ok", true), holding]
	if show and not _prompt.visible:
		Comic.pop_in(_prompt)
		Sfx.play(&"ui_hover", -10.0)
	elif not show and _prompt.visible:
		Comic.fade_out(_prompt)
	if show:
		_prompt.visible = true
	_prompt_ring.visible = holding
	if holding:
		_prompt_ring.material.set_shader_parameter(&"progress", clampf(_hold, 0.0, 1.0))
	if not show:
		_float_cap.visible = false
		_prompt_key = ""
		return
	var ok: bool = bool(r.get("ok", true))
	var action: StringName = StringName(r.get("action", &"interact"))
	if holding and r.is_empty():
		action = &"interact"
	_prompt_cap.set_action(action)
	_prompt_cap.set_blocked(not ok)
	_prompt.theme_type_variation = &"ComicTight" if ok else &"ComicDanger"
	var verb: String = _hold_text if holding and _hold_text != "" else String(r.get("text", ""))
	_prompt_text.text = verb.to_upper()
	_prompt_key = key
	_refresh_float_cap(r, ok, action)


func _refresh_float_cap(r: Dictionary, ok: bool, action: StringName) -> void:
	var node: Node3D = r.get("node") as Node3D
	var cam: Camera3D = get_viewport().get_camera_3d()
	if node == null or cam == null or _local == null or not is_instance_valid(node):
		_float_cap.visible = false
		return
	var world: Vector3 = node.global_position + Vector3.UP * 1.1
	if cam.is_position_behind(world) or _local.global_position.distance_to(node.global_position) > FLOAT_CAP_RANGE:
		_float_cap.visible = false
		return
	_float_cap.set_action(action)
	_float_cap.set_blocked(not ok)
	_float_cap.visible = true
	_float_cap.position = to_canvas(cam.unproject_position(world)) - _float_cap.size * 0.5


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
	var fused: bool = false
	for i: int in _tiles.size():
		var d: Dictionary = _slot_data(i)
		fused = fused or d.has("fusion_name")
		_tiles[i].set_data(d, _slot_action(i), REFRESH)
	var want: int = -8 if fused else 22
	if _slot_box.get_theme_constant(&"separation") != want:
		var tw: Tween = create_tween()
		tw.tween_method(func(v: float) -> void: _slot_box.add_theme_constant_override("separation", int(v)), float(_slot_box.get_theme_constant(&"separation")), float(want), 0.0 if Comic.reduce_motion() else 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _refresh_target() -> void:
	var r: Dictionary = aim_preview(_local)
	_crosshair.set_ok(not r.is_empty() and bool(r["ok"]))
	if r.is_empty() or not r.has("pos"):
		_target.visible = false
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	var pos: Vector3 = r["pos"]
	if cam == null or cam.is_position_behind(pos):
		_target.visible = false
		return
	_target.visible = true
	_target_cap.set_action(&"power_1" if int(r.get("slot", 0)) == 0 else &"power_2")
	_target_text.text = String(r["text"])
	_target.position = to_canvas(cam.unproject_position(pos)) - Vector2(_target.size.x * 0.5, 0)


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
		return {"action": &"drop_power", "text": "Hands full: drop a power to take %s" % friendly_prompt(blocked).trim_prefix("Take "), "ok": false, "node": blocked}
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
		return {"text": "High-five %s? No fusion with these powers: you'd both fall over" % best.display_name, "ok": false, "peer": best.peer_id}
	var d: FusionDef = m["def"] as FusionDef
	return {"text": "HIGH-FIVE %s together:  %s!" % [best.display_name.to_upper(), d.display_name.to_upper()], "ok": true, "peer": best.peer_id}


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
## frac < 0 hides it. `text` is what is being held for ("Revive Brenda").
func set_hold_progress(frac: float, text: String = "") -> void:
	_hold = frac
	_hold_text = text
	if frac < 0.0 and _prompt_ring != null:
		_prompt_ring.visible = false


func toast(text: String) -> void:
	if _toast == null:
		return
	_toast_text.text = text
	_toast_left = TOAST_TIME
	if not _toast.visible:
		_toast.visible = true
		Comic.pop_in(_toast)


## One red-strip line for a refused sprint. reason: &"carrying" | &"crouching" | &"big_guy_suit" | &"tutorial_gate".
## Rate-limited to one show per SPRINT_TOAST_GAP. No Player signal exists yet; the movement thread will emit `sprint_blocked(reason)` and connect it here.
func show_sprint_blocked(reason: StringName) -> void:
	if not SPRINT_BLOCKED_TEXT.has(reason):
		return
	var now: float = Time.get_ticks_msec() / 1000.0
	if now - _last_sprint_toast < SPRINT_TOAST_GAP:
		return
	_last_sprint_toast = now
	toast(String(SPRINT_BLOCKED_TEXT[reason]))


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
				toast(why)
				Sfx.play(&"ui_error", -8.0)
				var i: int = 0 if a == &"power_1" else (1 if a == &"power_2" else -1)
				if i >= 0 and i < _tiles.size():
					_shake(_tiles[i])


## A refused press answers with a 4 px side-to-side shake (reduced motion: none).
func _shake(c: Control) -> void:
	if Comic.reduce_motion():
		return
	var x0: float = c.position.x
	var tw: Tween = c.create_tween()
	tw.tween_property(c, "position:x", x0 + 4.0, 0.03)
	tw.tween_property(c, "position:x", x0 - 4.0, 0.06)
	tw.tween_property(c, "position:x", x0, 0.03)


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


## The crosshair: four ink-outlined ticks and a centre dot, gold when an aimed power has a target.
class Crosshair extends Control:
	var _ok: bool = false

	func set_ok(v: bool) -> void:
		if v != _ok:
			_ok = v
			queue_redraw()

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var col: Color = Comic.GOLD if _ok else Comic.CREAM
		for d: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			var a: Vector2 = c + d * 7.0
			var b: Vector2 = c + d * 14.0
			draw_line(a, b, Comic.INK, 6.0)
		for d: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			draw_line(c + d * 7.0, c + d * 14.0, col, 3.0)
		draw_circle(c, 4.0, Comic.INK)
		draw_circle(c, 2.2, col)
