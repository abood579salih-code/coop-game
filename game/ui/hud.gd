class_name Hud
extends CanvasLayer
## Minimal HUD: player list (top left), phase (top center), FPS (top right), your two power slots (bottom).

const REFRESH: float = 0.2

@onready var _players: RichTextLabel = $Players
@onready var _phase: Label = $Phase
@onready var _fps: Label = $Fps
@onready var _powers: Label = $Powers

var _accum: float = 0.0
var _local: Player


func _ready() -> void:
	_players.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_players.size = Vector2(300, 140)
	_players.position = Vector2(12, 10)
	_players.bbcode_enabled = true
	_players.fit_content = true
	_players.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_phase.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_phase.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_fps.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_fps.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_powers.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_powers.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_powers.position.y -= 24
	Net.player_joined.connect(func(_id: int, _i: Dictionary) -> void: _refresh_players())
	Net.player_left.connect(func(_id: int) -> void: _refresh_players())
	Game.phase_changed.connect(func(_p: Game.Phase) -> void: _refresh_phase())
	_refresh_players()
	_refresh_phase()


func _process(delta: float) -> void:
	_accum += delta
	if _accum < REFRESH:
		return
	_accum = 0.0
	_fps.text = "%d FPS" % Engine.get_frames_per_second()
	if _local == null or not is_instance_valid(_local):
		_local = _find_local_player()
	_powers.text = _power_text()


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
	_phase.text = Game.phase_name()
