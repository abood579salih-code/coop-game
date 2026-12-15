extends SceneTree
## Display jar + villain pets (game/jar). The assertions live in res://jar/jar_selftest.gd; it is loaded at runtime so it can
## use classes that need the autoloads (Net, Game, Log).


func _initialize() -> void:
	await process_frame
	var body: Node = (load("res://jar/jar_selftest.gd") as GDScript).new()
	root.add_child(body)
	body.finished.connect(_on_finished)
	body.call("run")


func _on_finished(failures: int) -> void:
	print("PASS test_jar" if failures == 0 else "FAIL test_jar (%d)" % failures)
	quit(1 if failures > 0 else 0)
