extends SceneTree
## HQ photo mode maths: file name format, 6 m free-camera radius, FOV 20-90, roll +-30, 8 poses, 5 filters, last-12 list,
## the filter shader compiles, and the stamp / headline defaults.

var _failures: int = 0


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failures += 1
		print("  FAIL: ", what)


func _initialize() -> void:
	# file name
	var dt: Dictionary = {"year": 2027, "month": 3, "day": 9, "hour": 7, "minute": 5, "second": 2}
	_check(PhotoMode.filename(dt) == "CAPERS_2027-03-09_070502.png", "filename format (got %s)" % PhotoMode.filename(dt))
	var re: RegEx = RegEx.new()
	re.compile("^CAPERS_\\d{4}-\\d{2}-\\d{2}_\\d{6}\\.png$")
	_check(re.search(PhotoMode.filename(Time.get_datetime_dict_from_system())) != null, "filename matches CAPERS_YYYY-MM-DD_HHMMSS.png")
	_check(PhotoMode.DIR == "user://photos", "photos go to user://photos")
	_check(PhotoMode.date_stamp_text(dt) == "09.03.2027", "stamp date text")

	# camera radius clamp (6 m)
	var c: Vector3 = Vector3(1, 1.4, 2)
	var inside: Vector3 = c + Vector3(3, 1, -2)
	_check(PhotoMode.clamp_position(c, inside) == inside, "a point inside 6 m is unchanged")
	var far: Vector3 = c + Vector3(30, 0, 40)
	var cl: Vector3 = PhotoMode.clamp_position(c, far)
	_check(absf(cl.distance_to(c) - 6.0) < 0.0001, "a far point is pulled to exactly 6 m (got %.4f)" % cl.distance_to(c))
	_check((cl - c).normalized().is_equal_approx((far - c).normalized()), "clamp keeps the direction")
	_check(absf(PhotoMode.clamp_position(c, c + Vector3(0, 7, 0)).y - (c.y + 6.0)) < 0.0001, "vertical clamp too")
	_check(PhotoMode.RADIUS == 6.0, "radius constant is 6")

	# FOV and roll
	_check(PhotoMode.clamp_fov(5.0) == 20.0 and PhotoMode.clamp_fov(200.0) == 90.0 and PhotoMode.clamp_fov(60.0) == 60.0, "FOV clamps to 20..90")
	_check(PhotoMode.clamp_roll(-80.0) == -30.0 and PhotoMode.clamp_roll(45.0) == 30.0 and PhotoMode.clamp_roll(12.5) == 12.5, "roll clamps to +-30")

	# poses and filters
	_check(PhotoMode.POSES.size() == 8, "8 poses")
	var names: Array = []
	for p: Dictionary in PhotoMode.POSES:
		names.append(p["name"])
	_check(names == ["Hero landing", "Arms crossed", "Peace sign", "Flex", "Point", "Shrug", "Salute", "Sit"], "pose names per the brief (got %s)" % str(names))
	_check(PhotoMode.pose_for_key(1)["name"] == "Hero landing" and PhotoMode.pose_for_key(8)["name"] == "Sit" and PhotoMode.pose_for_key(99)["name"] == "Sit", "pose_for_key clamps")
	_check(PhotoMode.FILTERS == ["None", "Newsprint", "Mugshot", "Instant", "Night Edition"], "5 filters")
	var sh: Shader = load("res://hq/photo_filter.gdshader") as Shader
	_check(sh != null and sh.code.contains("uniform int mode"), "filter shader loads")

	# last 12 pinned to the corkboard
	var list: Array = []
	for i: int in 15:
		list = PhotoMode.push_recent(list, "user://photos/p%02d.png" % i)
	_check(list.size() == 12 and list[0] == "user://photos/p14.png" and list[11] == "user://photos/p03.png", "keeps the newest 12 (got %d, first %s)" % [list.size(), list[0]])
	list = PhotoMode.push_recent(list, "user://photos/p05.png")
	_check(list.size() == 12 and list[0] == "user://photos/p05.png" and list.count("user://photos/p05.png") == 1, "re-pinning moves to front without duplicates")

	# directory scan returns newest first, capped at 12
	var dir: String = "user://test_hq_photos"
	DirAccess.make_dir_recursive_absolute(dir)
	for i: int in 14:
		var img: Image = Image.create(2, 2, false, Image.FORMAT_RGB8)
		img.save_png("%s/CAPERS_2027-01-%02d_120000.png" % [dir, i + 1])
	img_noise(dir)
	var scan: Array = PhotoMode.scan_recent(dir)
	_check(scan.size() == 12, "scan caps at 12 (got %d)" % scan.size())
	_check(scan.size() > 0 and String(scan[0]).ends_with("CAPERS_2027-01-14_120000.png"), "scan is newest first")
	_check(not String(scan[scan.size() - 1]).contains("notes"), "scan ignores other files")
	var da: DirAccess = DirAccess.open(dir)
	for f: String in da.get_files():
		da.remove(f)
	DirAccess.remove_absolute(dir)

	print("PASS test_hq_photo" if _failures == 0 else "FAIL test_hq_photo (%d)" % _failures)
	quit(1 if _failures > 0 else 0)


func img_noise(dir: String) -> void:
	var f: FileAccess = FileAccess.open(dir + "/notes.txt", FileAccess.WRITE)
	f.store_string("not a photo")
