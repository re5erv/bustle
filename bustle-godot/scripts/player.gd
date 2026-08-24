extends CharacterBody2D

@export var move_speed = 120
@export var strafe_speed = 100
<<<<<<< HEAD
<<<<<<< HEAD
@export var current_weapon_name: String = ""
@export var ammo_in_pocket = 64

=======
>>>>>>> parent of 2d077a2 (Day1 GameJam full closed)
=======
>>>>>>> parent of 2d077a2 (Day1 GameJam full closed)
@onready var Legs_sprite = $Torso/Legs
@onready var Torso_sprite = $Torso
@onready var camera = $Camera2D
@onready var shoot_sound = $ShootSound
@onready var reload_sound = $ReloadSound
<<<<<<< HEAD
<<<<<<< HEAD
@onready var axe_sound = $ProAxe
@onready var holster_sprite = $Torso/Holster
=======
>>>>>>> parent of 2d077a2 (Day1 GameJam full closed)
=======
>>>>>>> parent of 2d077a2 (Day1 GameJam full closed)

@onready var liner_scene = preload("res://scenes/objects/Liner.tscn")
var bullet_path = preload("res://scenes/objects/Bullet.tscn")

var weapon_holstered = false
var is_holster_animating = false

var zoom_level = 5
var min_zoom = 1
var max_zoom = 5
var zoom_step = 0.1

var dead = false
var current_weapon = null
var current_weapon_scene = null
var shoot_timer = 0.0
var fire_rate = 0.08

<<<<<<< HEAD
<<<<<<< HEAD
var ammo_in_mag = 0
var max_ammo_in_mag = 32
=======
=======
>>>>>>> parent of 2d077a2 (Day1 GameJam full closed)
var ammo = 32
var max_ammo = 32
>>>>>>> parent of 2d077a2 (Day1 GameJam full closed)
var is_reloading = false

func _ready():
	Torso_sprite.play("Larp")
	Legs_sprite.play("Larp")
	holster_sprite.visible = false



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
	
	if InputMap.has_action("holster") and Input.is_action_just_pressed("holster") and not is_holster_animating:
		toggle_holster()
	
	if InputMap.has_action("reload") and Input.is_action_just_pressed("reload") and current_weapon_name != "" and not is_reloading and not weapon_holstered and ammo_in_pocket > 0:
		reload()
		
<<<<<<< HEAD
<<<<<<< HEAD
	if InputMap.has_action("shoot") and Input.is_action_pressed("shoot") and current_weapon_name != "" and not is_reloading and not weapon_holstered and not is_holster_animating:
		if current_weapon_name == "Axe":
			axe_attack()
		else:
			if ammo_in_mag > 0:
				shoot_timer += _delta
				if shoot_timer >= fire_rate:
					shoot_timer = 0.0
					shoot_nigg()

func toggle_holster():
	if current_weapon_name == "" or is_holster_animating or is_reloading:
		return
	
	is_holster_animating = true
	weapon_holstered = !weapon_holstered
	
	if weapon_holstered:
		Torso_sprite.play("HolsterDown")
		await Torso_sprite.animation_finished
		holster_sprite.visible = true
	else:
		Torso_sprite.play("HolsterUp")
		await Torso_sprite.animation_finished
		holster_sprite.visible = false
	
	Torso_sprite.play("Larp")
	is_holster_animating = false
=======
	if InputMap.has_action("shoot") and Input.is_action_pressed("shoot") and current_weapon and not is_reloading:
		if ammo > 0:
			shoot_timer += _delta
			if shoot_timer >= fire_rate:
				shoot_timer = 0.0
				shoot_nigg()
		else:
			reload()
>>>>>>> parent of 2d077a2 (Day1 GameJam full closed)
=======
	if InputMap.has_action("shoot") and Input.is_action_pressed("shoot") and current_weapon and not is_reloading:
		if ammo > 0:
			shoot_timer += _delta
			if shoot_timer >= fire_rate:
				shoot_timer = 0.0
				shoot_nigg()
		else:
			reload()
>>>>>>> parent of 2d077a2 (Day1 GameJam full closed)

