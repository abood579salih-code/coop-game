class_name BigGuyLines
## Quick-chat lines for the Head. Loads res://data/writing/big_guy_head_lines.json when it exists
## (array, or {"lines": [...]}, entries {"id", "text"|"line", "delta"|"suspicion"|"suspicion_delta"}),
## else uses the built-in placeholders. Each line: {"id": String, "text": String, "delta": float}.

const PATH: String = "res://data/writing/big_guy_head_lines.json"

const BUILTIN: Array[Dictionary] = [
	{"id": "mustache", "text": "Morning, chief. Great mustache. Is that new?", "delta": -10.0},
	{"id": "snacks", "text": "Sorry, I was told there would be snacks at this checkpoint.", "delta": -4.0},
	{"id": "nothing", "text": "Nothing to declare except my deep love of this job.", "delta": 0.0},
	{"id": "union", "text": "Union rules say we both have to wave. Wave with me.", "delta": 5.0},
	{"id": "password", "text": "The password is pudding. Boss said to say pudding.", "delta": 10.0},
	{"id": "sweat", "text": "Everything is fine. Why are you sweating? Oh, that is me.", "delta": 15.0},
	{"id": "shoes", "text": "Please do not look at my four sets of shoes.", "delta": 20.0},
	{"id": "singular", "text": "Just one regular guy here. One. Singular. Very tall.", "delta": 25.0},
]

static var _cache: Array[Dictionary] = []


static func all() -> Array[Dictionary]:
	if _cache.is_empty():
		_cache = _load_file()
		if _cache.is_empty():
			_cache = BUILTIN.duplicate()
	return _cache


static func _load_file() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not FileAccess.file_exists(PATH):
		return out
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	var arr: Array = []
	if parsed is Array:
		arr = parsed
	elif parsed is Dictionary and (parsed as Dictionary).get("lines") is Array:
		arr = (parsed as Dictionary)["lines"]
	for i: int in arr.size():
		if not (arr[i] is Dictionary):
			continue
		var d: Dictionary = arr[i]
		var text: String = String(d.get("text", d.get("line", "")))
		if text.is_empty():
			continue
		var delta: float = float(d.get("delta", d.get("suspicion_delta", d.get("suspicion", 0.0))))
		out.append({"id": String(d.get("id", "line%d" % i)), "text": text, "delta": clampf(delta, -100.0, 100.0)})
	return out if out.size() >= 3 else [] as Array[Dictionary]


## Indices of 3 lines to offer: one from the best third, the middle, the worst third (by delta).
## `rng` null = deterministic (best, middle, worst); else random within each third and shuffled order.
static func offer(lines: Array[Dictionary], rng: RandomNumberGenerator = null) -> Array[int]:
	var idx: Array[int] = []
	for i: int in lines.size():
		idx.append(i)
	idx.sort_custom(func(a: int, b: int) -> bool: return float(lines[a]["delta"]) < float(lines[b]["delta"]))
	var n: int = idx.size()
	var third: int = maxi(n / 3, 1)
	var out: Array[int] = []
	if rng == null:
		out = [idx[0], idx[n / 2], idx[n - 1]]
	else:
		out = [idx[rng.randi() % third], idx[n / 2 - (third / 2) + rng.randi() % third], idx[n - 1 - rng.randi() % third]]
		for i: int in range(out.size() - 1, 0, -1):
			var j: int = rng.randi() % (i + 1)
			var t: int = out[i]
			out[i] = out[j]
			out[j] = t
	return out
