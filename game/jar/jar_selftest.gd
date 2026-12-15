extends Node
## Test body for game/tests/test_jar.gd (a runtime-loaded Node, because SceneTree test scripts compile before the autoloads exist).
## Display jar + villain pets (game/jar): data, jarring, smash timing, revive returns control, pet movement and tricks,
## guards ignoring pets, and the real Player hook (knock_out -> jar, revive -> freed).

signal finished(failures: int)

var failures: int = 0
var _level: Node3D
var _jars: JarSystem
var _jarred_log: Array = []
var _freed_log: Array = []


func check(ok: bool, msg: String) -> void:
	if not ok:
		failures += 1
		print("  FAIL: ", msg)


func frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func run() -> void:
	await get_tree().process_frame
	_data()
	_make_level()
	await frames(2)
	await _jar_and_smash()
	await _revive_returns_control()
	await _pet_movement()
	await _tricks()
	_guards_ignore_pets()
	await _late_joiner()
	await _real_player()
	finished.emit(failures)


func _make_level() -> void:
	_level = Node3D.new()
	_level.name = "Level"
	get_tree().root.add_child(_level)
	var floor_body: StaticBody3D = StaticBody3D.new()
	floor_body.name = "Floor"
	var cs: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(80, 1, 80)
	cs.shape = box
	floor_body.add_child(cs)
	floor_body.position = Vector3(0, -0.5, 0)
	_level.add_child(floor_body)
	var wall: StaticBody3D = StaticBody3D.new()
	wall.name = "Wall"
	var wcs: CollisionShape3D = CollisionShape3D.new()
	var wbox: BoxShape3D = BoxShape3D.new()
	wbox.size = Vector3(1, 3, 10)
	wcs.shape = wbox
	wall.add_child(wcs)
	wall.position = Vector3(-14, 1.5, 0)
	_level.add_child(wall)
	var counter: StaticBody3D = StaticBody3D.new()
	counter.name = "Counter"
	var ccs: CollisionShape3D = CollisionShape3D.new()
	var cbox: BoxShape3D = BoxShape3D.new()
	cbox.size = Vector3(2, 0.7, 2)
	ccs.shape = cbox
	counter.add_child(ccs)
	counter.position = Vector3(20, 0.35, 0)
	_level.add_child(counter)
	var placed: JarStation = JarStation.new()
	placed.name = "Jar_A"
	placed.position = Vector3(5, 0, 5)
	_level.add_child(placed)
	_jars = JarSystem.new()
	_jars.local_presentation = false
	_jars.attach(_level)
	_jars.jarred.connect(func(p: int, pet: StringName) -> void: _jarred_log.append([p, pet]))
	_jars.freed.connect(func(p: int, by: int) -> void: _freed_log.append([p, by]))


func _data() -> void:
	var ids: Array[StringName] = JarData.pet_ids()
	check(ids.size() == 3 and ids.has(&"cat") and ids.has(&"goldfish") and ids.has(&"robot_vacuum"), "pets.json has cat, goldfish, robot_vacuum")
	check(JarData.pet_for_level("level_01") == &"cat", "Collector's level uses the cat")
	check(JarData.pet_for_level("level_02") == &"robot_vacuum", "level_02 (Madame Minute) uses the vacuum")
	check(JarData.pet_for_level("no_such_level") == &"cat", "unknown level falls back to the Collector's cat")
	var cat: Dictionary = JarData.pet_config(&"cat")
	var fish: Dictionary = JarData.pet_config(&"goldfish")
	var vac: Dictionary = JarData.pet_config(&"robot_vacuum")
	check(float(cat["speed"]) > float(vac["speed"]) and float(vac["speed"]) > float(fish["speed"]), "speed order: cat > vacuum > goldfish")
	check(float(cat["jump_velocity"]) > 0.0 and float(fish["jump_velocity"]) == 0.0 and float(vac["jump_velocity"]) == 0.0, "only the cat jumps")
	check(String(cat["ability"]) == "swat" and String(fish["ability"]) == "splash" and String(vac["ability"]) == "carry", "one ability each")
	for id: StringName in ids:
		var c: Dictionary = JarData.pet_config(id)
		check(c.has("model_path") and c.has("radius") and c.has("accel") and c.has("blurb"), "%s has model_path and tuning keys" % id)
		var v: PetVisual = PetVisual.build(id)
		check(v.parts.size() > 5, "%s primitive body has parts" % id)
		v.free()


