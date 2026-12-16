class_name BoothLoadout
extends Node
## What the Phone Booth gave each hero this run, applied from `PhoneBoothSession.closed(results)`. The results are identical
## on every peer (the host broadcasts them), so every peer builds the same loadout; a late joiner gets a snapshot RPC
## from the host (see BoothHub). The host is the only peer that CONSUMES per-floor charges (quirk skips); everything else
## here is a pure lookup the power / interact code asks, so it stays host-authoritative: a client cannot change it.
##
## Wired effects (everything else a perk says is stored and shown but not applied yet, see README "Not wired"):
##   power level 2 / 3   cooldown x0.85 / x0.70; level 3 also lasts x1.25
##   cursed power        lasts x1.5, cooldown x0.6, and every use is LOUD (host reports noise at the hero)
##   second_wind         all cooldowns x0.9
##   lucky_sock          holds (interact) need 1/1.2 of the time
##   quirk_polish        once per floor the next Phase drop / Stretch tangle does not happen
##   fusion_flair        a failed high five knocks you out and blocks a retry 30% shorter
##   comfy_shoes         footstep radius guards hear x0.8
##   emergency_wig       a disguise fills guard suspicion x0.7 (30% slower)
##   plot_armor          once per floor the first knockout is replaced by a stumble (3 s of grace, no jar)
##   cape_clip           once per floor a guard catch tears the cape: no cell, 3 s unseen by guards
##   swap powers         two heroes who name each other trade power slots, levels and curses (BoothHub applies the slots on the host)
##   juice_box           +15 Juice at the start of the NEXT booth visit (there is one booth per run today; kept for floors)

const GROUP: StringName = &"booth_loadout"
const LEVEL_COOLDOWN: Dictionary = {1: 1.0, 2: 0.85, 3: 0.7}
const LEVEL_DURATION: Dictionary = {1: 1.0, 2: 1.0, 3: 1.25}
const CURSED_DURATION: float = 1.5
const CURSED_COOLDOWN: float = 0.6
const CURSED_NOISE_DEFAULT: float = 6.0

signal applied(results: Array)

## peer_id -> {perk_id: String, power_levels: {power_id: level}, cursed: [power_id], juice_left: int}
var entries: Dictionary = {}
var _skips_used: Dictionary = {} ## host only: peer_id -> quirk skips used this floor
var _charges_used: Dictionary = {} ## host only: "perk_id:peer_id" -> true once the once-per-floor perk fired


func _ready() -> void:
	add_to_group(GROUP)


static func of(tree: SceneTree) -> BoothLoadout:
	return tree.get_first_node_in_group(GROUP) as BoothLoadout if tree != null else null


func apply_results(results: Array) -> void:
	entries.clear()
	_skips_used.clear()
	_charges_used.clear()
	for r: Variant in results:
		var d: Dictionary = r as Dictionary
		entries[int(d["peer_id"])] = {
			"perk_id": String(d.get("perk_id", "")),
			"power_levels": (d.get("power_levels", {}) as Dictionary).duplicate(),
			"cursed": (d.get("cursed", []) as Array).duplicate(),
			"juice_left": int(d.get("juice_left", 0)),
			"swapped_with": int(d.get("swapped_with", 0)),
		}
	for peer: Variant in entries:
		_log("booth_applied", {"id": int(peer), "perk": entries[peer]["perk_id"], "levels": entries[peer]["power_levels"],
			"cursed": entries[peer]["cursed"], "juice_left": entries[peer]["juice_left"]})
	applied.emit(results)


func snapshot() -> Array:
	var out: Array = []
	var ids: Array = entries.keys()
	ids.sort()
	for p: Variant in ids:
		var e: Dictionary = entries[p]
		out.append({"peer_id": int(p), "perk_id": e["perk_id"], "power_levels": e["power_levels"], "cursed": e["cursed"], "juice_left": e["juice_left"], "swapped_with": e.get("swapped_with", 0)})
	return out


func entry(peer: int) -> Dictionary:
	return entries.get(peer, {}) as Dictionary


func perk_of(peer: int) -> String:
	return String(entry(peer).get("perk_id", ""))


func level_of(peer: int, power_id: String) -> int:
	return int((entry(peer).get("power_levels", {}) as Dictionary).get(power_id, 1))


func is_cursed(peer: int, power_id: String) -> bool:
	return (entry(peer).get("cursed", []) as Array).has(power_id)


# --- pure rules (static: unit tests call these with plain dictionaries) ----------

