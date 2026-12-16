class_name HoldingCells
extends RefCounted
## Where caught heroes go. A level opts in by having a node in group `holding_cell` (Level 01: marker "holding_cell" in the
## cells room off the lobby). Without one, a catch is still the old knockout. Pure helpers, host side.

const GROUP: StringName = &"holding_cell"
const BARS_GROUP: StringName = &"cell_bars"
const SLOT_OFFSETS: Array[Vector2] = [Vector2(-2.0, -1.5), Vector2(2.0, -1.5), Vector2(-2.0, 1.5), Vector2(2.0, 1.5)]


static func marker(tree: SceneTree) -> Node3D:
	return tree.get_first_node_in_group(GROUP) as Node3D


static func has_cells(tree: SceneTree) -> bool:
	return marker(tree) != null


## Spot for the next caged hero (the n-th hero in the cell stands in the n-th corner).
static func slot_position(tree: SceneTree) -> Vector3:
	var m: Node3D = marker(tree)
	var n: int = caged_count(tree)
	var off: Vector2 = SLOT_OFFSETS[n % SLOT_OFFSETS.size()]
	return m.global_position + Vector3(off.x, 0.3, off.y)


static func caged_count(tree: SceneTree) -> int:
	var n: int = 0
	for node: Node in tree.get_nodes_in_group(&"players"):
		var p: Player = node as Player
		if p != null and p.caged:
			n += 1
	return n


## Heroes currently in a cell.
static func caged_players(tree: SceneTree) -> Array[Player]:
	var out: Array[Player] = []
	for node: Node in tree.get_nodes_in_group(&"players"):
		var p: Player = node as Player
		if p != null and p.caged:
			out.append(p)
	return out
