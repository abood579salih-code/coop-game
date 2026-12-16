class_name CodeKeypad
extends Gadget
## Vault keypad. The host rolls a random `digits`-digit code per run (VaultCodeLogic) and tells every peer; the code is
## only DRAWN on CodeMonitors with the same `lock_id` when a player stands close to them, so one hero reads and another
## types. Interact opens a keypad panel (KeypadUI) on the interacting player's own screen; the typed code goes to the host.
## Right = gate `gate_id` opens for everyone. `strikes_for_alarm` wrong codes in a row = alarm +1. When the alarm reaches
## `lockdown_alarm` the code changes and goes public (every monitor and TV shows it from anywhere).
## Signals (host): unlocked(by_peer), wrong_code(by_peer, alarm_raised).
## Test helpers (only with --test-log): --vault-code=123 forces the code; KeypadUI honours --pad-entry.

signal unlocked(by_peer: int)
signal wrong_code(by_peer: int, alarm_raised: bool)

const KEYPADS: StringName = &"code_keypad"

@export var lock_id: String = "vault"
@export var gate_id: String = "vault_door"
@export var digits: int = 3
@export var strikes_for_alarm: int = 2
@export var lockdown_alarm: int = 2 ## 0 = never goes public
@export var max_alarm: int = 3

var code: String = "" ## every peer (drawn only by monitors in range)
var public: bool = false
var solved: bool = false

var _logic: VaultCodeLogic
var _screen: Label3D
var _led: MeshInstance3D
var _panel: Node3D
var _ui: KeypadUI


func _ready() -> void:
	super()
	add_to_group(KEYPADS)
	prompt = "Type the vault code"
	interact_range = 2.2
	_build_visual()
	# Levels load before the peer hosts or joins, so the code is rolled once this peer is known to be the host.
	Net.player_joined.connect(func(_id: int, _info: Dictionary) -> void: _ensure_code())
	Game.alarm_level_changed.connect(_on_alarm)
	_ensure_code()


## Host only, once: roll this run's code and tell everyone (clients get "" until then, so monitors stay blank).
func _ensure_code() -> void:
	if _logic != null or not Net.is_online or not multiplayer.is_server() or not is_inside_tree():
		return
	var forced: String = Cli.get_value("vault-code", "") if Log.enabled else ""
	_logic = VaultCodeLogic.new(digits, -1, forced)
	_logic.strikes_for_alarm = strikes_for_alarm
	_set_code.rpc(_logic.code, false)


func _build_visual() -> void:
	_panel = Node3D.new()
	_panel.name = "Panel"
	add_child(_panel)
	GadgetFx.box(_panel, Vector3(0.55, 0.75, 0.12), Vector3.ZERO, GadgetFx.mat(Color("2b2d42")))
	for i: int in 12: # button grid, 3 x 4
		var bx: float = (float(i % 3) - 1.0) * 0.14
		var by: float = 0.02 - float(i / 3) * 0.12
		GadgetFx.box(_panel, Vector3(0.1, 0.08, 0.04), Vector3(bx, by, 0.07), GadgetFx.mat(Color("8d99ae")))
	_led = GadgetFx.box(_panel, Vector3(0.42, 0.12, 0.04), Vector3(0, 0.27, 0.07), GadgetFx.mat(Color("e63946"), 1.5))
	_screen = Label3D.new()
	_screen.pixel_size = 0.004
	_screen.font_size = 40
	_screen.outline_size = 8
	_screen.position = Vector3(0, 0.27, 0.1)
	_screen.text = "LOCKED"
	_panel.add_child(_screen)


func can_interact(player: Node3D) -> bool:
	var p: Player = player as Player
	return not solved and p != null and not p.knocked_out


## Host: open the panel on the interacting player's screen.
func interact(player: Node3D) -> void:
	var p: Player = player as Player
	Log.event("keypad_open", {"lock": lock_id, "by": p.peer_id})
	_open_pad.rpc_id(p.peer_id)


@rpc("authority", "call_local", "reliable")
func _open_pad() -> void:
	var me: Player = local_player()
	if me == null or solved:
		return
	if _ui == null or not is_instance_valid(_ui):
		_ui = KeypadUI.new()
		_ui.name = "KeypadUI"
		_ui.setup(self, me)
		get_tree().root.add_child(_ui)
	GadgetFx.play_at(self, &"keypad_beep", global_position)


