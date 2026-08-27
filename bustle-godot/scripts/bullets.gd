extends CharacterBody2D

@onready var hit_area = $Area2D

var pos: Vector2
var dir: float
var speed = 500
var max_distance = 500
var start_pos: Vector2
var can_hit = true

func _ready():
	global_position = pos
	rotation = dir
	start_pos = global_position
	
	# Настраиваем Area2D
	hit_area.body_entered.connect(_on_hit_area_body_entered)
	
	# Отключаем физическое взаимодействие пули
	# Пуля будет лететь, но не толкать игрока
	collision_layer = 0  # Пуля не на физическом слое
	collision_mask = 0   # Пуля не ищет столкновения

func _physics_process(_delta):
	# Двигаем вручную
	position += Vector2(0, -speed).rotated(rotation) * _delta
	
	if global_position.distance_to(start_pos) > max_distance:
		queue_free()

func _on_hit_area_body_entered(body):
	if not can_hit:
		return
	
	can_hit = false
	print("Попадание в: ", body.name)
	
	if body.is_in_group("player"):
		if body.has_method("play_collision_sound"):
			body.play_collision_sound()
	
	queue_free()
