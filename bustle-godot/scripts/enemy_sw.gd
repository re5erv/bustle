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

var player = null
var shoot_timer = 0.0
var ammo = 32
var max_ammo = 32
var is_reloading = false
var reaction_timer = 0.0
var dead = false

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
	
	var direction = global_position.direction_to(player.global_position)
	var distance = global_position.distance_to(player.global_position)
	
	rotation = direction.angle() + PI/2.0
	
	if is_reloading:
		velocity = Vector2.ZERO
		move_and_slide()
		return
	
	Torso_sprite.play("LarpUzi")
	Legs_sprite.play("Larp")
	
	var can_see_player = false
	if distance < view_range:
		ray_cast.target_position = to_local(player.global_position)
		ray_cast.force_raycast_update()
		
		if ray_cast.is_colliding():
			var collider = ray_cast.get_collider()
			
			
			if collider.is_in_group("player"):
				can_see_player = true
			else:
				can_see_player = false
		else:
			
			can_see_player = true
	
	if distance < attack_range and can_see_player:
		reaction_timer += delta
		if reaction_timer >= reaction_delay:
			shoot_timer += delta
			if shoot_timer >= fire_rate and ammo > 0:
				shoot_timer = 0.0
				shoot()
			elif ammo <= 0:
				reload()
	else:
		reaction_timer = 0.0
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
	get_parent().add_child(bullet)
	
	shoot_sound.play()

func reload():
	is_reloading = true
	reload_sound.play()
	Torso_sprite.play("ReloadUzi")
	await Torso_sprite.animation_finished
	ammo = max_ammo
	is_reloading = false
	Torso_sprite.play("LarpUzi")

func take_damage(dmg):
	if dead:
		return
	stats.health -= dmg
	update_hp_color()
	if stats.health <= 0:
		die()

func update_hp_color():
	var health_percent = float(stats.health) / float(stats.max_health)
	var red_intensity = 0.1 + (1.0 - health_percent) * 0.5
	Torso_sprite.modulate = Color(1.0, 1.0 - red_intensity * 0.5, 1.0 - red_intensity * 0.5)
	Legs_sprite.modulate = Color(1.0, 1.0 - red_intensity * 0.5, 1.0 - red_intensity * 0.5)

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
		
func play_hit_sound():
	$HitShot.play()
