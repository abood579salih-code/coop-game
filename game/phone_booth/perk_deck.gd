class_name PerkDeck
extends RefCounted
## Pure logic (no autoloads, no nodes): seeded 3-card perk offers for the Phone Booth.
## Rules: weighted rarity per card, no duplicate inside a hand, no duplicates across the table (while the pool
## allows it), never offers a perk the player already owns, and degrades gracefully when pools run dry.

const DATA_PATH: String = "res://phone_booth/data/modifiers.json"
const HAND_SIZE: int = 3
## Tuning: relative weight of each rarity per card slot.
const RARITY_WEIGHTS: Dictionary = {"common": 70.0, "rare": 25.0, "legendary": 5.0}
const RARITY_ORDER: Array[String] = ["common", "rare", "legendary"]

var _perks: Dictionary = {} ## id -> perk dict
var _by_rarity: Dictionary = {} ## rarity -> Array[String] of ids (sorted, so seeds are stable)
var weights: Dictionary = RARITY_WEIGHTS.duplicate()


func _init(perks: Array = []) -> void:
	for p: Variant in perks:
		if not p is Dictionary or not (p as Dictionary).has("id"):
			continue
		var d: Dictionary = p as Dictionary
		var id: String = String(d["id"])
		var rarity: String = String(d.get("rarity", "common"))
		if _perks.has(id):
			continue
		_perks[id] = d
		if not _by_rarity.has(rarity):
			_by_rarity[rarity] = []
		(_by_rarity[rarity] as Array).append(id)
	for r: Variant in _by_rarity:
		(_by_rarity[r] as Array).sort()


static func load_perks() -> Array:
	var f: FileAccess = FileAccess.open(DATA_PATH, FileAccess.READ)
	if f == null:
		push_warning("PerkDeck: cannot open %s" % DATA_PATH)
		return []
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if parsed is Dictionary:
		return (parsed as Dictionary).get("perks", []) as Array
	return []


static func from_data() -> PerkDeck:
	return PerkDeck.new(load_perks())


func size() -> int:
	return _perks.size()


func has_perk(id: String) -> bool:
	return _perks.has(id)


func get_perk(id: String) -> Dictionary:
	return _perks.get(id, {}) as Dictionary


func rarity_of(id: String) -> String:
	return String(get_perk(id).get("rarity", ""))


## One hand for one player. `exclude` = ids that must not appear (owned perks, other players' cards).
func offer(rng: RandomNumberGenerator, exclude: Array = []) -> Array[String]:
	var taken: Dictionary = {}
	for e: Variant in exclude:
		taken[String(e)] = true
	var hand: Array[String] = []
	for _i: int in HAND_SIZE:
		var id: String = _draw(rng, taken)
		if id.is_empty():
			break
		taken[id] = true
		hand.append(id)
	return hand


## Hands for a whole table. `owned`: {peer_id: [perk ids]}. Returns {peer_id: Array[String]}.
## Peers are processed in sorted order so the same (peers, seed, owned) always gives the same table.
func offer_table(peers: Array, rng_seed: int, owned: Dictionary = {}) -> Dictionary:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = rng_seed
	var ids: Array = peers.duplicate()
	ids.sort()
	var table_taken: Array = []
	var out: Dictionary = {}
	for peer: Variant in ids:
		var own: Array = owned.get(peer, []) as Array
		var hand: Array[String] = offer(rng, own + table_taken)
		if hand.size() < HAND_SIZE:
			# Table-wide uniqueness ran dry: allow cards other players hold, but never owned ones.
			hand = offer(rng, own)
		table_taken.append_array(hand)
		out[peer] = hand
	return out


func _draw(rng: RandomNumberGenerator, taken: Dictionary) -> String:
	var avail: Dictionary = {} ## rarity -> Array[String] not taken
	var total: float = 0.0
	for r: String in RARITY_ORDER:
		var list: Array = []
		for id: Variant in (_by_rarity.get(r, []) as Array):
			if not taken.has(id):
				list.append(id)
		if not list.is_empty():
			avail[r] = list
			total += float(weights.get(r, 0.0))
	for r: Variant in _by_rarity: # unknown rarities still count as a last resort
		if not avail.has(r) and not RARITY_ORDER.has(String(r)):
			var list2: Array = []
			for id2: Variant in (_by_rarity[r] as Array):
				if not taken.has(id2):
					list2.append(id2)
			if not list2.is_empty():
				avail[r] = list2
	if avail.is_empty():
		return ""
	if total <= 0.0: # only zero-weight rarities left: take whatever exists
		var k: String = String(avail.keys()[0])
		return String((avail[k] as Array)[rng.randi() % (avail[k] as Array).size()])
	var roll: float = rng.randf() * total
	for r: String in RARITY_ORDER:
		if not avail.has(r):
			continue
		roll -= float(weights.get(r, 0.0))
		if roll <= 0.0:
			return String((avail[r] as Array)[rng.randi() % (avail[r] as Array).size()])
	var last: String = String(avail.keys()[avail.size() - 1])
	return String((avail[last] as Array)[0])
