class_name FeedingPuzzle
extends Node
## The vault puzzle (JSON vault_puzzle): five loose food crates in the Cargo Hold, a menu of three in a random order
## on the Bridge wall, the feeder chute in the throat, and belly lights in the gut that blink once per right food.
## Wrong food: Gerald hiccups (+25 noise), the order resets, the food is spat back up beside the hatch and anything
## already eaten goes back to the hold. Three right in a row opens the pyloric door (vault_door).
## Host decides; menu, progress and crate visibility replicate by RPC. Test override: --menu=fish,tyre,cake.

signal solved_changed

var level: Level03
var menu: PackedStringArray = PackedStringArray()
var progress: int = 0
var solved: bool = false
var crates: Dictionary = {} ## "food_fish" -> LooseObject
var feeder_pos: Vector3
var menu_label: Label3D
var belly_label: Label3D

var _holders: Dictionary = {} ## food id -> peer id
var _eaten: Array[String] = []


func setup_host(data: Dictionary) -> void:
	var vp: Dictionary = data.get("vault_puzzle", {})
	var foods: Array = vp.get("foods", ["fish", "tyre", "cake", "anchor", "barrel"])
	var n: int = int(vp.get("menu_length", 3))
	var forced: String = Cli.get_value("menu", "")
	var picked: PackedStringArray = PackedStringArray()
	if forced != "":
		picked = forced.split(",")
	else:
		var pool: Array = foods.duplicate()
		pool.shuffle()
		for i: int in mini(n, pool.size()):
			picked.append(str(pool[i]))
	_set_state.rpc(picked, 0, false)
	Log.event("menu_rolled", {"menu": ",".join(picked)})


## Host: late joiner catches up.
func sync_to(peer_id: int) -> void:
	_set_state.rpc_id(peer_id, menu, progress, solved)


@rpc("authority", "call_local", "reliable")
func _set_state(p_menu: PackedStringArray, p_progress: int, p_solved: bool) -> void:
	menu = p_menu
	progress = p_progress
	solved = p_solved
	if menu_label != null:
		var lines: PackedStringArray = PackedStringArray()
		for i: int in menu.size():
			lines.append("%d. %s" % [i + 1, menu[i].to_upper()])
		menu_label.text = "GERALD'S MENU\n" + "\n".join(lines)
	if belly_label != null:
		var dots: String = ""
		for i: int in menu.size():
			dots += "● " if i < progress else "○ "
		belly_label.text = "OPEN" if solved else dots.strip_edges()
	solved_changed.emit()


## Host: `p` picks up a food crate.
func pick_up(p: Player, crate: LooseObject) -> void:
	p.set_carried(StringName(crate.object_id))
	_holders[crate.object_id] = p.peer_id
	crate.rpc_present.rpc(false, crate.global_position)
	Log.event("food_picked", {"food": crate.object_id, "by": p.peer_id})


## Host: `p` drops what it carries down the feeder.
func feed(p: Player) -> void:
	var food: String = String(p.carried_id)
	p.set_carried(&"")
	_holders.erase(food)
	var name_only: String = food.trim_prefix("food_")
	if progress < menu.size() and menu[progress] == name_only:
		_eaten.append(food)
		Log.event("food_fed", {"food": name_only, "ok": true, "progress": progress + 1})
		var done: bool = progress + 1 >= menu.size()
		_set_state.rpc(menu, progress + 1, done)
		if done:
			Log.event("vault_opened", {})
			level.open_gate_everywhere("vault_door", true)
		return
	Log.event("food_fed", {"food": name_only, "ok": false})
	level.gerald.add_noise(25.0, feeder_pos, "wrong_food")
	var crate: LooseObject = crates.get(food)
	if crate != null:
		crate.rpc_present.rpc(true, feeder_pos + Vector3(0, 1.2, 1.5))
	for e: String in _eaten:
		var c: LooseObject = crates.get(e)
		if c != null:
			c.rpc_present.rpc(true, c.home)
	_eaten.clear()
	_set_state.rpc(menu, 0, false)


## Host, each tick: a hero who lost the crate they carried (Phase, knocked out) puts it down where they stand.
func check_dropped(players: Array[Player]) -> void:
	for food: String in _holders.keys():
		var holder: Player = null
		for p: Player in players:
			if p.peer_id == int(_holders[food]):
				holder = p
		if holder != null and holder.carried_id == StringName(food) and not holder.knocked_out:
			continue
		var at: Vector3 = holder.global_position if holder != null else (crates[food] as LooseObject).home
		if holder != null and holder.carried_id == StringName(food):
			holder.set_carried(&"")
		_holders.erase(food)
		(crates[food] as LooseObject).rpc_present.rpc(true, at + Vector3(0, 0.5, 0))
		Log.event("food_dropped", {"food": food})
