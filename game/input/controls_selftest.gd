class_name ControlsSelfTest
extends Node
## Test helper, only with --controls-selftest and --test-log. Once the local player exists it pings, says a quick-chat
## line, opens and closes the pause menu and logs what it saw, so a multi-process run can check every peer got it.
## Checked by game/input/tests/check_controls_logs.gd (run game/input/tests/run_controls_mp.sh).

var layer: ControlsLayer
var _t: float = -1.0
var _step: int = 0


func _process(delta: float) -> void:
	var me: Player = PromptHud.find_local_player(get_tree())
	if me == null:
		return
	if _t < 0.0:
		_t = 0.0
		Log.event("controls_ready", {"id": me.peer_id})
	_t += delta
	match _step:
		0 when _t > 3.0:
			var fwd: Vector3 = Basis(Vector3.UP, me.look_yaw) * Vector3.FORWARD
			layer.ping_chat.ping_at(me, me.global_position + fwd * 3.0, null)
			_step += 1
		1 when _t > 4.5:
			layer.ping_chat.say(me.peer_id % PingChat.LINES.size())
			_step += 1
		2 when _t > 5.5:
			var p: PauseMenu = layer.open_pause()
			Log.event("selftest_pause", {"blocked": InputGate.blocked(), "gated": me.input_source is GatedPlayerInput,
				"move_zero": me.input_source.get_move() == Vector2.ZERO, "menu": p != null,
				"card": PauseMenu.key_card().contains("LMB")})
			_step += 1
		3 when _t > 6.5:
			layer.open_pause().close()
			Log.event("selftest_resume", {"blocked": InputGate.blocked(), "markers": layer.ping_chat.marker_count(),
				"feed": layer.ping_chat.feed_count(), "slot_key": Bindings.glyph(&"power_1")})
			_step += 1
