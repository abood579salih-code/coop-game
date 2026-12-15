class_name LevelLighting
extends RefCounted
## Rendering & lighting stream owns this file. Called once per level from World._ready() after _build() and LevelDressing.
## Replaces whatever a level scene ships (level_01's generated Lighting node) with a LightingRig: night sky, environment,
## moon, practical lights, reflection probes, alarm beacons. Per level rigs: level_01, slice, and a default for the labs.
## Returns at once when headless, so tests and the dedicated server are unchanged.


static func apply(world: Node3D, level_name: String) -> LightingRig:
	if DisplayServer.get_name() == "headless":
		return null
	_remove_generated(world)
	var rig: LightingRig = LightingRig.new()
	rig.name = "LightingRig"
	match level_name:
		"level_01": _level_01(rig, world)
		"slice": _slice(rig, world)
		_: _default(rig, world)
	world.add_child(rig)
	rig.finish()
	return rig


## Drops the lights and environment the level scene came with, so they do not double up with the rig.
static func _remove_generated(world: Node3D) -> void:
	var old: Node = world.get_node_or_null("Lighting")
	if old != null:
		world.remove_child(old)
		old.queue_free()
	for n: Node in world.find_children("*", "WorldEnvironment", true, false):
		n.get_parent().remove_child(n)
		n.queue_free()


static func _pos_of_group(world: Node, group: StringName) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for n: Node in world.get_tree().get_nodes_in_group(group):
		if n is Node3D and world.is_ancestor_of(n):
			out.append((n as Node3D).global_position)
	return out


# ---- Level 01: Gala Street and The Collector's museum ----------------------------------------------------------------
# Grid: x = col*2+1, z = row*2+1. Street z 40..56 (outdoor). Museum x 0..80, z 0..40: gallery (2..26, 2..24), loading dock
# (2..26, 26..38), atrium (28..52, 2..38, open above 32..48 x 16..34), gift shop and cells (54..78, 2..10), lobby
# (54..78, 12..38). Upper floor y 6..12: security (2..26, 2..18), laser hall, mezzanine, vault (54..78, 2..26), terrace.

