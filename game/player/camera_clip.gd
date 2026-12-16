class_name CameraClip
extends RefCounted
## Pure math for the third-person camera's wall/ceiling clearance and near-camera model fade (tests/test_camera_clip.gd).

const FADE_START: float = 1.4 ## camera-to-head distance where the local model begins to fade
const FADE_END: float = 0.7 ## ...and is fully hidden


## Arm length that keeps the camera `clearance` in front of a wall hit `hit_dist` along a head -> camera ray of
## length `total`; `arm_len` is the length that produced the camera position. Never below `min_len`.
static func arm_length_after_pull(arm_len: float, total: float, hit_dist: float, clearance: float, min_len: float) -> float:
	var safe: float = maxf(hit_dist - clearance, 0.0)
	return maxf(arm_len - maxf(total - safe, 0.0), min_len)


## How far to lower a pivot at `pivot_y` so it sits `margin` under a ceiling at `ceil_y` (0 when already clear).
static func ceiling_drop(pivot_y: float, ceil_y: float, margin: float) -> float:
	return maxf(pivot_y - (ceil_y - margin), 0.0)


## Move `cur` toward `goal` with `fast_rate` when the goal is toward "in" and `slow_rate` when releasing.
## `in_is_up` says whether larger values mean further in (ceiling drop) or smaller (arm length).
static func smooth_asym(cur: float, goal: float, fast_rate: float, slow_rate: float, delta: float, in_is_up: bool) -> float:
	var going_in: bool = goal > cur if in_is_up else goal < cur
	var rate: float = fast_rate if going_in else slow_rate
	return lerpf(cur, goal, 1.0 - exp(-rate * delta))


## Opacity of the local model for a camera-to-head distance: 1 at FADE_START and beyond, 0 at FADE_END and closer.
static func fade_alpha(dist: float) -> float:
	var k: float = clampf((dist - FADE_END) / (FADE_START - FADE_END), 0.0, 1.0)
	return k * k * (3.0 - 2.0 * k)
