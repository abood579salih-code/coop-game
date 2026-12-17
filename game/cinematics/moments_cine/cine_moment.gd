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
## Emitted when the cinematic puts up its title card (say()). The card itself is drawn by the cinematic (TitleCard),
## so the game's caption box never needs to show it; the signal is for loggers and previews.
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
## Hide the in-game HUD, prompts, caption box, waypoint and nameplates while playing (restored on finish, skip or free).
@export var hide_game_ui: bool = true
## Keep the lens out of walls, the van and the crew (CineKit.safe_camera_pos), tested every frame.
@export var safe_camera: bool = true
## Look up an authored anchor (anchors.json, see CineStage) when no `origin` is handed in. false = skip anchors.
@export var use_anchor: bool = true
## When no `origin` is handed in and a level is loaded (and has no authored anchor): look for open ground in the level (stage_spec) or go isolated.
## false = always isolated in a level. Only the van arrival searches by default; the others carry their own set pieces.
@export var search_level: bool = false

var clock: float = 0.0: set = seek
var cam: Camera3D
var playing: bool = false
var targets: Dictionary = {}
## true = the cinematic builds its own backdrop, sky and fill lights. Default: true when no `origin` target is given;
## force it with targets.stage (e.g. {"origin": far_away, "stage": true} plays a pocket stage out of sight of the level).
var standalone: bool = true
var bars: CineKit.Letterbox
var title: CineKit.TitleCard
## Where the title card sits (fraction of the screen height; 0.77 = lower third). Set it in _init / _build.
var card_y: float = 0.77
## How the stage was chosen: &"supplied" (origin handed in), &"level" (open ground found in the level),
## &"isolated" (own stage far above the level), &"anchor" (authored anchors.json spot in the real level), &"preview" (no level loaded, plays where it stands).
var stage_mode: StringName = &"preview"
## The authored anchor used (anchors.json entry: id, position, heading_deg, notes, keep_clear, drive_m?), {} if none.
var anchor: Dictionary = {}
## Decor AABBs near an anchored stage (trees, lamps, shop-row trim ...): the lens is kept out of them too.
var _decor: Array[AABB] = []

var _prev_cam: Camera3D
var _ts: CineKit.TimeScale
var _tween: Tween
var _events: Array[Array] = []
var _fired: int = 0
var _built: bool = false
var _ui: CineKit.UiHider
var _muted: Array[Light3D] = []
## Real level nodes hidden while the cinematic plays (anchor "hide_nodes": a stand-in is drawn instead), restored on finish/skip/free.
var _hidden: Array[Node3D] = []
var _card_text: String = ""
var _card_t0: float = -1.0


func _ready() -> void:
	# cinematics are placed per frame by their clock: no physics interpolation (also keeps MultiMesh quiet)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if autoplay:
		play.call_deferred()


## Build everything and take the camera without starting the clock (the shooter and editors scrub with seek()).
func prepare(t: Dictionary = {}) -> void:
	targets = t
	if not _built:
		standalone = bool(t.get("stage", not t.has("origin")))
	if t.has("origin") and not _built:
		global_transform = CineKit.to_xform(t["origin"])
		stage_mode = &"supplied"
	if not _built:
		_built = true
		var an: Dictionary = {}
		if not t.has("origin") and is_inside_tree() and use_anchor and bool(t.get("anchor", true)) and anchor_id() != "":
			an = CineStage.anchor_for(Game.level_name, anchor_id())
		if not an.is_empty():
			# authored anchor: play in the real level exactly there (no search, no isolated stage)
			anchor = an["data"] as Dictionary
			global_transform = _anchor_xform(an["xform"] as Transform3D)
			stage_mode = &"anchor"
			standalone = false
			for nm: Variant in anchor.get("hide_nodes", []) as Array:
				var hn: Node3D = lvl_node(String(nm))
				if hn != null and hn.visible:
					hn.visible = false
					_hidden.append(hn)
			for gname: Variant in anchor.get("hide_groups", ["guard_agents", "players"]) as Array:
				# the level's own guards and players within 40 m are not in the shot: the doubles stand in (restored after)
				for gn: Node in get_tree().get_nodes_in_group(StringName(gname)):
					if gn is Node3D and (gn as Node3D).visible and not _in_cine_node(gn) and (gn as Node3D).global_position.distance_to(global_position) < 40.0:
						(gn as Node3D).visible = false
						_hidden.append(gn as Node3D)
			_decor = CineStage.decor_near(get_tree().root, global_position, 45.0) # after the hide: a hidden node is no obstacle
		elif not t.has("origin") and is_inside_tree():
			var st: Dictionary = CineStage.choose(self, stage_spec() if search_level else {})
			stage_mode = st["mode"]
			if stage_mode != &"preview":
				global_transform = st["xform"] as Transform3D
				standalone = stage_mode != &"level"
			if stage_mode == &"isolated":
				_muted = CineStage.mute_suns(get_tree(), self)
		if hide_game_ui and is_inside_tree():
			_ui = CineKit.UiHider.new()
			_ui.name = "UiHider"
			add_child(_ui)
			_ui.hide_ui(self)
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
		title = CineKit.TitleCard.new()
		title.name = "TitleCard"
		add_child(title)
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
		if use_engine_time_scale and not _online_match():
			_ts.set_scale(ts)
		elif _tween != null:
			_tween.set_speed_scale(ts)
	if letterbox:
		bars.amount = CineKit.smooth(clock / 0.35) * (1.0 - CineKit.smooth((clock - duration + 0.3) / 0.3))
	if film_grain:
		bars.set_grain_seed(floorf(clock * 24.0))
	_shot(clock)
	if safe_camera:
		_keep_lens_clear()
	if title != null:
		title.y_frac = card_y
		title.update_card(_card_text, clock - _card_t0 if _card_t0 >= 0.0 else -1.0, duration - clock)


