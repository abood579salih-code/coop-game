extends CanvasLayer
## Autoload `Moments`: frames the big beats (VISION 2, 4, 5): a comic title card with a flash and a camera punch.
## No RPCs. Every peer derives the same moment from state it already receives (fusion_begin, phase_changed, the
## run summary, BigGuy.wobbling), so this adds nothing to the wire. Pure data and rules: moment_rules.gd, moments.json.
## Never touches Engine.time_scale (the host simulation must not stutter for a flourish).

const BANGERS: Font = preload("res://ui_theme/fonts/Bangers-Regular.ttf")
const THEME: Theme = preload("res://ui_theme/capers_theme.tres")
const SNAP_S: float = 0.14
const FADE_S: float = 0.3

var data: Dictionary = {}
var still: bool = false ## screenshots: show the finished card and keep it (software rendering is too slow for the tween)
var shown_id: String = "" ## the card on screen ("" = none)
var _shown_priority: int = 0
var _shown_left: float = 0.0
var _fired: Dictionary = {} ## once-per-run ids
var _last_phase: int = -1
var _root: Control
var _flash: ColorRect
var _panel: PanelContainer
var _title: Label
var _sub: Label
var _tween: Tween


func _ready() -> void:
	_setup()


func _setup() -> void:
	if _panel != null:
		return
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	data = MomentRules.load_data()
	_build()
	Game.phase_changed.connect(_on_phase)
	Game.run_summary_ready.connect(_on_summary)
	_last_phase = int(Game.phase)


func _process(delta: float) -> void:
	_shown_left = maxf(_shown_left - delta, 0.0)
	if shown_id != "" and not _panel.visible:
		shown_id = ""


# --- triggers (all peers) ----------------------------------------------------------------------------------------

## A fusion started for `peer` with `partner` (called from PowerController.fusion_begin on every peer).
func on_fusion(fusion_id: StringName, peer: int, partner: int) -> void:
	if not MomentRules.is_pair_leader(peer, partner):
		return
	var def: FusionDef = FusionSystem.get_def(fusion_id)
	var a: String = Net.get_player_name(peer)
	var b: String = Net.get_player_name(partner)
	var is_new: bool = FusionBook.discover(Meta.profile(), String(fusion_id), [a, b], int(Time.get_unix_time_from_system()))
	if is_new and not Log.enabled:
		Meta.save_profile() ## test runs never touch the real save
	play(&"fusion", {"a": a, "b": b, "fusion": (def.display_name if def != null else String(fusion_id)).to_upper()}, is_new)


## The unknown-combo high-five (PowerFx fusion_fail_vfx, every peer): name the two players nearest the puff.
func on_fusion_fail(at: Vector3) -> void:
	var near: Array[Player] = []
	for n: Node in get_tree().get_nodes_in_group(&"players"):
		if n is Player:
			near.append(n as Player)
	near.sort_custom(func(x: Player, y: Player) -> bool: return x.global_position.distance_squared_to(at) < y.global_position.distance_squared_to(at))
	if near.size() < 2:
		return
	play(&"fusion_fail", {"a": Net.get_player_name(near[0].peer_id), "b": Net.get_player_name(near[1].peer_id)})


## The Big Guy started to wobble (BigGuy.wobbling, every peer). `legs_peer` = who is the legs.
func on_wobble(legs_peer: int) -> void:
	play(&"wobble", {"legs": Net.get_player_name(legs_peer) if legs_peer > 0 else "Somebody"})


func _on_phase(p: Game.Phase) -> void:
	var prev: int = _last_phase
	_last_phase = int(p)
	if p == Game.Phase.GETAWAY and prev == int(Game.Phase.CAPER):
		play(&"vault", {})
	elif p == Game.Phase.WON or p == Game.Phase.LOST:
		_clear_fired.call_deferred() ## next run may fire again (after the summary handler below ran)


func _clear_fired() -> void:
	_fired.clear()


func _on_summary(summary: Dictionary) -> void:
	if MomentRules.planted_payoff(summary):
		play(&"planted", {})


# --- view --------------------------------------------------------------------------------------------------------

## Shows a moment. Returns the resolved card ({} when unknown, repeated "once" id, or outranked).
func play(id: StringName, vars: Dictionary, is_new: bool = false) -> Dictionary:
	_setup()
	var m: Dictionary = MomentRules.resolve(data, String(id), vars, is_new, Game.level_name)
	if m.is_empty() or (bool(m["once"]) and _fired.has(String(id))):
		return {}
	if shown_id != "" and not MomentRules.replaces(_shown_priority, _shown_left, int(m["priority"])):
		return {}
	_fired[String(id)] = true
	shown_id = String(id)
	_shown_priority = int(m["priority"])
	_shown_left = float(m["hold"])
	Log.event("moment_shown", {"id": String(id), "title": m["title"], "sub": m["sub"], "new": is_new})
	CameraShake.add(float(m["shake"]))
	if String(m["sfx"]) != "":
		Sfx.play(StringName(m["sfx"]))
	_present(m)
	return m


func _present(m: Dictionary) -> void:
	var col: Color = Color(String(m["color"]))
	_title.text = String(m["title"])
	_title.add_theme_color_override("font_color", col)
	_sub.text = String(m["sub"])
	_panel.rotation_degrees = float(m["tilt"])
	_panel.visible = true
	_panel.modulate = Color.WHITE
	_panel.pivot_offset = _panel.size * 0.5
	_panel.scale = Vector2(1.7, 1.7)
	_flash.color = Color(1, 1, 1, float(m["flash"]))
	if still:
		_panel.scale = Vector2.ONE
		_flash.color.a = 0.0
		return
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.tween_property(_panel, "scale", Vector2.ONE, SNAP_S).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_flash, "color:a", 0.0, 0.18)
	_tween.chain().tween_interval(maxf(float(m["hold"]) - FADE_S, 0.1))
	_tween.chain().tween_property(_panel, "modulate:a", 0.0, FADE_S)
	_tween.chain().tween_callback(func() -> void:
		_panel.visible = false
		shown_id = "")


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = THEME
	add_child(_root)
	_flash = ColorRect.new()
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.color = Color(1, 1, 1, 0)
	_root.add_child(_flash)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.anchor_top = 0.12
	center.anchor_bottom = 0.5
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(center)
	_panel = PanelContainer.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.visible = false
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color("fbf3dc")
	sb.border_color = Color("0f1a3a")
	sb.set_border_width_all(6)
	sb.set_corner_radius_all(6)
	sb.shadow_color = Color(0, 0, 0, 0.55)
	sb.shadow_size = 8
	sb.shadow_offset = Vector2(7, 8)
	sb.content_margin_left = 34
	sb.content_margin_right = 34
	sb.content_margin_top = 8
	sb.content_margin_bottom = 16
	_panel.add_theme_stylebox_override("panel", sb)
	center.add_child(_panel)
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", -4)
	_panel.add_child(v)
	_title = Label.new()
	_title.add_theme_font_override("font", BANGERS)
	_title.add_theme_font_size_override("font_size", 92)
	_title.add_theme_constant_override("outline_size", 12)
	_title.add_theme_color_override("font_outline_color", Color("0f1a3a"))
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_title)
	_sub = Label.new()
	_sub.add_theme_font_size_override("font_size", 26)
	_sub.add_theme_color_override("font_color", Color("1a2347"))
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sub.custom_minimum_size.x = 780
	v.add_child(_sub)
