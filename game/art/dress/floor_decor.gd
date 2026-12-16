class_name FloorDecor
extends RefCounted
## Breaks the 2 m floor grid of the museum: a dark marble border band 55 cm from the walls, a medallion at room centres,
## runner rugs, scuffs and grime, oil on the dock, a drain trench and bolted plate seams in the vault. All mesh decals
## (DecalKit), visual only, seeded so every peer and every run matches.

static func apply(world: Node3D, _root: Node3D) -> void:
	if not DecorCollision.visuals:
		return
	var r: RandomNumberGenerator = RandomNumberGenerator.new()
	r.seed = 4242
	var band: Color = Color(0.025, 0.03, 0.04, 0.93)
	var gallery: AABB = Level01Dresser._room_box(world, "gallery")
	var atrium: AABB = Level01Dresser._room_box(world, "atrium")
	var lobby: AABB = Level01Dresser._room_box(world, "lobby")
	for bx: AABB in [gallery, atrium, lobby]:
		if bx.size.x <= 0.0:
			continue
		var rect: Rect2 = Rect2(bx.position.x, bx.position.z, bx.size.x, bx.size.z)
		DecalKit.ring(rect.grow(-0.55), rect.grow(-0.95), bx.position.y, band)
		DecalKit.ring(rect.grow(-1.0), rect.grow(-1.04), bx.position.y, Color(0.72, 0.55, 0.2, 0.9)) # brass line inside the band
	if gallery.size.x > 0.0:
		var c: Vector3 = gallery.get_center()
		DecalKit.stain(DecalKit.Tile.MEDALLION, Vector3(c.x, gallery.position.y, c.z), Vector2(6.4, 6.4), 0.0, Color.WHITE, 0.012)
		for x: float in [6.5, 21.5]:
			DecalKit.stain(DecalKit.Tile.RUG, Vector3(x, gallery.position.y, c.z), Vector2(2.2, 13.0), PI * 0.5, Color.WHITE, 0.016)
	if atrium.size.x > 0.0:
		DecalKit.stain(DecalKit.Tile.MEDALLION, Vector3(40.0, atrium.position.y, 24.0), Vector2(15.0, 15.0), 0.0, Color.WHITE, 0.012)
	if lobby.size.x > 0.0:
		var lc: Vector3 = lobby.get_center()
		DecalKit.stain(DecalKit.Tile.MEDALLION, Vector3(lc.x, lobby.position.y, lc.z), Vector2(6.0, 6.0), 0.0, Color.WHITE, 0.012)
	# scuffs, plank wear and grime on every museum floor, oil and tyre marks on the dock
	for id: String in ["gallery", "atrium", "lobby", "giftshop", "dock", "security", "anteroom", "vault", "mezzanine"]:
		var bx2: AABB = Level01Dresser._room_box(world, id)
		if bx2.size.x <= 0.0:
			continue
		var count: int = int(bx2.size.x * bx2.size.z / 28.0)
		for i: int in count:
			var p: Vector3 = Vector3(bx2.position.x + 1.0 + r.randf() * (bx2.size.x - 2.0), bx2.position.y, bx2.position.z + 1.0 + r.randf() * (bx2.size.z - 2.0))
			var kind: int = DecalKit.Tile.SCUFFS if i % 3 != 2 else DecalKit.Tile.GRIME
			var tint: Color = Color(1, 1, 1, 0.55 if id in ["vault", "anteroom", "security"] else 0.8)
			DecalKit.stain(kind, p, Vector2(2.6, 2.6) * r.randf_range(0.8, 1.7), r.randf() * TAU, tint, 0.014)
		if id == "dock":
			for i: int in 5:
				var p2: Vector3 = Vector3(bx2.position.x + 2.0 + r.randf() * (bx2.size.x - 4.0), bx2.position.y, bx2.position.z + 2.0 + r.randf() * (bx2.size.z - 4.0))
				DecalKit.stain(DecalKit.Tile.OIL, p2, Vector2(1.5, 1.2) * r.randf_range(0.8, 1.6), r.randf() * TAU, Color.WHITE, 0.012)
	var vault: AABB = Level01Dresser._room_box(world, "vault")
	if vault.size.x > 0.0:
		# drain trench along the length of the vault floor with a grate cover every 2 m
		var tx: float = vault.position.x + 3.0
		DecalKit.solid(Vector3(tx, vault.position.y, vault.position.z + 2.0), Vector3(tx + 0.5, vault.position.y, vault.position.z + 2.0),
				Vector3(tx + 0.5, vault.position.y, vault.end.z - 2.0), Vector3(tx, vault.position.y, vault.end.z - 2.0), Color(0.012, 0.014, 0.02, 1.0), 0.012)
		var z: float = vault.position.z + 2.5
		while z < vault.end.z - 2.0:
			DecalKit.stain(DecalKit.Tile.DRAIN, Vector3(tx + 0.25, vault.position.y, z), Vector2(0.55, 1.6), PI * 0.5, Color(0.8, 0.82, 0.9, 1.0), 0.016)
			z += 2.0
