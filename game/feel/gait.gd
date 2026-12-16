class_name Gait
extends RefCounted
## Pure locomotion-clip selection and stride matching (no scene dependencies, so unit tests can run it).


## Playback rate that makes `clip` (authored at `authored` m/s) cover the ground at `speed`.
static func stride_rate(speed: float, authored: float, lo: float, hi: float) -> float:
	return clampf(speed / maxf(authored, 0.1), lo, hi)


## Which locomotion clip and rate to use at this ground speed. Pure, so tests can check the mapping.
## `have` = names of the available clips. Returns {clip, rate}.
static func pick_ground(speed: float, crouching: bool, have: Array, m: MovementTuning, current: StringName = &"") -> Dictionary:
	if speed < 0.35:
		return {"clip": &"crouch_idle" if crouching and &"crouch_idle" in have else &"idle", "rate": 1.0}
	if crouching and &"crouch_walk" in have:
		return {"clip": &"crouch_walk", "rate": stride_rate(speed, 1.5, m.rate_min, m.rate_max)}
	if &"jog" in have and (&"walk" in have or &"sprint" in have):
		# Bands split where two neighbouring clips would run at the same rate ratio (geometric mean), with 0.3 m/s hysteresis.
		var wj: float = sqrt(m.walk_clip_speed * m.jog_clip_speed)
		var js: float = sqrt(m.jog_clip_speed * m.sprint_clip_speed)
		var h: float = 0.3
		var clip: StringName = &"jog"
		if &"walk" in have and speed < wj + (h if current == &"walk" else -h):
			clip = &"walk"
		elif &"sprint" in have and speed > js + (-h if current == &"sprint" else h):
			clip = &"sprint"
		var authored: float = {&"walk": m.walk_clip_speed, &"jog": m.jog_clip_speed, &"sprint": m.sprint_clip_speed}[clip]
		return {"clip": clip, "rate": stride_rate(speed, authored, m.rate_min, m.rate_max)}
	return {"clip": &"run", "rate": stride_rate(speed, m.run_clip_speed, m.run_rate_min, m.run_rate_max)}
