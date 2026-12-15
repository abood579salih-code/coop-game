extends SceneTree
## The credits screen must carry the attribution line CC BY 4.0 requires, exactly as assets/audio/CREDITS.md writes it,
## and name both fonts (OFL). Needs no autoloads.


func _initialize() -> void:
	var failures: int = 0
	var text: String = FileAccess.get_file_as_string("res://assets/audio/CREDITS.md")
	var required: String = ""
	var after_heading: bool = false
	for line: String in text.split("\n"):
		if line.begins_with("## Required in-game credit line"):
			after_heading = true
		elif after_heading and line.begins_with("> "):
			required = line.substr(2).strip_edges()
			break
	if required.is_empty():
		failures += 1
		print("  FAIL: no required credit line found in assets/audio/CREDITS.md")
	var lines: Array[String] = Credits.lines()
	if not lines.has(required):
		failures += 1
		print("  FAIL: Credits does not show the required line exactly:\n    ", required)
	var all: String = "\n".join(lines)
	for need: String in ["Bangers", "Nunito", "Kenney", "CC BY 4.0"]:
		if not all.contains(need):
			failures += 1
			print("  FAIL: credits miss ", need)
	var c: Credits = Credits.new()
	root.add_child(c)
	await process_frame
	if c.find_children("*", "Label", true, false).size() < lines.size():
		failures += 1
		print("  FAIL: credits screen did not build a label per line")
	print("PASS test_credits" if failures == 0 else "FAIL test_credits (%d)" % failures)
	quit(1 if failures > 0 else 0)
