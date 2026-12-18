class_name ElementDefs
extends RefCounted
## Per-element combat numbers (tunable, no scene needed) plus the pure maths the host and the tests share.
## Four elements. Every player gets one from color_index mod 4: Ember, Stone, Tide, Gale.

const EMBER: StringName = &"ember"
const STONE: StringName = &"stone"
const TIDE: StringName = &"tide"
const GALE: StringName = &"gale"
const ALL: Array[StringName] = [EMBER, STONE, TIDE, GALE]

const SOAK_TIME: float = 4.0         ## Tide Jet
const STEAM_RADIUS: float = 3.0      ## Soaked + any Ember damage: guards this close to the soaked one are blinded
const STEAM_BLIND: float = 5.0
const FREEZE_STAGGER: float = 3.0    ## Soaked + Gale Gust
const LIFELINE_PICK_RADIUS: float = 1.3 ## how near the aim ray must pass a knocked-out mate (they lie down, the capsule is vertical)
const PUSH_MARGIN: float = 0.5       ## a pushed guard stops this far short of a wall

const AIM_RANGE: float = 40.0        ## crosshair ray length
const ORIGIN_TOLERANCE: float = 2.0  ## host: owner's reported origin must be this close to the host's head position
const HEAD_HEIGHT: float = 1.4       ## times body scale
const GUARD_RADIUS: float = 0.45     ## vertical capsule used for ray-vs-guard
const GUARD_HEIGHT: float = 1.8
const MAX_BULWARKS: int = 2
const BULWARK_SIZE: Vector3 = Vector3(4.0, 1.2, 0.6)
const BULWARK_HP: float = 150.0
const BULWARK_LIFETIME: float = 20.0

## kind: "ray" (instant line, range m), "rock" is the same ray with a different tracer.
const DEFS: Dictionary = {
	EMBER: {
		"label": "Ember",
		"primary": {"name": "Bolt", "damage": 10.0, "rate": 0.22, "range": 14.0, "heat_per_shot": 0.08, "cool_rate": 0.3,
			"overheat_at": 1.0, "lockout": 2.0, "burn_time": 3.0, "stagger": 0.0},
		"q": {"name": "Flame Wall", "cooldown": 12.0, "duration": 5.0, "length": 6.0, "thickness": 1.0, "ahead": 3.0,
			"dps": 5.0, "blind": 0.6},
		"r": {"name": "Flare", "cooldown": 18.0, "damage": 35.0, "radius": 3.0, "max_range": 40.0},
	},
	STONE: {
		"label": "Stone",
		"primary": {"name": "Rock", "damage": 20.0, "rate": 1.0, "range": 18.0, "heat_per_shot": 0.0, "cool_rate": 0.0,
			"overheat_at": 1.0, "lockout": 0.0, "burn_time": 0.0, "stagger": 0.8},
		"q": {"name": "Bulwark", "cooldown": 8.0, "ahead": 2.5},
		"r": {"name": "Slam", "cooldown": 14.0, "radius": 5.0, "damage": 10.0, "stagger": 1.5},
	},
	TIDE: {
		"label": "Tide",
		"primary": {"name": "Jet", "damage": 5.0, "rate": 0.12, "range": 12.0, "heat_per_shot": 0.0, "cool_rate": 0.0,
			"overheat_at": 1.0, "lockout": 0.0, "burn_time": 0.0, "stagger": 0.0, "soak": SOAK_TIME, "push": 0.0},
		"q": {"name": "Slick", "cooldown": 10.0, "duration": 8.0, "diameter": 5.0, "ahead": 4.0, "stagger": 1.5},
		"r": {"name": "Lifeline", "cooldown": 20.0, "range": 15.0, "radius": 3.0},
	},
	GALE: {
		"label": "Gale",
		"primary": {"name": "Puff", "damage": 4.0, "rate": 0.2, "range": 12.0, "heat_per_shot": 0.0, "cool_rate": 0.0,
			"overheat_at": 1.0, "lockout": 0.0, "burn_time": 0.0, "stagger": 0.0, "soak": 0.0, "push": 2.0},
		"q": {"name": "Gust", "cooldown": 6.0, "range": 8.0, "half_angle": 35.0, "shove": 3.0, "stagger": 0.6},
		"r": {"name": "Updraft", "cooldown": 14.0, "lift": 6.0, "ally_range": 6.0, "glide": 3.0, "launch_speed": 12.0, "launch_time": 0.5},
	},
}