static func cooldown_mult_for(e: Dictionary, power_id: String) -> float:
	if e.is_empty():
		return 1.0
	var m: float = float(LEVEL_COOLDOWN.get(clampi(int((e["power_levels"] as Dictionary).get(power_id, 1)), 1, 3), 1.0))
	if (e["cursed"] as Array).has(power_id):
		m *= CURSED_COOLDOWN
	if String(e["perk_id"]) == "second_wind":
		m *= 0.9
	return m


static func duration_mult_for(e: Dictionary, power_id: String) -> float:
	if e.is_empty():
		return 1.0
	var m: float = float(LEVEL_DURATION.get(clampi(int((e["power_levels"] as Dictionary).get(power_id, 1)), 1, 3), 1.0))
	if (e["cursed"] as Array).has(power_id):
		m *= CURSED_DURATION
	return m


## Juice a hero arrives at the booth with: JuiceRules.earned from their run stats, plus juice_box if they already own it.
static func start_juice(stats: Dictionary, owned_perk: String) -> int:
	return JuiceRules.earned(stats) + (15 if owned_perk == "juice_box" else 0)


# --- lookups used by the game code ------------------------------------------------

static func cooldown_mult(tree: SceneTree, peer: int, power_id: StringName) -> float:
	var l: BoothLoadout = of(tree)
	return 1.0 if l == null else cooldown_mult_for(l.entry(peer), String(power_id))


static func duration_mult(tree: SceneTree, peer: int, power_id: StringName) -> float:
	var l: BoothLoadout = of(tree)
	return 1.0 if l == null else duration_mult_for(l.entry(peer), String(power_id))


static func interact_mult(tree: SceneTree, peer: int) -> float:
	var l: BoothLoadout = of(tree)
	return 1.2 if l != null and l.perk_of(peer) == "lucky_sock" else 1.0


static func fusion_fail_mult(tree: SceneTree, peer: int) -> float:
	var l: BoothLoadout = of(tree)
	return 0.7 if l != null and l.perk_of(peer) == "fusion_flair" else 1.0


## Host: the cursed power's noise radius for this use (0 = not cursed). Called when the host runs `host_activate`.
static func cursed_noise(tree: SceneTree, peer: int, power_id: StringName) -> float:
	var l: BoothLoadout = of(tree)
	if l == null or not l.is_cursed(peer, String(power_id)):
		return 0.0
	var power: Dictionary = BoothData.load_powers().get(String(power_id), {}) as Dictionary
	var params: Dictionary = BoothData.cursed(power).get("params", {}) as Dictionary
	return float(params.get("noise", CURSED_NOISE_DEFAULT))


## Footstep radius multiplier the guards apply to this hero (comfy_shoes).
static func noise_mult(tree: SceneTree, peer: int) -> float:
	var l: BoothLoadout = of(tree)
	return 0.8 if l != null and l.perk_of(peer) == "comfy_shoes" else 1.0


## How fast a disguise fills guard suspicion for this hero (emergency_wig: 30% slower).
static func disguise_vis_mult(tree: SceneTree, peer: int) -> float:
	var l: BoothLoadout = of(tree)
	return 0.7 if l != null and l.perk_of(peer) == "emergency_wig" else 1.0


## Host only. True once per floor for a hero who owns `perk_id` (plot_armor, cape_clip); the second call returns false.
static func consume_floor_charge(tree: SceneTree, peer: int, perk_id: String) -> bool:
	var l: BoothLoadout = of(tree)
	if l == null or l.perk_of(peer) != perk_id:
		return false
	var key: String = "%s:%d" % [perk_id, peer]
	if l._charges_used.has(key):
		return false
	l._charges_used[key] = true
	_log("perk_charge_used", {"id": peer, "perk": perk_id})
	return true


## Host only. True (once per floor) when this hero's quirk should be skipped this time.
static func consume_quirk_skip(tree: SceneTree, peer: int) -> bool:
	var l: BoothLoadout = of(tree)
	if l == null or l.perk_of(peer) != "quirk_polish" or int(l._skips_used.get(peer, 0)) >= 1:
		return false
	l._skips_used[peer] = 1
	_log("quirk_skipped", {"id": peer})
	return true


## Log.event without naming the autoload, so unit tests (-s, no autoloads) can load this class.
static func _log(event: String, data: Dictionary) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var log_node: Node = tree.root.get_node_or_null("Log") if tree != null else null
	if log_node != null:
		log_node.call("event", event, data)
