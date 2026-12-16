class_name HqStation
extends Interactable
## An interactable HQ station. The host validates the press (Interactable.try_interact) and emits `used`; hq.gd then
## tells ONLY the pressing peer to open its local panel (panels are local UI, the host sends display state).
## Prompt wording is fixed by docs/design/HQ_BRIEF.md.

signal used(station: HqStation, player: Node3D)

const PROMPTS: Dictionary = {
	"van": "E: Pick a job",
	"editor_desk": "E: Spend Fame",
	"wardrobe": "E: Change your look",
	"chalkboard": "E: Check crew records",
	"lectern": "E: Read the back issues",
	"crate": "E: Crack it open",
}

var station_id: String = ""
var enabled: bool = true


static func make(id: String, pos: Vector3, rng: float = 2.4) -> HqStation:
	var s: HqStation = HqStation.new()
	s.station_id = id
	s.name = "Station_" + "".join(id.split("_")).capitalize().replace(" ", "")
	s.prompt = String(PROMPTS.get(id, "E: Use"))
	s.interact_range = rng
	s.position = pos
	s.add_to_group(&"hq_station")
	return s


func can_interact(_player: Node3D) -> bool:
	return enabled


func interact(player: Node3D) -> void:
	used.emit(self, player)
