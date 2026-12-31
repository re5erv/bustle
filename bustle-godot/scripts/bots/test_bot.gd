extends "res://scripts/bots/bot.gd"
## Тестовая турель: стоит на месте и стреляет, когда игрок подходит. Выстрелы пишутся в Output.

@export var trigger_range: float = 220.0
@export var fire_interval: float = 0.6
@export_enum("Стоя", "Присяд", "Лёжа") var test_stance: int = 0

var log_hits: bool = true


func _ready() -> void:
	bot_id = -100
	faction = 1
	wave = 1
	nick = "[БОТ] Мишень"
	super._ready()
	health.died.connect(_revive)


func _decide() -> void:
	_target = null
	var best: float = trigger_range
	for node in get_tree().get_nodes_in_group("player"):
		var dist: float = global_position.distance_to(node.global_position)
		var query := PhysicsRayQueryParameters2D.create(global_position, node.global_position, 1)
		if not node.dead and dist < best and get_world_2d().direct_space_state.intersect_ray(query).is_empty():
			best = dist
			_target = node


func _act(_delta: float) -> void:
	stance = test_stance
	velocity = Vector2.ZERO
	if _target == null or not is_instance_valid(_target):
		return
	rotation = global_position.direction_to(_target.global_position).angle() + PI / 2.0
	if _cooldown <= 0.0:
		_cooldown = fire_interval
		# Без разброса: промахи дают только правила стоек и дистанции
		_rpc_fire.rpc(global_position + Vector2.UP.rotated(rotation) * 14.0, rotation)


func _revive(_killer_id: int) -> void:
	await get_tree().create_timer(3.0).timeout
	health.server_reset()
	get_node("CollisionShape2D").set_deferred("disabled", false)
	_label.show()
	_play(_torso, "LarpUzi")