const BURN_DPS: float = 5.0


static func element_for_color(color_index: int) -> StringName:
	return ALL[posmod(color_index, ALL.size())]


static func get_def(element: StringName) -> Dictionary:
	return DEFS.get(element, DEFS[EMBER])


static func primary(element: StringName) -> Dictionary:
	return get_def(element)["primary"]


static func tracer_color(element: StringName) -> Color:
	match element:
		EMBER: return Color(1.0, 0.55, 0.12)
		TIDE: return Color(0.25, 0.6, 1.0)
		GALE: return Color(0.8, 0.95, 0.9)
	return Color(0.55, 0.45, 0.38)


## Number of shots of `element` needed to knock a guard with `hp` out (direct damage only).
static func shots_to_ko(element: StringName, hp: float) -> int:
	return int(ceil(hp / float(primary(element)["damage"])))


# --- combos and area maths (pure; the host applies the results) --------------------------------------------------

## Steam: a Soaked guard hit by any Ember damage.
static func steam_triggers(soaked_left: float, source_element: StringName) -> bool:
	return soaked_left > 0.0 and source_element == EMBER


## Freeze: a Soaked guard caught in a Gale Gust.
static func freeze_triggers(soaked_left: float, source_element: StringName, ability: StringName) -> bool:
	return soaked_left > 0.0 and source_element == GALE and ability == &"gust"


## Is p (xz) inside the cone from `origin` along flat unit `fwd`, reaching `range_m`, half-angle in degrees?
static func in_cone(origin: Vector3, fwd: Vector3, p: Vector3, range_m: float, half_angle_deg: float) -> bool:
	var d: Vector3 = Vector3(p.x - origin.x, 0.0, p.z - origin.z)
	var len: float = d.length()
	if len > range_m:
		return false
	if len < 0.001:
		return true
	return d.normalized().dot(Vector3(fwd.x, 0.0, fwd.z).normalized()) >= cos(deg_to_rad(half_angle_deg))


## Is p inside the round slick puddle (xz)?
static func in_puddle(p: Vector3, centre: Vector3, diameter: float) -> bool:
	return Vector2(p.x - centre.x, p.z - centre.z).length() <= diameter * 0.5


## How far a pushed guard actually travels: `push` m, or up to `margin` short of a wall `free_dist` m ahead (-1 = no wall).
static func push_travel(push: float, free_dist: float, margin: float = PUSH_MARGIN) -> float:
	if free_dist < 0.0:
		return push
	return clampf(free_dist - margin, 0.0, push)


## Distance along the ray (origin, unit dir) to the point on it closest to p when that passes within `radius` of p and is within max_len, else -1.
static func ray_near_point(origin: Vector3, dir: Vector3, max_len: float, p: Vector3, radius: float) -> float:
	var t: float = (p - origin).dot(dir)
	if t < 0.0 or t > max_len:
		return -1.0
	return t if (origin + dir * t).distance_to(p) <= radius else -1.0


# --- heat (Ember). state = {"heat": float, "lock": float}; owner predicts, host is the judge ---------------------

static func new_heat() -> Dictionary:
	return {"heat": 0.0, "lock": 0.0}


static func heat_can_fire(state: Dictionary) -> bool:
	return float(state["lock"]) <= 0.0


## Add one shot of heat. Returns true when this shot overheated (lockout starts).
static func heat_fire(state: Dictionary, p: Dictionary) -> bool:
	if float(p["heat_per_shot"]) <= 0.0:
		return false
	state["heat"] = minf(float(state["heat"]) + float(p["heat_per_shot"]), float(p["overheat_at"]))
	if float(state["heat"]) >= float(p["overheat_at"]):
		state["lock"] = float(p["lockout"])
		return true
	return false


static func heat_tick(state: Dictionary, p: Dictionary, delta: float) -> void:
	state["heat"] = maxf(0.0, float(state["heat"]) - float(p["cool_rate"]) * delta)
	if float(state["lock"]) > 0.0:
		state["lock"] = maxf(0.0, float(state["lock"]) - delta)


# --- aim maths -------------------------------------------------------------------------------------------------

