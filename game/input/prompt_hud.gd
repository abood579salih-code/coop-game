class_name PromptHud
extends CanvasLayer
## On-screen prompts that always show the CURRENT key (they follow rebinding):
##  - interact prompt for the nearest usable thing ("[E] Take Stretch"), plus "hands full" when a canister can't be taken
##  - high-five hint when a teammate is close enough, naming the fusion you'd get (or warning you'd both fall over)
##  - power slots with their keys, icon, READY / ACTIVE / cooldown bar, and fusion state
##  - target preview for aimed powers (Stretch, Swap: who you'd hit; Doodle: whether a doodle wall is in reach)
##  - short feedback when a press does nothing (empty slot, recharging, nothing to drop)
## Reads game state only; never changes it.

const REFRESH: float = 1.0 / 15.0
const TOAST_TIME: float = 1.6
const AIMED: Dictionary = {&"stretch": [12.0, &"stretchable"], &"swap": [25.0, &"swappable"]}

var _local: Player
var _accum: float = 0.0
var _root: Control
var _crosshair: Label
var _target: Label
var _fusion_prompt: PanelContainer
var _fusion_key: Label
var _fusion_text: Label
var _interact_prompt: PanelContainer
var _interact_key: Label
var _interact_text: Label
var _status: Label
var _toast: Label
var _toast_left: float = 0.0
var _hold_bar: ProgressBar
var _hold_label: Label
var _slots: Array[Dictionary] = [] ## {panel, key, icon, name, state, bar}


func _ready() -> void:
	layer = 5
	Bindings.ensure_loaded()
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	_crosshair = _label(_root, "+", &"HudLabel")
	_crosshair.add_theme_font_size_override("font_size", 22)
	_crosshair.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_crosshair.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_crosshair.grow_vertical = Control.GROW_DIRECTION_BOTH
	_crosshair.modulate = Color(1, 1, 1, 0.55)
	_target = _label(_root, "", &"HudSmallLabel")
	_target.visible = false

	var prompts: VBoxContainer = VBoxContainer.new()
	prompts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompts.add_theme_constant_override("separation", 8)
	_root.add_child(prompts)
	prompts.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	prompts.grow_horizontal = Control.GROW_DIRECTION_BOTH
	prompts.grow_vertical = Control.GROW_DIRECTION_BEGIN
	prompts.position.y -= 150
	_status = _label(prompts, "", &"HudLabel")
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var fp: Array = _prompt_panel(prompts, &"PromptPanel", &"PromptLabel")
	_fusion_prompt = fp[0]
	_fusion_key = fp[1]
	_fusion_text = fp[2]
	var ip: Array = _prompt_panel(prompts, &"HudPanel", &"HudLabel")
	_interact_prompt = ip[0]
	_interact_key = ip[1]
	_interact_text = ip[2]
	_toast = _label(prompts, "", &"HudSmallLabel")
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hold_label = _label(prompts, "", &"HudSmallLabel")
	_hold_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hold_label.visible = false
	_hold_bar = ProgressBar.new()
	_hold_bar.custom_minimum_size = Vector2(220, 14)
	_hold_bar.show_percentage = false
	_hold_bar.max_value = 1.0
	_hold_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_hold_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hold_bar.visible = false
	prompts.add_child(_hold_bar)

	var slots: HBoxContainer = HBoxContainer.new()
	slots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slots.add_theme_constant_override("separation", 18)
	_root.add_child(slots)
	slots.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	slots.grow_horizontal = Control.GROW_DIRECTION_BOTH
	slots.grow_vertical = Control.GROW_DIRECTION_BEGIN
	slots.position.y -= 18
	for i: int in Player.SLOT_COUNT:
		_slots.append(_make_slot(slots))
	_hide_all()


func _process(delta: float) -> void:
	if _toast_left > 0.0:
		_toast_left -= delta
		if _toast_left <= 0.0:
			_toast.text = ""
	_accum += delta
	if _accum < REFRESH:
		return
	_accum = 0.0
	if _local == null or not is_instance_valid(_local):
		_local = find_local_player(get_tree())
	refresh()


