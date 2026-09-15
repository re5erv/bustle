extends CharacterBody2D

@export var move_speed = 40

@onready var stats = $Stats
@onready var Torso_sprite = $Torso
@onready var Legs_sprite = $Torso/Legs
@onready var ray_cast = $RayCast2D

@export var dead: bool = false

func _ready():
	add_to_group("civilians")
	add_to_group("vincible")
	
	stats.max_health = 100
	stats.health = 100
	
	Torso_sprite.play("Walk")
	Legs_sprite.play("Walk")
	ray_cast.enabled = true

func _physics_process(_delta):
	if dead:
		return
	
	# Проверяем препятствие перед собой
	if ray_cast.is_colliding():
		rotation += PI
		await get_tree().create_timer(0.2).timeout
	
	# Движение ВПЕРЁД относительно поворота
	velocity = Vector2.UP.rotated(rotation) * move_speed
	move_and_slide()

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
	
	var collision = get_node_or_null("CollisionShape2D")
	if collision:
		collision.queue_free()
	
	if not from_enemy:
		var players = get_tree().get_nodes_in_group("player")
		for player in players:
			if player.has_method("set_innocent"):
				player.stats.total_kills += 1
				print("убил мирного игрок")
				player.set_innocent(false)

func play_hit_sound():
	$HitShot.play()

func is_alive():
	return not dead
