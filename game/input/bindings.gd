class_name Bindings
extends RefCounted
## Keyboard and mouse bindings: the rebindable action list, key names for prompts, rebinding with conflict swap,
## and the player's overrides saved to user://controls.cfg. Gamepad events in the InputMap are never touched.
##
## Call Bindings.ensure_loaded() once at startup (ControlsLayer does) so saved rebinds apply before play.

static var path: String = "user://controls.cfg" ## tests point this elsewhere

## [action, label, group]. Order is the order shown on the Controls screen.
const ACTIONS: Array[Array] = [
	[&"move_forward", "Move forward", "Movement"],
	[&"move_back", "Move back", "Movement"],
	[&"move_left", "Move left", "Movement"],
	[&"move_right", "Move right", "Movement"],
	[&"jump", "Jump / mantle", "Movement"],
	[&"sprint", "Sprint", "Movement"],
	[&"crouch", "Crouch (sprint + crouch = slide)", "Movement"],
	[&"interact", "Interact / revive", "Actions"],
	[&"power_1", "Canister power 1", "Actions"],
	[&"power_2", "Canister power 2", "Actions"],
	[&"element_1", "Element skill 1", "Combat"],
	[&"element_2", "Element skill 2", "Combat"],
	[&"fire", "Fire", "Combat"],
	[&"aim", "Aim (hold)", "Combat"],
	[&"lean_left", "Lean left (hold)", "Combat"],
	[&"lean_right", "Lean right (hold)", "Combat"],
	[&"drop_power", "Drop last used power / leave the suit", "Actions"],
	[&"high_five", "High-five (fusion)", "Actions"],
	[&"ping", "Ping", "Team"],
	[&"quick_chat", "Quick chat", "Team"],
	[&"help_route", "Hold: show the route (tutorial)", "Team"],
]

## Never bindable: Escape opens the pause menu, number keys pick quick-chat lines.
const RESERVED_KEYS: Array[int] = [KEY_ESCAPE, KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6]

static var sprint_toggle: bool = false
static var crouch_toggle: bool = false
static var _defaults: Dictionary = {} ## action -> Array[InputEvent] (keyboard and mouse only), from project.godot
static var _loaded: bool = false


static func action_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for a: Array in ACTIONS:
		out.append(a[0])
	return out


static func label_of(action: StringName) -> String:
	for a: Array in ACTIONS:
		if a[0] == action:
			return String(a[1])
	return String(action)


static func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	_capture_defaults()
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(path) != OK:
		return
	sprint_toggle = bool(cfg.get_value("options", "sprint_toggle", false))
	crouch_toggle = bool(cfg.get_value("options", "crouch_toggle", false))
	if not cfg.has_section("keys"):
		return
	for action: String in cfg.get_section_keys("keys"):
		if not InputMap.has_action(action) or not action_ids().has(StringName(action)):
			continue
		var ev: InputEvent = decode(String(cfg.get_value("keys", action, "")))
		if ev != null:
			_set_kbm(StringName(action), [ev])


static func save() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	cfg.set_value("options", "sprint_toggle", sprint_toggle)
	cfg.set_value("options", "crouch_toggle", crouch_toggle)
	for action: StringName in action_ids():
		var cur: Array[InputEvent] = kbm_events(action)
		if not _same_list(cur, _defaults.get(action, [])) and not cur.is_empty():
			cfg.set_value("keys", String(action), encode(cur[0]))
	cfg.save(path)


## Keyboard and mouse events currently bound to `action`.
static func kbm_events(action: StringName) -> Array[InputEvent]:
	var out: Array[InputEvent] = []
	if not InputMap.has_action(action):
		return out
	for ev: InputEvent in InputMap.action_get_events(action):
		if ev is InputEventKey or ev is InputEventMouseButton:
			out.append(ev)
	return out


## Short name of the first keyboard/mouse binding, for prompts: "E", "LMB", "Space". "?" when unbound.
static func glyph(action: StringName) -> String:
	ensure_loaded()
	var evs: Array[InputEvent] = kbm_events(action)
	return event_name(evs[0]) if not evs.is_empty() else "?"


## All keyboard/mouse bindings joined: "Ctrl / C".
static func glyphs(action: StringName) -> String:
	ensure_loaded()
	var names: PackedStringArray = []
	for ev: InputEvent in kbm_events(action):
		names.append(event_name(ev))
	return " / ".join(names) if not names.is_empty() else "unbound"


static func event_name(ev: InputEvent) -> String:
	if ev is InputEventMouseButton:
		match (ev as InputEventMouseButton).button_index:
			MOUSE_BUTTON_LEFT: return "LMB"
			MOUSE_BUTTON_RIGHT: return "RMB"
			MOUSE_BUTTON_MIDDLE: return "MMB"
			MOUSE_BUTTON_WHEEL_UP: return "Wheel Up"
			MOUSE_BUTTON_WHEEL_DOWN: return "Wheel Down"
			MOUSE_BUTTON_XBUTTON1: return "Mouse 4"
			MOUSE_BUTTON_XBUTTON2: return "Mouse 5"
		return "Mouse %d" % (ev as InputEventMouseButton).button_index
	if ev is InputEventKey:
		var k: InputEventKey = ev as InputEventKey
		var code: Key = k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode
		# Show what the player's layout prints on that physical key (AZERTY players see Z, not W).
		if k.physical_keycode != KEY_NONE and DisplayServer.get_name() != "headless":
			var local: Key = DisplayServer.keyboard_get_keycode_from_physical(k.physical_keycode)
			if local != KEY_NONE:
				code = local
		match code:
			KEY_SPACE: return "Space"
			KEY_SHIFT: return "Shift"
			KEY_CTRL: return "Ctrl"
			KEY_ALT: return "Alt"
			KEY_TAB: return "Tab"
			KEY_ENTER: return "Enter"
			KEY_BACKSPACE: return "Backspace"
			KEY_CAPSLOCK: return "Caps"
		return OS.get_keycode_string(code)
	return "?"


