extends RefCounted
## Единая точка выстрела. Ярких трассеров нет: только слабый воздушный след. Урон наносит хост.

## false — вернуть законсервированные физические пули (без стоек, брони и конечностей)
const USE_HITSCAN := true
const HIT_MASK := 3 # 1 = environment, 2 = characters
const Resolver := preload("res://scripts/combat/hit_resolver.gd")
const BULLET := preload("res://scenes/objects/Bullet.tscn")
const LINER := preload("res://scenes/objects/Liner.tscn")


static func fire(shooter: Node2D, from: Vector2, angle: float, shooter_id: int, enemy: bool,
		weapon_id: String = "Uzi", attachments: Dictionary = {}) -> void:
	var stats: Dictionary = Catalog.weapon_stats(weapon_id, attachments)
	if not stats["explosive"]:
		_eject_casing(shooter)
	if USE_HITSCAN:
		_hitscan(shooter, from, angle, shooter_id, enemy, stats)
	else:
		_physical(shooter, from, angle, shooter_id, enemy)


static func _hitscan(shooter: Node2D, from: Vector2, angle: float, shooter_id: int, enemy: bool, stats: Dictionary) -> void:
	var space := shooter.get_world_2d().direct_space_state
	var to := from + Vector2.UP.rotated(angle) * float(stats["range"])
	var exclude: Array[RID] = []
	var origin := shooter.global_position
	if shooter is CollisionObject2D:
		exclude.append(shooter.get_rid())
	var vehicle: Variant = shooter.get("vehicle")
	if vehicle:
		exclude.append(vehicle.get_rid())
		origin = from
	var server := shooter.multiplayer.is_server()
	var end := to
	# Сначала отрезок от центра стрелка до дула (стрельба в упор сквозь стену), затем полёт
	var segments: Array = [[origin, from], [from, to]]
	for segment in segments:
		var blocked := false
		for attempt in 4:
			var query := PhysicsRayQueryParameters2D.create(segment[0], segment[1], HIT_MASK, exclude)
			var hit := space.intersect_ray(query)
			if hit.is_empty():
				break
			var body: Node2D = hit.collider
			if server and body.get_node_or_null("Health"):
				var chance: float = Resolver.hit_chance(Resolver.stance_of(shooter), Resolver.stance_of(body),
					origin.distance_to(body.global_position))
				var missed: bool = randf() > chance
				if shooter.get("log_hits") == true or body.get("log_hits") == true:
					print("Выстрел: шанс %d%% | дистанция %d px | стойки %s -> %s | %s" % [roundi(chance * 100.0),
						roundi(origin.distance_to(body.global_position)), Resolver.STANCES[Resolver.stance_of(shooter)],
						Resolver.STANCES[Resolver.stance_of(body)], "ПРОМАХ" if missed else "ПОПАЛ"])
				if missed:
					exclude.append(hit.rid) # мимо: пуля летит дальше
					continue
			end = hit.position
			blocked = true
			if server and not stats["explosive"]:
				_apply_hit(shooter, body, hit.position, from, shooter_id, enemy, stats)
			break
		if blocked:
			break
	_draw_trail(shooter.get_tree().current_scene, from, end, stats)
	if stats["explosive"]:
		_flash(shooter.get_tree().current_scene, end, stats["blast"])
		if server:
			Resolver.explode(shooter, end, stats, shooter_id)


static func _apply_hit(shooter: Node2D, body: Node2D, point: Vector2, from: Vector2, shooter_id: int, enemy: bool, stats: Dictionary) -> void:
	if body.is_in_group("vehicle"):
		body.server_hit(stats, point, from.direction_to(point), from.distance_to(point), shooter_id)
		return
	if body.get_node_or_null("Health"):
		# Свой по своему — преступление
		if body.is_in_group("player") and shooter.is_in_group("player") and body.faction == shooter.faction:
			shooter.set_innocent(false)
		Resolver.apply(body, stats, shooter_id, from)
		return
	if not body.has_method("take_damage"):
		return
	body.set_meta("last_shooter", shooter_id)
	var damage := int(stats["damage"])
	if body.is_in_group("Psycho"):
		damage *= 2
	elif body.is_in_group("vincible"):
		damage = 100
	body.take_damage(damage, enemy)
	if body.has_method("play_hit_sound"):
		body.play_hit_sound()


static func _draw_trail(world: Node, from: Vector2, to: Vector2, stats: Dictionary) -> void:
	var line := Line2D.new()
	line.width = 0.8
	var alpha := Balance.value("fx_trail_alpha", 0.18) * (0.4 if stats["silent"] else 1.0)
	line.default_color = Color(0.85, 0.9, 1.0, alpha)
	line.points = PackedVector2Array([from, to])
	line.z_index = 5
	world.add_child(line)
	var tween := line.create_tween()
	tween.tween_property(line, "modulate:a", 0.0, 0.12)
	tween.tween_callback(line.queue_free)


static func _flash(world: Node, pos: Vector2, radius: float) -> void:
	var circle := Polygon2D.new()
	var points := PackedVector2Array()
	for i in 16:
		points.append(Vector2.from_angle(TAU * i / 16.0) * radius)
	circle.polygon = points
	circle.color = Color(1.0, 0.6, 0.2, 0.6)
	circle.position = pos
	circle.z_index = 6
	world.add_child(circle)
	var tween := circle.create_tween()
	tween.tween_property(circle, "modulate:a", 0.0, 0.35)
	tween.tween_callback(circle.queue_free)


static func _physical(shooter: Node2D, from: Vector2, angle: float, shooter_id: int, enemy: bool) -> void:
	var bullet := BULLET.instantiate()
	_strip_sync(bullet)
	bullet.pos = from
	bullet.dir = angle
	bullet.shooter_id = shooter_id
	bullet.enemy_bullet = enemy
	shooter.get_tree().current_scene.add_child(bullet)


static func _eject_casing(shooter: Node2D) -> void:
	var liner: Node2D = LINER.instantiate()
	_strip_sync(liner)
	shooter.get_tree().current_scene.add_child(liner)
	liner.global_position = shooter.global_position + Vector2(randf_range(8, 16), randf_range(-20, -10)).rotated(shooter.rotation)
	liner.rotation = randf_range(-PI, PI)


## Локальные эффекты не должны синхронизироваться по сети
static func _strip_sync(node: Node) -> void:
	var sync := node.get_node_or_null("MultiplayerSynchronizer")
	if sync:
		node.remove_child(sync)
		sync.free()
