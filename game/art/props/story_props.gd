class_name StoryProps
extends RefCounted
## Registry for the Level 01 story props (see game/art/dress/level01_storyprops.gd). Meshes are built once with MeshKit in feet-
## based coordinates (origin on the floor, front faces +Z, 1 unit = 1 m) and cached. A delivered glb with the same id wins
## (EnvAssets: res://assets/models/env/<set>/<kind>_<variant>.glb, then <kind>.glb), exactly like PropFactory.mesh().
## One mesh, up to seven surfaces: matte vertex-colour cloth/wood/plastic, painted metal, cool screen, warm bulb, red lamp,
## green exit lamp, glass. PropBatcher merges them per 24 m chunk and material, so a whole room costs a handful of draws.

static var _cache: Dictionary = {}

const BUILDERS: Array[String] = ["gallery", "dock", "atrium", "shop", "cells", "lobby", "security", "anteroom", "vault", "terrace", "roof", "street"]


static func mesh(kind: String, variant: int = 0) -> ArrayMesh:
	var key: String = "%s/%d" % [kind, variant]
	if _cache.has(key):
		return _cache[key]
	var m: ArrayMesh = EnvAssets.mesh("%s_%d" % [kind, variant])
	if m == null:
		m = EnvAssets.mesh(kind)
	if m == null:
		var k: MeshKit = _build(kind, variant)
		if k == null:
			push_error("StoryProps: unknown prop " + kind)
			m = ArrayMesh.new()
		else:
			m = StoryKit.finish(k)
	m.resource_name = key
	_cache[key] = m
	return m


static func _build(kind: String, v: int) -> MeshKit:
	var k: MeshKit = StoryPropsCommon.build(kind, v)
	if k != null:
		return k
	k = StoryPropsMuseum.build(kind, v)
	if k != null:
		return k
	k = StoryPropsHall.build(kind, v)
	if k != null:
		return k
	k = StoryPropsBack.build(kind, v)
	if k != null:
		return k
	k = StoryPropsOutdoor.build(kind, v)
	return k
