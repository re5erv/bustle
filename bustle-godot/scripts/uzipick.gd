extends Sprite2D

<<<<<<< HEAD
@onready var datagun = $DataGun
=======
@export var weapon_name: String = "Uzi"
@export var weapon_texture_in_hand: Texture2D
@export var weapon_scale_in_hand: Vector2 = Vector2(1, 1)
<<<<<<< HEAD
>>>>>>> parent of 2d077a2 (Day1 GameJam full closed)
=======
>>>>>>> parent of 2d077a2 (Day1 GameJam full closed)

func _ready():
	add_to_group("weapon_pickup")
	datagun.weapon_name = "Uzi"
	datagun.ammo_in_mag = 32
	datagun.max_ammo_in_mag = 32
