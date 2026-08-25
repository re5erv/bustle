extends Sprite2D

@export var item_name: String = "Timber"
@export var speed_multiplier: float = 0.5

func _ready():
	add_to_group("item_pickup")
