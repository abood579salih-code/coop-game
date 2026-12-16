class_name DifficultyRules
extends RefCounted
## The numbers behind the "stakes" rules of docs/design/FUN_AND_DIFFICULTY.md section 5b, read from the level JSON's
## `difficulty` block (Level01 calls configure() on every peer). Static on purpose: Player, VaultPrize, the guards and the
## level read the same values without holding references. Defaults equal the JSON, so levels that never configure keep
## sane values; `heavy_prize` stays false there so other levels carry the prize as before.

## Which carry mode a hero is in (Player.carry_mode, host-authoritative, replicated).
enum Carry { NONE, SOLO, DUO, GROWN }

static var heavy_prize: bool = false ## true once a level opts in (Level01)
static var solo_speed_mult: float = 0.6 ## of walk speed, no sprint
static var solo_can_sprint: bool = false
static var duo_speed_mult: float = 1.0
static var duo_can_sprint: bool = false
static var duo_max_gap_m: float = 2.0
static var grown_speed_mult: float = 1.0 ## of sprint speed
static var rescue_hold_s: float = 2.0
static var revive_hold_s: float = 2.0
static var alarm_cooldown_s: float = 30.0
static var alarm_floor_after_catch: int = 1
static var window_smash_hold_s: float = 3.0
static var window_noise_radius_m: float = 12.0


## Reads the level's `difficulty` dictionary (missing keys keep their defaults) and turns the heavy prize on.
static func configure(d: Dictionary) -> void:
	heavy_prize = true
	var carry: Dictionary = d.get("carry", {})
	solo_speed_mult = float(carry.get("one_holder_speed_mult_of_walk", solo_speed_mult))
	solo_can_sprint = bool(carry.get("one_holder_can_sprint", solo_can_sprint))
	duo_speed_mult = float(carry.get("two_holders_speed_mult_of_walk", duo_speed_mult))
	duo_can_sprint = bool(carry.get("two_holders_can_sprint", duo_can_sprint))
	duo_max_gap_m = float(carry.get("two_holders_max_gap_m", duo_max_gap_m))
	grown_speed_mult = float(carry.get("grown_holder_speed_mult_of_sprint", grown_speed_mult))
	var catch: Dictionary = d.get("catch", {})
	rescue_hold_s = float(catch.get("rescue_hold_s", rescue_hold_s))
	alarm_floor_after_catch = int(catch.get("alarm_floor_after_catch", alarm_floor_after_catch))
	revive_hold_s = float(d.get("revive_hold_s", revive_hold_s))
	alarm_cooldown_s = float(d.get("alarm_cooldown_s", alarm_cooldown_s))
	var win: Dictionary = d.get("giftshop_window", {})
	window_smash_hold_s = float(win.get("smash_hold_s", window_smash_hold_s))
	window_noise_radius_m = float(win.get("noise_radius_m", window_noise_radius_m))


## Back to the defaults (a level that configured them calls this when it leaves the tree).
static func reset() -> void:
	heavy_prize = false
	solo_speed_mult = 0.6
	solo_can_sprint = false
	duo_speed_mult = 1.0
	duo_can_sprint = false
	duo_max_gap_m = 2.0
	grown_speed_mult = 1.0
	rescue_hold_s = 2.0
	revive_hold_s = 2.0
	alarm_cooldown_s = 30.0
	alarm_floor_after_catch = 1
	window_smash_hold_s = 3.0
	window_noise_radius_m = 12.0


## Top speed cap for a carry mode given the tuning's walk and sprint speeds. `sprinting` = the hero is asking to sprint.
static func carry_top_speed(mode: int, sprinting: bool, walk: float, sprint: float) -> float:
	match mode:
		Carry.SOLO:
			return walk * solo_speed_mult if not solo_can_sprint or not sprinting else sprint * solo_speed_mult
		Carry.DUO:
			return walk * duo_speed_mult if not duo_can_sprint or not sprinting else sprint * duo_speed_mult
		Carry.GROWN:
			return sprint * grown_speed_mult if sprinting else walk
	return sprint if sprinting else walk


## Mode for the hero holding the prize: Grown wins, then a helper close enough, else alone.
static func carry_mode_for(grown: bool, helper_gap_m: float) -> int:
	if grown:
		return Carry.GROWN
	if helper_gap_m >= 0.0 and helper_gap_m <= duo_max_gap_m:
		return Carry.DUO
	return Carry.SOLO
