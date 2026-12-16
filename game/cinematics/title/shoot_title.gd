extends Node
## Captures PNG frames of the title sequence. Run (see README):
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path game --rendering-driver opengl3 --resolution 1600x900 \
##     res://cinematics/title/shoot_title.tscn -- --out=/tmp/title_shots
## Times are measured in scene time (accumulated, time-scaled delta), so slow software rendering still gets the right frames.

const SHOTS: Array[Array] = [
	[0.45, "01_t0.4_first_letter"], [1.1, "02_t1.0_letters"], [1.95, "03_t1.9_word_done"],
	[2.6, "04_t2.6_mask_snaps"], [3.1, "05_t3.1_tagline_stamp"], [4.6, "06_idle"], [-1.0, "07_menu"],
]

var _out: String = "user://title_shots"
var _title: TitleScreen
var _clock: float = 0.0
var _i: int = 0
var _busy: bool = false
var _menu_clock: float = -1.0


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(_out)
	_title = (load("res://cinematics/title/title_screen.tscn") as PackedScene).instantiate() as TitleScreen
	add_child(_title)
	print("shoot_title: writing to ", _out, " viewport ", get_viewport().get_visible_rect().size)


func _process(delta: float) -> void:
	_clock += delta
	if _busy or _i >= SHOTS.size():
		return
	var at: float = SHOTS[_i][0]
	if at < 0.0:
		# menu: enter from idle, then wait 1.2 s
		if _menu_clock < 0.0:
			_title.enter_menu()
			_menu_clock = 0.0
		_menu_clock += delta
		if _menu_clock < 1.3:
			return
	elif _clock < at:
		return
	_busy = true
	_capture(SHOTS[_i][1])


func _capture(label: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	var path: String = "%s/%s.png" % [_out, label]
	img.save_png(path)
	print("shot ", path, " ", img.get_size(), " at t=", snappedf(_clock, 0.01))
	_i += 1
	_busy = false
	if _i >= SHOTS.size():
		get_tree().quit()
