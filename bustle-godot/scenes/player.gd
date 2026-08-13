extends CharacterBody2D

@export var move_speed = 200
@onready var Legs_sprite = $Torso/Legs
@onready var Torso_sprite = $Torso

var dead = false

func _process(_delta):
	if dead:
		return
	var mouse_angle = global_position.direction_to(get_global_mouse_position()).angle()
	rotation = mouse_angle + PI/2.0

func _physics_process(_delta):
	if dead:
		return
	var move_input = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	
	var forward = Vector2.UP.rotated(rotation)
	var final_dir = forward * -move_input.y + forward.rotated(PI/2.0) * move_input.x
	velocity = final_dir * move_speed
	move_and_slide()
	
	if move_input.length() > 0.1:
		if Input.is_action_pressed("move_up") or Input.is_action_pressed("move_down"):
			if Legs_sprite.animation != "Walk":
				Legs_sprite.play("Walk")
		elif Input.is_action_pressed("move_left"):
			if Legs_sprite.animation != "CrabLeft":
				Legs_sprite.play("CrabLeft")
		elif Input.is_action_pressed("move_right"):
			if Legs_sprite.animation != "CrabRight":
				Legs_sprite.play("CrabRight")
		else:
			if Legs_sprite.animation != "Walk":
				Legs_sprite.play("Walk")
		
		if Torso_sprite.animation != "Walk":
			Torso_sprite.play("Walk")
	else:
		if Legs_sprite.animation != "Larp":
			Legs_sprite.play("Larp")
		if Torso_sprite.animation != "Larp":
			Torso_sprite.play("Larp")
