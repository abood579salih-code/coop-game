class_name DoodleWall
extends StaticBody3D
## A wall made of 1 m cells. The host can open a rectangle of cells for a while (a doodled door) or add a ladder.
## Opening is replicated by RPC; every peer disables the same cells and re-enables them when the timer ends.
## Every opening is also registered in group `doodle_openings` (node with meta width/height/expires) so guards can path through.
## Origin = bottom centre of the wall.

const CELL: float = 1.0

var cols: int = 1
var rows: int = 1
var thickness: float = 0.5
var color_name: String = "gray"

var _shapes: Array[CollisionShape3D] = []
var _meshes: Array[MeshInstance3D] = []
var _open_count: PackedInt32Array = PackedInt32Array()
var _orig_mat: Array[Material] = [] ## cosmetic: the cell material to restore after the crayon effect
var _dfx: DoodleVFX ## cosmetic only (vfx/doodle_vfx.gd); null in headless runs


static func create(wall_name: String, wall_cols: int, wall_rows: int, wall_thickness: float, color: String) -> DoodleWall:
	var w: DoodleWall = DoodleWall.new()
	w.name = wall_name
	w.cols = wall_cols
	w.rows = wall_rows
	w.thickness = wall_thickness
	w.color_name = color
	return w


func _ready() -> void:
	add_to_group(&"doodleable")
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(CELL, CELL, thickness)
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = box.size
	_open_count.resize(cols * rows)
	if PowerFx.active():
		_dfx = (load("res://vfx/doodle_vfx.tscn") as PackedScene).instantiate() as DoodleVFX
		add_child(_dfx)
	for r: int in rows:
		for c: int in cols:
			var p: Vector3 = Vector3((c + 0.5) * CELL - cols * CELL * 0.5, (r + 0.5) * CELL, 0.0)
			var cs: CollisionShape3D = CollisionShape3D.new()
			cs.shape = box
			cs.position = p
			add_child(cs)
			_shapes.append(cs)
			var mi: MeshInstance3D = MeshInstance3D.new()
			mi.mesh = mesh
			mi.position = p
			# Checkerboard of two shades so a doodled hole reads as a hole.
			mi.material_override = Mats.get_mat(color_name if (r + c) % 2 == 0 else "dark")
			add_child(mi)
			_meshes.append(mi)
			_orig_mat.append(mi.material_override)


## Host only. Opens a `w` x `h` cell rectangle (anchored at the floor) around the hit point for `duration` seconds.
func open_at(world_point: Vector3, w: int, h: int, duration: float) -> void:
	if not multiplayer.is_server():
		return
	var local: Vector3 = to_local(world_point)
	var c0: int = clampi(floori(local.x / CELL + cols * 0.5), 0, cols - 1)
	var first: int = clampi(c0 - (w - 1) / 2, 0, maxi(cols - w, 0))
	var cells: PackedInt32Array = PackedInt32Array()
	for r: int in mini(h, rows):
		for c: int in range(first, mini(first + w, cols)):
			cells.append(r * cols + c)
	var center: Vector3 = Vector3((first + w * 0.5) * CELL - cols * CELL * 0.5, h * CELL * 0.5, 0.0)
	_apply_open.rpc(cells, duration, center, w, h)
	# Doodled doors are real for guards: make a little noise now; guard AI reads group `doodle_openings` later.
	Game.report_noise.rpc_id(1, to_global(center), 10.0)


@rpc("authority", "call_local", "reliable")
func _apply_open(cells: PackedInt32Array, duration: float, center: Vector3, w: int, h: int) -> void:
	for i: int in cells:
		_open_count[i] += 1
		_shapes[i].set_deferred("disabled", true)
		if _dfx == null:
			_meshes[i].visible = false
	if _dfx != null: # cosmetic: the wall cells scribble away instead of vanishing
		var gone: Array = []
		for i: int in cells:
			gone.append(_meshes[i])
		_dfx.erase_group(gone, 0.35, func() -> void:
			for i: int in cells:
				if _open_count[i] > 0:
					_meshes[i].visible = false
				_meshes[i].material_override = _orig_mat[i])
	var marker: Node3D = Node3D.new()
	marker.name = "Opening"
	marker.position = center
	marker.set_meta("width", float(w) * CELL)
	marker.set_meta("height", float(h) * CELL)
	marker.set_meta("expires", Time.get_ticks_msec() / 1000.0 + duration)
	add_child(marker)
	marker.add_to_group(&"doodle_openings")
	Log.event("doodle_opened", {"wall": String(name), "w": w, "h": h, "cells": cells.size(), "duration": duration, "openings": get_tree().get_nodes_in_group(&"doodle_openings").size()})
	get_tree().create_timer(duration).timeout.connect(_close.bind(cells, marker))


