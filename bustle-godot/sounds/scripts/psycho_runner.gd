extends CharacterBody2D
const NetSync = preload("res://scripts/net/npc_net_sync.gd")

@export var move_speed = 120

@onready var Torso_sprite = $Torso
@onready var Legs_sprite = $Torso/Legs
@onready var stats = $Stats

var player = null
var is_active = false
var dead = false

func _ready():
	NetSync.attach(self)
	add_to_group("Psycho")
	Torso_sprite.play("Larp")
	Legs_sprite.play("Larp")
	
	stats.max_health = 100
	stats.health = 100

func activate():
	print("Психопат активирован!")
	await get_tree().create_timer(2).timeout
	is_active = true


func _physics_process(_delta):
	if dead or not is_active:
		return
	
	player = NetSync.nearest_player(self)
	
	if not player:
		return
	
	var direction = global_position.direction_to(player.global_position)
	var distance = global_position.distance_to(player.global_position)
	
	# Поворачиваемся к игроку
	rotation = direction.angle() + PI/2.0
	
	# Просто бежим к игроку
	velocity = direction * move_speed
	move_and_slide()
	
	Torso_sprite.play("Axe")
	Legs_sprite.play("Walk")
	
	if distance < 30:
		player.play_psycho_sound()
		player.play_dead_sound()
		player.die()

func take_damage(dmg, _from_enemy = false):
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

func die(_from_enemy = false):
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
