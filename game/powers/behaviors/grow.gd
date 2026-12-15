class_name GrowBehavior
extends PowerBehavior
## Giant (2.5): pushes heavy doors, cannot fit through 1 m doorways. Quirk: every step is loud (Game.noise_emitted).

const SCALE: float = 2.5
const STRIDE: float = 2.2 ## metres per loud step
const NOISE_RADIUS: float = 18.0

var _stride_acc: float = 0.0


func _init() -> void:
	toggleable = true


func activate() -> void:
	super()
	player.set_body_scale(SCALE)


func _end() -> void:
	player.set_body_scale(1.0)
	super()


func physics_tick(delta: float) -> void:
	super(delta)
	if not active:
		return
	if player.is_on_floor():
		_stride_acc += Vector2(player.velocity.x, player.velocity.z).length() * delta
		if _stride_acc >= STRIDE:
			_stride_acc = 0.0
			Game.report_noise.rpc_id(1, player.global_position, NOISE_RADIUS)
	for i: int in player.get_slide_collision_count():
		var c: Object = player.get_slide_collision(i).get_collider()
		if c is HeavyDoor:
			(c as HeavyDoor).request_push.rpc_id(1)
