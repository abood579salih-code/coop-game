class_name Level01StoryText
extends RefCounted
## Level 01 environmental text from docs/story/L1_ENV_TEXT.md: room title stamps (painted wall lettering with a subtitle), the
## extra signs and notes, six exhibit plaques in the Vault and the cell graffiti. Visual only (Label3D + plate meshes).
## Skipped on purpose: sign 10 (dock door is a closed shutter in the level data, not propped) and sign 13 (no Morris edge
## behaviour exists); sign 14 (vent memo) is placed at the dock vent, the only vent in the level.

const S = preload("res://art/dress/level01_storyprops.gd")
const GOLD: Color = Color("f4cc58")
const CREAM: Color = Color("f4e9c9")
const INK: Color = Color("2a2118")
const VY: float = 6.0


static func build_interior(_holder: Node3D) -> void:
	var up: float = PI * 0.5
	# room stamps (title + subtitle) high on a wall, above the existing signs
	_stamp("HALL OF BORROWED GLORY", "Borrowed. Indefinitely.", Vector3(10.0, 4.5, 2.08), 0.0)
	_stamp("LOADING DOCK", "Deliveries in. Capes also in, apparently.", Vector3(8.0, 4.5, 26.08), 0.0)
	_stamp("ATRIUM OF ME", "You are here. So is he. Mostly he.", Vector3(51.9, 4.7, 8.0), -up)
	_stamp("GIFT SHOP", "All exits lead here. He checked.", Vector3(61.0, 4.9, 2.06), 0.0)
	_stamp("HOLDING CELLS", "For guests who touched things.", Vector3(73.0, 4.2, 2.06), 0.0)
	_stamp("THE LOBBY", "Please admire quietly.", Vector3(68.0, 4.8, 12.08), 0.0)
	_stamp("SECURITY OFFICE", "Nine screens. One chair. Many crumbs.", Vector3(18.0, VY + 4.3, 2.06), 0.0)
	_stamp("LASER HALL", "The red lines are not decorative.", Vector3(41.0, VY + 3.9, 9.95), PI)
	_stamp("THE MEZZANINE", "Half a floor. Full view.", Vector3(44.0, VY + 4.3, 12.06), 0.0)
	_stamp("THE VAULT", "Where the good stuff sulks.", Vector3(66.0, VY + 4.5, 2.06), 0.0)
	_stamp("STATUE TERRACE", "Twice life size. He insisted.", Vector3(66.0, VY + 4.1, 28.06), 0.0)
	# lobby: Darlene's note (hint: chatting pulls her off the gate) and Dale's sneeze log (hint: 30 s, 2 s window)
	_flat_note("Darlene: when you chat, you stop\nwatching the gate.\nThis is the fourth note. - Mgmt", Vector3(62.4, 1.13, 20.7), 0.15, 0.042)
	var dale: String = "Dale's sneeze log:\nevery 30 seconds,\neyes shut each time.\nDale, please see a doctor."
	for c: Vector4 in [Vector4(54.08, 1.9, 34.4, up), Vector4(77.94, 1.9, 34.6, -up), Vector4(71.8, 1.9, 37.92, PI), Vector4(58.0, 1.9, 37.92, PI)]:
		if S.free_at(Vector3(c.x, c.y, c.z), 0.2, S.H_WALL | S.H_ROUTE):
			S.sign(dale, Vector3(c.x, c.y, c.z), c.w, 1, 5, 0.062, INK, 9.0)
			break
	# gallery
	S.sign("DO NOT TOUCH. Do not point.\nPointing is touching\nwith intent.", Vector3(2.08, 1.9, 19.8), up, 1, 0, 0.06, INK, 10.0)
	S.sign("Reserved for\nwhatever it is\nyou can do.", Vector3(9.0, 1.5, 2.08), 0.0, 0, 0, 0.045, INK, 8.0)
	# atrium: framed poster with its caption
	if S.put("poster", 1, Vector3(28.1, 2.5, 32.6), up, 1.0, 0.0, S.H_WALL | S.H_FREE):
		S.sign("A portrait of me admiring\na portrait of me.\nPlease admire both.", Vector3(28.1, 1.2, 32.6), up, 1, 3, 0.062, GOLD, 9.0)
	# gift shop
	S.sign("Collector action figure.\nDo not remove from box.\nDo not even think loudly\nnear the box.", Vector3(59.0, 1.55, 2.06), 0.0, 1, 0, 0.06, INK, 8.0)
	S.sign("All sales final.\nAll returns become\nexhibits.", Vector3(65.92, 2.0, 7.0), -up, 1, 3, 0.07, GOLD, 8.0)
	# security: Mo's note, the second line in another hand
	if DecorCollision.visuals:
		_flat_note("Mo: screens first,\nsnacks second.", Vector3(9.6, VY + 0.77, 3.8), 0.2, 0.04, 0.5, 0.03)
		S.label("No.", Vector3(9.78, VY + 0.79, 3.95), 0.2 - 0.25, 0.055, Color("1a3a8a"), 6.0, 0.0, -PI * 0.5)
	# laser hall
	S.sign("CAUTION: LASERS.\nThey do not hurt.\nThey tattle.", Vector3(46.0, VY + 1.9, 9.95), PI, 2, 1, 0.1, Color("151515"), 12.0)
	# vault plaques: three on each long wall, above the plinths
	var plaques: Array[Array] = [
		["SUPER SPEED", "Taken from a woman who kept\nfinishing my sentences.\nAnd my sandwich."],
		["INVISIBILITY", "Acquired, I am told.\nI have not actually seen it."],
		["WEATHER CONTROL", "Removed from a man who rained\non exactly one parade. Mine."],
		["SUPER HEARING", "Its owner overheard me rehearsing\nmy speech. He had notes."],
		["TALKS TO PIGEONS", "Seized because the pigeons were\nsaying things about my hat."],
		["THE FIRST STICKER", "Not a power. Mother missed one.\nDo not breathe on it."],
	]
	var spots: Array[Array] = [[54.06, 12.6, up], [54.06, 19.4, up], [54.06, 24.0, up], [77.94, 12.6, -up], [77.94, 19.4, -up], [77.94, 24.0, -up]]
	for i: int in plaques.size():
		var sp: Array = spots[i]
		_plaque(String((plaques[i] as Array)[0]), String((plaques[i] as Array)[1]), Vector3(float(sp[0]), VY + 2.3, float(sp[1])), float(sp[2]))
	# cells: scratched graffiti and the note under the bunk
	S.label("Day 1. Touched a velvet rope.\nWorth it.", Vector3(68.06, 1.4, 3.1), up, 0.05, Color("3a3a3a"), 8.0)
	S.label("||||  ||||  ||||  ||||  ||||\nLost count. It has been an hour.", Vector3(77.94, 1.3, 8.0), -up, 0.05, Color("3a3a3a"), 8.0)
	_flat_note("He read me the whole audio guide.\nI confessed at track nine.", Vector3(71.9, 0.02, 4.4), -0.3, 0.04)


