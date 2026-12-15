class_name MovementTuning
extends Resource
## All movement numbers for Player in one Resource so feel can be tuned in the editor without touching code.
## The default instance is `res://feel/movement_tuning.tres`. Speeds in m/s, accelerations in m/s^2, times in s.
## Everything that depends on body size goes through the *_for_scale helpers (a giant is heavy, a tiny hero is zippy).

@export_group("Ground")
@export var walk_speed: float = 6.0
@export var sprint_speed: float = 9.0
@export var crouch_speed: float = 3.0
@export var ground_accel: float = 70.0 ## snappy start
@export var ground_decel: float = 80.0 ## short skid when input is released
@export var turn_accel_mult: float = 1.5 ## extra accel when the wish direction opposes the current velocity (sharp turns)

@export_group("Air")
@export var air_accel: float = 35.0
@export var air_decel: float = 6.0 ## keep momentum in the air
@export var air_turn_rate: float = 1.0

@export_group("Jump")
@export var jump_velocity: float = 9.0
@export var gravity: float = 26.0
@export var fall_gravity_mult: float = 1.4
@export var cut_jump_mult: float = 2.2 ## extra gravity while rising with the key released (variable height)
@export var apex_speed: float = 1.8 ## |vy| below this counts as the apex
@export var apex_gravity_mult: float = 0.65 ## lighter gravity around the apex (hang time)
@export var terminal_velocity: float = 38.0
@export var coyote_time: float = 0.12
@export var jump_buffer: float = 0.12

@export_group("Crouch and slide")
@export var crouch_height_mult: float = 0.6
@export var slide_min_speed: float = 6.5 ## horizontal speed needed to start a slide
@export var slide_boost: float = 1.1 ## speed multiplier at slide start
@export var slide_friction: float = 5.0 ## m/s^2 lost on flat ground
@export var slide_downhill_gain: float = 9.0 ## m/s^2 gained per unit of slope (momentum kept down ramps)
@export var slide_max_time: float = 1.1
@export var slide_end_speed: float = 3.0

@export_group("Mantle")
@export var mantle_min_ledge: float = 0.5 ## ledge top above the feet, metres at scale 1
@export var mantle_max_ledge: float = 1.6 ## likewise
@export var mantle_max_above_ground: float = 2.2 ## ledge top above the last floor height (jump + grab), at scale 1
@export var mantle_reach: float = 0.7 ## how far in front of the capsule a wall must be
@export var mantle_time: float = 0.38
@export var mantle_cooldown: float = 0.35

@export_group("Steps")
@export var step_height: float = 0.35 ## small steps are walked over without jumping (scaled by body size)

@export_group("Facing")
@export var turn_rate: float = 14.0 ## rad/s smoothing toward the move direction
@export var lean_amount: float = 0.18 ## radians of tilt per unit of lateral acceleration, visual only
@export var lean_max: float = 0.28
@export var land_squash_max: float = 0.22


## Peak height reached by a jump that starts at `v` with constant gravity `g` (key held, no apex hang).
static func jump_height(v: float, g: float) -> float:
	return v * v / (2.0 * g)


## Launch speed needed to reach `height`.
static func jump_velocity_for_height(height: float, g: float) -> float:
	return sqrt(2.0 * g * height)


## Seconds a jump needs to rise to its peak.
static func jump_rise_time(v: float, g: float) -> float:
	return v / g


## Heavier bodies accelerate slower, tiny ones faster: scale^-0.5 clamped.
static func accel_scale_for(body_scale: float) -> float:
	return clampf(pow(maxf(body_scale, 0.05), -0.5), 0.6, 1.5)


## A giant jumps a bit higher (longer legs) but not 2.5x; a tiny hero jumps a bit lower.
static func jump_scale_for(body_scale: float) -> float:
	return clampf(pow(maxf(body_scale, 0.05), 0.35), 0.6, 1.4)


## Giants do not fall faster (they would feel like bricks) but are a touch faster on foot.
static func speed_scale_for(body_scale: float) -> float:
	return clampf(pow(maxf(body_scale, 0.05), 0.15), 0.8, 1.2)


## True while a buffered jump press and the coyote window overlap (a jump fires this tick).
static func jump_fires(buffer_left: float, coyote_left: float) -> bool:
	return buffer_left > 0.0 and coyote_left > 0.0
