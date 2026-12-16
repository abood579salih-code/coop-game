extends SceneTree
## Renders the four HQ preview shots (Press Hall, Trophy Vault, Morgue with the ledger open, Wardrobe). Needs a display:
##   xvfb-run -a godot --path game --rendering-driver opengl3 --resolution 1600x900 -s res://hq/tools/screenshot_hq.gd -- /abs/out/dir
## Uses the script-free greybox + HqBuilder (World needs autoloads), a demo profile with a few runs, and a plain night
## environment. Not part of the game; the real game gets lighting from LevelLighting.

const SCENE: String = "res://hq/hq_greybox.tscn"

var _out: String
var _cam: Camera3D
var _hq: Node3D


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else OS.get_user_data_dir()
	DirAccess.make_dir_recursive_absolute(_out)
	Meta.save_path = "user://hq_shots_profile.json"
	var prof: Dictionary = MetaProfile.fresh(1700000000)
	Meta.set_profile(prof)
	var heroes: Array = ["collector", "gardener", "the_mime", "leviathan", "count_mirror", "madame_minute"]
	for i: int in 6:
		var rep: Dictionary = RunReport.make(i % 4 != 3, heroes[i % heroes.size()], "level_01")
		rep["run_id"] = "demo%d" % i
		rep["ended_unix"] = 1700000000 + i * 86400
		rep["loot"] = ["gold_rubber_duck", "jumbo_pearl", "silver_spoon_set", "golden_toaster"].slice(0, 1 + i % 4)
		rep["score"] = 4000 + i * 700
		for n: String in ["Ann", "Bob", "Cy", "Di"]:
			RunReport.add_player(rep, n, {}, true)
		Meta.apply_run(Meta.profile(), rep, 1700000000 + i * 86400)
	Meta.profile()["fame"] = 900
	for id: String in ["hm_sticky_tires", "ip_tip_line"]:
		HqTree.buy(Meta.profile(), id)
	for id: String in Trophies.catalog().map(func(it: Dictionary) -> String: return it["id"]).slice(10, 14):
		Meta.profile()["trophies"][id] = {"count": 1, "first_unix": 1700200000, "crew": ["Ann", "Bob", "Cy", "Di"], "run_id": "d"}

	_hq = (load(SCENE) as PackedScene).instantiate() as Node3D
	root.add_child(_hq)
	var refs: Dictionary = HqBuilder.build(_hq)
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("0b1020")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("5a5566")
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = env
	_hq.add_child(we)
	var moon: DirectionalLight3D = DirectionalLight3D.new()
	moon.light_color = Color("8fa4d8")
	moon.light_energy = 0.35
	moon.rotation_degrees = Vector3(-50, 30, 0)
	_hq.add_child(moon)
	(refs["trophy_room"] as TrophyRoom).populate(Meta.trophy_room(), Meta.profile())
	(refs["scrapbook"] as Scrapbook).set_pages(Meta.scrapbook())
	(refs["scrapbook"] as Scrapbook).turn(-1)
	var st: Dictionary = HqState.from_profile(Meta.profile(), 1700000000)
	for b: String in refs["tubes"]:
		((refs["tubes"] as Dictionary)[b] as MeshInstance3D).material_override = HqMats.get_mat("tube_green" if bool(st["branches"].get(b, false)) else "tube_off")
	(refs["drying_line"] as DryingLine).set_page(st["newest_page"])
	(refs["delight"] as Delighters).set_pigeon_hat(st["newest_hat"])
	(refs["delight"] as Delighters).set_mugs(st["crew"])
	var hat: Dictionary = Cosmetics.item(String(Cosmetics.equipped(Meta.profile()).get("hat", "")))
	if not hat.is_empty():
		(refs["wardrobe_hat_anchor"] as Node3D).add_child(PartsModel.build(hat.get("parts", [])))
	(refs["vault_door"] as HqDoor).open = true
	_cam = Camera3D.new()
	_cam.far = 400.0
	_hq.add_child(_cam)
	_cam.make_current()
	for i: int in 30:
		await process_frame
	await _shot("press_hall", Vector3(6.4, 2.3, 4.5), Vector3(-2.5, 1.5, 0.3), 78.0)
	await _shot("trophy_vault", Vector3(8.2, 1.75, 2.6), Vector3(15.5, 1.0, -0.6), 78.0)
	await _shot("morgue_ledger", Vector3(-9.7, 1.65, 0.7), Vector3(-11.6, 1.05, -0.05), 52.0)
	await _shot("wardrobe", Vector3(-4.2, 1.75, -5.55), Vector3(-4.0, 1.1, -9.0), 88.0)
	quit(0)


func _shot(name: String, from: Vector3, at: Vector3, fov: float) -> void:
	_cam.fov = fov
	_cam.position = from
	_cam.look_at(at)
	for i: int in 20:
		await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = root.get_viewport().get_texture().get_image()
	img.save_png(_out.path_join(name + ".png"))
	print("shot ", name)
