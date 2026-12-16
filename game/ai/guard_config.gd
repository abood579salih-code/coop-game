class_name GuardConfig
extends Resource
## Tunables shared by many guards. One instance can serve every guard in a level.

@export_group("Vision")
@export var view_range: float = 14.0        ## metres, at alarm 0, for a normal-sized hero
@export var fov_deg: float = 100.0          ## full cone angle
@export var cone_draw_range: float = 9.0    ## drawn cone length cap in metres (detection still uses view_range)
@export var close_range: float = 2.0        ## noticed at any angle inside this (bumping into a guard)
@export var eye_height: float = 1.6
@export var max_height_diff: float = 3.5    ## other floors are never seen or heard
@export var detect_rate: float = 1.25       ## suspicion per second at point-blank
@export var far_factor: float = 0.3         ## rate multiplier at the edge of view_range
@export var still_factor: float = 0.5       ## rate multiplier for a hero standing still
@export var alarm_range_mult: float = 1.3   ## level data: "vision cone +30%" at alarm 1+
@export var alarm_speed_mult: float = 1.25  ## level data: "guards +25% speed" at alarm 1+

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
@export var decay_rate: float = 0.18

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
