class_name CineMoment
extends Node3D
## Base of every signature cinematic. A cinematic is a pure function of its `clock` (seconds of scene time):
## `_shot(t)` places the camera, actors and effects for time t. play() drives the clock with a Tween, so the
## whole thing can be scrubbed (seek), skipped, and re-shot frame-exactly by shoot_cines.gd.
##
##     var c: CineMoment = preload("res://cinematics/moments_cine/van_arrival.tscn").instantiate()
##     add_child(c)
##     c.caption.connect(func(text): my_title_card(text))
##     c.finished.connect(c.queue_free)
##     c.play({"origin": $StreetMarker})   # no targets = its own little stage (stand-alone preview)

signal finished
## Title-card hook. The cinematic draws no text: show `text` however the UI likes (Moments card, label...).
signal caption(text: String)

@export var duration: float = 6.0
@export var autoplay: bool = false
@export var letterbox: bool = true
@export var film_grain: bool = false
## restore_camera hook: give the view back to whichever Camera3D was current when play() was called.
@export var restore_camera: bool = true
@export var skippable: bool = true
## true = slow motion through Engine.time_scale (whole game slows: single player / host-approved beats).
## false = only this cinematic's own clock slows; the simulation and the network keep real time.
@export var use_engine_time_scale: bool = true
@export var hide_on_finish: bool = true

var clock: float = 0.0: set = seek
var cam: Camera3D
var playing: bool = false
var targets: Dictionary = {}
## true = the cinematic builds its own backdrop, sky and fill lights. Default: true when no `origin` target is given;
## force it with targets.stage (e.g. {"origin": far_away, "stage": true} plays a pocket stage out of sight of the level).
var standalone: bool = true
var bars: CineKit.Letterbox

var _prev_cam: Camera3D
var _ts: CineKit.TimeScale
var _tween: Tween
var _events: Array[Array] = []
var _fired: int = 0
var _built: bool = false


func _ready() -> void:
	# cinematics are placed per frame by their clock: no physics interpolation (also keeps MultiMesh quiet)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if autoplay:
		play.call_deferred()


## Build everything and take the camera without starting the clock (the shooter and editors scrub with seek()).
func prepare(t: Dictionary = {}) -> void:
	targets = t
	standalone = bool(t.get("stage", not t.has("origin")))
	if t.has("origin"):
		global_transform = CineKit.to_xform(t["origin"])
	if not _built:
		_built = true
		cam = Camera3D.new()
		cam.name = "CineCamera"
		cam.near = 0.08
		cam.far = 400.0
		add_child(cam)
		_ts = CineKit.TimeScale.new()
		_ts.name = "TimeScale"
		add_child(_ts)
		bars = CineKit.Letterbox.new()
		bars.name = "Letterbox"
		add_child(bars)
		_build()
		_events.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	bars.visible = letterbox or film_grain
	bars.set_grain(film_grain)
	visible = true
	var cur: Camera3D = get_viewport().get_camera_3d()
	if cur != cam:
		_prev_cam = cur
	cam.make_current()
	_fired = 0
	seek(0.0)


func play(t: Dictionary = {}) -> void:
	if playing:
		return
	prepare(t)
	playing = true
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "clock", duration, duration)
	_tween.finished.connect(_finish)


## Jump to the end state right now (time scale, camera and bars are restored, `finished` fires).
func skip() -> void:
	if playing:
		_finish()


func seek(t: float) -> void:
	clock = clampf(t, 0.0, duration)
	if not _built:
		return
	while _fired < _events.size() and float(_events[_fired][0]) <= clock:
		_fired += 1
		(_events[_fired - 1][1] as Callable).call()
	if playing:
		var ts: float = _time_scale(clock)
		if use_engine_time_scale:
			_ts.set_scale(ts)
		elif _tween != null:
			_tween.set_speed_scale(ts)
	if letterbox:
		bars.amount = CineKit.smooth(clock / 0.35) * (1.0 - CineKit.smooth((clock - duration + 0.3) / 0.3))
	if film_grain:
		bars.set_grain_seed(floorf(clock * 24.0))
	_shot(clock)


func _finish() -> void:
	if not playing:
		return
	playing = false
	if _tween != null:
		_tween.kill()
		_tween = null
	_ts.release()
	bars.amount = 0.0
	if restore_camera and is_instance_valid(_prev_cam) and _prev_cam.is_inside_tree():
		_prev_cam.make_current()
	elif cam.current:
		cam.clear_current()
	_prev_cam = null
	if hide_on_finish:
		visible = false
		bars.visible = false
	_on_finish()
	finished.emit()


func _exit_tree() -> void:
	# belt and braces: the TimeScale child restores itself too
	if _ts != null:
		_ts.release()
	playing = false


func _unhandled_input(event: InputEvent) -> void:
	if playing and skippable and targets.get("skippable", true) and (event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"ui_accept")):
		get_viewport().set_input_as_handled()
		skip()


## Schedule a one-off callback when the clock passes `t` (captions, one-shot VFX, sounds).
func at(t: float, c: Callable) -> void:
	_events.append([t, c])


func say(text: String) -> void:
	caption.emit(text)


## Local position of an optional target (Node3D / Vector3 / Transform3D), else `fallback`.
func target_pos(key: String, fallback: Vector3) -> Vector3:
	if not targets.has(key) or targets[key] == null:
		return fallback
	return to_local(CineKit.to_xform(targets[key]).origin) if is_inside_tree() else fallback


# ---- for the cinematics to override
func _build() -> void:
	pass

func _shot(_t: float) -> void:
	pass

func _time_scale(_t: float) -> float:
	return 1.0

func _on_finish() -> void:
	pass
