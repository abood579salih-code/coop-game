extends Node
## Offline preview of the Villain Journal + toast with a fake case file.
## Run: godot --path game res://traits/journal_preview.tscn   (J toggles the journal; 1/2/3 report fake clues; C confirm; R reset)
## Screenshots (needs a renderer): xvfb-run -a -s "-screen 0 1280x720x24" godot --path game --rendering-driver opengl3 --resolution 1280x720 res://traits/journal_preview.tscn -- --shots=/abs/dir

const NAMES: Dictionary = {1: "Mabel", 2: "Dexter", 3: "Priya", 4: "Bartholomew"}

var journal: JournalState
var ui: VillainJournalUI
var toast: TraitToast


func _ready() -> void:
	journal = JournalState.new()
	journal.name = "JournalState"
	add_child(journal)
	ui = VillainJournalUI.new()
	ui.name_of = func(id: int) -> String: return NAMES.get(id, "P%d" % id)
	add_child(ui)
	toast = TraitToast.new()
	toast.name_of = ui.name_of
	add_child(toast)
	ui.bind(journal)
	toast.bind(journal)
	_reset()
	var hint: Label = Label.new()
	hint.text = "J journal | 1 mirrors | 2 hair on TV | 3 bowl+toy | C confirm Vain | R reset"
	hint.position = Vector2(16, 4)
	hint.add_theme_font_size_override("font_size", 12)
	hint.visible = OS.get_cmdline_user_args().is_empty()
	add_child(hint)
	var dir: String = ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			dir = a.trim_prefix("--shots=")
	if not dir.is_empty():
		_shoot(dir)


func _reset() -> void:
	var rolled: Array[StringName] = TraitRoller.roll(&"collector", 3, 1234)
	journal.setup(&"collector", rolled)
	print("preview traits: ", rolled)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match (event as InputEventKey).keycode:
			KEY_1: journal.report_clue(&"vain", &"mirrors", 1)
			KEY_2: journal.report_clue(&"vain", &"hair_tv", 2)
			KEY_3: journal.report_clue(&"pet_lover", &"bowl_toy", 3)
			KEY_C: journal.confirm_trait(&"vain")
			KEY_R: _reset()


func _snap(dir: String, file: String) -> void:
	await get_tree().create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join(file))


func _shoot(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	journal.setup(&"collector", [&"vain", &"pet_lover"] as Array[StringName])
	await get_tree().process_frame
	# 1: first clue arrives as a toast, journal still closed
	journal.report_clue(&"pet_lover", &"bowl_toy", 3)
	await _snap(dir, "traits_toast.png")
	# 2: journal open mid-deduction
	await get_tree().create_timer(3.0).timeout
	toast.visible = false
	journal.report_clue(&"vain", &"mirrors", 1)
	journal.mark_clue(&"insomniac", &"coffee_mugs", 2)
	journal.rule_out(&"paranoid")
	journal.rule_out(&"show_off")
	ui.set_open(true)
	await _snap(dir, "traits_journal_deducing.png")
	# 3: confirmed stamp
	journal.report_clue(&"vain", &"hair_tv", 2)
	journal.confirm_trait(&"vain")
	journal.reveal_free(&"pet_lover")
	await _snap(dir, "traits_journal_confirmed.png")
	get_tree().quit()
