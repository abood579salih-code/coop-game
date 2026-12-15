class_name BigGuyRoles
## Pure role logic for the Big Guy suit. Occupants are listed in boarding order and receive roles in the
## order Legs, Hat, Arms, Head; with fewer than 4 occupants the roles merge:
##   1 = everything | 2 = Legs+Arms / Hat+Head | 3 = Legs / Hat / Arms+Head | 4 = one each.

const LEGS: StringName = &"legs"
const HAT: StringName = &"hat"
const ARMS: StringName = &"arms"
const HEAD: StringName = &"head"


## Role groups by occupant count: element i = the roles of the i-th occupant.
static func groups(count: int) -> Array:
	match count:
		1:
			return [[LEGS, HAT, ARMS, HEAD]]
		2:
			return [[LEGS, ARMS], [HAT, HEAD]]
		3:
			return [[LEGS], [HAT], [ARMS, HEAD]]
		4:
			return [[LEGS], [HAT], [ARMS], [HEAD]]
	return []


## peer id -> Array of role names (StringName), for occupants in boarding order.
static func assign(ids: Array[int]) -> Dictionary:
	var out: Dictionary = {}
	var g: Array = groups(ids.size())
	for i: int in g.size():
		out[ids[i]] = g[i]
	return out


## The peer holding `role`, or -1.
static func holder(assignment: Dictionary, role: StringName) -> int:
	for id: Variant in assignment:
		if (assignment[id] as Array).has(role):
			return int(id)
	return -1


## Wearer of Hat can see; the others get a black (Legs) or dim (Arms/Head) screen.
static func can_see(my_roles: Array) -> bool:
	return my_roles.has(HAT)
