class_name GuardEyes
extends Control
## Suspicion feedback (UX_DIRECTION 3.5): an eye over each guard that is getting suspicious, filling red with how close it is to
## spotting you, and a red wedge on the screen edge pointing at the most suspicious guard that is off screen.
## Reads guards from the group `guard_agents` and the optional properties `suspicion_view` (0..1) and `state_view` (0 calm .. 2 chase)
## that GuardAgent.set_guard_state() stores. No guards or no values: draws nothing.

var layer: ScaledLayer
var _eye_icon: Texture2D
var _guards: Array[Node3D] = []
var _poll: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_eye_icon = Comic.icon("eye")


func _process(delta: float) -> void:
	_poll -= delta
	if _poll <= 0.0:
		_poll = 0.5
		_guards.clear()
		for n: Node in get_tree().get_nodes_in_group(&"guard_agents"):
			if n is Node3D:
				_guards.append(n as Node3D)
	queue_redraw()


func _draw() -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	var k: float = layer.k if layer != null else 1.0
	var c: Vector2 = size * 0.5
	var safe: Rect2 = HudSettings.safe_rect(size)
	var worst: Node3D = null
	var worst_v: float = 0.0
	for g: Node3D in _guards:
		if not is_instance_valid(g):
			continue
		var v: float = float(g.get("suspicion_view")) if g.get("suspicion_view") != null else 0.0
		if v <= 0.02:
			continue
		var head: Vector3 = g.global_position + Vector3.UP * 2.5
		var behind: bool = cam.is_position_behind(head)
		var sp: Vector2 = cam.unproject_position(head) / k
		if not behind and safe.has_point(sp):
			_draw_eye(sp, v)
		elif v > worst_v:
			worst_v = v
			worst = g
	if worst != null:
		var head2: Vector3 = worst.global_position + Vector3.UP * 2.5
		var d: Vector2 = cam.unproject_position(head2) / k - c
		if cam.is_position_behind(head2):
			d = -d
		if d.length() < 1.0:
			d = Vector2.DOWN
		var rx: float = safe.size.x * 0.5
		var ry: float = safe.size.y * 0.5
		var p: Vector2 = c + d * (1.0 / sqrt(pow(d.x / rx, 2.0) + pow(d.y / ry, 2.0)))
		var dir: Vector2 = d.normalized()
		var perp: Vector2 = Vector2(-dir.y, dir.x)
		var pts: PackedVector2Array = PackedVector2Array([p + dir * 26.0, p - dir * 18.0 + perp * 30.0, p - dir * 18.0 - perp * 30.0])
		draw_colored_polygon(pts, Comic.INK)
		var inner: PackedVector2Array = PackedVector2Array([p + dir * 14.0, p - dir * 12.0 + perp * 20.0, p - dir * 12.0 - perp * 20.0])
		draw_colored_polygon(inner, Comic.RED)


func _draw_eye(at: Vector2, fill: float) -> void:
	var s: float = 56.0
	var r: Rect2 = Rect2(at - Vector2(s, s) * 0.5, Vector2(s, s))
	draw_circle(at + Vector2(3, 3), s * 0.55, Comic.INK)
	draw_circle(at, s * 0.55, Comic.INK)
	draw_circle(at, s * 0.55 - 4.0, Color("fff4d6"))
	draw_arc(at, s * 0.55 - 2.0, -PI * 0.5, -PI * 0.5 + TAU * clampf(fill, 0.0, 1.0), 32, Comic.RED, 5.0)
	if _eye_icon != null:
		draw_texture_rect(_eye_icon, r.grow(-8.0), false, Color(1, 1, 1, 0.55 + 0.45 * fill))
