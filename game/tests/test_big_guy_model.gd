extends SceneTree
## The GPT Big Guy glb loads with its 4 sockets and 5 animations, and the suit scene uses it.

var failures: int = 0
const MODEL_PATH: String = "res://assets/models/big_guy/big_guy.glb"


func check(ok: bool, msg: String) -> void:
	if not ok:
		failures += 1
		print("  FAIL: ", msg)


func _initialize() -> void:
	var ps: PackedScene = load(MODEL_PATH) as PackedScene
	check(ps != null, "big_guy.glb loads")
	if ps != null:
		var n: Node = ps.instantiate()
		for s: String in ["socket_legs", "socket_arms", "socket_head", "socket_hat"]:
			check(n.find_child(s, true, false) is Node3D, "glb has %s" % s)
		var ap: AnimationPlayer = n.find_child("AnimationPlayer", true, false) as AnimationPlayer
		check(ap != null, "glb has an AnimationPlayer")
		if ap != null:
			for a: String in ["idle", "walk", "wobble", "fall_apart", "handshake"]:
				check(ap.has_animation(a), "glb has animation %s" % a)
		var tris: int = 0
		for m: Node in n.find_children("*", "MeshInstance3D", true, false):
			var mesh: Mesh = (m as MeshInstance3D).mesh
			if mesh != null:
				for sf: int in mesh.get_surface_count():
					var arr: Array = mesh.surface_get_arrays(sf)
					var idx: Variant = arr[Mesh.ARRAY_INDEX]
					tris += (idx as PackedInt32Array).size() / 3
		check(tris > 0 and tris < 5000, "suit triangle count %d within budget" % tris)
		print("  suit triangles: ", tris)
		n.free()
	# BigGuy needs the autoloads (not compilable here), so check the wiring in source; the bg_* scenarios run it for real.
	var src: String = FileAccess.get_file_as_string("res://big_guy/big_guy.gd")
	check(src.contains('MODEL_PATH: String = "%s"' % MODEL_PATH) and src.contains("_load_model()"), "big_guy.gd loads the glb")
	check(src.contains("socket_position(socket)") and src.contains("fall_apart") and src.contains("handshake"), "suit parks occupants at sockets and plays fall_apart/handshake")
	print(("PASS" if failures == 0 else "FAIL") + " test_big_guy_model")
	quit(1 if failures > 0 else 0)