## Called by KeypadUI on the typing player's peer.
func submit(entry: String) -> void:
	_request_submit.rpc_id(1, entry)


## Local digit press feedback (only the typist hears it; cheap and private).
func local_press() -> void:
	GadgetFx.play_at(self, &"keypad_beep", global_position, -4.0, randf_range(0.95, 1.08))
	GadgetFx.pop(_panel, 0.04, 0.12)


@rpc("any_peer", "call_local", "reliable")
func _request_submit(entry: String) -> void:
	if not multiplayer.is_server() or solved or _logic == null:
		return
	var by: int = rpc_sender()
	var p: Player = find_player(by)
	if p == null or p.knocked_out or not in_range(p, RANGE_SLACK + 1.5):
		Log.event("keypad_rejected", {"lock": lock_id, "by": by})
		return
	var r: VaultCodeLogic.Result = _logic.submit(entry)
	Log.event("keypad_submit", {"lock": lock_id, "by": by, "result": VaultCodeLogic.result_name(r), "strikes": _logic.strikes})
	match r:
		VaultCodeLogic.Result.OK:
			Log.event("gate_switch", {"name": String(name), "gate": gate_id, "by": by}) # same event as GateSwitch (l1_full)
			_unlock.rpc(by)
			unlocked.emit(by)
		VaultCodeLogic.Result.WRONG, VaultCodeLogic.Result.INVALID:
			_feedback.rpc(false, false, by)
			wrong_code.emit(by, false)
		VaultCodeLogic.Result.WRONG_ALARM:
			_feedback.rpc(false, true, by)
			wrong_code.emit(by, true)
			Game.set_alarm_level(maxi(Game.alarm_level, mini(Game.alarm_level + 1, max_alarm)))
			Game.report_noise(global_position, 14.0)


@rpc("authority", "call_local", "reliable")
func _feedback(ok: bool, alarm: bool, by: int = 0) -> void:
	(_led as MeshInstance3D).material_override = GadgetFx.mat(Color("52b788") if ok else Color("e63946"), 2.5)
	_screen.text = "OPEN" if ok else ("ALARM!" if alarm else "WRONG")
	GadgetFx.play_at(self, &"keypad_ok" if ok else &"keypad_bad", global_position)
	GadgetFx.flash(self, global_position + global_basis.z * 0.4, Color("52b788") if ok else Color("e63946"), 2.0, 0.4, 3.0)
	GadgetFx.pop(_panel, 0.12, 0.3)
	if _ui != null and is_instance_valid(_ui) and (ok or by == multiplayer.get_unique_id()):
		_ui.show_result(ok)
	if not ok:
		var tw: Tween = create_tween()
		tw.tween_interval(1.0)
		tw.tween_callback(func() -> void:
			if not solved:
				_screen.text = "LOCKED")


@rpc("authority", "call_local", "reliable")
func _unlock(by: int) -> void:
	solved = true
	GateLink.open(self, gate_id)
	_feedback(true, false, by)
	GadgetFx.play_at(self, &"vault_open", global_position, 2.0)
	GadgetFx.burst(self, global_position + global_basis.z * 0.3, Color("f5b800"), 24, 4.0, 0.06, 0.8, 70.0, -9.0, 1.0)
	shake_near(global_position, 0.35, 10.0)
	Log.event("vault_unlocked", {"lock": lock_id, "by": by, "gate": gate_id})


func _on_alarm(level: int) -> void:
	if _logic == null or lockdown_alarm <= 0 or level < lockdown_alarm or public or solved or not is_host():
		return
	_logic.rotate()
	Log.event("vault_code_rotated", {"lock": lock_id})
	_set_code.rpc(_logic.code, true)


@rpc("authority", "call_local", "reliable")
func _set_code(c: String, is_public: bool) -> void:
	_apply_code(c, is_public)


func _apply_code(c: String, is_public: bool) -> void:
	var changed: bool = code != "" and c != code
	code = c
	public = is_public
	for n: Node in get_tree().get_nodes_in_group(CodeMonitor.GROUP) if is_inside_tree() else []:
		var m: CodeMonitor = n as CodeMonitor
		if m != null and m.lock_id == lock_id:
			m.refresh(changed)


func _sync_to(peer: int) -> void:
	_set_code.rpc_id(peer, code, public)
	if solved:
		_unlock.rpc_id(peer, 0)
