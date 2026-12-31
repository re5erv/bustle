extends Node2D
## Мир: спавн игроков, служебные узлы и конец матча.

const Session := preload("res://scripts/world/session.gd")
const BotDirector := preload("res://scripts/bots/bot_director.gd")

@export var spawn_distance: float = 300.0
@export var max_rounds: int = 3 # не используется: победителя определяет Session
@export var respawn_delay: float = 3.0
@export var sandbox: bool = false ## бесконечные жизни и стартовые деньги
@export var bot_fill: int = -1 ## -1 = из balance.json, 0 = без ботов

@onready var player_container = $PlayerContainer
@onready var match_score = $MatchScore

var session: Node


func _ready() -> void:
	match_score.reset()
	# Узлы нужны на всех пирах с одинаковыми именами (для RPC)
	session = Session.new()
	session.name = "Session"
	add_child(session)
	var bots := BotDirector.new()
	bots.name = "Bots"
	add_child(bots)
	await get_tree().process_frame
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	if not multiplayer.is_server():
		NetworkManager.server_disconnected.connect(_on_server_disconnected)
		return
	spawn_player(multiplayer.get_unique_id())
	for peer_id in multiplayer.get_peers():
		spawn_player(peer_id)
	bots.spawn_all(bot_fill, player_container.get_child_count(), player_container.global_position, spawn_distance)


func find_player(id: int) -> Node:
	return player_container.get_node_or_null(str(id))


func spawn_player(peer_id: int) -> void:
	if player_container.has_node(str(peer_id)):
		return
	var player = preload("res://scenes/objects/playerRC.tscn").instantiate()
	player.name = str(peer_id)
	player_container.add_child(player)
	session.server_add_player(player)
	force_position.rpc(peer_id, _spawn_point(player_container.get_child_count() - 1), 0.0)
	if sandbox:
		player.inventory.add_money(5000)


## Marker2D из группы "spawn_point", а без них две точки: слева и справа
func _spawn_point(slot: int) -> Vector2:
	var points: Array[Vector2] = []
	for marker in get_tree().get_nodes_in_group("spawn_point"):
		points.append(player_container.to_local(marker.global_position))
	if points.is_empty():
		points = [Vector2(-spawn_distance, 0), Vector2(spawn_distance, 0)]
	var round_index := floori(float(slot) / points.size())
	var step := floori((round_index + 1) / 2.0)
	var side := 1.0 if round_index % 2 == 1 else -1.0
	return points[slot % points.size()] + Vector2(0, 20.0 * step * side)


@rpc("authority", "call_local", "reliable")
func force_position(peer_id: int, pos: Vector2, rot: float) -> void:
	var p := find_player(peer_id)
	if p:
		p.teleport(pos, rot)


func respawn_later(peer_id: int) -> void:
	await get_tree().create_timer(respawn_delay).timeout
	var p := find_player(peer_id)
	if p and not session.ended:
		force_position.rpc(peer_id, _spawn_point(randi() % 16), 0.0)
		p.combat.server_respawn()


func register_kill(killer_id: int, victim_id: int) -> void:
	if multiplayer.is_server() and killer_id != 0 and killer_id != victim_id:
		match_score.add_win(killer_id)
		sync_score.rpc(match_score.scores)


@rpc("authority", "call_local", "reliable")
func sync_score(scores: Dictionary) -> void:
	match_score.scores = scores
	var hud := _local_hud("update_score")
	if hud:
		hud.update_score(scores)


func _local_hud(method: String) -> Node:
	var player := find_player(multiplayer.get_unique_id())
	var layer: Node = player.get_node_or_null("HudLayer") if player else null
	if layer:
		for child in layer.find_children("*", "Control", true, false):
			if child.has_method(method):
				return child
	return null


func end_match(winner_faction: int) -> void:
	show_match_end.rpc(winner_faction)
	await get_tree().create_timer(4.0).timeout
	if not is_inside_tree():
		return
	return_to_lobby_remote.rpc()
	await get_tree().create_timer(0.3).timeout
	return_to_lobby_local()


@rpc("authority", "call_local", "reliable")
func show_match_end(winner_faction: int) -> void:
	var player := find_player(multiplayer.get_unique_id())
	var hud := _local_hud("show_match_end")
	if player and hud:
		# HUD сравнивает два числа: победитель и "я"
		hud.show_match_end(winner_faction, player.faction)


@rpc("authority", "call_remote", "reliable")
func return_to_lobby_remote() -> void:
	return_to_lobby_local()


func return_to_lobby_local() -> void:
	for p in player_container.get_children():
		var sync = p.get_node_or_null("MultiplayerSynchronizer")
		if sync:
			sync.public_visibility = false
			sync.process_mode = Node.PROCESS_MODE_DISABLED
	await get_tree().physics_frame
	NetworkManager.disconnect_all()
	if is_inside_tree():
		get_tree().change_scene_to_file("res://serverres/SUI/lobby.tscn")


func _on_peer_disconnected(id: int) -> void:
	var p := find_player(id)
	if p:
		p.queue_free()


func _on_server_disconnected() -> void:
	await get_tree().create_timer(1.0).timeout
	if is_inside_tree():
		get_tree().change_scene_to_file("res://serverres/SUI/lobby.tscn")
