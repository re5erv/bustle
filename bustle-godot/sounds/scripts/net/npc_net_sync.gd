extends Node
## Хост считает ИИ и шлёт состояние NPC 20 раз в секунду, клиенты интерполируют.

const INTERVAL := 0.05
const Ballistics := preload("res://scripts/combat/ballistics.gd")

var _npc: Node2D
var _timer := 0.0
var _pos := Vector2.ZERO
var _rot := 0.0


func _ready() -> void:
	_npc = get_parent()
	_pos = _npc.position
	_rot = _npc.rotation
	if not multiplayer.is_server():
		_npc.set_physics_process(false)


func _process(delta: float) -> void:
	if multiplayer.is_server():
		_timer += delta
		if _timer >= INTERVAL and not multiplayer.get_peers().is_empty():
			_timer = 0.0
			_rpc_state.rpc(_npc.position, _npc.rotation, _npc.Torso_sprite.animation,
				_npc.Legs_sprite.animation, _npc.stats.health, _npc.dead)
	else:
		var w := 1.0 - exp(-15.0 * delta)
		_npc.position = _npc.position.lerp(_pos, w)
		_npc.rotation = lerp_angle(_npc.rotation, _rot, w)


@rpc("authority", "call_remote", "unreliable_ordered")
func _rpc_state(pos: Vector2, rot: float, torso: StringName, legs: StringName, health: int, dead: bool) -> void:
	_pos = pos
	_rot = rot
	if _npc.Torso_sprite.animation != torso:
		_npc.Torso_sprite.play(torso)
	if _npc.Legs_sprite.animation != legs:
		_npc.Legs_sprite.play(legs)
	_npc.stats.health = health
	if dead and not _npc.dead:
		_npc.dead = true
		_npc.remove_from_group("talkative")
		var shape := _npc.get_node_or_null("CollisionShape2D")
		if shape:
			shape.queue_free()


func shoot(from: Vector2, angle: float) -> void:
	_rpc_shoot.rpc(from, angle)


@rpc("authority", "call_local", "unreliable")
func _rpc_shoot(from: Vector2, angle: float) -> void:
	_npc.get_node("ShootSound").play()
	Ballistics.fire(_npc, from, angle, 0, true)


@rpc("any_peer", "call_local", "reliable")
func request_activate() -> void:
	if multiplayer.is_server() and _npc.has_method("activate") and not _npc.is_active:
		_npc.activate()


static func attach(npc: Node) -> Node:
	var sync: Node = load("res://scripts/net/npc_net_sync.gd").new()
	sync.name = "NetSync"
	npc.add_child(sync)
	return sync


static func nearest_player(from: Node2D) -> Node2D:
	var best: Node2D = null
	var best_dist := INF
	for p in from.get_tree().get_nodes_in_group("player"):
		var d: float = from.global_position.distance_squared_to(p.global_position)
		if not p.dead and d < best_dist:
			best = p
			best_dist = d
	return best


static func find_player(tree: SceneTree, id: int) -> Node:
	for p in tree.get_nodes_in_group("player"):
		if p.name.to_int() == id:
			return p
	return null
