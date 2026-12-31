extends RefCounted
## Правила попаданий из альманаха. Вызывается только на хосте.

enum Stance { STAND, CROUCH, PRONE }
const STANCES: Array[String] = ["stand", "crouch", "prone"]


static func stance_of(node: Object) -> int:
	var v: Variant = node.get("stance")
	return v if v != null else Stance.STAND


## Матрица стоек + сближение снимает штраф
static func hit_chance(shooter: int, target: int, dist: float) -> float:
	if shooter == Stance.PRONE:
		return Balance.value("hit_prone_all", 1.0)
	var base := Balance.value("hit_%s_%s" % [STANCES[shooter], STANCES[target]], 1.0)
	if target == Stance.STAND:
		return base
	var close := Balance.value("prone_close_range" if target == Stance.PRONE else "crouch_close_range")
	var mid := Balance.value("mid_range_dist")
	return lerpf(1.0, base, clampf((dist - close) / maxf(mid - close, 1.0), 0.0, 1.0))


static func roll_part(stance: int) -> String:
	var prefix := "part_%s_" % STANCES[stance]
	var roll := randf()
	var sum := 0.0
	for group in ["head", "torso", "arms", "legs"]:
		sum += Balance.value(prefix + group)
		if roll <= sum:
			match group:
				"arms": return "arm_l" if randf() < 0.5 else "arm_r"
				"legs": return "leg_l" if randf() < 0.5 else "leg_r"
			return group
	return "torso"


## Броня и шлем, затем урон в Health цели
static func apply(target: Node2D, stats: Dictionary, shooter_id: int, from: Vector2, part: String = "") -> void:
	var health := target.get_node_or_null("Health")
	if health == null or health.dead:
		return
	if part == "":
		part = roll_part(stance_of(target))
	var damage: float = stats["damage"]
	var gear: Dictionary = target.get("gear") if target.get("gear") != null else {}
	if part == "head":
		if Catalog.entry("gear", gear.get("head", {}).get("id", "")).get("helmet", false):
			_helmet(target, health, stats, shooter_id, from)
			return
		damage *= Balance.value("head_damage_mult", 1.0)
	else:
		var slots: Array = {"torso": ["vest", "jacket"], "arm_l": ["jacket"], "arm_r": ["jacket"],
			"leg_l": ["pants"], "leg_r": ["pants"]}[part]
		for slot in slots:
			if gear.has(slot):
				damage *= 1.0 - Balance.value("gear_%s_armor" % gear[slot]["id"]) * _condition(gear[slot])
				_wear(target, slot)
	health.server_hit(part, damage, shooter_id, from)


static func _helmet(target: Node2D, health: Node, stats: Dictionary, shooter_id: int, from: Vector2) -> void:
	_wear(target, "head")
	if stats["caliber"] == "light":
		if randf() < Balance.value("helmet_light_concussion"):
			health.server_concuss(0.7)
		health.server_hit("head", 0.0, shooter_id, from)
		return
	var ricochet := Balance.value("helmet_rifle_ricochet")
	var concuss := Balance.value("helmet_rifle_concussion")
	var roll := randf() * (ricochet + concuss + Balance.value("helmet_rifle_lethal"))
	if roll < ricochet:
		health.server_hit("head", 0.0, shooter_id, from)
	elif roll < ricochet + concuss:
		health.server_concuss(1.0)
		health.server_hit("head", 5.0, shooter_id, from)
	else:
		health.server_hit("head", 9999.0, shooter_id, from)


static func _condition(item: Dictionary) -> float:
	return float(item.get("cond", 0)) / maxf(Balance.value("gear_condition_steps", 3.0), 1.0)


static func _wear(target: Node, slot: String) -> void:
	var inventory := target.get_node_or_null("Inventory")
	if inventory and randf() < 0.35:
		inventory.server_wear(slot)


## Взрыв: урон и контузия по всем в радиусе
static func explode(world: Node, pos: Vector2, stats: Dictionary, shooter_id: int) -> void:
	var tree := world.get_tree()
	var radius: float = maxf(stats["blast"], 8.0)
	for node in tree.get_nodes_in_group("player") + tree.get_nodes_in_group("bot"):
		var dist: float = pos.distance_to(node.global_position)
		var health: Node = node.get_node_or_null("Health")
		if health == null or health.dead or dist > radius * 2.0:
			continue
		health.server_concuss(1.0 - dist / (radius * 2.0))
		if dist <= radius:
			var damaged := stats.duplicate()
			damaged["damage"] = stats["damage"] * (1.0 - dist / radius * 0.6)
			apply(node, damaged, shooter_id, pos, "torso")
	for vehicle in tree.get_nodes_in_group("vehicle"):
		if pos.distance_to(vehicle.global_position) <= radius:
			vehicle.server_hit(stats, pos, pos.direction_to(vehicle.global_position), 0.0, shooter_id)
