extends Node2D

@export var enemy_scene = preload("res://scenes/objects/EnemySW.tscn")
@export var spawn_timer = 5.0
@export var max_enemies = 5

var enemies = []
var timer = Timer.new()

func _ready():
	var net_spawner = MultiplayerSpawner.new()
	net_spawner.name = name + "_Net"
	net_spawner.add_spawnable_scene(enemy_scene.resource_path)
	get_parent().add_child.call_deferred(net_spawner)
	net_spawner.tree_entered.connect(func(): net_spawner.spawn_path = NodePath(".."))
	if not multiplayer.is_server():
		return
	
	
	add_child(timer)
	timer.wait_time = spawn_timer
	timer.timeout.connect(_on_timer_timeout)
	timer.start()
	

func _on_timer_timeout():
	# Удаляем мёртвых врагов из списка
	enemies = enemies.filter(func(e): return e != null and not e.dead)
	
	
	if enemies.size() < max_enemies:
		var enemy = enemy_scene.instantiate()
		var offset = Vector2(randf_range(-50, 50), randf_range(-50, 50))
		enemy.global_position = global_position + offset
		get_parent().add_child(enemy, true)
		enemies.append(enemy)
		
	else:
		print("Максимум врагов: ", max_enemies)