static func build_outdoor() -> void:
	var walk: Callable = func(x: float, z: float) -> Vector3: return Vector3(x, StreetDresser.ground_y(Vector3(x, 0.0, z)), z)
	_stamp("GALA STREET", "Red carpet. Not for you.", Vector3(20.0, 4.7, 40.092), 0.0)
	S.sign("GRAND OPENING TONIGHT\nEveryone is invited to\nwatch from outside.", Vector3(67.0, 3.7, 40.1), 0.0, 4, 3, 0.11, GOLD, 22.0)
	var sb: Vector3 = walk.call(74.0, 42.4)
	if S.put("sandwich_board", 2, sb, -0.3, 1.0, 0.4):
		S.label("Queue here to admire\nthe building.\nQueue over there to\nadmire it from the side.", sb + Vector3(-0.04, 0.5, 0.19), -0.3, 0.036, CREAM, 10.0)
	# roof: no walls, so the stamp is stencilled on the gravel by the deck chairs, readable from the roof stair
	S.label("THE ROOF", Vector3(14.0, 12.03, 9.5), 0.0, 0.7, GOLD, 40.0, 8.0, -PI * 0.5)
	S.label("Nice night for a getaway.", Vector3(14.0, 12.03, 10.6), 0.0, 0.2, CREAM, 40.0, 4.0, -PI * 0.5)
	# the vent memo hangs at the dock vent (the only vent in level_01_opening_night.json); the doc put it in the vault
	S.sign("The vent is far too small\nfor a person.\nStop filing requests to\nwiden it. - C", Vector3(18.9, 1.9, 37.92), PI, 1, 0, 0.06, INK, 9.0)


## Painted room title with its subtitle underneath. Title size follows its length so it stays about 3 m wide.
static func _stamp(title: String, sub: String, pos: Vector3, yaw: float) -> void:
	var lh: float = clampf(4.2 / (float(title.length()) * 0.55), 0.16, 0.42)
	var fwd: Vector3 = Vector3(sin(yaw), 0, cos(yaw))
	S.label(title, pos + fwd * 0.02, yaw, lh, GOLD, 26.0, 8.0)
	S.label(sub, pos + fwd * 0.02 + Vector3(0, -lh * 0.95 - 0.1, 0), yaw, 0.115, CREAM, 18.0, 4.0)


## Wall plaque: the shared brass plate (variant 1, not the cracked one) with a title line and a short body.
static func _plaque(title: String, body: String, pos: Vector3, yaw: float) -> void:
	if not S.free_at(Vector3(pos.x, pos.y - 2.3, pos.z), 0.3, S.H_WALL | S.H_ROUTE):
		S.dropped.append("plaque_" + title)
		return
	S.put("brass_plaque", 1, pos, yaw, 1.0, 0.0, S.H_WALL | S.H_FREE)
	var fwd: Vector3 = Vector3(sin(yaw), 0, cos(yaw))
	S.label(title, pos + fwd * 0.045 + Vector3(0, 0.12, 0), yaw, 0.075, Color("3a2506"), 8.0)
	S.label(body, pos + fwd * 0.045 + Vector3(0, -0.07, 0), yaw, 0.04, Color("3a2506"), 8.0)


## Paper note lying on a flat surface (plate pitched face up with its text on top).
static func _flat_note(text: String, pos: Vector3, yaw: float, line_h: float, w: float = 1.0, h: float = 0.5) -> void:
	if not DecorCollision.visuals:
		return
	var size: int = 1 if w > 0.7 else 0
	var b: Basis = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -PI * 0.5)
	S.batch.add_mesh(StoryProps.mesh("plate", size * 10), Transform3D(b, pos))
	S.placed += 1
	S.label(text, pos + Vector3(0, 0.02, 0), yaw, line_h, INK, 7.0, 0.0, -PI * 0.5)
