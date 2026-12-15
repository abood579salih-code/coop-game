class_name LevelDressing
extends RefCounted
## Environment art stream owns this file. Called once per level from World._ready() after _build(),
## before LevelLighting. Swaps gray-box materials for real ones and adds set dressing and backdrops.
## Must not change collision used by gameplay or any gameplay group. Safe and cheap headless (does nothing there).
## Pieces: ArtMats (materials), SurfaceDresser + DressProfiles (re-skin of the boxes), PropFactory (props),
## StreetDresser / MuseumDresser (set dressing), Backdrop (skyline). Flags: --no-art skips everything.


static func apply(world: Node3D, level_name: String) -> void:
	if DisplayServer.get_name() == "headless" or Cli.has("no-art"):
		return
	var t0: int = Time.get_ticks_msec()
	var profile: RefCounted = DressProfiles.make(level_name, world)
	var bodies: Array[StaticBody3D] = DressProfiles.collect_bodies(world, ["Geometry", "Props", "Gates"])
	var sd: SurfaceDresser = SurfaceDresser.new(profile)
	sd.run(bodies, world)
	match level_name:
		"level_01":
			Level01Dresser.apply(world)
		"slice":
			SliceDresser.apply(world)
	print("[art] dressed %s: %d bodies merged in %d ms" % [level_name, sd.merged_bodies, Time.get_ticks_msec() - t0])