## Pull the lens out of level collision, the van and the crew (CineKit.safe_camera_pos), along the line from the shot's
## look-at target to the lens. Runs after every _shot, so every cinematic is covered, in a level or not.
func _keep_lens_clear() -> void:
	if cam == null or not cam.is_inside_tree() or not cam.has_meta(&"cine_target"):
		return
	var tgt: Vector3 = to_global(cam.get_meta(&"cine_target") as Vector3)
	var want: Vector3 = cam.global_position
	var p: Vector3 = CineKit.safe_camera_pos(tgt, want, [], get_world_3d(), cam_avoid())
	if not p.is_equal_approx(want):
		cam.global_position = p


## World AABBs the lens must stay out of: the van and every visible crew actor that is a direct child (+ decor near an anchor).
func cam_avoid() -> Array[AABB]:
	var out: Array[AABB] = _decor.duplicate()
	for c: Node in get_children():
		if c is CineVan:
			out.append((c as CineVan).solid_aabb())
		elif c is CineKit.Actor and (c as CineKit.Actor).visible:
			out.append(CineKit.actor_aabb(c as Node3D))
	return out


## Id of this cinematic's authored anchor in anchors.json ("" = it has none). Overridden per cinematic.
func anchor_id() -> String:
	return ""


## Footprint the stage search must find clear (local frame: origin on the ground, y up). Keys: boxes [[centre, size]],
## segs [[from, to]] camera lines, sky [points] + sky_h, flat [points], backdrop [from, dir, min, max]. See CineStage.
func stage_spec() -> Dictionary:
	return {"boxes": [[Vector3(0, 3.0, 0), Vector3(12, 5.0, 12)]], "sky": [Vector3(0, 0.5, 0)], "sky_h": 8.0}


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
	_restore_world()
	if hide_on_finish:
		visible = false
		bars.visible = false
		title.visible = false
	_on_finish()
	finished.emit()


## A node of the loaded level by name (first match from the tree root, never inside a cinematic), null if absent.
## "parent/child" matches a node called `child` whose parent is called `parent` (e.g. "plant_car/Proxy").
func lvl_node(node_name: String) -> Node3D:
	if not is_inside_tree() or node_name == "":
		return null
	var parts: PackedStringArray = node_name.split("/")
	for n: Node in get_tree().root.find_children(parts[parts.size() - 1], "Node3D", true, false):
		if _in_cine_node(n):
			continue
		if parts.size() > 1 and (n.get_parent() == null or String(n.get_parent().name) != parts[parts.size() - 2]):
			continue
		return n as Node3D
	return null


func _in_cine_node(n: Node) -> bool:
	var p: Node = n
	while p != null:
		if p is CineMoment:
			return true
		p = p.get_parent()
	return false


## Override to adapt the authored anchor frame (flexible anchors compute it from the targets, e.g. the two fusing players).
func _anchor_xform(xf: Transform3D) -> Transform3D:
	return xf


func _restore_world() -> void:
	for h: Node3D in _hidden:
		if is_instance_valid(h):
			h.visible = true
	_hidden.clear()
	if _ui != null and is_instance_valid(_ui):
		_ui.restore()
	for l: Light3D in _muted:
		if is_instance_valid(l):
			l.visible = true
	_muted.clear()


func _exit_tree() -> void:
	# belt and braces: the TimeScale child restores itself too
	if _ts != null:
		_ts.release()
	_restore_world()
	playing = false


func _unhandled_input(event: InputEvent) -> void:
	if playing and skippable and targets.get("skippable", true) and (event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"ui_accept")):
		get_viewport().set_input_as_handled()
		skip()


## Schedule a one-off callback when the clock passes `t` (captions, one-shot VFX, sounds).
func at(t: float, c: Callable) -> void:
	_events.append([t, c])


func say(text: String) -> void:
	_card_text = text
	_card_t0 = clock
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


## Engine-wide slow motion would slow the host and every peer, so it is never applied in an online match.
## Only the cinematic's own clock slows (use_engine_time_scale = false behaviour).
func _online_match() -> bool:
	var net: Node = get_node_or_null(^"/root/Net")
	return net != null and bool(net.get("is_online"))
