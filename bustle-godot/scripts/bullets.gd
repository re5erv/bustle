extends CharacterBody2D

var pos: Vector2
var dir: float
var speed = 500
var max_distance = 500
var start_pos: Vector2

func _ready():
	global_position = pos
	rotation = dir
	start_pos = global_position

func _physics_process(_delta):
	velocity = Vector2(0, -speed).rotated(rotation)
	move_and_slide()
	
	if global_position.distance_to(start_pos) > max_distance:
		queue_free()
	
	if get_slide_collision_count() > 0:
		# Находим игрока
		var players = get_tree().get_nodes_in_group("player")
		for player in players:
			if player.has_method("play_collision_sound"):
				player.play_collision_sound()
		queue_free()
