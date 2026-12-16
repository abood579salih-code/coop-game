class_name TraitRoller
extends RefCounted
## Pure, seeded rolling of a villain's traits for one run. Same (villain, heat, seed) -> same traits, on every peer.

## Rolls the traits for a run. Forced traits (per villain) always come first and count toward N; excluded traits
## never roll; contradictory pairs never roll together. N comes from heat (see clues.json rules.count_by_heat)
## unless `count_override` >= 0. Result is in roll order.
static func roll(villain_id: StringName, heat: int, rng_seed: int, count_override: int = -1) -> Array[StringName]:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = rng_seed
	var n: int = count_override if count_override >= 0 else TraitClues.count_for_heat(heat)
	var out: Array[StringName] = []
	for f: StringName in TraitClues.forced_for(villain_id):
		if out.size() < n and not _clashes(f, out):
			out.append(f)
	var pool: Array[StringName] = []
	var excluded: Array[StringName] = TraitClues.excluded_for(villain_id)
	for id: StringName in TraitClues.trait_ids():
		if not excluded.has(id) and not out.has(id):
			pool.append(id)
	while out.size() < n and not pool.is_empty():
		var pick: StringName = pool[rng.randi_range(0, pool.size() - 1)]
		pool.erase(pick)
		if not _clashes(pick, out):
			out.append(pick)
	return out


## The informant's free reveal: one of the rolled traits, seeded (a different seed than the roll's, so the pick is independent).
static func reveal_free(rolled: Array[StringName], rng_seed: int) -> StringName:
	if rolled.is_empty():
		return &""
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = rng_seed ^ 0x1F2E3D
	return rolled[rng.randi_range(0, rolled.size() - 1)]


## Traits that can possibly roll for this villain at all.
static func eligible(villain_id: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	var excluded: Array[StringName] = TraitClues.excluded_for(villain_id)
	for id: StringName in TraitClues.trait_ids():
		if not excluded.has(id):
			out.append(id)
	return out


static func _clashes(candidate: StringName, chosen: Array[StringName]) -> bool:
	for c: StringName in chosen:
		if TraitClues.contradicts(candidate, c):
			return true
	return false
