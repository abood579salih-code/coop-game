extends SceneTree
## Pure-math tests for the camera wall/ceiling clearance, pull-in/release smoothing and the near-camera model fade.

var failures: int = 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		failures += 1
		print("  FAIL: ", msg)


func _initialize() -> void:
	# Wall between head and camera: camera ends HEAD_CLEARANCE in front of the hit.
	var l: float = CameraClip.arm_length_after_pull(3.2, 3.2, 1.0, 0.25, 0.3)
	check(absf(l - 0.75) < 0.001, "wall at 1.0 m -> arm 0.75 m (got %f)" % l)
	l = CameraClip.arm_length_after_pull(3.2, 3.2, 0.1, 0.25, 0.3)
	check(absf(l - 0.3) < 0.001, "wall hugging the head -> clamped to min arm 0.3 (got %f)" % l)
	l = CameraClip.arm_length_after_pull(2.0, 2.0, 2.0, 0.25, 0.3)
	check(l <= 2.0 and l >= 1.75 - 0.001, "hit at the camera -> pulled by clearance only (got %f)" % l)
	# Ceiling: pivot 0.3 m below the ceiling.
	check(absf(CameraClip.ceiling_drop(1.6, 1.9, 0.3)) < 0.001, "ceiling 0.3 above: no drop")
	check(absf(CameraClip.ceiling_drop(1.6, 1.8, 0.3) - 0.1) < 0.001, "ceiling 0.2 above: drop 0.1")
	check(CameraClip.ceiling_drop(1.6, 5.0, 0.3) == 0.0, "far ceiling: no drop")
	# Asymmetric smoothing: pull in fast, release slow, never overshoot.
	var d: float = 1.0 / 60.0
	var cur: float = 3.2
	for i: int in 6:
		cur = CameraClip.smooth_asym(cur, 1.0, 30.0, 4.0, d, false)
	check(cur < 1.4, "pulling in converges fast (%f after 6 ticks)" % cur)
	var out: float = 1.0
	for i: int in 6:
		out = CameraClip.smooth_asym(out, 3.2, 30.0, 4.0, d, false)
	check(out < 2.0, "releasing is slow, no pop (%f after 6 ticks)" % out)
	var prev: float = 1.0
	var mono: bool = true
	for i: int in 600:
		var n: float = CameraClip.smooth_asym(prev, 3.2, 30.0, 4.0, d, false)
		if n < prev or n > 3.2:
			mono = false
		prev = n
	check(mono and absf(prev - 3.2) < 0.01, "release is monotonic and reaches the goal")
	check(CameraClip.smooth_asym(0.0, 0.5, 30.0, 4.0, d, true) > 0.5 - CameraClip.smooth_asym(0.5, 0.0, 30.0, 4.0, d, true), "ceiling drop in is faster than out")
	# Fade
	check(CameraClip.fade_alpha(3.2) == 1.0, "default distance: fully visible")
	check(CameraClip.fade_alpha(1.4) == 1.0, "1.4 m: still fully visible")
	check(CameraClip.fade_alpha(0.7) == 0.0, "0.7 m: fully hidden")
	check(CameraClip.fade_alpha(0.2) == 0.0, "closer than 0.7 m: hidden")
	var mid: float = CameraClip.fade_alpha(1.05)
	check(absf(mid - 0.5) < 0.001, "midpoint 1.05 m: half faded (%f)" % mid)
	var last: float = 0.0
	var ok: bool = true
	for i: int in 100:
		var a: float = CameraClip.fade_alpha(0.5 + i * 0.015)
		if a < last:
			ok = false
		last = a
	check(ok, "fade alpha is monotonic in distance")
	# Nameplate
	check(CameraClip.plate_scale(4.0) == 1.0 and CameraClip.plate_scale(10.0) == 1.0, "plate: authored size at 4 m and beyond")
	for dd: float in [0.3, 0.8, 1.5, 2.0, 2.67, 3.0, 3.9]:
		var app: float = CameraClip.plate_scale(dd) * CameraClip.PLATE_REF_DIST / dd
		check(app <= 1.5 + 0.001, "plate apparent size <= 1.5x at %.2f m (got %f)" % [dd, app])
	check(CameraClip.plate_alpha(2.0) == 1.0 and CameraClip.plate_alpha(1.5) == 1.0, "plate opaque at 1.5 m+")
	check(CameraClip.plate_alpha(1.0) == 0.0 and CameraClip.plate_alpha(0.3) == 0.0, "plate hidden at 1.0 m and closer")
	check(absf(CameraClip.plate_alpha(1.25) - 0.5) < 0.001, "plate half faded at 1.25 m")
	if failures == 0:
		print("PASS test_camera_clip")
	quit(1 if failures > 0 else 0)
