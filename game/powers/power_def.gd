class_name PowerDef
extends Resource
## Data for one power. Adding a power = one .tres in powers/defs/ + one behavior script.

@export var id: StringName = &""
@export var display_name: String = ""
@export_multiline var description: String = ""
@export_multiline var quirk: String = ""
@export var cooldown: float = 5.0 ## seconds, starts when the effect ends
@export var duration: float = 0.0 ## 0 = instant
@export var behavior: Script
@export var color: Color = Color.WHITE
