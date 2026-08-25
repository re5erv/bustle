extends CharacterBody2D

@export var move_speed = 120
@export var strafe_speed = 100
@onready var stats = $Stats

@onready var Legs_sprite = $Torso/Legs
@onready var Torso_sprite = $Torso
@onready var camera = $Camera2D
@onready var shoot_sound = $ShootSound
@onready var reload_sound = $ReloadSound
@onready var axe_sound = $ProAxe

@onready var liner_scene = preload("res://scenes/objects/Liner.tscn")
var bullet_path = preload("res://scenes/objects/Bullet.tscn")

var zoom_level = 5
var min_zoom = 1
var max_zoom = 5
var zoom_step = 0.1

var dead = false
var shoot_timer = 0.0
var fire_rate = 0.08

var is_reloading = false
var can_axe_attack = true
var current_datagun = null  
var is_empty_sound_playing = false

func _ready():
	DisplayServer.window_set_current_screen(0)
	add_to_group("player")
	Torso_sprite.play("Larp")
	Legs_sprite.play("Larp")
	stats.current_weapon = ""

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
		
	if InputMap.has_action("shoot") and Input.is_action_pressed("shoot") and stats.current_weapon != "" and not is_reloading:
		if stats.current_weapon == "Axe":
			axe_attack()
		else:
			if current_datagun and current_datagun.ammo_in_mag > 0:
				shoot_timer += _delta
				if shoot_timer >= fire_rate:
					shoot_timer = 0.0
					shoot_nigg()
			else:
				# Пустой магазин
				if not is_empty_sound_playing:
					is_empty_sound_playing = true
					Torso_sprite.play("EmptyUzi")
					$Empty.play()
					await get_tree().create_timer(0.3).timeout
					is_empty_sound_playing = false

func shoot_nigg():
	if current_datagun:
		current_datagun.ammo_in_mag -= 1
	else:
		# Если нет патронов
		Torso_sprite.play("EmptyUzi")
		$Empty.play()
		return
	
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

func axe_attack():
	if not can_axe_attack:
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
	await get_tree().create_timer(0.5).timeout
	can_axe_attack = true

func reload():
	if is_reloading:
		return
	if stats.ammo_in_pocket <= 0:
		return
	if not current_datagun:
		return
	if current_datagun.ammo_in_mag >= current_datagun.in_mag_max:
		return
	
	is_reloading = true
	Torso_sprite.play("ReloadUzi")
	reload_sound.play()
	
	await Torso_sprite.animation_finished
	
	var needed = current_datagun.in_mag_max - current_datagun.ammo_in_mag
	var taken = min(needed, stats.ammo_in_pocket)
	current_datagun.ammo_in_mag += taken
	stats.ammo_in_pocket -= taken
	
	is_reloading = false
	Torso_sprite.play("LarpUzi" if stats.current_weapon != "" else "Larp")

func update_animations(move_input):
	var is_moving = move_input.length() > 0.1
	var is_left = move_input.x < -0.1
	var is_right = move_input.x > 0.1
	var is_forward = move_input.y < -0.1
	var is_backward = move_input.y > 0.1
	
	var torso_anim = "Larp"
	var legs_anim = "Larp"
	
	if is_moving:
		if stats.current_weapon != "":
			if stats.current_weapon == "Axe":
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
		if stats.current_weapon == "Axe":
			torso_anim = "LarpAxe"
		else:
			torso_anim = "LarpUzi" if stats.current_weapon != "" else "Larp"
		legs_anim = "Larp"
	
	if Torso_sprite.animation != torso_anim and Torso_sprite.animation != "ShootUzi" and Torso_sprite.animation != "ReloadUzi" and Torso_sprite.animation != "ShootAxe":
		Torso_sprite.play(torso_anim)
	if Legs_sprite.animation != legs_anim:
		Legs_sprite.play(legs_anim)

func interact():
	var nearby = get_nearest_weapon()
	
	if nearby:
		pickup_weapon(nearby)
	else:
		if stats.current_weapon != "":
			drop_weapon()

func get_nearest_weapon():
	var weapons = get_tree().get_nodes_in_group("weapon_pickup")
	var nearest = null
	var nearest_dist = 30.0
	
	for w in weapons:
		var dist = global_position.distance_to(w.global_position)
		if dist < nearest_dist:
			nearest_dist = dist
			nearest = w
	
	return nearest

func pickup_weapon(pickup):
	if stats.current_weapon != "":
		drop_weapon()
	
	var pickup_datagun = pickup.get_node_or_null("DataGunNode")
	if pickup_datagun:
		pickup.remove_child(pickup_datagun)
		add_child(pickup_datagun)
		current_datagun = pickup_datagun
		stats.current_weapon = pickup_datagun.gun_name
		current_datagun.edited = true
	else:
		# Для топора и оружия без патронов
		stats.current_weapon = pickup.weapon_name
		current_datagun = null
	
	is_reloading = false
	can_axe_attack = true
	
	pickup.queue_free()

func drop_weapon():
	if stats.current_weapon == "":
		return
	
	if is_reloading:
		is_reloading = false
	
	Torso_sprite.play("Larp")
	
	var drop_pos = global_position + Vector2(20, 0)
	
	var pickup_path = "res://scenes/objects/" + stats.current_weapon + "Pick.tscn"
	var pickup = load(pickup_path).instantiate()
	pickup.global_position = drop_pos
	
	# Находим DataGunNode в свежесозданном пикапе
	var pickup_datagun = pickup.get_node_or_null("DataGunNode")
	
	if pickup_datagun and current_datagun:
		# КОПИРУЕМ ДАННЫЕ ИЗ НАШЕГО DataGunNode В ПИКАП
		pickup_datagun.gun_name = current_datagun.gun_name
		pickup_datagun.ammo_in_mag = current_datagun.ammo_in_mag
		pickup_datagun.in_mag_max = current_datagun.in_mag_max
		pickup_datagun.edited = true
		
		# УДАЛЯЕМ НАШ DataGunNode
		current_datagun.queue_free()
		current_datagun = null
	
	get_parent().add_child(pickup)
	
	stats.current_weapon = ""
	can_axe_attack = true
	
func play_collision_sound():
	$Collision.play()
