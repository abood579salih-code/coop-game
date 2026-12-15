class_name TutorialDispenser
extends PowerPedestal
## A refilling sample dispenser (Orientation Day only: decision #7 has one-use canisters, the tutorial refills so
## every hero can try every power). Optionally locked until a Level00 flag is set (the Swap one waits for Donut Doug).

var needs_flag: String = ""


func can_interact(player: Node3D) -> bool:
	if needs_flag != "":
		var lv: Level00 = get_parent() as Level00
		if lv == null or not lv.flag(needs_flag):
			return false
	return super(player)
