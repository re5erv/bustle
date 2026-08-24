extends Sprite2D

@onready var trunk = $Trunk
@onready var hit_sound = $HitWood
@onready var fall_sound = $TreeFall

var hp = 5
var max_hp = 5

func _ready():
	add_to_group("walls")
	add_to_group("trees")
	

func take_damage(dmg):
	hp -= dmg
	hit_sound.play()
	
	if hp <= 0:
		die()

func die():
	fall_sound.play()
	await get_tree().create_timer(2.0).timeout
	queue_free()
