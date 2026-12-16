class_name RidePath
extends RefCounted
## Pure path math for the rides (unit tested). Zipline: a sagging cable (parabola, deepest at the middle) and a speed
## profile that starts slow and builds up. Car: a polyline sampled by distance with smooth start and stop.


## Point on a cable from `a` to `b` that sags `sag` metres at the middle. s in 0..1.
static func cable_point(a: Vector3, b: Vector3, sag: float, s: float) -> Vector3:
	s = clampf(s, 0.0, 1.0)
	return a.lerp(b, s) + Vector3.DOWN * sag * 4.0 * s * (1.0 - s)


## Fraction of the cable covered after `t` seconds of a ride lasting `total`: accelerates (ease-in) then cruises,
## like gravity on a sagging line. Monotonic, 0 at t=0, 1 at t>=total.
static func zip_progress(t: float, total: float) -> float:
	if total <= 0.0:
		return 1.0
	var x: float = clampf(t / total, 0.0, 1.0)
	return x * x * (2.0 - x) * 0.5 + x * 0.5 # blend of ease-in and linear: never stalls, still builds speed


## Total length of a polyline.
static func length(points: PackedVector3Array) -> float:
	var d: float = 0.0
	for i: int in range(1, points.size()):
		d += points[i - 1].distance_to(points[i])
	return d


## Point at distance `d` along the polyline (clamped to its ends).
static func sample(points: PackedVector3Array, d: float) -> Vector3:
	if points.is_empty():
		return Vector3.ZERO
	if d <= 0.0:
		return points[0]
	for i: int in range(1, points.size()):
		var seg: float = points[i - 1].distance_to(points[i])
		if d <= seg and seg > 0.0:
			return points[i - 1].lerp(points[i], d / seg)
		d -= seg
	return points[points.size() - 1]


## Direction of travel at distance `d` (unit vector, flat paths keep y = 0).
static func heading(points: PackedVector3Array, d: float) -> Vector3:
	var a: Vector3 = sample(points, d - 0.5)
	var b: Vector3 = sample(points, d + 0.5)
	var v: Vector3 = b - a
	return v.normalized() if v.length() > 0.001 else Vector3.FORWARD


## Smooth start and stop (smoothstep), 0..1 over `total` seconds.
static func drive_progress(t: float, total: float) -> float:
	if total <= 0.0:
		return 1.0
	var x: float = clampf(t / total, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)
