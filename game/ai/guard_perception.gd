class_name GuardPerception
extends RefCounted
## Pure maths, no scene access. Line of sight is checked by the caller only when these return > 0.

static func forward(yaw: float) -> Vector3:
	return Vector3(-sin(yaw), 0.0, -cos(yaw)) # yaw 0 faces -Z, same as the player

## Suspicion per second this guard would gain from seeing the target (0 = cannot see), before line of sight.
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
	if d > cfg.close_range * minf(t.range_mult, 1.0):
		var dot: float = (dx * -sin(yaw) + dz * -cos(yaw)) / d
		if dot < cos(deg_to_rad(cfg.fov_deg * 0.5)):
			return 0.0
	var disguised: bool = (t.flags & GuardTarget.DISGUISED) != 0
	if alarm >= 2 and not disguised:
		return 100.0 # lockdown: chase on sight
	var gain: float = cfg.detect_rate * lerpf(1.0, cfg.far_factor, d / rng) * t.vis_mult
	if t.speed < 0.5:
		gain *= cfg.still_factor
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
