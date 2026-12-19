class_name MonologueMeter
extends RefCounted
## Pure Patience maths for THE MONOLOGUE (no nodes, no network), so it is easy to unit test and tune.
## Patience drains constantly; every flattery pick adds or removes a chunk. Zero = he is done talking.

enum Kind { GREAT, OKAY, BAD, TIMEOUT }

const MAX_PATIENCE: float = 100.0
const START_PATIENCE: float = 70.0
const DRAIN_PER_SEC: float = 4.0 ## ~14 per 3.5 s round: an all-okay run loses ground, a great pick nets a little gain
const DELTA_GREAT: float = 22.0
const DELTA_OKAY: float = 8.0
const DELTA_BAD: float = -28.0
const DELTA_TIMEOUT: float = -28.0 ## a timeout is a bad pick
const CHOICE_TIME: float = 3.8 ## seconds the hero has to pick
const REACT_TIME: float = 0.8 ## beat between a pick and the next speech line
const MAX_DURATION: float = 40.0 ## seconds: he talks at most this long, then he is done regardless of patience

var patience: float = START_PATIENCE
var looks_multiplier: float = 1.0 ## 2.0 when Vain
var drain: float = DRAIN_PER_SEC
var _elapsed: float = 0.0 ## seconds since this meter was created


## Patience change for a pick. Vain doubles looks-flattery gains; it never doubles penalties.
static func delta_for(kind: Kind, looks: bool, looks_mult: float = 1.0) -> float:
	var d: float
	match kind:
		Kind.GREAT: d = DELTA_GREAT
		Kind.OKAY: d = DELTA_OKAY
		Kind.BAD: d = DELTA_BAD
		_: d = DELTA_TIMEOUT
	if looks and d > 0.0:
		d *= looks_mult
	return d


## Applies a pick; returns the change actually applied (after clamping to 0..MAX).
func apply_pick(kind: Kind, looks: bool) -> float:
	var before: float = patience
	patience = clampf(patience + delta_for(kind, looks, looks_multiplier), 0.0, MAX_PATIENCE)
	return patience - before


## Advances the clock. Returns true while he is still talking (patience left and under MAX_DURATION).
func tick(delta: float) -> bool:
	_elapsed += delta
	patience = maxf(patience - drain * delta, 0.0)
	return patience > 0.0 and _elapsed < MAX_DURATION


func is_out() -> bool:
	return patience <= 0.0


func fraction() -> float:
	return patience / MAX_PATIENCE
