class_name WaypointLayer
extends Control
## World waypoint (HUD_STYLE_V2 5.9): ONE gold diamond with an ink outline and a cream keyline, the objective's icon inside and
## the distance on a small ink plate below it. Off screen it clamps to an ellipse 64 px inside the safe area, grows a pointer toward
## the target and keeps the distance plate on the inward side. Never inside 120 px of the screen centre; 30% alpha within 6 m on
## screen, hidden within 3 m. pop_in plus one punch when the objective changes, one punch every 12 s without progress.
## A knocked-out teammate overrides the target with a revive marker.

const CROSSHAIR_R: float = 120.0
const EDGE_INSET: float = 64.0
const R_GOLD: float = 24.0 ## half-diagonal of the gold face
const POINTER: float = 16.0
const NUDGE_EVERY: float = 12.0
const HIDE_NEAR: float = 3.0
const FADE_NEAR: float = 6.0

var layer: ScaledLayer
var _marker: Control
var _gem: Control
var _icon: TextureRect
var _plate: Control
var _dist: Label
var _kind: String = ""
var _pulsing: bool = false ## the lost-player rescue ladder is pulsing the marker
var _local: Player
var _objectives: Objectives
var _last_target: Node3D
var _best_dist: float = INF
var _since_nudge: float = 0.0
var _point_dir: Vector2 = Vector2.ZERO
var _pointing: bool = false
## Demo hook (gallery): {target: Node3D, kind}
var demo_target: Node3D = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_marker = Control.new()
	_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marker.visible = false
	add_child(_marker)
	_gem = Control.new()
	_gem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gem.draw.connect(_draw_gem)
	_marker.add_child(_gem)
	_icon = TextureRect.new()
	_icon.custom_minimum_size = Vector2(22, 22)
	_icon.size = Vector2(22, 22)
	_icon.position = Vector2(-11, -11)
	_icon.self_modulate = Comic.INK
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marker.add_child(_icon)
	_plate = Comic.plate(&"PlateInk", Comic.GOLD)
	var c: MarginContainer = Comic.plate_content(_plate)
	c.add_theme_constant_override(&"margin_top", 2)
	c.add_theme_constant_override(&"margin_bottom", 2)
	_dist = Comic.label(c, "", &"TLabel")
	_dist.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dist.custom_minimum_size.x = 64.0
	_marker.add_child(_plate)


## Cream keyline outside an ink outline outside the gold face; a pointer toward the target when it is off screen.
func _draw_gem() -> void:
	var k: float = sqrt(2.0)
	for layer_i: int in 3:
		var grow: float = [6.0, 4.0, 0.0][layer_i]
		var col: Color = [Comic.CREAM, Comic.INK, Comic.GOLD][layer_i]
		var r: float = R_GOLD + grow * k
		_gem.draw_colored_polygon(PackedVector2Array([Vector2(0, -r), Vector2(r, 0), Vector2(0, r), Vector2(-r, 0)]), col)
		if _pointing:
			var a: float = _point_dir.angle()
			var base: float = R_GOLD * 0.55
			var h: float = 13.0 + grow
			var tip: float = R_GOLD + POINTER + grow * 1.5
			var f: Vector2 = Vector2.from_angle(a)
			var n: Vector2 = Vector2(-f.y, f.x)
			_gem.draw_colored_polygon(PackedVector2Array([f * base + n * h, f * tip, f * base - n * h]), col)


## Cached "players" group (refreshed at most every 0.25 s; entries may have been freed since, so callers skip invalid ones).
var _pl_cache: Array[Node] = []
var _pl_at_msec: int = -1000


func _cached_players() -> Array[Node]:
	var now: int = Time.get_ticks_msec()
	if now - _pl_at_msec >= 250 or _pl_cache.is_empty():
		_pl_cache = get_tree().get_nodes_in_group(&"players")
		_pl_at_msec = now
	return _pl_cache


