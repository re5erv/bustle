extends Sprite2D

@onready var datagun = $DataGunNode
@export var weapon_name: String = "Uzi"

func _ready():
	add_to_group("weapon_pickup")
	datagun.gun_name = "Uzi"
	datagun.in_mag_max = 32
