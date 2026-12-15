class_name Level02PlantSpot
extends EscapeSpot
## Plant spot for the night tram (street) or the gala balloon (West Roof). EscapeSpot only knows "zipline" and "car",
## so this subclass keeps its one-plant rule (RIDE_IN, nothing planted yet) and swaps the labels. kind = "tram" / "balloon".


func _ready() -> void:
	super()
	prompt = "Wedge the brake: night tram" if kind == "tram" else "Patch the gala balloon"


func _refresh(planted: String) -> void:
	super(planted)
	var nice: String = "NIGHT TRAM" if kind == "tram" else "GALA BALLOON"
	if planted == kind:
		_label.text = nice + "\nPLANTED"
	elif planted != "":
		_label.text = nice + "\n(not used)"
	else:
		_label.text = nice + "\nplant here"
