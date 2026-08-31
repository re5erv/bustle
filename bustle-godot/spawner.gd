extends Node2D

@export var enemy_scene = preload("res://scenes/objects/EnemySW.tscn")
@export var spawn_timer = 5.0
@export var max_enemies = 5

var enemies = []
var timer = Timer.new()

func _ready():
	print("Спавнер готов!")
	
	add_child(timer)
	timer.wait_time = spawn_timer
	timer.timeout.connect(_on_timer_timeout)
	timer.start()
	print("Таймер создан и запущен!")

func _on_timer_timeout():
	# Удаляем мёртвых врагов из списка
	enemies = enemies.filter(func(e): return e != null and not e.dead)
	
	print("Таймер сработал! Врагов: ", enemies.size())
	if enemies.size() < max_enemies:
		var enemy = enemy_scene.instantiate()
		var offset = Vector2(randf_range(-50, 50), randf_range(-50, 50))
		enemy.global_position = global_position + offset
		get_parent().add_child(enemy)
		enemies.append(enemy)
		print("Враг заспавнен на позиции: ", enemy.global_position)
	else:
		print("Максимум врагов: ", max_enemies)
