extends CharacterBody2D

@export var fire_rate = 0.1
@export var attack_range = 250
@export var view_range = 600
@export var reaction_delay = 0.3

@onready var Torso_sprite = $Torso
@onready var Legs_sprite = $Torso/Legs
@onready var shoot_pos = $ShootPos
@onready var shoot_sound = $ShootSound
@onready var reload_sound = $ReloadSound
@onready var ray_cast = $RayCast2D
@onready var bullet_scene = preload("res://scenes/objects/Bullet.tscn")
@onready var liner_scene = preload("res://scenes/objects/Liner.tscn")
@onready var stats = $Stats
var from_enemy = false

var player = null
var shoot_timer = 0.0
var ammo = 32
var max_ammo = 32
var is_reloading = false
var reaction_timer = 0.0
var dead = false
var is_shooting = false

func _ready():
	add_to_group("enemies")
	Torso_sprite.play("LarpUzi")
	Legs_sprite.play("Larp")
	
	ray_cast.enabled = true
	ray_cast.collide_with_areas = true
	ray_cast.collide_with_bodies = true
	
	stats.max_health = 100
	stats.health = 100

func _physics_process(delta):
	if dead:
		return
	
	if not player:
		player = get_tree().get_first_node_in_group("player")
	
	if not player:
		return
	
	# Проверяем видимость игрока
	var player_distance = global_position.distance_to(player.global_position)
	var can_see_player = false
	if player_distance < view_range:
		ray_cast.target_position = to_local(player.global_position)
		ray_cast.force_raycast_update()
		if ray_cast.is_colliding():
			var collider = ray_cast.get_collider()
			if collider == player or collider.is_in_group("player"):
				can_see_player = true
			else:
				can_see_player = false
		else:
			can_see_player = true
	
	# Поиск видимого союзника
	var friendlies = get_tree().get_nodes_in_group("friendlies")
	var visible_friendly = null
	var visible_friendly_dist = attack_range
	
	for friendly in friendlies:
		if friendly == self or friendly.dead:
			continue
		var dist = global_position.distance_to(friendly.global_position)
		
		var friendly_visible = false
		if dist < view_range:
			ray_cast.target_position = to_local(friendly.global_position)
			ray_cast.force_raycast_update()
			if ray_cast.is_colliding():
				var collider = ray_cast.get_collider()
				if collider == friendly or collider.is_in_group("friendlies"):
					friendly_visible = true
				else:
					friendly_visible = false
			else:
				friendly_visible = true
		
		if friendly_visible and dist < visible_friendly_dist:
			visible_friendly_dist = dist
			visible_friendly = friendly
	
	# Выбор цели: только видимые!
	var target = null
	var target_distance = 0
	
	if visible_friendly:
		target = visible_friendly
		target_distance = visible_friendly_dist
	elif can_see_player:
		target = player
		target_distance = player_distance
	else:
		# Если нет цели — смотрим на игрока (если виден) или стоим
		if can_see_player:
			var dir = global_position.direction_to(player.global_position)
			rotation = dir.angle() + PI/2.0
		else:
			Torso_sprite.play("LarpUzi")
			Legs_sprite.play("Larp")
			velocity = Vector2.ZERO
			move_and_slide()
			return
	
	# Если есть цель — поворачиваемся и стреляем
	if target:
		var target_dir = global_position.direction_to(target.global_position)
		rotation = target_dir.angle() + PI/2.0
		
		if is_reloading:
			velocity = Vector2.ZERO
			move_and_slide()
			return
		
		if target_distance < attack_range:
			reaction_timer += delta
			if reaction_timer >= reaction_delay:
				if not is_shooting:
					is_shooting = true
					Torso_sprite.play("ShootUzi")
				
				shoot_timer += delta
				if shoot_timer >= fire_rate and ammo > 0:
					shoot_timer = 0.0
					shoot()
				elif ammo <= 0:
					reload()
		else:
			reaction_timer = 0.0
			if is_shooting:
				is_shooting = false
				Torso_sprite.play("LarpUzi")
			velocity = Vector2.ZERO
			move_and_slide()
	else:
		velocity = Vector2.ZERO
		move_and_slide()

func shoot():
	ammo -= 1
	
	var liner = liner_scene.instantiate()
	var spawn_offset = Vector2(randf_range(8, 16), randf_range(-10, -20)).rotated(rotation)
	liner.global_position = global_position + spawn_offset
	liner.rotation = randf_range(-PI, PI)
	get_parent().add_child(liner)
	
	var bullet = bullet_scene.instantiate()
	bullet.visible = true
	bullet.pos = shoot_pos.global_position
	bullet.dir = rotation
	bullet.enemy_bullet = true  
	get_parent().add_child(bullet)
	
	shoot_sound.play()

func reload():
	is_reloading = true
	if is_shooting:
		is_shooting = false
		Torso_sprite.play("LarpUzi")
	reload_sound.play()
	Torso_sprite.play("ReloadUzi")
	await Torso_sprite.animation_finished
	ammo = max_ammo
	is_reloading = false
	Torso_sprite.play("LarpUzi")


func update_hp_color():
	var health_percent = float(stats.health) / float(stats.max_health)
	var red_intensity = 0.1 + (1.0 - health_percent) * 0.5
	Torso_sprite.modulate = Color(1.0, 1.0 - red_intensity * 0.5, 1.0 - red_intensity * 0.5)
	Legs_sprite.modulate = Color(1.0, 1.0 - red_intensity * 0.5, 1.0 - red_intensity * 0.5)

func take_damage(dmg):
	if dead:
		return
	stats.health -= dmg
	update_hp_color()
	if stats.health <= 0:
		die()

func die():
	if dead:
		return
	dead = true
	Torso_sprite.play("Dead")
	Legs_sprite.play("Larp")
	Torso_sprite.modulate = Color(1, 1, 1)
	Legs_sprite.modulate = Color(1, 1, 1)
	
	var collision = get_node_or_null("CollisionShape2D")
	if collision:
		collision.queue_free()
	
	# За убийство врага даём деньги игроку (если он военный)
	var players = get_tree().get_nodes_in_group("player")
	# За убийство врага даём деньги игроку (если он военный)
	for p in players:
		if p.military:  # ← прямое обращение к переменной
			p.stats.moneys += 30
			print("+30$ за убийство врага!")
		
func play_hit_sound():
	$HitShot.play()
