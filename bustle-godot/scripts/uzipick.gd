extends Sprite2D

@export var weapon_name: String = "Uzi"
@export var weapon_texture_in_hand: Texture2D
@export var weapon_scale_in_hand: Vector2 = Vector2(1, 1)

func _ready():
	add_to_group("weapon_pickup")
