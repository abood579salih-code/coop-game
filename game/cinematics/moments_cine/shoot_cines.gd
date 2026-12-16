extends Node
## preview.tscn: plays the five signature cinematics back to back (stand-alone stages), or shoots stills of them.
##
## Watch:   godot --path game res://cinematics/moments_cine/preview.tscn        (1-5 jump, Space/Enter skip, Esc quit)
## Shoot:   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1600x900x24" godot --path game \
##            --rendering-driver vulkan --audio-driver Dummy --resolution 1600x900 res://cinematics/moments_cine/preview.tscn \
##            -- --out=/tmp/cine --quality=medium      (medium keeps software Vulkan fast; --out must be absolute)
##          optional: --only=van_arrival,vault_reveal   --times=1.2,3.4 (overrides the still times of the --only list)
## Stills are deterministic: a cinematic is a function of its clock, so the shooter seeks to each time (stepping the
## last few frames so one-shot events fire in order) and grabs the frame. No wall-clock time is involved.

const DIR: String = "res://cinematics/moments_cine/"
const CINES: Array[Array] = [
	["van_arrival", [1.2, 3.3, 5.7, 7.2]],
	["vault_reveal", [1.3, 3.2, 4.45, 6.7]],
	["collapse_cine", [0.9, 2.5, 3.6, 4.9]],
	["escape_cine", [1.3, 2.4, 4.5, 7.3]],
	["highfive_fusion_cine", [0.84, 1.1, 1.3, 2.6]],
]

var _out: String = ""
var _only: PackedStringArray = PackedStringArray()
var _times: Array = []
var _cine: CineMoment
var _index: int = -1
var _label: Label


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--only="):
			_only = a.substr(7).split(",")
		elif a.begins_with("--times="):
			for s: String in a.substr(8).split(","):
				_times.append(s.to_float())
	if _out != "":
		_shoot.call_deferred()
		return
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	_label = Label.new()
	_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_label.position.y -= 110.0
	_label.add_theme_font_size_override("font_size", 54)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layer.add_child(_label)
	_next()


func _load(cine_name: String) -> CineMoment:
	var c: CineMoment = (load(DIR + cine_name + ".tscn") as PackedScene).instantiate() as CineMoment
	add_child(c)
	return c


# ---------------------------------------------------------------- watch
func _next(index: int = -1) -> void:
	if is_instance_valid(_cine):
		_cine.queue_free()
	_index = (_index + 1) % CINES.size() if index < 0 else index
	_label.text = ""
	_cine = _load(CINES[_index][0])
	_cine.caption.connect(func(text: String) -> void: _label.text = text)
	_cine.finished.connect(func() -> void: get_tree().create_timer(0.6).timeout.connect(_next.bind(-1)), CONNECT_ONE_SHOT)
	_cine.skippable = false
	_cine.hide_on_finish = false
	_cine.play()


func _unhandled_key_input(event: InputEvent) -> void:
	var k: InputEventKey = event as InputEventKey
	if _out != "" or k == null or not k.pressed or k.echo:
		return
	if k.keycode == KEY_ESCAPE:
		get_tree().quit()
	elif k.keycode >= KEY_1 and k.keycode <= KEY_5:
		_next(k.keycode - KEY_1)
	elif k.keycode == KEY_SPACE or k.keycode == KEY_ENTER:
		_next()


# ---------------------------------------------------------------- shoot
func _shoot() -> void:
	DirAccess.make_dir_recursive_absolute(_out)
	print("shoot_cines: writing to ", _out, " viewport ", get_viewport().get_visible_rect().size)
	for entry: Array in CINES:
		var cine_name: String = entry[0]
		if not _only.is_empty() and not _only.has(cine_name):
			continue
		var times: Array = entry[1] if _times.is_empty() or _only.is_empty() else _times
		var c: CineMoment = _load(cine_name)
		c.caption.connect(func(text: String) -> void: print("caption ", cine_name, " \"", text, "\" at t=", snappedf(c.clock, 0.01)))
		c.prepare()
		await get_tree().process_frame
		var n: int = 0
		for t: float in times:
			n += 1
			# walk up to the frame in small steps: events fire in order and anything frame-driven settles
			var from: float = c.clock
			var steps: int = clampi(int(ceil((t - from) / 0.1)), 3, 60)
			for s: int in steps:
				c.seek(lerpf(from, t, float(s + 1) / float(steps)))
				if s >= steps - 3:
					await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var img: Image = get_viewport().get_texture().get_image()
			var path: String = "%s/%s_%d_t%.2f.png" % [_out, cine_name, n, t]
			img.save_png(path)
			print("shot ", path, " ", img.get_size())
		c.queue_free()
		await get_tree().process_frame
	print("shoot_cines: done")
	get_tree().quit()
