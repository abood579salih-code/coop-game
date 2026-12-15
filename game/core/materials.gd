class_name Mats
## Shared gray-box materials: one StandardMaterial3D per color name, created once.

const PALETTE: Dictionary = {
	"navy": Color("0f1a3a"),
	"gold": Color("f5b800"),
	"red": Color("e63946"),
	"gray": Color("8d99ae"),
	"dark": Color("2b2d42"),
	"white": Color("edf2f4"),
	"blue": Color("3a86ff"),
	"green": Color("52b788"),
	"orange": Color("fb8500"),
	"purple": Color("9d4edd"),
}
## Player colors by color_index.
const PLAYER_COLORS: Array[String] = ["red", "gold", "blue", "green"]

static var _cache: Dictionary = {}


static func get_mat(color_name: String) -> StandardMaterial3D:
	if _cache.has(color_name):
		return _cache[color_name]
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = PALETTE.get(color_name, Color.MAGENTA)
	m.roughness = 0.85
	_cache[color_name] = m
	return m


static func player_mat(color_index: int) -> StandardMaterial3D:
	return get_mat(PLAYER_COLORS[color_index % PLAYER_COLORS.size()])