func _jar_and_smash() -> void:
	check(_jars.host_jar(1, 0, "Alpha"), "host_jar succeeds")
	check(not _jars.host_jar(1, 0, "Alpha"), "cannot jar the same player twice")
	check(_jars.is_jarred(1) and _jars.jarred_count() == 1, "player 1 is jarred")
	check(_jarred_log == [[1, &"cat"]], "jarred signal carries peer and pet id (%s)" % [_jarred_log])
	var pet: Pet = _jars.pet_of(1)
	check(pet != null and pet.state == Pet.State.CONTROLLED and pet.owner_peer == 1, "pet is controlled by the downed player")
	var st: JarStation = _jars.station_at(0)
	check(st.name == "Jar_A" and st.occupied and st.occupant_peer == 1, "level-placed station is used first")
	check(pet.global_position.distance_to(st.bed_point()) < 0.5, "pet wakes at the jar's bed")
	check(_jars.host_jar(2, 1, "Bravo") and _jars.station_at(1).occupied and _jars.station_at(1).name.begins_with("FallbackJar"), "second jar uses a spawned fallback station")
	check(_jars.host_jar(3, 2, "C") and _jars.host_jar(4, 3, "D") and not _jars.host_jar(5, 0, "E"), "at most four jars")
	_jars.host_free(3, 0, false)
	_jars.host_free(4, 0, false)
	# Smash timing: 1.5 s of continuous hits.
	var idx1: int = 0
	_jars._advance_smash({idx1: 2}, 1.0)
	check(is_equal_approx(_jars.entries[1].smash, 1.0 / JarSystem.SMASH_TIME) and _jars.is_jarred(1), "after 1.0 s of hitting the jar is not yet open")
	_jars._advance_smash({}, 0.5)
	check(_jars.entries[1].smash < 1.0 / JarSystem.SMASH_TIME and _jars.entries[1].smash > 0.0, "progress decays when the teammate lets go")
	_jars._advance_smash({idx1: 2}, 1.0)
	check(_jars.is_jarred(1), "just under SMASH_TIME of net hitting still holds")
	_jars._advance_smash({idx1: 2}, 0.2)
	check(not _jars.is_jarred(1), "enough continuous hits break the glass")
	check(_freed_log.has([1, 2]), "freed signal names the smasher (%s)" % [_freed_log])
	check(not st.occupied and pet.state == Pet.State.HOMING and pet.owner_peer == 0, "jar is empty and the pet heads home")
	check(is_equal(JarSystem.SMASH_TIME, 1.5), "smash time is 1.5 s")
	_jars.host_free(2, 0, false)
	await frames(2)


func is_equal(a: float, b: float) -> bool:
	return is_equal_approx(a, b)


func _revive_returns_control() -> void:
	_freed_log.clear()
	_jars.host_jar(1, 0, "Alpha")
	var pet: Pet = _jars.pet_of(1)
	_jars.feed_input(1, Vector2(1, 0), 0.0, 0, 0)
	await frames(30)
	var away: float = pet.global_position.distance_to(_jars.station_at(0).bed_point())
	check(away > 1.0, "pet moved while controlled (%.2f m)" % away)
	check(_jars.host_free(1, 0, false), "old-style revive frees the jar")
	check(_freed_log == [[1, 0]], "freed with by_peer 0 for the plain revive")
	check(not _jars.is_jarred(1) and pet.owner_peer == 0, "control returns: no entry, pet has no owner")
	var t: int = 0
	while pet.state != Pet.State.ASLEEP and t < 1200:
		await get_tree().physics_frame
		t += 1
	check(pet.state == Pet.State.ASLEEP and pet.global_position.distance_to(pet.bed_pos) < 0.6, "pet wandered back to its bed and fell asleep (%d ticks)" % t)
	_jars.feed_input(1, Vector2(1, 0), 0.0, 0, 0) # ignored: no entry
	check(not _jars.is_jarred(1), "stray input after release does nothing")