## Is this event something a player may bind (a key press or a mouse button press, not reserved)?
static func bindable(ev: InputEvent) -> bool:
	if ev is InputEventKey:
		var k: InputEventKey = ev as InputEventKey
		var code: Key = k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode
		return k.pressed and not k.echo and code != KEY_NONE and not RESERVED_KEYS.has(code)
	if ev is InputEventMouseButton:
		return (ev as InputEventMouseButton).pressed
	return false


## Binds `ev` (keyboard or mouse) as the only keyboard/mouse binding of `action`. If another rebindable action
## already uses it, that action takes `action`'s old binding instead (swap), so nothing is ever left unbound.
## Returns the action that was swapped, or &"" when there was no conflict. Does not save; call save().
static func rebind(action: StringName, ev: InputEvent) -> StringName:
	ensure_loaded()
	if not bindable(ev) or not InputMap.has_action(action):
		return &""
	var clean: InputEvent = normalize(ev)
	var old: Array[InputEvent] = kbm_events(action)
	var swapped: StringName = conflict_of(clean, action)
	if swapped != &"":
		var replacement: Array = []
		if not old.is_empty():
			replacement = [old[0]]
		_set_kbm(swapped, replacement)
	_set_kbm(action, [clean])
	return swapped


## The other rebindable action already using this input, or &"".
static func conflict_of(ev: InputEvent, except: StringName = &"") -> StringName:
	var clean: InputEvent = normalize(ev)
	for a: StringName in action_ids():
		if a == except:
			continue
		for other: InputEvent in kbm_events(a):
			if same_input(other, clean):
				return a
	return &""


static func reset_all() -> void:
	ensure_loaded()
	for a: StringName in action_ids():
		_set_kbm(a, _defaults.get(a, []))
	sprint_toggle = false
	crouch_toggle = false


static func reset(action: StringName) -> void:
	ensure_loaded()
	_set_kbm(action, _defaults.get(action, []))


## A plain physical-key or mouse-button event (no modifiers, no position) for the InputMap.
static func normalize(ev: InputEvent) -> InputEvent:
	if ev is InputEventKey:
		var src: InputEventKey = ev as InputEventKey
		var k: InputEventKey = InputEventKey.new()
		k.physical_keycode = src.physical_keycode if src.physical_keycode != KEY_NONE else src.keycode
		return k
	if ev is InputEventMouseButton:
		var m: InputEventMouseButton = InputEventMouseButton.new()
		m.button_index = (ev as InputEventMouseButton).button_index
		return m
	return ev


static func same_input(a: InputEvent, b: InputEvent) -> bool:
	if a is InputEventKey and b is InputEventKey:
		var ka: InputEventKey = a as InputEventKey
		var kb: InputEventKey = b as InputEventKey
		var ca: Key = ka.physical_keycode if ka.physical_keycode != KEY_NONE else ka.keycode
		var cb: Key = kb.physical_keycode if kb.physical_keycode != KEY_NONE else kb.keycode
		return ca == cb
	if a is InputEventMouseButton and b is InputEventMouseButton:
		return (a as InputEventMouseButton).button_index == (b as InputEventMouseButton).button_index
	return false


## "key:87" or "mouse:1".
static func encode(ev: InputEvent) -> String:
	if ev is InputEventKey:
		var k: InputEventKey = ev as InputEventKey
		return "key:%d" % (k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode)
	if ev is InputEventMouseButton:
		return "mouse:%d" % (ev as InputEventMouseButton).button_index
	return ""


static func decode(s: String) -> InputEvent:
	var parts: PackedStringArray = s.split(":")
	if parts.size() != 2 or not parts[1].is_valid_int():
		return null
	if parts[0] == "key":
		var k: InputEventKey = InputEventKey.new()
		k.physical_keycode = int(parts[1]) as Key
		return k
	if parts[0] == "mouse":
		var m: InputEventMouseButton = InputEventMouseButton.new()
		m.button_index = int(parts[1]) as MouseButton
		return m
	return null


static func _capture_defaults() -> void:
	for a: StringName in action_ids():
		var setting: Variant = ProjectSettings.get_setting("input/" + String(a))
		var list: Array[InputEvent] = []
		if setting is Dictionary:
			for ev: Variant in (setting as Dictionary).get("events", []):
				if ev is InputEventKey or ev is InputEventMouseButton:
					list.append(ev as InputEvent)
		_defaults[a] = list


static func _set_kbm(action: StringName, events: Array) -> void:
	for ev: InputEvent in kbm_events(action):
		InputMap.action_erase_event(action, ev)
	for ev: Variant in events:
		InputMap.action_add_event(action, ev as InputEvent)


static func _same_list(a: Array, b: Array) -> bool:
	if a.size() != b.size():
		return false
	for i: int in a.size():
		if not same_input(a[i] as InputEvent, b[i] as InputEvent):
			return false
	return true
