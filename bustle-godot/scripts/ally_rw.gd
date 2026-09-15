extends CharacterBody2D

@export var fire_rate = 0.1
@export var attack_range = 350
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

var player = null
var shoot_timer = 0.0
var ammo = 32
var max_ammo = 32
var is_reloading = false
var reaction_timer = 0.0
var dead = false
var is_shooting = false
var current_target = null

var start_position = Vector2.ZERO

func _ready():
	add_to_group("friendlies")
	Torso_sprite.play("Larp")
	Legs_sprite.play("Larp")
	
	ray_cast.enabled = true
	ray_cast.collide_with_areas = true
	ray_cast.collide_with_bodies = true
	
	stats.max_health = 100
	stats.health = 100
	start_position = global_position

func _physics_process(delta):
	if dead:
		return
	
	if not player:
		player = get_tree().get_first_node_in_group("player")
	
	if not player:
		return
	
	global_position = start_position
	
	var player_innocent = player.innocent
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
	
	# Поиск видимого врага
	var enemies = get_tree().get_nodes_in_group("enemies")
	var visible_enemy = null
	var visible_enemy_dist = attack_range
	
	# Поиск видимого психопата
	var psychos = get_tree().get_nodes_in_group("Psycho")
	var visible_psycho = null
	var visible_psycho_dist = attack_range
	
	for enemy in enemies:
		if enemy == self or enemy.dead:
			continue
		var dist = global_position.distance_to(enemy.global_position)
		
		var enemy_visible = false
		if dist < view_range:
			ray_cast.target_position = to_local(enemy.global_position)
			ray_cast.force_raycast_update()
			if ray_cast.is_colliding():
				var collider = ray_cast.get_collider()
				if collider == enemy or collider.is_in_group("enemies"):
					enemy_visible = true
				else:
					enemy_visible = false
			else:
				enemy_visible = true
		
		if enemy_visible and dist < visible_enemy_dist:
			visible_enemy_dist = dist
			visible_enemy = enemy
	
	for psycho in psychos:
		if psycho == self or psycho.dead:
			continue
		var dist = global_position.distance_to(psycho.global_position)
		
		var psycho_visible = false
		if dist < view_range:
			ray_cast.target_position = to_local(psycho.global_position)
			ray_cast.force_raycast_update()
			if ray_cast.is_colliding():
				var collider = ray_cast.get_collider()
				if collider == psycho or collider.is_in_group("Psycho"):
					psycho_visible = true
				else:
					psycho_visible = false
			else:
				psycho_visible = true
		
		if psycho_visible and dist < visible_psycho_dist:
			visible_psycho_dist = dist
			visible_psycho = psycho
	
	# Определяем цель (ПСИХОПАТ В ПРИОРИТЕТЕ!)
	var target = null
	var target_distance = 0
	
	# Если психопат виден и находится между игроком и союзником

	if visible_psycho:
		# Проверяем, не стоит ли игрок перед психопатом
		var player_in_front = false
		if can_see_player:
			var dir_to_psycho = global_position.direction_to(visible_psycho.global_position)
			var dir_to_player = global_position.direction_to(player.global_position)
			var angle_diff = abs(dir_to_psycho.angle() - dir_to_player.angle())
			if angle_diff < 0.5 and player_distance < visible_psycho_dist:
				player_in_front = true
		
		if not player_in_front:
			target = visible_psycho
			target_distance = visible_psycho_dist
		else:
			# Если игрок перед психопатом — не стреляем
			target = null
	
	if not target and visible_enemy:
		target = visible_enemy
		target_distance = visible_enemy_dist
	elif not target and can_see_player and not player_innocent:
		target = player
		target_distance = player_distance
	
	# Если цель изменилась — сбрасываем анимацию
	if target != current_target:
		current_target = target
		if is_shooting:
			is_shooting = false
			Torso_sprite.play("LarpUzi")
	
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
				if is_shooting:
					is_shooting = false
					Torso_sprite.play("LarpUzi")
		else:
			reaction_timer = 0.0
			if is_shooting:
				is_shooting = false
				Torso_sprite.play("LarpUzi")
			velocity = Vector2.ZERO
			move_and_slide()
	else:
		if can_see_player:
			var dir = global_position.direction_to(player.global_position)
			rotation = dir.angle() + PI/2.0
		else:
			Torso_sprite.play("Larp")
			Legs_sprite.play("Larp")
			velocity = Vector2.ZERO
			move_and_slide()
			return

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

func take_damage(dmg, from_enemy = false):
	if dead:
		return
	stats.health -= dmg
	update_hp_color()
	if stats.health <= 0:
		die(from_enemy)

func die(from_enemy = false):
	if dead:
		return
	dead = true
	Torso_sprite.play("Dead")
	Legs_sprite.play("Larp")
	Torso_sprite.modulate = Color(1, 1, 1)
	Legs_sprite.modulate = Color(1, 1, 1)
	if is_in_group("talkative"):
		remove_from_group("talkative")
		
	var collision = get_node_or_null("CollisionShape2D")
	if collision:
		collision.queue_free()
	
	if not from_enemy:
		var players = get_tree().get_nodes_in_group("player")
		for p in players:
			if p.has_method("set_innocent"):
				p.set_innocent(false)
				p.stats.total_kills += 1
				print("игрок убил союзника")
			

func play_hit_sound():
	$HitShot.play()