func _close(cells: PackedInt32Array, marker: Node3D) -> void:
	var back: Array = []
	for i: int in cells:
		_open_count[i] = maxi(_open_count[i] - 1, 0)
		if _open_count[i] == 0:
			_shapes[i].set_deferred("disabled", false)
			_meshes[i].visible = true
			back.append(_meshes[i])
	if _dfx != null and not back.is_empty(): # cosmetic: the wall is drawn back in
		_dfx.draw_in_group(back, 0.4, func() -> void:
			for i: int in cells:
				if _open_count[i] == 0:
					_meshes[i].material_override = _orig_mat[i])
	if is_instance_valid(marker):
		marker.queue_free()
	Log.event("doodle_closed", {"wall": String(name), "cells": cells.size()})


## Host only: a climbable ladder drawn on the wall face.
func ladder_at(world_point: Vector3, _normal: Vector3, duration: float) -> void:
	if not multiplayer.is_server():
		return
	var local: Vector3 = to_local(world_point)
	_apply_ladder.rpc(Vector3(snappedf(local.x, CELL * 0.5), 0.0, 0.0), duration)


@rpc("authority", "call_local", "reliable")
func _apply_ladder(local_pos: Vector3, duration: float) -> void:
	var l: DoodleLadder = DoodleLadder.new()
	l.position = local_pos
	l.height = float(rows) * CELL
	l.thickness = thickness
	add_child(l)
	if _dfx != null and l.sketch != null: # cosmetic: the ladder is drawn in, and erased 0.6 s before it goes
		_dfx.draw_in(l.sketch)
		get_tree().create_timer(maxf(duration - 0.6, 0.0)).timeout.connect(func() -> void:
			if is_instance_valid(l) and is_instance_valid(_dfx):
				_dfx.erase(l.sketch))
	Log.event("ladder_opened", {"wall": String(name), "height": l.height})
	get_tree().create_timer(duration).timeout.connect(func() -> void:
		if is_instance_valid(l):
			l.queue_free())


## Climbable zone. Players inside it who push forward climb (Player reads ladder_contacts).
class DoodleLadder extends Area3D:
	var height: float = 5.0
	var thickness: float = 0.5
	var _inside: Array[Player] = []
	var sketch: MeshInstance3D ## the visible ladder mesh (cosmetic hooks)

	func _ready() -> void:
		add_to_group(&"doodle_openings")
		set_meta("width", 1.0)
		set_meta("height", height)
		var cs: CollisionShape3D = CollisionShape3D.new()
		var box: BoxShape3D = BoxShape3D.new()
		box.size = Vector3(1.0, height, thickness + 2.0)
		cs.shape = box
		cs.position = Vector3(0, height * 0.5, 0)
		add_child(cs)
		var mi: MeshInstance3D = MeshInstance3D.new()
		var bm: BoxMesh = BoxMesh.new()
		bm.size = Vector3(0.8, height, 0.1)
		mi.mesh = bm
		mi.position = Vector3(0, height * 0.5, thickness * 0.5 + 0.1)
		mi.material_override = Mats.get_mat("gold")
		add_child(mi)
		sketch = mi
		body_entered.connect(func(b: Node3D) -> void:
			var p: Player = b as Player
			if p != null and not _inside.has(p):
				_inside.append(p)
				p.ladder_contacts += 1)
		body_exited.connect(func(b: Node3D) -> void:
			var p: Player = b as Player
			if p != null and _inside.has(p):
				_inside.erase(p)
				p.ladder_contacts -= 1)

	func _exit_tree() -> void:
		for p: Player in _inside:
			if is_instance_valid(p):
				p.ladder_contacts -= 1
		_inside.clear()