func _pet_movement() -> void:
	var results: Dictionary = {}
	for id: StringName in JarData.pet_ids():
		var pet: Pet = Pet.new()
		pet.simulate = true
		_level.add_child(pet)
		pet.setup(id)
		pet.global_position = Vector3(-6, 0.1, -20)
		await frames(5)
		var peak: float = 0.0
		for i: int in 120:
			pet.step(Vector2(0, -1), 0.0, false, 1.0 / 60.0)
			await get_tree().physics_frame
			peak = maxf(peak, Vector2(pet.velocity.x, pet.velocity.z).length())
		results[id] = peak
		var top: float = pet.stat("speed")
		check(peak > top * 0.8 and peak <= top + 0.01, "%s reaches its top speed %.1f (got %.2f)" % [id, top, peak])
		pet.queue_free()
	check(results[&"cat"] > results[&"robot_vacuum"] and results[&"robot_vacuum"] > results[&"goldfish"], "measured speeds: cat > vacuum > goldfish")
	# Jump height: cat clears a 0.7 m counter, goldfish does not leave the floor.
	var cat: Pet = Pet.new()
	_level.add_child(cat)
	cat.setup(&"cat")
	cat.global_position = Vector3(20, 1.9, 0.0)
	for i: int in 90:
		cat.step(Vector2.ZERO, 0.0, false, 1.0 / 60.0)
		await get_tree().physics_frame
	check(cat.is_on_floor() and absf(cat.global_position.y - 0.7) < 0.1, "cat can stand on a counter (y=%.2f)" % cat.global_position.y)
	cat.global_position = Vector3(8, 0.05, -20)
	await frames(10)
	var maxy: float = 0.0
	cat.step(Vector2.ZERO, 0.0, true, 1.0 / 60.0)
	for i: int in 60:
		cat.step(Vector2.ZERO, 0.0, false, 1.0 / 60.0)
		await get_tree().physics_frame
		maxy = maxf(maxy, cat.global_position.y)
	check(maxy > 0.9 and maxy < 1.4, "cat jump apex about 1.1 m (got %.2f)" % maxy)
	cat.queue_free()
	var fish: Pet = Pet.new()
	_level.add_child(fish)
	fish.setup(&"goldfish")
	fish.global_position = Vector3(8, 0.05, -20)
	await frames(10)
	fish.step(Vector2.ZERO, 0.0, true, 1.0 / 60.0)
	await frames(10)
	check(fish.global_position.y < 0.3, "goldfish does not jump")
	fish.queue_free()
	# A wall stops a pet.
	var vac: Pet = Pet.new()
	_level.add_child(vac)
	vac.setup(&"robot_vacuum")
	vac.global_position = Vector3(-10, 0.05, 0)
	await frames(5)
	var bumps: Array = []
	vac.bumped.connect(func(s: float) -> void: bumps.append(s))
	for i: int in 150:
		vac.step(Vector2(-1, 0), 0.0, false, 1.0 / 60.0)
		await get_tree().physics_frame
	check(vac.global_position.x > -13.6 and vac.global_position.x < -13.0, "vacuum is stopped by the wall (x=%.2f)" % vac.global_position.x)
	check(bumps.size() > 0, "vacuum reports a bump")
	vac.queue_free()


func _tricks() -> void:
	var noises: Array = []
	get_node("/root/Game").noise_emitted.connect(func(pos: Vector3, radius: float) -> void: noises.append([pos, radius]))
	# Cat swats a vase and the guards hear it.
	var cat: Pet = Pet.new()
	_level.add_child(cat)
	cat.setup(&"cat")
	cat.global_position = Vector3(30, 0.05, 0)
	var vase: RigidBody3D = JarLabProps.make_vase(Vector3(30, 0.3, -0.8))
	_level.add_child(vase)
	await frames(30)
	var before: Vector3 = vase.global_position
	check(cat.use_ability(), "cat swat fires")
	await frames(20)
	check(vase.global_position.distance_to(before) > 0.2, "the vase was knocked")
	check(noises.size() == 1 and float(noises[0][1]) == cat.stat("noise_radius_hit"), "swat that hits reports a loud noise to the guards (%s)" % [noises])
	check(not cat.use_ability(), "swat has a cooldown")
	for i: int in 70:
		cat.step(Vector2.ZERO, 0.0, false, 1.0 / 60.0)
		await get_tree().physics_frame
	cat.use_ability()
	check(noises.size() == 2 and float(noises[1][1]) == cat.stat("noise_radius_miss"), "swat at nothing is a small meow")
	cat.queue_free()
	vase.queue_free()
	# Goldfish splash shorts out a laser prop.
	var fish: Pet = Pet.new()
	_level.add_child(fish)
	fish.setup(&"goldfish")
	fish.global_position = Vector3(40, 0.05, 0)
	var laser: JarLabProps.LaserProp = JarLabProps.LaserProp.new()
	laser.position = Vector3(41.2, 0.6, 0)
	_level.add_child(laser)
	await frames(3)
	check(laser.is_active(), "laser starts active")
	fish.use_ability()
	check(not laser.is_active(), "splash shorts out a laser in group jar_splashable")
	var far_laser: JarLabProps.LaserProp = JarLabProps.LaserProp.new()
	far_laser.position = Vector3(48, 0.6, 0)
	_level.add_child(far_laser)
	await frames(2)
	await frames(130)
	fish.use_ability()
	check(far_laser.is_active(), "splash does not reach a far laser")
	fish.queue_free()
	laser.queue_free()
	far_laser.queue_free()
	# Vacuum carries one item and drops it.
	var vac: Pet = Pet.new()
	_level.add_child(vac)
	vac.setup(&"robot_vacuum")
	vac.global_position = Vector3(50, 0.05, 10)
	var loot: RigidBody3D = JarLabProps.make_loot(Vector3(50.5, 0.2, 10))
	_level.add_child(loot)
	await frames(20)
	check(vac.use_ability() and vac.carried == loot, "vacuum picks up the loot")
	for i: int in 30:
		vac.step(Vector2(1, 0), 0.0, false, 1.0 / 60.0)
		await get_tree().physics_frame
	check(loot.global_position.distance_to(vac.global_position + Vector3.UP * 0.3) < 0.1, "carried loot rides on the vacuum")
	for i: int in 40:
		vac.step(Vector2.ZERO, 0.0, false, 1.0 / 60.0)
		await get_tree().physics_frame
	check(vac.use_ability() and vac.carried == null, "second press drops it")
	check(loot.global_position.x > 50.9, "loot was moved by the vacuum")
	vac.queue_free()
	loot.queue_free()


