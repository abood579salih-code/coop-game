class_name FusionDef
extends Resource
## A recipe: any player holding `power_a` + any other holding `power_b` (order-free) get `behavior` for `duration`.

@export var id: StringName = &""
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var power_a: StringName = &""
@export var power_b: StringName = &""
@export var duration: float = 20.0 ## seconds the fusion lasts
@export var cooldown: float = 2.0 ## between uses of the fusion action
@export var rider_radius: float = 0.0 ## > 0: bystanders within this range of either player join as role "rider"
@export var behavior: Script
