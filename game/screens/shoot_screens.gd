extends Node
## Captures PNGs of each end screen: mid-animation + final. Needs a renderer (no --headless):
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path game --rendering-driver opengl3 --resolution 1600x900 res://screens/shoot_screens.tscn -- --out=/tmp/screen_shots
## Options: --size=1920x1080  --only=busted|victory|newspaper  --players=1..4  --variants  (also shoot collapse/loss, 1-3 players and levels 2-3)
##          --scales  (final frame of every screen at 1280x720, 1920x1080 and 2560x1440)

const SCREENS: Dictionary = {
	"busted": {"scene": "res://screens/busted_screen.tscn", "mid": 1.99, "won": false},
	"victory": {"scene": "res://screens/victory_screen.tscn", "mid": 1.5, "won": true},
	"newspaper": {"scene": "res://screens/newspaper_debrief.tscn", "mid": 0.55, "won": true},
}

var out_dir: String = "user://screen_shots"
var shot_size: Vector2i = Vector2i(1600, 900)
var only: String = ""
var players: int = 4
var variants: bool = false
var scales: bool = false
var photos: bool = false


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.trim_prefix("--out=")
		elif a.begins_with("--size="):
			var p: PackedStringArray = a.trim_prefix("--size=").split("x")
			shot_size = Vector2i(int(p[0]), int(p[1]))
		elif a.begins_with("--only="):
			only = a.trim_prefix("--only=")
		elif a.begins_with("--players="):
			players = clampi(int(a.trim_prefix("--players=")), 1, 4)
		elif a == "--variants":
			variants = true
		elif a == "--scales":
			scales = true
		elif a == "--photos":
			photos = true
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _run() -> void:
	if photos:
		await _shoot_photos()
		get_tree().quit(0)
		return
	for key: String in SCREENS:
		if only != "" and only != key:
			continue
		var cfg: Dictionary = SCREENS[key]
		var won: bool = cfg["won"]
		await _shoot(key, cfg, RunSummary.demo(won, players, 1, "caught"), shot_size, "", true)
		if variants:
			if key == "busted":
				await _shoot(key, cfg, RunSummary.demo(false, 4, 2, "collapse"), shot_size, "_collapse", false)
				await _shoot(key, cfg, RunSummary.demo(false, 2, 1, "caught"), shot_size, "_2p", false)
				await _shoot(key, cfg, RunSummary.demo(false, 1, 3, "caught"), shot_size, "_1p", false)
			else:
				await _shoot(key, cfg, RunSummary.demo(true, 3, 2), shot_size, "_3p_l2", false)
				await _shoot(key, cfg, RunSummary.demo(true, 1, 3), shot_size, "_1p_l3", false)
			if key == "newspaper":
				await _shoot(key, cfg, RunSummary.demo(false, 4, 1, "caught"), shot_size, "_lost", false)
				await _shoot(key, cfg, RunSummary.demo(false, 4, 3, "collapse"), shot_size, "_collapse", false)
		if scales:
			for sz: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
				await _shoot(key, cfg, RunSummary.demo(won, players, 1, "caught"), sz, "_%dx%d" % [sz.x, sz.y], false)
	print("shoot_screens done -> ", out_dir)
	get_tree().quit(0)


func _shoot(key: String, cfg: Dictionary, s: RunSummary, sz: Vector2i, suffix: String, with_mid: bool) -> void:
	var vp: SubViewport = SubViewport.new()
	vp.size = sz
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var scr: Control = (load(cfg["scene"]) as PackedScene).instantiate() as Control
	vp.add_child(scr)
	for i: int in 3:
		await get_tree().process_frame
	scr.call("show_summary", s)
	if with_mid:
		var t0: int = Time.get_ticks_msec()
		while (Time.get_ticks_msec() - t0) / 1000.0 < float(cfg["mid"]):
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		_save(vp, "%s_mid%s" % [key, suffix])
	scr.call("skip_to_end")
	var t1: int = Time.get_ticks_msec()
	while (Time.get_ticks_msec() - t1) < 1600:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	_save(vp, "%s%s" % [key, suffix])
	vp.queue_free()
	await get_tree().process_frame


func _save(vp: SubViewport, name: String) -> void:
	var img: Image = vp.get_texture().get_image()
	var path: String = "%s/%s.png" % [out_dir, name]
	img.save_png(path)
	print("shot ", path, " ", img.get_size())


## Debug: the raw (un-halftoned) press photo for each outcome.
func _shoot_photos() -> void:
	var cases: Array = [["win", RunSummary.demo(true, 4, 1)], ["caught", RunSummary.demo(false, 4, 1, "caught")], ["collapse", RunSummary.demo(false, 4, 3, "collapse")]]
	for c: Array in cases:
		var vp: SubViewport = SubViewport.new()
		vp.size = Vector2i(848, 424)
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(vp)
		var art: HeistPhoto = HeistPhoto.new()
		art.size = Vector2(vp.size)
		vp.add_child(art)
		art.setup(c[1])
		for i: int in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		_save(vp, "photo_" + String(c[0]))
		vp.queue_free()