## One full update. Public so tests can call it without waiting for frames.
func refresh() -> void:
	if _local == null or not is_instance_valid(_local) or not _local.is_inside_tree():
		_hide_all()
		return
	_root.visible = true
	var in_suit: bool = _local.suit != null
	for s: Dictionary in _slots:
		(s["panel"] as Control).visible = not in_suit
	if in_suit: # the Big Guy suit has its own role UI
		_interact_prompt.visible = false
		_fusion_prompt.visible = false
		_status.text = ""
		_crosshair.visible = false
		_target.visible = false
		return
	_crosshair.visible = true
	_refresh_status()
	_refresh_interact()
	_refresh_high_five()
	_refresh_slots()
	_refresh_target()


# --- pieces ----------------------------------------------------------------------

func _refresh_status() -> void:
	if _local.caged:
		_status.text = "IN THE CELLS: a teammate has to open the bars"
		return
	if _local.knocked_out:
		_status.text = "KNOCKED OUT: a teammate can revive you (hold %s next to you)" % Bindings.glyph(&"interact")
		return
	var pc: PowerController = _local.powers
	if pc.fusion_def != null:
		var who: String = _partner_name()
		if pc.fusion_behavior != null and pc.fusion_behavior.is_actor() and pc.fusion_slot >= 0:
			_status.text = "FUSION %s with %s  %.0fs  -  you fire it: %s" % [pc.fusion_def.display_name.to_upper(), who, pc.fusion_left, Bindings.glyph(_slot_action(pc.fusion_slot))]
		else:
			_status.text = "FUSION %s with %s  %.0fs" % [pc.fusion_def.display_name.to_upper(), who, pc.fusion_left]
		return
	_status.text = ""


func _refresh_interact() -> void:
	var r: Dictionary = interact_hint(_local)
	_interact_prompt.visible = not r.is_empty()
	if r.is_empty():
		return
	_interact_key.text = Bindings.glyph(StringName(r["action"]))
	_interact_text.text = String(r["text"])
	_interact_prompt.modulate = Color(1, 1, 1, 1) if bool(r["ok"]) else Color(1, 0.75, 0.7, 0.85)


func _refresh_high_five() -> void:
	var r: Dictionary = high_five_hint(_local)
	_fusion_prompt.visible = not r.is_empty()
	if r.is_empty():
		return
	_fusion_key.text = Bindings.glyph(&"high_five")
	_fusion_text.text = String(r["text"])
	_fusion_prompt.modulate = Color(1, 1, 1, 1) if bool(r["ok"]) else Color(1, 0.8, 0.75, 0.8)


func _refresh_slots() -> void:
	var pc: PowerController = _local.powers
	var cds: Dictionary = pc.get("_cd") if pc.get("_cd") is Dictionary else {}
	for i: int in _slots.size():
		var s: Dictionary = _slots[i]
		(s["key"] as Label).text = Bindings.glyph(_slot_action(i))
		var id: StringName = _local.power_slots[i]
		var icon_path: String = "res://ui_theme/icons/power_%s.svg" % ("empty" if id == &"" else String(id))
		var tex: TextureRect = s["icon"]
		if tex.get_meta(&"path", "") != icon_path:
			tex.set_meta(&"path", icon_path)
			tex.texture = load(icon_path) as Texture2D if ResourceLoader.exists(icon_path) else null
		var name_l: Label = s["name"]
		var state: Label = s["state"]
		var bar: ProgressBar = s["bar"]
		var panel: PanelContainer = s["panel"]
		panel.modulate = Color(1, 1, 1, 1)
		bar.visible = false
		if pc.fusion_behavior != null and pc.fusion_slot == i and pc.fusion_behavior.is_actor():
			name_l.text = pc.fusion_def.display_name.to_upper()
			var fcd: float = float(pc.get("_fusion_cd"))
			state.text = "recharging" if fcd > 0.0 else "FUSION READY"
			continue
		if id == &"":
			name_l.text = "EMPTY"
			state.text = "grab a canister"
			panel.modulate = Color(1, 1, 1, 0.55)
			continue
		var def: PowerDef = PowerRegistry.get_def(id)
		name_l.text = (def.display_name if def != null else String(id)).to_upper()
		var b: PowerBehavior = pc.behaviors.get(id)
		var cd: float = float(cds.get(id, 0.0))
		if b != null and b.active:
			state.text = "ACTIVE %.0fs%s" % [maxf(b.time_left, 0.0), "  (press to end)" if b.toggleable else ""]
		elif cd > 0.0:
			state.text = "%.1fs" % cd
			bar.visible = true
			bar.max_value = maxf(def.cooldown if def != null else cd, 0.01)
			bar.value = bar.max_value - cd
			panel.modulate = Color(1, 1, 1, 0.7)
		else:
			state.text = "READY"


