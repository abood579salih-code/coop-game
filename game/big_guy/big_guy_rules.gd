class_name BigGuyRules
## Pure suspicion rules (rates per second), kept separate so they can be unit tested.

const RATE_BUSY_MOVE: float = 15.0 ## suit moves while Arms is mid-interaction or Head is mid-answer
const RATE_DISAGREE: float = 8.0 ## Legs walks more than DISAGREE_ANGLE away from the Hat's active ping
const RATE_CALM: float = -3.0
const DISAGREE_ANGLE: float = 60.0
const HANDSHAKE_PENALTY: float = 25.0
const MAX_SUSPICION: float = 100.0
const WOBBLE_ON: float = 50.0
const WOBBLE_OFF: float = 45.0


static func rate(moving: bool, arms_busy: bool, head_busy: bool, disagree: bool) -> float:
	var r: float = 0.0
	if moving and (arms_busy or head_busy):
		r += RATE_BUSY_MOVE
	if disagree:
		r += RATE_DISAGREE
	return r if r > 0.0 else RATE_CALM


## True when the horizontal walking direction is more than DISAGREE_ANGLE away from the direction to the ping.
static func disagrees(wish: Vector3, to_ping: Vector3) -> bool:
	var a: Vector2 = Vector2(wish.x, wish.z)
	var b: Vector2 = Vector2(to_ping.x, to_ping.z)
	if a.length() < 0.2 or b.length() < 0.5:
		return false
	return rad_to_deg(absf(a.angle_to(b))) > DISAGREE_ANGLE
