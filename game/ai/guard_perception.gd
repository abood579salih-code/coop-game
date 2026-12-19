class_name GuardPerception
extends RefCounted
## Pure maths, no scene access. Line of sight is checked by the caller only when these return > 0.

static func forward(yaw: float) -> Vector3:
	return Vector3(-sin(yaw), 0.0, -cos(yaw)) # yaw 0 faces -Z, same as the player

## Detection weight by how many of the head / chest / feet rays reach the target (0..3).
static func exposure(hits: int, cfg: GuardConfig = null) -> float:
	var lv: PackedFloat32Array = cfg.exposure_levels if cfg != null else PackedFloat32Array([0.0, 0.35, 0.7, 1.0])
	return lv[clampi(hits, 0, lv.size() - 1)]

## 1.0 up to falloff_near metres, linearly down to falloff_far_mult at `rng` (max range).
static func distance_falloff(cfg: GuardConfig, d: float, rng: float) -> float:
	if d <= cfg.falloff_near or rng <= cfg.falloff_near:
		return 1.0
	return lerpf(1.0, cfg.falloff_far_mult, clampf((d - cfg.falloff_near) / (rng - cfg.falloff_near), 0.0, 1.0))

## Still x0.5, crouch-walking x0.8, walking x1.0, sprinting x1.6.
static func motion_mult(cfg: GuardConfig, speed: float, flags: int = 0) -> float:
	if speed < cfg.periph_min_speed:
		return cfg.motion_still_mult
	if speed >= cfg.sprint_vis_speed:
		return cfg.motion_sprint_mult
	if flags & GuardTarget.CROUCHED:
		return cfg.motion_crouch_mult
	return cfg.motion_walk_mult

## Zone weight for a target `angle` radians off the gaze at `dist` metres (range_mult scales the ranges). 0 = not seen.
## focus: half 30 deg to view_range x1.0. periph: half 85 deg to 9 m x0.3, only if moving. proximity: close_range all round x0.5.
static func zone_gain(cfg: GuardConfig, angle: float, dist: float, moving: bool, range_mult: float = 1.0, alarm: int = 0) -> float:
	var a: float = absf(angle)
	var boost: float = cfg.alarm_range_mult if alarm >= 1 else 1.0
	var g: float = 0.0
	if dist <= cfg.close_range * minf(range_mult, 1.0):
		g = cfg.proximity_mult
	if a <= deg_to_rad(cfg.focus_half_deg) and dist <= cfg.view_range * range_mult * boost:
		g = maxf(g, cfg.focus_mult)
	elif moving and a <= deg_to_rad(cfg.periph_half_deg) and dist <= cfg.periph_range * range_mult * boost:
		g = maxf(g, cfg.periph_mult)
	return g

## Suspicion per second this guard would gain from seeing the target (0 = cannot see), before line of sight and
## exposure (the caller multiplies by GuardPerception.exposure(hits)). yaw is the gaze (body yaw + head offset).
static func vision_gain(cfg: GuardConfig, gpos: Vector3, yaw: float, t: GuardTarget, alarm: int) -> float:
	if t.vis_mult <= 0.0 or absf(t.pos.y - gpos.y) > cfg.max_height_diff:
		return 0.0
	var dx: float = t.pos.x - gpos.x
	var dz: float = t.pos.z - gpos.z
	var rng: float = cfg.view_range * t.range_mult
	if alarm >= 1:
		rng *= cfg.alarm_range_mult
	var d2: float = dx * dx + dz * dz
	if d2 > rng * rng:
		return 0.0
	var d: float = sqrt(d2)
	var ang: float = 0.0
	if d > 0.001:
		ang = acos(clampf((dx * -sin(yaw) + dz * -cos(yaw)) / d, -1.0, 1.0))
	var zone: float = zone_gain(cfg, ang, d, t.speed >= cfg.periph_min_speed, t.range_mult, alarm)
	if zone <= 0.0:
		return 0.0
	var disguised: bool = (t.flags & GuardTarget.DISGUISED) != 0
	if alarm >= 2 and not disguised:
		return 100.0 # lockdown: chase on sight
	var gain: float = cfg.detect_rate * zone * distance_falloff(cfg, d, rng) * motion_mult(cfg, t.speed, t.flags) * t.vis_mult
	if disguised and alarm >= 1:
		gain *= 2.0
	return gain

## Suspicion per second from the target's footsteps (0 = silent or out of earshot). Walls do not block sound.
static func hearing_gain(cfg: GuardConfig, gpos: Vector3, t: GuardTarget) -> float:
	if t.noise_mult <= 0.0 or t.speed < cfg.walk_noise_speed or absf(t.pos.y - gpos.y) > cfg.max_height_diff:
		return 0.0
	var r: float = (cfg.hear_sprint_radius if t.speed >= cfg.sprint_noise_speed else cfg.hear_walk_radius) * t.noise_mult
	if t.flags & GuardTarget.CROUCHED:
		r *= cfg.crouch_noise_mult
	var dx: float = t.pos.x - gpos.x
	var dz: float = t.pos.z - gpos.z
	var d2: float = dx * dx + dz * dz
	if d2 > r * r:
		return 0.0
	return cfg.hear_rate * (1.0 - 0.5 * sqrt(d2) / r)

## True if a point (a lure, a doodled door) is inside the view cone and range.
static func sees_point(cfg: GuardConfig, gpos: Vector3, yaw: float, p: Vector3, alarm: int) -> bool:
	if absf(p.y - gpos.y) > cfg.max_height_diff:
		return false
	var dx: float = p.x - gpos.x
	var dz: float = p.z - gpos.z
	var rng: float = cfg.view_range * (cfg.alarm_range_mult if alarm >= 1 else 1.0)
	var d2: float = dx * dx + dz * dz
	if d2 > rng * rng:
		return false
	var d: float = sqrt(d2)
	return d < cfg.close_range or (dx * -sin(yaw) + dz * -cos(yaw)) / d >= cos(deg_to_rad(cfg.fov_deg * 0.5))
