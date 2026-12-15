class_name SurfaceTags
extends RefCounted
## Footstep surface tags for the level's own floor and prop bodies, from the same material rules that dress them
## (DressProfiles): wood, metal and soft (carpet, velvet) bodies get the `surface` meta that PlayerFeel.surface_of() reads
## through the player's floor ray; everything else stays the default concrete (marble, terrazzo, asphalt, gravel...).
## Runs on every peer, headless included (the tags are cheap metadata, no visuals).


static func apply(world: Node, profile: RefCounted) -> int:
	var count: int = 0
	for body: StaticBody3D in DressProfiles.collect_bodies(world, ["Geometry", "Props", "Gates"]):
		var mat: String = profile.keep_mat(body)
		if mat == "" or mat == DressProfiles.KEEP:
			var n: String = String(body.name)
			if n.begins_with("Floor_") or n.begins_with("Roof_") or n.begins_with("F1_") or n.begins_with("F2_") or n == "Street":
				mat = profile.top_mat(body, Vector3.ZERO)
		var surface: String = surface_for_material(mat)
		if surface != "":
			body.set_meta(&"surface", StringName(surface))
			count += 1
	return count


## Footstep surface for an ArtMats name ("" = default concrete).
static func surface_for_material(mat: String) -> String:
	if mat.begins_with("wood"):
		return "wood"
	if mat.begins_with("steel") or mat == "brass" or mat.begins_with("painted"):
		return "metal"
	if mat.begins_with("carpet") or mat == "velvet":
		return "soft"
	return ""
