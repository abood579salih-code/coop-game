class_name NetSampler
extends RefCounted
## Pure snapshot sampling for NetInterpolator (no engine state, unit tested in tests/test_movement.gd).


## Pure: position and yaw to show at time `t` (seconds, same clock as `times`). Returns {"pos", "yaw"}.
static func sample(times: PackedFloat64Array, pos: PackedVector3Array, yaw: PackedFloat32Array, vels: PackedVector3Array, t: float, max_extrap: float) -> Dictionary:
	var n: int = times.size()
	if n == 0:
		return {"pos": Vector3.ZERO, "yaw": 0.0}
	if n == 1 or t <= times[0]:
		return {"pos": pos[0], "yaw": yaw[0]}
	if t >= times[n - 1]:
		var vel: Vector3 = vels[n - 1] # replicated velocity: zero once the player stopped, so no overshoot
		var ahead: float = minf(t - times[n - 1], max_extrap)
		return {"pos": pos[n - 1] + vel * ahead, "yaw": yaw[n - 1]}
	for i: int in range(n - 1, 0, -1):
		if times[i - 1] <= t:
			var span: float = times[i] - times[i - 1]
			var k: float = 0.0 if span <= 0.0001 else (t - times[i - 1]) / span
			return {"pos": pos[i - 1].lerp(pos[i], k), "yaw": lerp_angle(yaw[i - 1], yaw[i], k)}
	return {"pos": pos[n - 1], "yaw": yaw[n - 1]}
