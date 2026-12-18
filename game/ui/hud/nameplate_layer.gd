class_name NameplateLayer
extends Control
## World nameplates in screen space (UX_DIRECTION 3.7): a small ink plate in the crew colour (T_LABEL), never over your own head, faded beyond 25 m, hidden behind
## walls, except a knocked-out or pinging mate who shows through walls at 50% with a revive icon. Replaces the Player's own
## Label3D (hidden here) so the own-player nameplate is gone.

const FADE_FROM: float = 18.0
const FADE_TO: float = 25.0

var layer: ScaledLayer
var _plates: Dictionary = {} ## Player -> {box, label, icon}
## Demo: list of {pos: Vector3, name, color, ko}
var demo: Array = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _process(_delta: float) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	var me: Player = PromptHud.find_local_player(get_tree())
	var seen: Dictionary = {}
	if cam != null:
		for n: Node in _cached_players():
			if not is_instance_valid(n):
				continue
			var p: Player = n as Player
			if p == null or not p.is_inside_tree():
				continue
			_hide_label3d(p)
			if p == me:
				continue
			seen[p] = true
			_update_plate(cam, me, p)
	for p: Variant in _plates.keys():
		if not seen.has(p) or not is_instance_valid(p):
			(_plates[p]["box"] as Control).queue_free()
			_plates.erase(p)


## Cached "players" group (refreshed at most every 0.25 s; entries may have been freed since, so callers skip invalid ones).
var _pl_cache: Array[Node] = []
var _pl_at_msec: int = -1000


func _cached_players() -> Array[Node]:
	var now: int = Time.get_ticks_msec()
	if now - _pl_at_msec >= 250 or _pl_cache.is_empty():
		_pl_cache = get_tree().get_nodes_in_group(&"players")
		_pl_at_msec = now
	return _pl_cache


func _hide_label3d(p: Player) -> void:
	var l: Label3D = p.get("_label") as Label3D
	if l != null and l.visible:
		l.visible = false


func _update_plate(cam: Camera3D, me: Player, p: Player) -> void:
	if not _plates.has(p):
		_plates[p] = _make_plate()
	var plate: Dictionary = _plates[p]
	var box: Control = plate["box"]
	var head: Vector3 = p.global_position + Vector3.UP * (2.25 * maxf(p.body_scale, 0.5))
	var dist: float = cam.global_position.distance_to(head)
	var ko: bool = p.knocked_out
	var pinging: bool = bool(p.get_meta(&"pinging", false))
	var behind: bool = cam.is_position_behind(head)
	var a: float = 1.0 - clampf((dist - FADE_FROM) / (FADE_TO - FADE_FROM), 0.0, 1.0)
	var hidden_by_wall: bool = not behind and _occluded(cam, head, p, me)
	if hidden_by_wall:
		a = 0.5 if (ko or pinging) else 0.0
	if behind or a <= 0.01:
		box.visible = false
		return
	box.visible = true
	box.modulate.a = a
	var k: float = layer.k if layer != null else 1.0
	(plate["label"] as Label).text = p.display_name.to_upper()
	var col: Color = Mats.PALETTE[Mats.PLAYER_COLORS[p.color_index % Mats.PLAYER_COLORS.size()]]
	if plate["color"] != col:
		plate["color"] = col
		(Comic.plate_face(box).get_theme_stylebox(&"panel") as StyleBoxFlat).border_color = col
		Comic.plate_set_accent(box, col)
	(plate["icon"] as Control).visible = ko
	box.size = Vector2.ZERO
	box.position = cam.unproject_position(head) / k - Vector2(box.size.x * 0.5, box.size.y)


func _occluded(cam: Camera3D, head: Vector3, p: Player, me: Player) -> bool:
	var space: PhysicsDirectSpaceState3D = cam.get_world_3d().direct_space_state
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(cam.global_position, head, 1)
	q.exclude = [p.get_rid()] + ([me.get_rid()] if me != null else [])
	return not space.intersect_ray(q).is_empty()


func _make_plate() -> Dictionary:
	var box: Control = Comic.plate(&"PlateInk", Comic.CREAM)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var c: MarginContainer = Comic.plate_content(box)
	c.add_theme_constant_override(&"margin_left", 18)
	c.add_theme_constant_override(&"margin_top", 2)
	c.add_theme_constant_override(&"margin_right", 14)
	c.add_theme_constant_override(&"margin_bottom", 4)
	var h: HBoxContainer = HBoxContainer.new()
	h.add_theme_constant_override(&"separation", 6)
	c.add_child(h)
	var icon: TextureRect = TextureRect.new()
	icon.texture = Comic.icon("revive")
	icon.custom_minimum_size = Vector2(26, 26)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.visible = false
	h.add_child(icon)
	var l: Label = Comic.label(h, "", &"TLabel")
	add_child(box)
	return {"box": box, "label": l, "icon": icon, "color": Color(0, 0, 0, 0)}
