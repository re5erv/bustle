extends Sprite2D

@onready var datagun = $DataGun

func _ready():
	add_to_group("weapon_pickup")
	datagun.weapon_name = "Uzi"
	datagun.ammo_in_mag = 32
	datagun.max_ammo_in_mag = 32