func shoot_nigg():
	ammo_in_mag -= 1
	
	var liner = liner_scene.instantiate()
	var spawn_offset = Vector2(randf_range(8, 16), randf_range(-10, -20)).rotated(rotation)
	liner.global_position = global_position + spawn_offset
	liner.rotation = randf_range(-PI, PI)
	get_parent().add_child(liner)
	
	var bullet = bullet_path.instantiate()
	bullet.dir = rotation
	bullet.pos = $ShootPos.global_position
	get_parent().add_child(bullet)
	
	Torso_sprite.play("ShootUzi")
	shoot_sound.play()
	
	await get_tree().create_timer(0.1).timeout
	if not Input.is_action_pressed("shoot"):
		Torso_sprite.play("Uzi")
<<<<<<< HEAD
<<<<<<< HEAD

func reload():
	if is_reloading or weapon_holstered or ammo_in_pocket <= 0 or ammo_in_mag >= max_ammo_in_mag:
		return
	
	is_reloading = true
	Torso_sprite.play("ReloadUzi")
	reload_sound.play()
	
	await Torso_sprite.animation_finished
	
	var needed = max_ammo_in_mag - ammo_in_mag
	var taken = min(needed, ammo_in_pocket)
	ammo_in_mag += taken
	ammo_in_pocket -= taken
	
	is_reloading = false
	
	if current_weapon_name == "Axe":
		Torso_sprite.play("LarpAxe")
	else:
		Torso_sprite.play("LarpUzi")

func axe_attack():
	if not can_axe_attack or weapon_holstered:
		return
	
	can_axe_attack = false
	Torso_sprite.play("ShootAxe")
	
	var hit_something = false
	var trees = get_tree().get_nodes_in_group("trees")
	for tree in trees:
		var dist = global_position.distance_to(tree.global_position)
		if dist < 25:
			tree.take_damage(1)
			hit_something = true
	
	if not hit_something:
		axe_sound.play()
	
	await get_tree().create_timer(0.5).timeout
	Torso_sprite.play("LarpAxe")
	await get_tree().create_timer(2.0).timeout
	can_axe_attack = true
=======
>>>>>>> parent of 2d077a2 (Day1 GameJam full closed)

=======

func reload():
	if is_reloading:
		return
	is_reloading = true
	Torso_sprite.play("ReloadUzi")
	
	reload_sound.play()
	
	await Torso_sprite.animation_finished
	ammo = max_ammo
	is_reloading = false
	Torso_sprite.play("LarpUzi" if current_weapon else "Larp")
	
	await Torso_sprite.animation_finished
	ammo = max_ammo
	is_reloading = false
	Torso_sprite.play("LarpUzi" if current_weapon else "Larp")
	
	
<<<<<<< HEAD
>>>>>>> parent of 2d077a2 (Day1 GameJam full closed)
=======
>>>>>>> parent of 2d077a2 (Day1 GameJam full closed)
func update_animations(move_input):
	if is_holster_animating:
		return
	
	var is_moving = move_input.length() > 0.1
	var is_left = move_input.x < -0.1
	var is_right = move_input.x > 0.1
	var is_forward = move_input.y < -0.1
	var is_backward = move_input.y > 0.1
	
	var torso_anim = "Larp"
	var legs_anim = "Larp"
	
	if is_moving:
<<<<<<< HEAD
<<<<<<< HEAD
		if weapon_holstered:
=======
=======
>>>>>>> parent of 2d077a2 (Day1 GameJam full closed)
		if current_weapon:
			if is_left or is_right:
				torso_anim = "LarpUzi"
			else:
				torso_anim = "Uzi"
		else:
>>>>>>> parent of 2d077a2 (Day1 GameJam full closed)
			if is_left or is_right:
				torso_anim = "Larp"
			else:
				torso_anim = "Walk"
		else:
			if current_weapon_name != "":
				if current_weapon_name == "Axe":
					torso_anim = "Axe"
				else:
					if is_left or is_right:
						torso_anim = "LarpUzi"
					else:
						torso_anim = "Uzi"
			else:
				if is_left or is_right:
					torso_anim = "Larp"
				else:
					torso_anim = "Walk"
		
		if is_forward or is_backward:
			legs_anim = "Walk"
		elif is_left:
			legs_anim = "CrabLeft"
		elif is_right:
			legs_anim = "CrabRight"
		else:
			legs_anim = "Walk"
	else:
<<<<<<< HEAD
<<<<<<< HEAD
		if weapon_holstered:
			torso_anim = "Larp"
		else:
			if current_weapon_name == "Axe":
				torso_anim = "LarpAxe"
			else:
				torso_anim = "LarpUzi" if current_weapon_name != "" else "Larp"
		legs_anim = "Larp"
	
	var blocked_anims = ["ShootUzi", "ReloadUzi", "ShootAxe", "HolsterDown", "HolsterUp"]
	if Torso_sprite.animation != torso_anim and Torso_sprite.animation not in blocked_anims and not is_holster_animating:
