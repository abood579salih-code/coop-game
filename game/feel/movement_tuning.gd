class_name MovementTuning
extends Resource
## All movement numbers for Player in one Resource so feel can be tuned in the editor without touching code.
## The default instance is `res://feel/movement_tuning.tres`. Speeds in m/s, accelerations in m/s^2, times in s.
## Everything that depends on body size goes through the *_for_scale helpers (a giant is heavy, a tiny hero is zippy).

@export_group("Ground")
@export var walk_speed: float = 5.0 ## the "jog": normal movement speed (UX_DIRECTION section 5: 5.0)
@export var sprint_speed: float = 8.0
@export var crouch_speed: float = 1.2 ## the UAL crouch walk (0.3 to 0.5 m/s authored) plays at 2.6x to 3.8x here; 1.4 would be 3.0x to 4.4x
@export var ground_accel: float = 26.0 ## 0 to jog in about 0.19 s (target 0.18 to 0.22)
@export var ground_decel: float = 28.0 ## jog to stop in about 0.18 s (target 0.16 to 0.20)
@export var sprint_accel: float = 16.0 ## acceleration above jog speed: jog to sprint in about 0.19 s (director plan 1.3)
@export var turn_accel_mult: float = 1.5 ## extra accel when the wish direction opposes the current velocity: a reverse takes about 0.26 s

@export_group("Air")
@export var air_accel: float = 16.0 ## was 35: less snap in the air, momentum kept
@export var air_decel: float = 6.0 ## keep momentum in the air
@export var air_turn_rate: float = 1.0

@export_group("Jump")
@export var jump_velocity: float = 9.0
@export var gravity: float = 26.0
@export var fall_gravity_mult: float = 1.4
@export var cut_jump_mult: float = 2.2 ## extra gravity while rising with the key released (variable height)
@export var apex_speed: float = 1.8 ## |vy| below this counts as the apex
@export var apex_gravity_mult: float = 0.65 ## lighter gravity around the apex of a jump, on both sides of the peak (hang time)
@export var terminal_velocity: float = 38.0
@export var coyote_time: float = 0.08 ## about 5 frames at 60 Hz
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
@export var turn_rate: float = 10.0 ## rad/s smoothing toward the move direction
@export var lean_amount: float = 0.18 ## radians of tilt per unit of lateral acceleration, visual only
@export var lean_max: float = 0.2
@export var lean_smooth: float = 0.15 ## seconds to ease the lean
@export var sprint_pitch: float = 0.105 ## forward pitch at full sprint (6 degrees)
@export var accel_pitch: float = 0.012 ## radians of pitch per m/s^2 of forward acceleration (leans into a start, back on a stop)
@export var upper_body_lead: float = 0.55 ## share of the turn error the chest and head are already facing (turn-in-place lead)
@export var upper_body_lead_max: float = 0.7 ## radians

@export_group("Pose")
## Procedural body language on the crew skeleton (feel/crew_pose.gd), all visual only. Distances in metres at scale 1.
@export var lean_whole_body: float = 0.35 ## share of the forward lean that tilts the whole model (the rest bends at the hips)
@export var jump_push_time: float = 0.07 ## take-off: the legs extend out of a crouch over this long (the jump itself is not delayed)
@export var jump_push_drop: float = 0.13 ## hip drop at the start of the push-off
@export var land_spring_freq: float = 13.0 ## rad/s of the leg-compression spring (landing, stop, mantle)
@export var land_spring_damping: float = 0.8 ## 1 = no rebound
@export var land_impulse_soft: float = 6.0 ## spring kick for a 2 m/s landing (peak compression about 0.2)
@export var land_impulse_hard: float = 27.0 ## spring kick for a 24 m/s landing (peak compression about 0.85)
@export var land_drop: float = 0.20 ## hip drop at full compression
@export var land_torso: float = 0.45 ## radians of forward bend at full compression
@export var crouch_drop: float = 0.30 ## hip drop when fully crouched
@export var crouch_torso: float = 0.35 ## radians of forward bend when fully crouched
@export var fall_arm_raise: float = 0.35 ## radians the arms open out when falling at 10 m/s or faster
@export var step_smooth_rate: float = 22.0 ## /s the model catches up after a step-up snap
@export var hard_land_speed: float = 14.0 ## fall speed (m/s) from which a landing briefly slows the run
@export var hard_land_slow: float = 0.8 ## horizontal speed kept after the hardest landing (24 m/s fall)

@export_group("Animation")
## Authored ground speed of each locomotion clip (m/s). The playback rate is speed / authored so feet do not slide.
## `run` is the crew glbs' own clip (fallback, and the fast crouch). walk/jog/sprint/crouch_walk come from the
## Quaternius UAL libraries (game/assets/anims); each clip carries its measured speed per hero as metadata
## `authored_speed`, so these are only the defaults (showoff's measured values).
@export var run_clip_speed: float = 5.5
@export var walk_clip_speed: float = 0.83
@export var jog_clip_speed: float = 5.1
@export var sprint_clip_speed: float = 7.14
@export var crouch_walk_clip_speed: float = 0.46
@export var idle_speed: float = 0.3 ## below this ground speed the idle clip plays
@export var rate_min: float = 0.7
@export var rate_max: float = 1.4
@export var walk_rate_max: float = 2.4 ## the UAL walk is slow (0.83 m/s): up to 2.0 m/s before the jog takes over
@export var jog_rate_min: float = 0.55 ## the jog plays down to 55 percent speed (2.4 to 2.8 m/s) so it meets the walk's top speed
@export var xfade_walk_jog: float = 0.3 ## longer blend at the walk <-> jog hand-over
@export var crouch_rate_max: float = 3.4 ## crouch_walk at crouch_speed 1.2 needs 2.6x (showoff) to 3.75x (menace)
@export var run_rate_min: float = 0.6 ## the fallback `run` stands in for walk (slow) and sprint (fast): speed / run_clip_speed clamped to 0.6..1.4
@export var run_rate_max: float = 1.4
@export var xfade_loco: float = 0.2
@export var xfade_air: float = 0.1
@export var land_clip_air_time: float = 0.75 ## air time (s) after which a landing plays `land_hard` (UAL Jump_Land) instead of only the procedural knee bend

@export_group("Camera")
@export var cam_follow_h: float = 12.0 ## /s horizontal follow
@export var cam_follow_v: float = 8.0 ## /s vertical follow
@export var cam_fov: float = 70.0
@export var cam_sprint_fov: float = 10.0
@export var cam_fov_in: float = 0.18 ## seconds to reach the sprint FOV
@export var cam_fov_out: float = 0.40
@export var cam_sprint_arm: float = 0.4 ## metres of extra camera distance at full sprint
@export var cam_arm_time: float = 0.4
@export var cam_bob_walk: float = 0.004 ## vertical head-bob amplitude, metres
@export var cam_bob_sprint: float = 0.0107
@export var cam_bob_roll: float = 0.004 ## radians of roll sway at sprint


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


## Gravity for this tick (Player._move): heavier falling, heavier rising with the key released (variable height),
## and lighter within apex_speed of the peak of a jump on BOTH sides of it (the hang; walking off a ledge gets none).
static func gravity_for(m: MovementTuning, vy: float, jump_held: bool, from_jump: bool) -> float:
	if from_jump and absf(vy) < m.apex_speed and (jump_held or vy <= 0.0):
		return m.gravity * m.apex_gravity_mult
	if vy < 0.0:
		return m.gravity * m.fall_gravity_mult
	if vy > 0.0 and not jump_held:
		return m.gravity * m.cut_jump_mult
	return m.gravity
