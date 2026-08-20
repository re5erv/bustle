extends CharacterBody2D

@export var move_speed = 120
@export var strafe_speed = 100
@onready var Legs_sprite = $Torso/Legs
@onready var Torso_sprite = $Torso
@onready var camera = $Camera2D

var zoom_level = 5
var min_zoom = 1
var max_zoom = 5
var zoom_step = 0.1

var dead = false
var current_weapon = null
var current_weapon_scene = null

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
	
	var is_strafing = abs(move_input.x) > 0.1 and abs(move_input.y) < 0.1
	var current_speed = strafe_speed if is_strafing else move_speed
	
	velocity = final_dir * current_speed
	move_and_slide()
	
	update_animations(move_input)
	
	if Input.is_action_pressed("cam_plus"):
		zoom_level = clamp(zoom_level + zoom_step, min_zoom, max_zoom)
		camera.zoom = Vector2(zoom_level, zoom_level)
		
	if Input.is_action_pressed("cam_minus"):
		zoom_level = clamp(zoom_level - zoom_step, min_zoom, max_zoom)
		camera.zoom = Vector2(zoom_level, zoom_level)
	
	if InputMap.has_action("interact") and Input.is_action_just_pressed("interact"):
		interact()

func update_animations(move_input):
	var is_moving = move_input.length() > 0.1
	var is_left = move_input.x < -0.1
	var is_right = move_input.x > 0.1
	var is_forward = move_input.y < -0.1
	var is_backward = move_input.y > 0.1
	
	var torso_anim = "Larp"
	var legs_anim = "Larp"
	
	if is_moving:
		if current_weapon:
			if is_left or is_right:
				torso_anim = "LarpUzi"
			else:
				torso_anim = "Uzi"
		else:
			if is_left or is_right:
				torso_anim = "Larp"
			else:
				torso_anim = "Walk"
		
		# Ноги: приоритет у вперёд/назад
		if is_forward or is_backward:
			legs_anim = "Walk"
		elif is_left:
			legs_anim = "CrabLeft"
		elif is_right:
			legs_anim = "CrabRight"
		else:
			legs_anim = "Walk"
	else:
		torso_anim = "LarpUzi" if current_weapon else "Larp"
		legs_anim = "Larp"
	
	if Torso_sprite.animation != torso_anim:
		Torso_sprite.play(torso_anim)
	if Legs_sprite.animation != legs_anim:
		Legs_sprite.play(legs_anim)

func interact():
	var nearby = get_nearest_weapon()
	
	if nearby:
		pickup_weapon(nearby)
	else:
		if current_weapon:
			drop_weapon()

func get_nearest_weapon():
	var weapons = get_tree().get_nodes_in_group("weapon_pickup")
	var nearest = null
	var nearest_dist = 80.0
	
	for w in weapons:
		var dist = global_position.distance_to(w.global_position)
		if dist < nearest_dist:
			nearest_dist = dist
			nearest = w
	
	return nearest

func pickup_weapon(pickup):
	if current_weapon:
		drop_weapon()
	
	current_weapon = pickup.weapon_name
	current_weapon_scene = pickup.scene_file_path
	
	pickup.queue_free()

func drop_weapon():
	if not current_weapon:
		return
	
	var drop_pos = global_position + Vector2(20, 0)
	
	var pickup = load(current_weapon_scene).instantiate()
	pickup.global_position = drop_pos
	
	get_parent().add_child(pickup)
	
	current_weapon = null
	current_weapon_scene = null
