extends AnimatedSprite2D

@onready var trunk = $Trunk
@onready var hit_sound = $HitWood
@onready var fall_sound = $TreeFall

var hp = 5
var max_hp = 5
var is_dead = false

func _ready():
	add_to_group("trees")
	play("default")

func take_damage(dmg):
	if is_dead:
		return
	
	hp -= dmg
	hit_sound.play()
	
	if hp <= 0:
		die()

func die():
	if is_dead:
		return
	
	is_dead = true
	trunk.queue_free()
	
	play("fall")
	fall_sound.play()
	
	await get_tree().create_timer(0.5).timeout
	
	var timber = preload("res://scenes/objects/TimberPick.tscn").instantiate()
	timber.global_position = global_position + Vector2(20, 0).rotated(global_rotation)
	timber.rotation = global_rotation
	get_parent().add_child(timber)
	
	await get_tree().create_timer(1.5).timeout
	queue_free()
