extends Sprite2D

@export var weapon_name: String = "Axe"

func _ready():
	add_to_group("weapon_pickup")
