class_name LevelLighting
extends RefCounted
## Rendering & lighting stream owns this file. Called once per level from World._ready() after _build().
## Adds the level's sky, environment, light rig, fog and probes according to the current quality preset.
## Must be cheap and safe headless (return early when DisplayServer is headless).


static func apply(world: Node3D, level_name: String) -> void:
	pass
