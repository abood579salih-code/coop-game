extends Node
## Offline preview: plays any ending with a fake crew, fake history and generated "photos". No network, no save file.
##   godot --path game res://campaign/ending_preview.tscn -- --ending=big_shush      (cake, big_shush, thank_you, standing_ovation)
## Screenshots (needs a renderer): xvfb-run -a -s "-screen 0 1280x720x24" godot --path game --rendering-driver opengl3 \
##   --resolution 1280x720 res://campaign/ending_preview.tscn -- --ending=cake --shots=/abs/dir --pick=0,5,7

const CREW: Array[String] = ["Mabel", "Dexter", "Priya", "Bartholomew"]
const VILLAINS: Array[String] = ["collector", "gardener", "count_mirror", "madame_minute", "leviathan"]
const HEADLINES: Array[String] = [
	"CAPERS SWIPE SNOW GLOBE FROM UNDER COLLECTOR'S NOSE", "GARDEN PARTY CRASHED, HEDGE 'DEEPLY HURT'",
	"MIRROR MAYHEM: WHICH ONE WAS THE REAL DEXTER?", "LATE FOR EVERYTHING, ON TIME FOR THE HEIST",
	"LEVIATHAN'S LAIR LEAVES TOWN, GERALD YAWNS",
]

var _cards: EndingCards


func _ready() -> void:
	var ending: String = "cake"
	var shots: String = ""
	var pick: Array[int] = []
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--ending="):
			ending = a.trim_prefix("--ending=")
		elif a.begins_with("--shots="):
			shots = a.trim_prefix("--shots=")
		elif a.begins_with("--pick="):
			for n: String in a.trim_prefix("--pick=").split(",", false):
				pick.append(int(n))
	var profile: Dictionary = fake_profile()
	var cards: Array[Dictionary] = EndingSequence.cards(ending, profile, CREW)
	print("ending ", ending, ": ", cards.size(), " cards")
	_cards = EndingCards.new()
	add_child(_cards)
	_cards.music_cue.connect(func(id: String) -> void:
		print("  music cue: ", id)
		var ad: AudioDirector = AudioDirector.get_instance()
		if ad != null:
			ad.play_cue(id))
	_cards.finished.connect(_on_finished)
	if shots != "":
		_cards.auto_advance = false
		_cards.play(cards)
		_shoot(shots, ending, pick)
	else:
		_cards.play(cards)


func _on_finished() -> void:
	print("ending preview finished")
	if not OS.get_cmdline_user_args().is_empty():
		get_tree().quit()


func _shoot(dir: String, ending: String, pick: Array[int]) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	for i: int in pick:
		_cards.show_card(i)
		await get_tree().create_timer(0.8).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(dir.path_join("%s_%02d.png" % [ending, i]))
	get_tree().quit()


## A crew with five heists, a photo each (drawn here, saved under user://), and matching front pages.
static func fake_profile() -> Dictionary:
	var p: Dictionary = MetaProfile.fresh(1_765_000_000)
	p["crew_name"] = "The Marigold Mob"
	p["runs_played"] = 6
	p["runs_won"] = 5
	for n: String in CREW:
		p["crew"][n] = {"first_unix": 1_765_000_000, "last_unix": 1_766_000_000, "runs": 6, "visits": 6, "stats": {}}
	DirAccess.make_dir_recursive_absolute("user://campaign_preview")
	for i: int in VILLAINS.size():
		var rid: String = "run_%d" % i
		var unix: int = 1_765_000_000 + i * 86400 * 3
		p["history"].append({"run_id": rid, "unix": unix, "level": "level_0%d" % (i + 1), "villain": VILLAINS[i], "won": true, "rank": "A", "fame": 500, "cash": 1000})
		p["pages"].append({"run_id": rid, "headline": HEADLINES[i], "crew": CREW, "unix": unix})
		var path: String = "user://campaign_preview/photo_%d.png" % i
		_draw_photo(i).save_png(path)
		p["photos"].append({"file": path, "thumb": path, "unix": unix, "level": "level_0%d" % (i + 1), "crew": CREW, "run_id": rid})
	return p


## A stand-in "game photo": sky gradient, a skyline, four coloured blobs for the crew.
static func _draw_photo(seed_i: int) -> Image:
	var w: int = 540
	var h: int = 320
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGB8)
	var top: Color = Color.from_hsv(fmod(0.58 + seed_i * 0.07, 1.0), 0.45, 0.85)
	var bottom: Color = Color.from_hsv(fmod(0.08 + seed_i * 0.07, 1.0), 0.35, 0.98)
	for y: int in h:
		var c: Color = top.lerp(bottom, float(y) / h)
		for x: int in w:
			img.set_pixel(x, y, c)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_i + 11
	var x: int = 0
	while x < w:
		var bw: int = rng.randi_range(40, 90)
		var bh: int = rng.randi_range(60, 170)
		img.fill_rect(Rect2i(x, h - 60 - bh, bw - 4, bh), Color("1b2a52"))
		x += bw
	img.fill_rect(Rect2i(0, h - 60, w, 60), Color("2a3a6a"))
	var cols: Array[Color] = [Color("e63946"), Color("f5b800"), Color("3b82f6"), Color("22c55e")]
	for i: int in 4:
		var cx: int = 150 + i * 80
		img.fill_rect(Rect2i(cx, h - 120, 44, 70), cols[i])
		img.fill_rect(Rect2i(cx + 6, h - 148, 32, 32), Color("f1c7a0"))
	return img
