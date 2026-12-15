extends Control
## Demo only: makes the example HUD feel alive (timer counts down, alarm pulses, cooldown refills).
## The real HUD (res://ui/hud.gd) should drive the same node names from Game/Player state.

@onready var _timer: Label = %TimerValue
@onready var _alarm: ProgressBar = %AlarmBar
@onready var _cooldown: ProgressBar = %Slot2Cooldown
@onready var _fusion: Control = %FusionPrompt

var _time_left: float = 89.0
var _t: float = 0.0


func _process(delta: float) -> void:
	_t += delta
	_time_left = maxf(_time_left - delta, 0.0)
	_timer.text = "%02d:%02d" % [int(_time_left) / 60, int(_time_left) % 60]
	_alarm.value = 55.0 + sin(_t * 1.3) * 10.0
	_alarm.modulate = Color(1, 1, 1).lerp(Color(1.4, 1.1, 1.1), (sin(_t * 8.0) + 1.0) * 0.5) if _alarm.value > 60.0 else Color.WHITE
	_cooldown.value = fmod(_t * 20.0, 100.0)
	_fusion.scale = Vector2.ONE * (1.0 + sin(_t * 6.0) * 0.03)