## Host: keep a client-sent direction usable. Normalised, never zero, pitch limited to about 80 degrees.
static func clamp_dir(dir: Vector3, fallback: Vector3 = Vector3.FORWARD) -> Vector3:
	if not is_finite(dir.x) or not is_finite(dir.y) or not is_finite(dir.z) or dir.length_squared() < 0.0001:
		return fallback
	var d: Vector3 = dir.normalized()
	if absf(d.y) > 0.985:
		var flat: Vector3 = Vector3(d.x, 0.0, d.z)
		flat = flat.normalized() if flat.length_squared() > 0.0001 else fallback
		d = (flat * 0.1736 + Vector3(0.0, signf(d.y) * 0.9848, 0.0)).normalized()
	return d


## Host: origin must be near the host's copy of the head, else it snaps to the head.
static func clean_origin(origin: Vector3, head: Vector3) -> Vector3:
	if not origin.is_finite() or origin.distance_to(head) > ORIGIN_TOLERANCE:
		return head
	return origin


## Distance along the ray (origin, unit dir) to a vertical capsule standing on `base` (feet), or -1.0 for a miss.
## Radius r, total height h. Hits closer than max_len only.
static func ray_vs_capsule(origin: Vector3, dir: Vector3, max_len: float, base: Vector3, r: float = GUARD_RADIUS, h: float = GUARD_HEIGHT) -> float:
	var best: float = INF
	var y0: float = base.y + r
	var y1: float = base.y + h - r
	# side cylinder (xz), only where y lies between the sphere centres
	var ox: float = origin.x - base.x
	var oz: float = origin.z - base.z
	var a: float = dir.x * dir.x + dir.z * dir.z
	if a > 0.000001:
		var b: float = 2.0 * (ox * dir.x + oz * dir.z)
		var c: float = ox * ox + oz * oz - r * r
		var disc: float = b * b - 4.0 * a * c
		if disc >= 0.0:
			var sq: float = sqrt(disc)
			for t: float in [(-b - sq) / (2.0 * a), (-b + sq) / (2.0 * a)]:
				if t >= 0.0:
					var y: float = origin.y + dir.y * t
					if y >= y0 and y <= y1:
						best = minf(best, t)
						break
	# caps
	for cy: float in [y0, y1]:
		var t: float = _ray_sphere(origin, dir, Vector3(base.x, cy, base.z), r)
		if t >= 0.0:
			best = minf(best, t)
	if best == INF or best > max_len:
		return -1.0
	return best


static func _ray_sphere(origin: Vector3, dir: Vector3, centre: Vector3, r: float) -> float:
	var oc: Vector3 = origin - centre
	var b: float = oc.dot(dir)
	var c: float = oc.dot(oc) - r * r
	var disc: float = b * b - c
	if disc < 0.0:
		return -1.0
	var sq: float = sqrt(disc)
	var t: float = -b - sq
	if t < 0.0:
		t = -b + sq
	return t if t >= 0.0 else -1.0


## Is point p inside the flame wall box? centre on the floor, `right` the unit vector along its length.
static func in_wall(p: Vector3, centre: Vector3, right: Vector3, half_len: float, half_thick: float, height: float = 2.2) -> bool:
	var d: Vector3 = p - centre
	var along: float = d.dot(right)
	var fwd: Vector3 = right.cross(Vector3.UP)
	var across: float = d.dot(fwd)
	return absf(along) <= half_len and absf(across) <= half_thick and d.y >= -0.5 and d.y <= height


## Aim point for a camera ray: nearest of wall hit (or NaN-free `wall_d` < 0 = none) and guard capsule hits, at least min_d along the ray.
## guard_bases: Array[Vector3] capsule base positions. Returns the world-space point.
static func aim_point(from: Vector3, cdir: Vector3, wall_d: float, guard_bases: Array, max_d: float = AIM_RANGE, min_d: float = 6.0) -> Vector3:
	var best: float = wall_d if wall_d >= 0.0 else max_d
	var found: bool = wall_d >= 0.0
	for base: Vector3 in guard_bases:
		var t: float = ray_vs_capsule(from, cdir, best, base)
		if t >= 0.0 and t < best:
			best = t
			found = true
	if not found:
		best = max_d
	return from + cdir * maxf(best, min_d)