=======
		torso_anim = "LarpUzi" if current_weapon else "Larp"
		legs_anim = "Larp"
	
	if Torso_sprite.animation != torso_anim and Torso_sprite.animation != "ShootUzi" and Torso_sprite.animation != "ReloadUzi":
>>>>>>> parent of 2d077a2 (Day1 GameJam full closed)
=======
		torso_anim = "LarpUzi" if current_weapon else "Larp"
		legs_anim = "Larp"
	
	if Torso_sprite.animation != torso_anim and Torso_sprite.animation != "ShootUzi" and Torso_sprite.animation != "ReloadUzi":
>>>>>>> parent of 2d077a2 (Day1 GameJam full closed)
		Torso_sprite.play(torso_anim)
	if Legs_sprite.animation != legs_anim:
		Legs_sprite.play(legs_anim)

func interact():
	var nearby = get_nearest_weapon()
	
	if nearby:
		pickup_weapon(nearby)
	else:
<<<<<<< HEAD
<<<<<<< HEAD
		if current_weapon_name != "":
=======
		if current_weapon:
>>>>>>> parent of 2d077a2 (Day1 GameJam full closed)
=======
		if current_weapon:
>>>>>>> parent of 2d077a2 (Day1 GameJam full closed)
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
<<<<<<< HEAD
<<<<<<< HEAD
	if current_weapon_name != "":
		drop_weapon()
	
	current_weapon_name = pickup.weapon_name
	
	if pickup.has_method("get_ammo"):
		ammo_in_mag = pickup.ammo_in_mag
		is_reloading = pickup.is_reloading
	else:
		ammo_in_mag = max_ammo_in_mag
		is_reloading = false
	
	is_reloading = false
	can_axe_attack = true
	weapon_holstered = false
	holster_sprite.visible = false
	is_holster_animating = false
=======
=======
>>>>>>> parent of 2d077a2 (Day1 GameJam full closed)
	if current_weapon:
		drop_weapon()
	
	current_weapon = pickup.weapon_name
	current_weapon_scene = pickup.scene_file_path
	ammo = max_ammo
	is_reloading = false
<<<<<<< HEAD
>>>>>>> parent of 2d077a2 (Day1 GameJam full closed)
=======
>>>>>>> parent of 2d077a2 (Day1 GameJam full closed)
	
	pickup.queue_free()

func drop_weapon():
<<<<<<< HEAD
<<<<<<< HEAD
	if current_weapon_name == "":
=======
	if not current_weapon:
>>>>>>> parent of 2d077a2 (Day1 GameJam full closed)
=======
	if not current_weapon:
>>>>>>> parent of 2d077a2 (Day1 GameJam full closed)
		return
	
	
	if is_reloading:
		is_reloading = false
		reload_sound.stop()
	
	weapon_holstered = false
	holster_sprite.visible = false
	is_holster_animating = false
	
	
	
	Torso_sprite.play("Larp")
	
	var drop_pos = global_position + Vector2(20, 0)
	
<<<<<<< HEAD
<<<<<<< HEAD
	var pickup_path = "res://scenes/objects/" + current_weapon_name + "Pick.tscn"
	var pickup = load(pickup_path).instantiate()
=======
	var pickup = load(current_weapon_scene).instantiate()
>>>>>>> parent of 2d077a2 (Day1 GameJam full closed)
=======
	var pickup = load(current_weapon_scene).instantiate()
>>>>>>> parent of 2d077a2 (Day1 GameJam full closed)
	pickup.global_position = drop_pos
	
	if pickup.has_method("set_ammo"):
		pickup.set_ammo(ammo_in_mag, is_reloading)
	
	get_parent().add_child(pickup)
	
<<<<<<< HEAD
<<<<<<< HEAD
	current_weapon_name = ""
	ammo_in_mag = 0
	is_reloading = false
	can_axe_attack = true
=======
	current_weapon = null
	current_weapon_scene = null
	ammo = max_ammo
>>>>>>> parent of 2d077a2 (Day1 GameJam full closed)
=======
	current_weapon = null
	current_weapon_scene = null
	ammo = max_ammo
>>>>>>> parent of 2d077a2 (Day1 GameJam full closed)