static func _level_01(rig: LightingRig, world: Node3D) -> void:
	var moon_dir: Vector3 = Vector3(0.42, 0.76, -0.50)
	rig.setup_environment(moon_dir, Color(0.17, 0.23, 0.40), 1.0)
	rig.add_moon(moon_dir, 0.95)
	rig.fog_density = 0.0018
	rig.vfog_density = 0.007

	# Street: four sodium lamps along the kerb with pools on the wet asphalt (spots, so one shadow pass each).
	var lamp_prio: Array[int] = [7, 1, 5, 8]
	for i: int in 4:
		rig.street_lamp("Lamp%d" % i, Vector3(10.0 + 20.0 * i, 6.5, 46.0), lamp_prio[i])
	rig.street_lamp("LampEast", Vector3(90.0, 6.5, 46.0), 0, 12.0)
	# Facade wash so the museum front reads as a lit set piece.
	rig.spot("FacadeWashW", Vector3(22, 1.0, 47), Vector3(22, 5.0, 40.5), LightingRig.WARM, 6.0, 12.0, 40.0)
	rig.spot("FacadeWashE", Vector3(60, 1.0, 47), Vector3(60, 5.0, 40.5), LightingRig.WARM, 6.0, 12.0, 40.0)

	# Gallery (Hall of Borrowed Glory): tungsten ceiling light, picture lights washing the walls.
	rig.omni("GalleryCeiling", Vector3(14, 4.7, 13), LightingRig.WARM, 3.0, 17.0, 6)
	for x: float in [6.0, 11.0, 16.0, 21.0]:
		rig.spot("PicNorth%d" % int(x), Vector3(x, 4.8, 4.4), Vector3(x, 2.2, 2.2), LightingRig.GOLD, 6.0, 7.0, 36.0)
	for z: float in [8.0, 13.0, 18.0]:
		rig.spot("PicWest%d" % int(z), Vector3(4.4, 4.8, z), Vector3(2.2, 2.2, z), LightingRig.GOLD, 6.0, 7.0, 36.0)
	# Glowing display cases (the gallery_cases gate holds both).
	var cases: Array[Vector3] = _pos_of_group(world, &"gate")
	var case_lights: int = 0
	for n: Node in world.get_tree().get_nodes_in_group(&"gate"):
		if n is Node3D and String(n.get_meta("gate_id", "")) == "gallery_cases":
			var p: Vector3 = (n as Node3D).global_position
			rig.omni("CaseGlow%d" % case_lights, p + Vector3(0, 1.0, 0), LightingRig.CASE_GLOW, 3.2, 4.5)
			case_lights += 1
	if case_lights == 0 and not cases.is_empty():
		pass
	# Loading dock: cooler, working light.
	rig.omni("DockCeiling", Vector3(14, 4.7, 32), Color(1.0, 0.86, 0.66), 2.5, 16.0)

	# Atrium of Me: grand space. Lanterns, a cool skylight fill and the moon shaft through the opening.
	rig.omni("AtriumN", Vector3(40, 4.5, 9), LightingRig.WARM, 3.6, 15.0, 4)
	rig.omni("AtriumS", Vector3(40, 4.5, 33), LightingRig.WARM, 3.6, 15.0)
	rig.omni("AtriumLanternW", Vector3(33, 10.5, 24), LightingRig.WARM, 3.0, 12.0)
	rig.omni("AtriumLanternE", Vector3(47, 10.5, 24), LightingRig.WARM, 3.0, 12.0)
	rig.omni("SkylightFill", Vector3(40, 11.2, 25), Color(0.65, 0.78, 1.0), 3.2, 16.0, 0, 1.4, 2.0)
	for s: Vector3 in _pos_of_group(world, &"statue"):
		rig.spot("StatueUp", s + Vector3(2.5, 0.3, 2.5), s + Vector3(0, 2.2, 0), LightingRig.GOLD, 5.0, 9.0, 36.0)

	# Lobby, gift shop, cells.
	rig.omni("LobbyW", Vector3(60, 4.7, 25), LightingRig.WARM, 3.0, 14.0, 2)
	rig.omni("LobbyE", Vector3(72, 4.7, 25), LightingRig.WARM, 2.6, 13.0)
	rig.omni("Giftshop", Vector3(60, 4.7, 6), Color(1.0, 0.82, 0.6), 2.6, 9.0)
	rig.omni("Cells", Vector3(73, 4.7, 6), Color(0.9, 0.25, 0.2), 2.0, 8.0)

	# Upper floor: security (cool monitors), laser hall and vault door (villain red), mezzanine, vault (cool steel + gold).
	rig.omni("Security", Vector3(14, 10.7, 10), Color(0.6, 0.76, 1.0), 3.2, 16.0)
	rig.omni("LaserHallA", Vector3(34, 10.7, 6), LightingRig.RED, 1.8, 9.0)
	rig.omni("LaserHallB", Vector3(46, 10.7, 6), LightingRig.RED, 1.8, 9.0)
	rig.omni("LaserHallFill", Vector3(40, 10.9, 6), Color(0.85, 0.75, 0.78), 5.0, 17.0)
	rig.omni("Mezzanine", Vector3(40, 10.7, 25), LightingRig.WARM, 2.4, 16.0)
	rig.omni("Vault", Vector3(66, 10.7, 14), LightingRig.STEEL, 6.0, 18.0)
	rig.omni("VaultGold", Vector3(66, 7.5, 18), LightingRig.GOLD, 2.0, 8.0)
	rig.omni("VaultDoorRed", Vector3(56, 9.0, 10), LightingRig.RED, 2.4, 7.0)
	rig.omni("Terrace", Vector3(66, 9.5, 33), Color(0.72, 0.82, 1.0), 2.0, 14.0)
	var prize: Array[Vector3] = _pos_of_group(world, &"prize")
	var spot_pos: Vector3 = prize[0] if not prize.is_empty() else Vector3(65, 6.2, 17)
	rig.spot("CenterpieceSpot", spot_pos + Vector3(0, 5.2, 0), spot_pos, Color(1.0, 0.94, 0.78), 9.0, 10.0, 30.0, 3)

	# Reflection probes: street, each ground room, atrium column, upper rooms. Interior ones swap in warm ambient.
	rig.probe("ProbeStreet", Vector3(40, 3.0, 48), Vector3(84, 12, 20), false)
	rig.probe("ProbeGallery", Vector3(14, 3.0, 13), Vector3(24, 6, 22), true)
	rig.probe("ProbeDock", Vector3(14, 3.0, 32), Vector3(24, 6, 12), true)
	rig.probe("ProbeAtrium", Vector3(40, 6.0, 20), Vector3(24, 12, 36), true, Color(0.85, 0.72, 0.6), 0.5)
	rig.probe("ProbeLobby", Vector3(66, 3.0, 25), Vector3(24, 6, 26), true)
	rig.probe("ProbeGift", Vector3(66, 3.0, 6), Vector3(24, 6, 8), true)
	rig.probe("ProbeSecurity", Vector3(14, 9.0, 10), Vector3(24, 6, 16), true, Color(0.6, 0.72, 0.95), 0.5)
	rig.probe("ProbeVault", Vector3(66, 9.0, 14), Vector3(24, 6, 24), true, Color(0.7, 0.8, 1.0), 0.5)

	# Alarm beacons.
	for p: Vector3 in [Vector3(20, 4.9, 41), Vector3(60, 4.9, 41), Vector3(14, 5.0, 14), Vector3(40, 5.0, 8),
			Vector3(40, 5.0, 34), Vector3(66, 5.0, 25), Vector3(14, 11.0, 10), Vector3(40, 11.0, 6), Vector3(66, 11.0, 14)]:
		rig.beacon(p)