func _guards_ignore_pets() -> void:
	var pet: Pet = _jars.pet_of(1)
	check(pet != null, "a pet exists to inspect")
	if pet == null:
		return
	check(not pet.is_in_group(&"players"), "pets are not in the players group (guards scan heroes only)")
	check(pet.collision_layer == 0, "pets sit on no collision layer: guards step through or over them")
	check((pet as Node) is CharacterBody3D and not (pet as Node is Player), "a Pet is not a Player")
	check(not pet.has_method("get_guard_flags"), "pets expose no guard target data")


func _real_player() -> void:
	var players: Node3D = Node3D.new()
	players.name = "Players"
	_level.add_child(players)
	var p: Player = (load("res://player/player.tscn") as PackedScene).instantiate() as Player
	p.name = "1"
	p.position = Vector3(0, 0.2, 10)
	players.add_child(p)
	await frames(10)
	_jarred_log.clear()
	_freed_log.clear()
	p.knock_out(30.0)
	var t: int = 0
	while not _jars.is_jarred(1) and t < 60:
		await get_tree().physics_frame
		t += 1
	check(_jars.is_jarred(1), "knock_out puts the real Player in a jar (%d ticks)" % t)
	check(_jarred_log.size() == 1 and _jarred_log[0][0] == 1, "jarred emitted once for the real Player")
	check(p.knocked_out, "the body keeps its knocked-out state")
	p.revive(3)
	await frames(3)
	check(not _jars.is_jarred(1) and _freed_log.size() == 1, "existing revive frees the jar and returns control")
	# Smash path revives the body too (after the 3 s revive grace, where knock_out is ignored).
	await frames(200)
	p.knock_out(30.0)
	t = 0
	while not _jars.is_jarred(1) and t < 100:
		await get_tree().physics_frame
		t += 1
	check(_jars.is_jarred(1), "knocked out again after the grace period")
	if not _jars.is_jarred(1):
		return
	_freed_log.clear()
	_jars._advance_smash({_jars.entries[1].station: 2}, 2.0)
	await frames(2)
	check(not p.knocked_out and _freed_log == [[1, 2]], "smashing the jar also revives the body, freed by peer 2")
	p.queue_free()


## A second JarSystem (a client that joins late) rebuilds the jarred state from a snapshot.
func _late_joiner() -> void:
	_jars.host_jar(1, 2, "Late")
	_jars.entries[1].smash = 0.4
	var snap: Array = _jars._snapshot()
	var jar_a: JarStation = _level.get_node("Jar_A") as JarStation
	jar_a.remove_from_group(JarStation.JAR_GROUP) # one level per tree in the real game: hide the first level's jar from the second system
	var level2: Node3D = Node3D.new()
	level2.name = "Level2"
	get_tree().root.add_child(level2)
	var st: JarStation = JarStation.new()
	st.name = "Jar_A"
	st.position = Vector3(5, 0, 5)
	level2.add_child(st)
	var late: JarSystem = JarSystem.new()
	late.local_presentation = false
	late.attach(level2)
	await frames(2)
	check(not late.is_jarred(1), "the late joiner starts with nothing")
	late._send_snapshot(snap)
	check(late.is_jarred(1) and late.pet_of(1) != null and late.pet_of(1).state == Pet.State.CONTROLLED, "snapshot recreates the jarred player and their pet")
	check(late.station_at(0).occupied and late.station_at(0).occupant_peer == 1 and is_equal_approx(late.station_at(0).smash_progress, 0.4), "snapshot restores the occupied jar and its cracks")
	late._send_snapshot(snap)
	check(late.jarred_count() == 1, "a repeated snapshot is harmless")
	late.queue_free()
	level2.queue_free()
	jar_a.add_to_group(JarStation.JAR_GROUP)
	_jars.host_free(1, 0, false)
	await frames(2)
