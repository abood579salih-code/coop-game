class_name Hud
extends CanvasLayer
## Minimal HUD (CAPERS theme): player list (top left), phase + collapse timer + alarm (top center), FPS (top right),
## your two power slots (bottom).

const REFRESH: float = 0.2
const FINALE := preload("res://ui/finale.gd")

signal exit_requested

@onready var _players: RichTextLabel = $Players
@onready var _phase: Label = $Phase
@onready var _fps: Label = $Fps
@onready var _powers: Label = $Powers

var _accum: float = 0.0
var _local: Player
var _timer: Label
var _finale: FINALE


func _ready() -> void:
	_phase.theme_type_variation = &"HudLabel"
	_fps.theme_type_variation = &"HudSmallLabel"
	_powers.theme_type_variation = &"HudLabel"
	_timer = Label.new()
	_timer.theme_type_variation = &"BigNumberLabel"
	_timer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_timer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_timer)
	_timer.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_timer.position.y = 34.0
	_timer.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_players.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_players.size = Vector2(300, 140)
	_players.position = Vector2(12, 10)
	_players.bbcode_enabled = true
	_players.fit_content = true
	_players.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_phase.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_phase.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_phase.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_fps.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_fps.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_powers.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_powers.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_powers.position.y -= 24
	Net.player_joined.connect(func(_id: int, _i: Dictionary) -> void: _refresh_players())
	Net.player_left.connect(func(_id: int) -> void: _refresh_players())
	Game.phase_changed.connect(_on_phase_changed)
	_refresh_players()
	_refresh_phase()
	_on_phase_changed(Game.phase)

func _on_phase_changed(p: Game.Phase) -> void:
	_refresh_phase()
	var ended := p == Game.Phase.WON or p == Game.Phase.LOST
	for item: Control in [_players, _phase, _fps, _powers, _timer]:
		item.visible = not ended
	if ended:
		if _finale != null and is_instance_valid(_finale):
			return
		_finale = FINALE.new()
		_finale.won = p == Game.Phase.WON
		add_child(_finale)
		_finale.exit_requested.connect(func() -> void: exit_requested.emit())
	elif _finale != null and is_instance_valid(_finale):
		_finale.queue_free()
		_finale = null


func _process(delta: float) -> void:
	_accum += delta
	if _accum < REFRESH:
		return
	_accum = 0.0
	_fps.text = "%d FPS" % Engine.get_frames_per_second()
	if _local == null or not is_instance_valid(_local):
		_local = _find_local_player()
	_powers.text = _power_text()
	_refresh_phase()


func _find_local_player() -> Player:
	for n: Node in get_tree().get_nodes_in_group(&"players"):
		var p: Player = n as Player
		if p != null and p.is_multiplayer_authority():
			return p
	return null


func _power_text() -> String:
	if _local == null:
		return ""
	var parts: PackedStringArray = []
	for i: int in Player.SLOT_COUNT:
		parts.append("[%d] %s" % [i + 1, _local.powers.slot_status(i)])
	var text: String = "   ".join(parts)
	if _local.powers.fusion_def != null:
		text = "FUSION %s %.0fs\n" % [_local.powers.fusion_def.display_name, _local.powers.fusion_left] + text
	return "KNOCKED OUT - wait for a teammate\n" + text if _local.knocked_out else text


func _refresh_players() -> void:
	var text: String = ""
	for id: int in Net.players:
		var color: Color = Mats.PALETTE[Mats.PLAYER_COLORS[Net.get_color_index(id) % Mats.PLAYER_COLORS.size()]]
		text += "[color=#%s]%s[/color]%s\n" % [color.to_html(false), Net.get_player_name(id), " (host)" if id == 1 else ""]
	_players.text = text


func _refresh_phase() -> void:
	var text: String = Game.phase_name()
	if Game.alarm_level > 0:
		text += "  ALARM %d" % Game.alarm_level
	if Game.planted_escape != "":
		text += "  (escape: %s)" % Game.planted_escape
	_phase.text = text
	_timer.text = "%d" % int(ceilf(Game.collapse_time_left)) if Game.phase == Game.Phase.GETAWAY else ""
