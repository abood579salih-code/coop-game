class_name LevelDressing
extends RefCounted
## Environment art stream owns this file. Called once per level from World._ready() after _build(),
## before LevelLighting. Swaps gray-box materials for real ones and adds set dressing and backdrops.
## Must not change collision used by gameplay or any gameplay group. Safe and cheap headless.


static func apply(world: Node3D, level_name: String) -> void:
	pass
