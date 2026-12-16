class_name JuiceRules
extends RefCounted
## Where Juice comes from (the game had no Juice currency; the booth module only defined the wallet). Pure: derived from the
## run stats the awards module already counts, so nothing new has to be hooked or synced. The host computes it when the booth opens.
##   40 pocket money, +5 per power used (up to 10), +15 per teammate revived, +20 per successful fusion.

const BASE: int = 40
const PER_POWER_USE: int = 5
const POWER_USE_CAP: int = 10
const PER_REVIVE: int = 15
const PER_FUSION: int = 20


## `stats`: {"stat_name": float} for one peer (RunStats.snapshot()[peer]).
static func earned(stats: Dictionary) -> int:
	var uses: int = mini(int(stats.get("powers_used", 0.0)), POWER_USE_CAP)
	return BASE + uses * PER_POWER_USE + int(stats.get("revives_given", 0.0)) * PER_REVIVE + int(stats.get("fusions_ok", 0.0)) * PER_FUSION