# ---- Slice: night street and The Collector's lair ---------------------------------------------------------------------
# Street x -20..20, z 0..60. Lair x -16..16, z -30..0: floor 1 y 0..5, floor 2 (vault, landing) y 5..10, roof y 10.

static func _slice(rig: LightingRig, world: Node3D) -> void:
	var moon_dir: Vector3 = Vector3(0.40, 0.72, -0.56)
	rig.setup_environment(moon_dir, Color(0.17, 0.23, 0.40), 1.0)
	rig.add_moon(moon_dir, 0.95)
	rig.fog_density = 0.0018
	rig.vfog_density = 0.007
	rig.street_lamp("LampA", Vector3(-14, 6.5, 14), 4)
	rig.street_lamp("LampB", Vector3(14, 6.5, 30), 2)
	rig.street_lamp("LampC", Vector3(-14, 6.5, 44), 5)
	rig.street_lamp("LampD", Vector3(14, 6.5, 55), 0, 12.0)
	rig.spot("DoorWash", Vector3(0, 7.0, 8.0), Vector3(0, 2.5, -0.5), LightingRig.GOLD, 7.0, 14.0, 34.0, 3)
	rig.omni("Hall", Vector3(0, 3.9, -5), LightingRig.WARM, 3.0, 13.0, 6)
	rig.omni("Corridor", Vector3(0, 3.9, -15), LightingRig.WARM, 2.6, 13.0)
	rig.omni("BackRoom", Vector3(0, 3.9, -25), Color(0.95, 0.35, 0.28), 2.6, 12.0)
	rig.omni("VaultW", Vector3(-8, 8.8, -15), LightingRig.STEEL, 3.0, 12.0)
	rig.omni("VaultE", Vector3(8, 8.8, -15), LightingRig.STEEL, 3.0, 12.0)
	rig.omni("Landing", Vector3(0, 8.8, -5), LightingRig.WARM, 2.6, 12.0)
	rig.spot("PrizeSpot", Vector3(0, 9.6, -16.5), Vector3(0, 5.5, -18.5), Color(1.0, 0.94, 0.78), 9.0, 7.0, 30.0, 1)
	rig.probe("ProbeStreet", Vector3(0, 3.0, 30), Vector3(42, 10, 60), false)
	rig.probe("ProbeLair1", Vector3(0, 2.5, -15), Vector3(32, 5, 30), true)
	rig.probe("ProbeLair2", Vector3(0, 7.5, -15), Vector3(32, 5, 30), true, Color(0.7, 0.8, 1.0), 0.5)
	for p: Vector3 in [Vector3(-8, 6.5, 1.0), Vector3(8, 6.5, 1.0), Vector3(0, 4.7, -4), Vector3(0, 4.7, -24),
			Vector3(0, 9.4, -14), Vector3(0, 9.4, -4)]:
		rig.beacon(p)


# ---- Default: labs and the test level --------------------------------------------------------------------------------

static func _default(rig: LightingRig, world: Node3D) -> void:
	var moon_dir: Vector3 = Vector3(0.45, 0.78, 0.43)
	rig.setup_environment(moon_dir, Color(0.2, 0.26, 0.42), 0.9)
	rig.add_moon(moon_dir, 1.0)
	rig.fog_density = 0.002
	rig.vfog_density = 0.0
	var box: AABB = _scene_bounds(world)
	var c: Vector3 = box.get_center()
	var r: float = clampf(maxf(box.size.x, box.size.z) * 0.5, 8.0, 40.0)
	var h: float = clampf(box.position.y + minf(box.size.y, 7.0), 4.0, 9.0)
	var i: int = 0
	for off: Vector2 in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(-0.5, 0.5), Vector2(0.5, 0.5)]:
		var col: Color = LightingRig.WARM if i % 2 == 0 else LightingRig.STEEL
		rig.omni("Lab%d" % i, Vector3(c.x + off.x * r, h, c.z + off.y * r), col, 1.5, r * 0.9, 4 - i if i < 2 else 0)
		i += 1
	rig.probe("ProbeMain", c + Vector3(0, 3, 0), Vector3(box.size.x + 4, 8, box.size.z + 4), false)
	rig.beacon(Vector3(c.x, h, c.z))


static func _scene_bounds(world: Node3D) -> AABB:
	var box: AABB = AABB(Vector3(-10, 0, -10), Vector3(20, 6, 20))
	var first: bool = true
	for n: Node in world.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n as MeshInstance3D
		if mi.mesh == null:
			continue
		var b: AABB = mi.global_transform * mi.get_aabb()
		if b.size.length() > 300.0:
			continue
		box = b if first else box.merge(b)
		first = false
	return box
