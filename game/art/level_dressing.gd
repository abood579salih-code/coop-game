class_name LevelDressing
extends RefCounted
## Environment art stream owns this file. Called once per level from World._ready() after _build(),
## before LevelLighting. Swaps gray-box materials for real ones and adds set dressing and backdrops.
## Must not change collision used by gameplay or any gameplay group. Safe and cheap headless (does nothing there).
## Pieces: ArtMats (materials), SurfaceDresser + DressProfiles (re-skin of the boxes), PropFactory (props),
## StreetDresser / MuseumDresser (set dressing), Backdrop (skyline). Flags: --no-art skips everything.


static func apply(world: Node3D, level_name: String) -> void:
	var visuals: bool = not (DisplayServer.get_name() == "headless" or Cli.has("no-art"))
	var t0: int = Time.get_ticks_msec()
	var profile: RefCounted = DressProfiles.make(level_name, world)
	var merged: int = 0
	if visuals:
		DecalKit.begin()
		StreetDresser.reset_ground()
		var sd: SurfaceDresser = SurfaceDresser.new(profile)
		sd.run(DressProfiles.collect_bodies(world, ["Geometry", "Props", "Gates"]), world)
		merged = sd.merged_bodies
	# Footstep surface tags and the decor collision exist in every mode (every peer must agree on the physics world):
	# the dressers run their placement code with `visuals` false when there is no art, recording props for DecorCollision.
	if level_name == "level_00":
		# Visual-only dressing: no footstep tags, no decor collision (nothing is placed that a player could touch).
		if visuals:
			DecorCollision.begin(true)
			Level00Dresser.apply(world)
			DecalKit.build(world)
	elif level_name == "level_01" or level_name == "slice":
		SurfaceTags.apply(world, profile)
		DecorCollision.begin(visuals)
		match level_name:
			"level_01":
				Level01Dresser.apply(world)
			"slice":
				SliceDresser.apply(world)
		DecorCollision.build(world)
		DecorCollision.visuals = true
		if visuals:
			DecalKit.build(world)
	if visuals:
		print("[art] dressed %s: %d bodies merged in %d ms" % [level_name, merged, Time.get_ticks_msec() - t0])
