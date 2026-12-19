class_name GuardTarget
extends RefCounted
## What a guard needs to know about one hero this tick. Built by GuardManager's target provider.

const SHRUNK: int = 1
const GROWN: int = 2
const STRETCHED: int = 4
const PHASED: int = 8      ## ghost-like while Phase is active (and usually behind a wall anyway)
const DISGUISED: int = 16  ## inside the Big Guy suit
const DOWNED: int = 32
const HIDDEN: int = 64     ## any "cannot be seen at all" case (inside a prop, cutscene, ...)
const CROUCHED: int = 128  ## quieter footsteps (GuardConfig.crouch_noise_mult)

var id: int = 0            ## peer id
var pos: Vector3           ## feet
var speed: float = 0.0     ## horizontal m/s
var flags: int = 0
var in_cover: bool = false ## crouched behind cover: the chest and feet rays are treated as blocked
var node: Node3D           ## optional, lets the default line-of-sight ray ignore the hero's own body

## Derived by refresh().
var vis_mult: float = 1.0   ## how fast suspicion fills
var range_mult: float = 1.0 ## how far away the hero can be seen
var noise_mult: float = 1.0 ## footstep radius
var height: float = 1.8

func refresh() -> GuardTarget:
	vis_mult = 1.0
	range_mult = 1.0
	noise_mult = 1.0
	height = 1.8
	if flags & SHRUNK:
		vis_mult *= 0.45
		range_mult *= 0.5
		noise_mult *= 0.3
		height = 0.4
	if flags & GROWN:
		vis_mult *= 2.0
		range_mult *= 1.5
		noise_mult *= 2.0
		height = 3.4
	if flags & STRETCHED:
		vis_mult *= 1.25 # long limbs poke out of cover
	if flags & PHASED:
		vis_mult *= 0.5
	if flags & DISGUISED:
		vis_mult *= 0.15
	if flags & (DOWNED | HIDDEN):
		vis_mult = 0.0
		noise_mult = 0.0
	return self

static func make(p_id: int, p_pos: Vector3, p_speed: float = 0.0, p_flags: int = 0) -> GuardTarget:
	var t := GuardTarget.new()
	t.id = p_id
	t.pos = p_pos
	t.speed = p_speed
	t.flags = p_flags
	return t.refresh()