func _refresh_target() -> void:
	var r: Dictionary = aim_preview(_local)
	_crosshair.modulate = Color(1, 0.85, 0.2, 1) if not r.is_empty() and bool(r["ok"]) else Color(1, 1, 1, 0.55)
	if r.is_empty() or not r.has("pos"):
		_target.visible = false
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	var pos: Vector3 = r["pos"]
	if cam == null or cam.is_position_behind(pos):
		_target.visible = false
		return
	_target.visible = true
	_target.text = String(r["text"])
	_target.position = cam.unproject_position(pos) - Vector2(_target.size.x * 0.5, 0)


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
		return {"action": &"interact", "text": friendly_prompt(best), "ok": true}
	if blocked is PowerPedestal and not p.power_slots.has(&"") and not p.power_slots.has((blocked as PowerPedestal).power_id):
		return {"action": &"drop_power", "text": "Hands full: drop a power to take %s" % friendly_prompt(blocked).trim_prefix("Take "), "ok": false}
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
				return {"text": "%s: %s %s" % [Bindings.glyph(&"power_1" if i == 0 else &"power_2"), String(id).capitalize(), who], "ok": true, "pos": t.global_position + Vector3.UP * 2.2}
		elif id == &"doodle":
			var h: Dictionary = DoodleBehavior.find_wall(p, aim)
			if not h.is_empty():
				var what: String = "ladder" if float(aim.get("pitch", 0.0)) > DoodleBehavior.LADDER_PITCH else "door (look up for a ladder)"
				return {"text": "%s: doodle a %s" % [Bindings.glyph(&"power_1" if i == 0 else &"power_2"), what], "ok": true, "pos": h["pos"]}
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


## Hold-to-interact feedback (revive, cell bars, window smash): a bar that fills over the hold time. frac < 0 hides it.
func set_hold_progress(frac: float, text: String = "") -> void:
	if _hold_bar == null:
		return
	_hold_bar.visible = frac >= 0.0
	_hold_label.visible = frac >= 0.0 and text != ""
	_hold_bar.value = maxf(frac, 0.0)
	_hold_label.text = "Hold %s: %s" % [Bindings.glyph(&"interact"), text]


func toast(text: String) -> void:
	_toast.text = text
	_toast_left = TOAST_TIME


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


# --- building ----------------------------------------------------------------------------

func _hide_all() -> void:
	if _root != null:
		_root.visible = false


func _partner_name() -> String:
	var pc: PowerController = _local.powers
	var partner: int = pc.fusion_behavior.partner_id if pc.fusion_behavior != null else 0
	return Net.get_player_name(partner) if partner != 0 else "your crew"


static func _slot_action(i: int) -> StringName:
	return &"power_1" if i == 0 else &"power_2"


func _label(parent: Control, text: String, variation: StringName) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.theme_type_variation = variation
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _prompt_panel(parent: Control, panel_var: StringName, text_var: StringName) -> Array:
	var panel: PanelContainer = PanelContainer.new()
	panel.theme_type_variation = panel_var
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(panel)
	var h: HBoxContainer = HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	panel.add_child(h)
	var key: Label = _label(h, "E", &"KeyCap")
	key.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var text: Label = _label(h, "", text_var)
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	panel.visible = false
	return [panel, key, text]


func _make_slot(parent: Control) -> Dictionary:
	var panel: PanelContainer = PanelContainer.new()
	panel.theme_type_variation = &"SlotPanel"
	panel.custom_minimum_size = Vector2(190, 0)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(panel)
	var h: HBoxContainer = HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	panel.add_child(h)
	var key: Label = _label(h, "?", &"KeyCap")
	key.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var icon: TextureRect = TextureRect.new()
	icon.custom_minimum_size = Vector2(40, 40)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(icon)
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	var name_l: Label = _label(v, "", &"HudLabel")
	var state: Label = _label(v, "", &"HudSmallLabel")
	var bar: ProgressBar = ProgressBar.new()
	bar.theme_type_variation = &"CooldownBar"
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 6)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(bar)
	return {"panel": panel, "key": key, "icon": icon, "name": name_l, "state": state, "bar": bar}
