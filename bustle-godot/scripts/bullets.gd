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
		$Collision.play()
		queue_free()
