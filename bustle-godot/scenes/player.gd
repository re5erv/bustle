extends CharacterBody2D



@export var move_speed = 200
@onready var Torso_sprite = $Torso
@onready var Legs_sprite = $Torso/Legs

var dead = false

func _process(_delta):
	
	
	global_rotation = global_position.direction_to(get_global_mouse_position()).angle() + PI/2.0
	#if Input.is_action_just_pressed("shoot"):
	#	shoot()

func _physics_process(_delta):
	if dead:
		return
	var move_dir = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	velocity = move_dir * move_speed
	move_and_slide()
	

	if move_dir.length() > 0.1:
		if Torso_sprite.animation != "Walk":
			Torso_sprite.play("Walk")
		if Legs_sprite.animation != "Walk":
			Legs_sprite.play("Walk")
	else:
		if Torso_sprite.animation != "Larp":
			Torso_sprite.play("Larp")
		if Legs_sprite.animation != "Larp":
			Legs_sprite.play("Larp")
	
