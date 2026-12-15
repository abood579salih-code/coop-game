extends World
## Movement test room (`--level=move_lab`): flat floor, a 0.3 m kerb (walked over without jumping), a 2.0 m platform that
## needs the ledge mantle (jump apex is 1.56 m), a 1.2 m block, and a 20 degree ramp for sliding.
## Spawns on the south edge (z = 12), the platform front face is at z = -1.

const BOXES: Array[Dictionary] = [
	{"name": "Floor", "pos": Vector3(0, -0.5, 0), "size": Vector3(60, 1, 60), "color_name": "gray"},
	{"name": "Kerb", "pos": Vector3(0, 0.15, 6), "size": Vector3(12, 0.3, 2), "color_name": "gold"},
	{"name": "Platform", "pos": Vector3(0, 1.0, -9), "size": Vector3(10, 2.0, 16), "color_name": "navy"},
	{"name": "Block", "pos": Vector3(14, 0.6, -4), "size": Vector3(6, 1.2, 6), "color_name": "red"},
	{"name": "Ramp", "pos": Vector3(-14, 1.7, -2), "size": Vector3(6, 0.4, 14), "color_name": "gold", "rot": Vector3(20, 0, 0)},
]


func _build() -> void:
	LevelBuilder.build(self, BOXES)
