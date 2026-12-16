class_name WaypointLayer
extends Control
## World waypoint (UX_DIRECTION 3.2): ONE gold diamond sticker pinned to the primary objective with the distance below.
## Off screen it clamps to an ellipse 64 px inside the safe area and becomes an arrow. Fades to 30% within 3 m, and when
## the target is on screen within 6 m. Never sits inside the 120 px crosshair zone. A knocked-out teammate overrides the
## target with a revive marker (rule from section 4).

const CROSSHAIR_R: float = 120.0
const EDGE_INSET: float = 64.0

var layer: ScaledLayer
var _marker: Control
var _icon: TextureRect
var _arrow: TextureRect
var _dist: Label
var _kind: String = ""
var _pulsing: bool = false ## the lost-player rescue ladder is pulsing the marker
var _local: Player
var _objectives: Objectives
## Demo hook (gallery): {target: Node3D, kind}
var demo_target: Node3D = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_marker = Control.new()
	_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marker.visible = false
	add_child(_marker)
	_icon = _tex(Vector2(56, 56))
	_arrow = _tex(Vector2(56, 56))
	_arrow.texture = Comic.icon("arrow")
	_dist = Comic.label(_marker, "", &"HudDistance")
	_dist.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dist.custom_minimum_size = Vector2(120, 0)


func _tex(sz: Vector2) -> TextureRect:
	var t: TextureRect = TextureRect.new()
	t.custom_minimum_size = sz
	t.size = sz
	t.pivot_offset = sz * 0.5
	t.position = -sz * 0.5
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marker.add_child(t)
	return t


## What to point at and how it looks: {"node": Node3D, "kind": "goal" | "revive"} or {} for nothing.
func pick_target() -> Dictionary:
	if _local == null or not is_instance_valid(_local):
		_local = PromptHud.find_local_player(get_tree())
	if _local != null and _local.knocked_out: # you are down: point at the nearest standing teammate
		var best: Player = null
		var best_d: float = INF
		for n: Node in get_tree().get_nodes_in_group(&"players"):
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
		for n: Node in get_tree().get_nodes_in_group(&"players"):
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


func _process(_delta: float) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	var pick: Dictionary = pick_target()
	if cam == null or pick.is_empty() or _local == null or (pick["node"] as Node3D).get_tree() == null:
		_marker.visible = false
		return
	var tgt: Node3D = pick["node"]
	var kind: String = pick["kind"]
	if kind != _kind:
		_kind = kind
		_icon.texture = Comic.icon("revive" if kind == "revive" else ("player" if kind == "mate" else "diamond"))
		_arrow.modulate = Comic.GREEN if kind != "goal" else Color.WHITE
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
		_arrow.rotation = d.angle() - PI
	else:
		var off: Vector2 = pos - c
		if off.length() < CROSSHAIR_R: # keep clear of the crosshair zone
			off = off.normalized() * CROSSHAIR_R if off.length() > 0.5 else Vector2(0, -CROSSHAIR_R)
			pos = c + off
	_icon.visible = on_screen
	_arrow.visible = not on_screen
	_marker.position = pos
	_dist.text = "%d m" % roundi(dist)
	if _objectives != null and is_instance_valid(_objectives):
		if kind == "goal" and _objectives.primary_note != "":
			_dist.text += "\n" + _objectives.primary_note
		if _objectives.rescue_tier >= 1 and kind == "goal":
			_pulsing = true
			_marker.scale = Vector2.ONE * (1.0 + 0.18 * sin(Time.get_ticks_msec() * 0.008))
		elif _pulsing:
			_pulsing = false
			_marker.scale = Vector2.ONE
	_dist.position = Vector2(-60, 26)
	var a: float = 1.0
	if dist < 3.0 or (on_screen and dist < 6.0 and kind == "goal"):
		a = 0.3
	if not _marker.visible:
		_marker.visible = true
		Comic.pop_in(_marker)
	else:
		_marker.modulate.a = a
