extends RefCounted
## Единая точка выстрела. Урон наносит только хост.

## false — вернуть законсервированные физические пули (Bullet.tscn + bullets.gd)
const USE_TRACERS := true
const RANGE := 250.0
const HIT_MASK := 3 # 1 = environment, 2 = characters
const BULLET := preload("res://scenes/objects/Bullet.tscn")
const LINER := preload("res://scenes/objects/Liner.tscn")


static func fire(shooter: Node2D, from: Vector2, angle: float, shooter_id: int, enemy: bool) -> void:
	_eject_casing(shooter)
	if USE_TRACERS:
		_hitscan(shooter, from, angle, shooter_id, enemy)
	else:
		_physical(shooter, from, angle, shooter_id, enemy)


static func _hitscan(shooter: Node2D, from: Vector2, angle: float, shooter_id: int, enemy: bool) -> void:
	var space := shooter.get_world_2d().direct_space_state
	var to := from + Vector2.UP.rotated(angle) * RANGE
	# Луч начинаем от центра стрелка, чтобы нельзя было стрелять сквозь стену в упор
	var query := PhysicsRayQueryParameters2D.create(shooter.global_position, from, HIT_MASK, [shooter.get_rid()])
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		query.from = from
		query.to = to
		hit = space.intersect_ray(query)
	var end: Vector2 = hit.get("position", to)
	_draw_tracer(shooter.get_tree().current_scene, from, end)
	if not hit.is_empty() and shooter.multiplayer.is_server():
		_apply_hit(hit.collider, shooter_id, enemy)


static func _apply_hit(body: Node, shooter_id: int, enemy: bool) -> void:
	if body.is_in_group("player"):
		body.take_damage(10, shooter_id)
		return
	if not body.has_method("take_damage"):
		return
	body.set_meta("last_shooter", shooter_id)
	var dmg := 10
	if body.is_in_group("Psycho"):
		dmg = 20
	elif body.is_in_group("vincible"):
		dmg = 100
	body.take_damage(dmg, enemy)
	if body.has_method("play_hit_sound"):
		body.play_hit_sound()


static func _draw_tracer(world: Node, from: Vector2, to: Vector2) -> void:
	var line := Line2D.new()
	line.width = 0.8
	line.default_color = Color(1.0, 0.85, 0.4, 0.9)
	line.z_index = 5
	line.top_level = true
	# Короткий отрезок, летящий от дула к точке попадания
	var tail := minf(24.0, from.distance_to(to))
	var dir := from.direction_to(to)
	line.points = PackedVector2Array([Vector2.ZERO, dir * tail])
	world.add_child(line)
	line.global_position = from
	var time := from.distance_to(to) / 2500.0
	var tween := line.create_tween()
	tween.tween_property(line, "global_position", to - dir * tail, time)
	tween.tween_property(line, "modulate:a", 0.0, 0.05)
	tween.tween_callback(line.queue_free)


static func _physical(shooter: Node2D, from: Vector2, angle: float, shooter_id: int, enemy: bool) -> void:
	var bullet := BULLET.instantiate()
	# Пули локальные у каждого пира, синхронизатор им не нужен
	var sync := bullet.get_node_or_null("MultiplayerSynchronizer")
	if sync:
		bullet.remove_child(sync)
		sync.free()
	bullet.pos = from
	bullet.dir = angle
	bullet.shooter_id = shooter_id
	bullet.enemy_bullet = enemy
	shooter.get_tree().current_scene.add_child(bullet)


static func _eject_casing(shooter: Node2D) -> void:
	var liner: Node2D = LINER.instantiate()
	# Не в DebrisContainer: GilzaSpawner размножил бы гильзы хоста у клиентов
	# Гильза локальная: синхронизатор из Liner.tscn убираем, иначе ошибки "Node not found"
	var sync := liner.get_node_or_null("MultiplayerSynchronizer")
	if sync:
		liner.remove_child(sync)
		sync.free()
	shooter.get_tree().current_scene.add_child(liner)
	liner.global_position = shooter.global_position + Vector2(randf_range(8, 16), randf_range(-20, -10)).rotated(shooter.rotation)
	liner.rotation = randf_range(-PI, PI)
