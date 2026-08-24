extends Area2D

var pos: Vector2
var dir: float
var speed = 500
var max_distance = 500
var start_pos: Vector2

func _ready():
	global_position = pos
	rotation = dir
	start_pos = global_position

func _physics_process(delta):
	position += Vector2(0, -speed).rotated(rotation) * delta
	
	if global_position.distance_to(start_pos) > max_distance:
		queue_free()

func _on_body_entered(body):
	if body is TileMap or body.is_in_group("tree"):
		queue_free()
