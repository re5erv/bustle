extends CharacterBody2D
## Бот с конечностями и стойками. Волна 1 — массовка, волна 2 — играет как человек.

const BodyHealth := preload("res://scripts/combat/body_health.gd")
const Ballistics := preload("res://scripts/combat/ballistics.gd")
const Resolver := preload("res://scripts/combat/hit_resolver.gd")
const WEAPON := "Uzi"

var bot_id := -1
var wave := 1
var faction := 0
var nick := ""
var stance := 0
var gear: Dictionary = {}
var dead: bool:
	get: return health != null and health.dead

var health: Node
var _torso: AnimatedSprite2D
var _legs: AnimatedSprite2D
var _label: Label
var _target: Node2D = null
var _wander := Vector2.ZERO
var _think := 0.0
var _react := 0.0
var _cooldown := 0.0
var _ammo := 30
var _under_fire := 0.0
var _sync := 0.0
var _net_pos := Vector2.ZERO
var _net_rot := 0.0


func _ready() -> void:
	add_to_group("bot")
	collision_layer = 2
	collision_mask = 3
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 6.0
	shape.shape = circle
	shape.name = "CollisionShape2D"
	add_child(shape)
	_torso = AnimatedSprite2D.new()
	_torso.sprite_frames = load("res://SpriteFrames/torso/%s.tres" % ["RW1", "SW1"][faction])
	_legs = AnimatedSprite2D.new()
	_legs.sprite_frames = load("res://SpriteFrames/legs/%s.tres" % ["RWL1", "SWL1"][faction])
	_legs.show_behind_parent = true
	add_child(_torso)
	_torso.add_child(_legs)
	_label = Label.new()
	_label.text = nick
	_label.scale = Vector2.ONE * 0.25
	_label.top_level = true
	if wave == 1:
		_label.modulate = Color(0.55, 0.75, 0.95)
	add_child(_label)
	health = BodyHealth.new()
	health.name = "Health"
	add_child(health)
	health.died.connect(_on_died)
	health.hit_taken.connect(func(_from): _under_fire = 4.0)
	_play(_torso, "LarpUzi")
	_net_pos = position


func _play(sprite: AnimatedSprite2D, anim: String) -> void:
	if sprite.sprite_frames.has_animation(anim) and (sprite.animation != StringName(anim) or not sprite.is_playing()):
		sprite.play(anim)


func _process(_delta: float) -> void:
	_label.global_position = global_position + Vector2(-12, -20)
	_torso.scale = Vector2.ONE if dead else [Vector2.ONE, Vector2(0.85, 0.85), Vector2(0.8, 1.25)][stance]


func _physics_process(delta: float) -> void:
	if not multiplayer.is_server():
		var w := 1.0 - exp(-15.0 * delta)
		position = position.lerp(_net_pos, w)
		rotation = lerp_angle(rotation, _net_rot, w)
		return
	health.server_tick(delta, stance, velocity.length() > 1.0, false)
	if dead:
		return
	_under_fire = maxf(_under_fire - delta, 0.0)
	_cooldown = maxf(_cooldown - delta, 0.0)
	_think -= delta
	if _think <= 0.0:
		_think = 0.4
		_decide()
	_act(delta)
	_sync += delta
	if _sync >= 0.066 and not multiplayer.get_peers().is_empty():
		_sync = 0.0
		_rpc_state.rpc(position, rotation, stance, _torso.animation, _legs.animation)


func _decide() -> void:
	var previous := _target
	_target = null
	var best := Balance.value("bot_view_range", 220.0)
	for node in get_tree().get_nodes_in_group("player") + get_tree().get_nodes_in_group("bot"):
		if node == self or node.dead or node.faction == faction or node.get("vehicle") != null:
			continue
		var dist := global_position.distance_to(node.global_position)
		var query := PhysicsRayQueryParameters2D.create(global_position, node.global_position, 1)
		if dist < best and get_world_2d().direct_space_state.intersect_ray(query).is_empty():
			best = dist
			_target = node
	if _target != previous:
		_react = Balance.value("bot%d_reaction" % wave, 0.6)
	if _target == null:
		_wander = Vector2.from_angle(randf() * TAU) if randf() < 0.3 else Vector2.ZERO
		if wave == 2 and not health.bleeding.is_empty():
			health.server_treat("bandage")
	elif wave == 2:
		# Сильный бот маневрирует и ищет низкую стойку под огнём
		_wander = Vector2.from_angle(randf() * TAU) if randf() < 0.4 else Vector2.ZERO
	else:
		_wander = Vector2.ZERO


func _act(delta: float) -> void:
	stance = Resolver.Stance.STAND
	if wave == 2 and _target:
		stance = Resolver.Stance.PRONE if _under_fire > 0.0 else Resolver.Stance.CROUCH
	if health.must_crawl():
		stance = Resolver.Stance.PRONE
	var speed: float = Balance.value("base_move_speed", 120.0) * 0.6 * health.speed_multiplier()
	speed *= Balance.value("stance_%s_speed" % Resolver.STANCES[stance], 1.0)
	velocity = _wander * speed if health.fainted <= 0.0 else Vector2.ZERO
	move_and_slide()
	_play(_legs, "Walk" if velocity.length() > 1.0 else "Larp")
	if _target == null or not is_instance_valid(_target) or health.fainted > 0.0:
		if velocity.length() > 1.0:
			rotation = velocity.angle() + PI / 2.0
		return
	rotation = global_position.direction_to(_target.global_position).angle() + PI / 2.0
	_react -= delta
	if _react > 0.0 or _cooldown > 0.0:
		return
	if _ammo <= 0:
		_ammo = 30
		_cooldown = Balance.value("w_%s_reload" % WEAPON, 1.5)
		return
	_ammo -= 1
	_cooldown = Balance.value("w_%s_rate" % WEAPON, 0.1) * (3.0 if wave == 1 else 1.5)
	var spread := deg_to_rad(Balance.value("bot%d_spread" % wave, 6.0))
	_rpc_fire.rpc(global_position + Vector2.UP.rotated(rotation) * 14.0, rotation + randf_range(-spread, spread))


@rpc("authority", "call_local", "unreliable")
func _rpc_fire(from: Vector2, angle: float) -> void:
	_play(_torso, "ShootUzi")
	Ballistics.fire(self, from, angle, bot_id, false, WEAPON)


@rpc("authority", "call_remote", "unreliable_ordered")
func _rpc_state(pos: Vector2, rot: float, new_stance: int, torso: StringName, legs: StringName) -> void:
	_net_pos = pos
	_net_rot = rot
	stance = new_stance
	if not dead:
		_play(_torso, torso)
		_play(_legs, legs)


func _on_died(killer_id: int) -> void:
	_play(_torso, "Dead")
	_play(_legs, "Larp")
	_label.hide()
	get_node("CollisionShape2D").set_deferred("disabled", true)
	if multiplayer.is_server() and killer_id > 0:
		var killer: Node = get_tree().current_scene.find_player(killer_id)
		if killer:
			killer.inventory.add_kill()
