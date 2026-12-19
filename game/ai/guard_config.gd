class_name GuardConfig
extends Resource
## Tunables shared by many guards. One instance can serve every guard in a level.

@export_group("Vision")
@export var view_range: float = 14.0        ## metres, at alarm 0, for a normal-sized hero
@export var fov_deg: float = 100.0          ## full cone angle
@export var cone_draw_range: float = 9.0    ## drawn cone length cap in metres (detection still uses view_range)
@export var close_range: float = 1.5        ## proximity zone: noticed at any angle inside this, x proximity_mult (bumping into a guard)
@export var eye_height: float = 1.6
@export var max_height_diff: float = 3.5    ## other floors are never seen or heard
@export var detect_rate: float = 2.6        ## base suspicion per second, before zone x falloff x motion x exposure (a lit walking hero at 8 m in the focus cone fills in ~1.2 s incl. grace)
@export var far_factor: float = 0.3         ## rate multiplier at the edge of view_range
@export var still_factor: float = 0.5       ## rate multiplier for a hero standing still
@export var alarm_range_mult: float = 1.3   ## level data: "vision cone +30%" at alarm 1+
@export var alarm_speed_mult: float = 1.25  ## level data: "guards +25% speed" at alarm 1+

@export_group("Perception zones")
@export var focus_half_deg: float = 30.0    ## focus cone half-angle, out to view_range (x focus_mult)
@export var focus_mult: float = 1.0
@export var periph_half_deg: float = 85.0   ## peripheral half-angle
@export var periph_range: float = 9.0       ## metres; only registers a hero moving faster than periph_min_speed
@export var periph_mult: float = 0.3
@export var periph_min_speed: float = 0.5   ## m/s; stationary heroes are invisible in the periphery
@export var proximity_mult: float = 0.5     ## all-round zone inside close_range
@export var falloff_near: float = 3.0       ## full strength up to this distance...
@export var falloff_far_mult: float = 0.2   ## ...falling linearly to this at max range
@export var motion_still_mult: float = 0.5
@export var motion_crouch_mult: float = 0.8
@export var motion_walk_mult: float = 1.0
@export var motion_sprint_mult: float = 1.6
@export var sprint_vis_speed: float = 7.5   ## m/s that counts as sprinting for sight (Player sprint 8, walk 5)
@export var exposure_levels: PackedFloat32Array = PackedFloat32Array([0.0, 0.35, 0.7, 1.0]) ## by head/chest/feet rays that hit
@export var grace_s: float = 0.6            ## continuous sighting before suspicion starts to fill (skipped once already suspicious)

@export_group("Attention")
@export var step_toward_at: float = 0.70    ## suspicion where the guard stops and steps toward the last seen spot ("Someone there?")
@export var head_turn_rate: float = 10.0    ## 1/s smoothing of look_yaw_offset
@export var head_max_deg: float = 100.0
@export var head_hold_s: float = 1.5        ## keeps looking at the stimulus this long after the last sighting
@export var body_follow_delay: float = 0.4  ## head turns first, a standing guard's body follows this much later
@export var wary_speed_mult: float = 0.5    ## patrol speed while looking at something at suspicion >= investigate_at
@export var beam_fov_deg: float = 40.0      ## flashlight beam cone shown at suspicion >= investigate_at (the old cone is debug only)
@export var beam_length: float = 8.0
@export var beam_alpha: float = 0.12

@export_group("Hearing")
@export var hear_walk_radius: float = 3.0
@export var hear_sprint_radius: float = 9.0
@export var walk_noise_speed: float = 1.0   ## slower than this is silent
@export var sprint_noise_speed: float = 7.5 ## Player.WALK_SPEED is 6, SPRINT_SPEED is 9
@export var crouch_noise_mult: float = 0.4  ## footstep radius multiplier while crouched
@export var hear_rate: float = 0.9          ## suspicion per second from footsteps next to the guard
@export var hear_cap: float = 0.7           ## sound alone never starts a chase

@export_group("Suspicion")
@export var investigate_at: float = 0.35
@export var decay_delay: float = 1.0
@export var decay_rate: float = 0.12        ## 12 per second on a 0..100 meter

@export_group("Behaviour")
@export var chase_speed: float = 5.76       ## x alarm_speed_mult 1.25 = 7.2 m/s at alarm 1+: still under sprint 8.0 (MovementTuning), above walk 5.0
@export var investigate_speed_mult: float = 1.3
@export var turn_rate: float = 8.0
@export var catch_range: float = 1.3
@export var chase_memory: float = 4.0       ## seconds a guard keeps running at the last known spot
@export var search_time: float = 4.0
@export var reaction_time: float = 0.6      ## the "!" beat before a chase starts
@export var double_take_time: float = 1.3   ## Swap confusion
@export var gloat_time: float = 2.0         ## after a catch
@export var repath_interval: float = 0.4
@export var bark_cooldown: float = 3.0
