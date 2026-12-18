extends SceneTree
## Stealth interactables (barricade state machine, fuse box, flagstones containment, step) and the EventBanner queue timing.
## Run: godot --headless --path game -s res://tests/test_stealth_interactables.gd

var failures: int = 0


func check(ok: bool, msg: String) -> void:
	if ok:
		print("PASS: ", msg)
	else:
		failures += 1
		print("FAIL: ", msg)


func _initialize() -> void:
	await process_frame
	# Banner timing
	check(is_equal_approx(EventBanner.hold_time("Short"), 2.5), "short line holds the 2.5 s minimum")
	var long_text: String = "x".repeat(60)
	check(is_equal_approx(EventBanner.hold_time(long_text), 3.6), "60 chars hold 3.6 s")
	check(is_equal_approx(EventBanner.alpha_at(0.15, 2.5), 0.5), "half faded in at 0.15 s")
	check(is_equal_approx(EventBanner.alpha_at(1.0, 2.5), 1.0), "fully visible mid hold")
	check(EventBanner.alpha_at(2.5 + 0.6, 2.5) < 0.01, "gone at the end of the fade out")
	check(is_equal_approx(EventBanner.alpha_at(50.0, 2.5, true), 1.0), "held line never fades out")
	var b: EventBanner = EventBanner.new()
	b.enqueue("one")
	b.enqueue("two", true)
	b.enqueue("three")
	b.enqueue("   ")
	check(b.queued_count() == 3, "blank lines are ignored")
	b.tick(0.1)
	check(b.current_text() == "one" and b.queued_count() == 2, "one line at a time, FIFO")
	var t: float = 0.1
	while b.current_text() == "one" and t < 10.0:
		b.tick(0.1)
		t += 0.1
	check(t > 3.0 and t < 3.4, "line one lasted hold 2.5 + 2 fades (%.1f s)" % t)
	b.tick(0.1)
	check(b.current_text() == "two", "next line shows after the first ends")
	for i: int in 200:
		b.tick(0.1)
	check(b.current_text() == "two" and b.queued_count() == 1, "held line stays, queue waits behind it")
	b.clear()
	for i: int in 20:
		b.tick(0.1)
	check(b.current_text() == "three", "clear() releases the held line")
	b.free()

	# Barricade state machine
	var bar: ElementInteractable = ElementInteractable.make(&"barricade", "B")
	check(bar.size == Vector3(3, 2, 0.3) and bar.needs_element == &"ember", "barricade 3x2x0.3, needs ember")
	check(bar.apply_hit(&"stone", &"bolt") == &"" and bar.state == ElementInteractable.State.INTACT, "stone bolt does nothing")
	check(bar.apply_hit(&"ember", &"wall") == &"smoulder" and bar.state == ElementInteractable.State.SMOULDER, "flame wall starts smouldering")
	check(bar.apply_hit(&"ember", &"wall") == &"", "second wall tick does not restart it")
	check(not bar.advance(7.9) and bar.state == ElementInteractable.State.SMOULDER, "still smouldering at 7.9 s")
	check(bar.advance(0.2) and bar.state == ElementInteractable.State.GONE, "burned through at 8 s")
	check(not bar.advance(1.0) and bar.apply_hit(&"ember", &"bolt") == &"", "gone stays gone")
	var bar2: ElementInteractable = ElementInteractable.make(&"barricade", "B2")
	check(bar2.apply_hit(&"ember", &"bolt") == &"burn_instant" and bar2.state == ElementInteractable.State.GONE, "bolt burns it at once")
	var bar3: ElementInteractable = ElementInteractable.make(&"barricade", "B3")
	bar3.apply_hit(&"ember", &"wall")
	check(bar3.apply_hit(&"ember", &"flare") == &"burn_instant" and bar3.state == ElementInteractable.State.GONE, "flare finishes a smouldering one")
	bar3.advance(1.0)
	check(bar3.state == ElementInteractable.State.GONE, "no timer after instant burn")

	# Fuse box
	var fuse: ElementInteractable = ElementInteractable.make(&"fuse_box", "F")
	check(fuse.apply_hit(&"ember", &"wall") == &"" and fuse.state == ElementInteractable.State.INTACT, "flame wall does not blow a fuse box")
	check(fuse.apply_hit(&"stone", &"bolt") == &"blackout", "any bolt blacks out")
	check(fuse.apply_hit(&"ember", &"flare") == &"", "only once")

	# Containment
	var c: Vector3 = Vector3(45, 0, 10)
	var sz: Vector3 = Vector3(4, 0.05, 4)
	check(ElementInteractable.contains_xz(c, sz, Vector3(46.9, 0.6, 8.1)), "inside near the corner")
	check(not ElementInteractable.contains_xz(c, sz, Vector3(47.1, 0.6, 10)), "outside by 10 cm")
	check(ElementInteractable.contains_xz(c, sz, Vector3(45, 3, 10)), "height is ignored")
	var xf: Transform3D = Transform3D(Basis(), Vector3(0, 1, 0))
	check(ElementInteractable.point_near_box(xf, Vector3(1.5, 1, 0.15), Vector3(0, 1, 0.4), 0.35), "bolt surface point counts as a hit")
	check(not ElementInteractable.point_near_box(xf, Vector3(1.5, 1, 0.15), Vector3(0, 1, 0.8), 0.35), "far point does not")

	# Step on flagstones (in tree)
	var patch: ElementInteractable = ElementInteractable.make(&"flagstones", "P")
	patch.position = c
	root.add_child(patch)
	var on_patch: StaticBody3D = StaticBody3D.new()
	root.add_child(on_patch)
	on_patch.position = Vector3(45, 0.6, 10)
	var off_patch: StaticBody3D = StaticBody3D.new()
	root.add_child(off_patch)
	off_patch.position = Vector3(60, 0.6, 10)
	await process_frame
	check(ElementInteractable.on_bulwark_spawned(on_patch), "Bulwark on the patch gets a step")
	check(on_patch.get_node_or_null("FlagstoneStep") != null, "step is a child, so both despawn together")
	check(not ElementInteractable.on_bulwark_spawned(off_patch) and off_patch.get_child_count() == 0, "Bulwark off the patch gets none")
	var step: StaticBody3D = ElementInteractable.make_step(Vector3(4, 1.2, 0.6))
	check(is_equal_approx(step.position.y + 0.6, 0.5) and step.position.z > 0.3, "step: 1 m high on the floor, on the player side")
	step.free()
	for n: Node in [bar, bar2, bar3, fuse, patch, on_patch, off_patch]:
		n.free()
	print("stealth interactables: ", "OK" if failures == 0 else "%d FAILED" % failures)
	quit(1 if failures > 0 else 0)
