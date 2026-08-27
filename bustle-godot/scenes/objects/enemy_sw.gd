extends CharacterBody2D

@export var fire_rate = 0.1
@export var attack_range = 500

@onready var Torso_sprite = $Torso
@onready var Legs_sprite = $Torso/Legs
@onready var shoot_pos = $ShootPos
@onready var shoot_sound = $ShootSound
@onready var bullet_scene = preload("res://scenes/objects/Bullet.tscn")

var player = null
var shoot_timer = 0.0
var ammo = 32
var max_ammo = 32
var is_reloading = false

func _ready():
	add_to_group("enemies")
	Torso_sprite.play("LarpUzi")
	Legs_sprite.play("Larp")

func _physics_process(delta):
	if not player:
		player = get_tree().get_first_node_in_group("player")
	
	if not player:
		return
	
	var direction = global_position.direction_to(player.global_position)
	var distance = global_position.distance_to(player.global_position)
	
	rotation = direction.angle() + PI/2.0
	
	if is_reloading:
		return
	
	Torso_sprite.play("LarpUzi")
	Legs_sprite.play("Larp")
	
	if distance < attack_range:
		shoot_timer += delta
		if shoot_timer >= fire_rate and ammo > 0:
			shoot_timer = 0.0
			shoot()
		elif ammo <= 0:
			reload()

func shoot():
	ammo -= 1
	var bullet = bullet_scene.instantiate()
	bullet.visible = true
	bullet.pos = shoot_pos.global_position
	bullet.dir = rotation
	get_parent().add_child(bullet)
	shoot_sound.play()

func reload():
	is_reloading = true
	Torso_sprite.play("ReloadUzi")
	await Torso_sprite.animation_finished
	ammo = max_ammo
	is_reloading = false
	Torso_sprite.play("LarpUzi")
