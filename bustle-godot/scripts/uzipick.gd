extends Sprite2D

@onready var datagun = $WeaponData

func _ready():
	add_to_group("weapon_pickup")
	datagun.weapon_name = "Uzi"
	datagun.ammo_in_mag = 32
	datagun.max_ammo_in_mag = 32

func set_ammo(new_ammo, new_reloading):
	datagun.ammo_in_mag = new_ammo
	datagun.is_reloading = new_reloading

func get_weapon_name():
	return datagun.weapon_name

func get_ammo():
	return datagun.ammo_in_mag

func get_is_reloading():
	return datagun.is_reloading