## What to point at and how it looks: {"node": Node3D, "kind": "goal" | "revive"} or {} for nothing.
func pick_target() -> Dictionary:
	if _local == null or not is_instance_valid(_local):
		_local = PromptHud.find_local_player(get_tree())
	if _local != null and _local.knocked_out: # you are down: point at the nearest standing teammate
		var best: Player = null
		var best_d: float = INF
		for n: Node in _cached_players():
			if not is_instance_valid(n):
				continue
			var q: Player = n as Player
			if q != null and q != _local and not q.knocked_out and q.is_inside_tree():
				var d: float = q.global_position.distance_squared_to(_local.global_position)
				if d < best_d:
					best_d = d
					best = q
		if best != null:
			return {"node": best, "kind": "mate"}
		return {}
	if _local != null and not _local.knocked_out:
		for n: Node in _cached_players():
			if not is_instance_valid(n):
				continue
			var p: Player = n as Player
			if p != null and p != _local and p.knocked_out and p.is_inside_tree():
				return {"node": p, "kind": "revive"}
	if demo_target != null and is_instance_valid(demo_target):
		return {"node": demo_target, "kind": "goal"}
	if _objectives == null or not is_instance_valid(_objectives):
		_objectives = Objectives.of(get_tree())
	if _objectives != null and _objectives.primary_target != null and is_instance_valid(_objectives.primary_target):
		return {"node": _objectives.primary_target, "kind": "goal"}
	return {}


func _process(delta: float) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	var pick: Dictionary = pick_target()
	if cam == null or pick.is_empty() or _local == null or (pick["node"] as Node3D).get_tree() == null:
		_marker.visible = false
		_last_target = null
		return
	var tgt: Node3D = pick["node"]
	var kind: String = pick["kind"]
	if kind != _kind:
		_kind = kind
		_icon.texture = Comic.icon("revive" if kind == "revive" else ("player" if kind == "mate" else "diamond"))
		_marker.visible = false
	var up: float = 2.6 if tgt is Player else 1.0
	var world: Vector3 = tgt.global_position + Vector3.UP * up
	var dist: float = _local.global_position.distance_to(tgt.global_position)
	var canvas: Vector2 = size
	var k: float = layer.k if layer != null else 1.0
	var sp: Vector2 = cam.unproject_position(world) / k
	var behind: bool = cam.is_position_behind(world)
	var safe: Rect2 = HudSettings.safe_rect(canvas)
	var c: Vector2 = canvas * 0.5
	var on_screen: bool = not behind and safe.has_point(sp)
	var pos: Vector2 = sp
	var inward: Vector2 = Vector2.DOWN
	if not on_screen:
		var d: Vector2 = sp - c
		if behind:
			d = -d
			if d.length() < 1.0:
				d = Vector2(0, 1)
		var rx: float = safe.size.x * 0.5 - EDGE_INSET
		var ry: float = safe.size.y * 0.5 - EDGE_INSET
		var t: float = 1.0 / sqrt(pow(d.x / rx, 2.0) + pow(d.y / ry, 2.0))
		pos = c + d * t
		_point_dir = d.normalized()
		inward = -_point_dir
	else:
		var off: Vector2 = pos - c
		if off.length() < CROSSHAIR_R: # keep clear of the crosshair zone: slide outward along the same direction
			off = off.normalized() * CROSSHAIR_R if off.length() > 0.5 else Vector2(0, -CROSSHAIR_R)
			pos = c + off
	_pointing = not on_screen
	_gem.queue_redraw()
	_marker.position = pos
	_dist.text = "%d M" % roundi(dist)
	if _objectives != null and is_instance_valid(_objectives):
		if kind == "goal" and _objectives.primary_note != "":
			_dist.text += "\n" + _objectives.primary_note
		if _objectives.rescue_tier >= 1 and kind == "goal":
			_pulsing = true
			_marker.scale = Vector2.ONE * (1.0 + 0.18 * sin(Time.get_ticks_msec() * 0.008))
		elif _pulsing:
			_pulsing = false
			_marker.scale = Vector2.ONE
	_plate.size = Vector2.ZERO
	var reach: float = R_GOLD + 6.0 * sqrt(2.0) + 6.0
	var centre: Vector2 = inward * reach + Vector2(inward.x * _plate.size.x * 0.5, inward.y * _plate.size.y * 0.5)
	_plate.position = centre - _plate.size * 0.5
	var a: float = 1.0
	if on_screen and dist < FADE_NEAR and kind == "goal":
		a = 0.3
	var hidden: bool = dist < HIDE_NEAR
	if hidden:
		_marker.visible = false
		return
	# motion: pop_in plus one punch on a new objective; one punch every 12 s if the player has not moved closer
	if tgt != _last_target:
		_last_target = tgt
		_best_dist = dist
		_since_nudge = 0.0
		_marker.visible = false
	if not _marker.visible:
		_marker.visible = true
		Comic.pop_in(_marker)
		get_tree().create_timer(0.25).timeout.connect(Comic.punch.bind(_marker))
	else:
		_marker.modulate.a = a
	if dist < _best_dist - 1.0:
		_best_dist = dist
		_since_nudge = 0.0
	_since_nudge += delta
	if _since_nudge >= NUDGE_EVERY:
		_since_nudge = 0.0
		Comic.punch(_marker)
