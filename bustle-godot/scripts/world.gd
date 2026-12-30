extends Node2D

@export var spawn_distance: float = 300.0
@export var max_rounds: int = 3
@export var respawn_delay: float = 3.0

@onready var player_container = $PlayerContainer
@onready var match_score = $MatchScore

var match_active: bool = true
var match_ended: bool = false


func _ready():
	print("=== World._ready ===")
	print("  is_server: ", multiplayer.is_server())
	print("  my_id: ", multiplayer.get_unique_id())
	
	match_score.max_rounds = max_rounds
	match_score.reset()
	match_active = true
	match_ended = false
	
	# Даём один кадр, чтобы MultiplayerSpawner встал в дерево
	await get_tree().process_frame
	
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.peer_connected.connect(_on_peer_connected)
	
	if multiplayer.is_server():
		spawn_player(multiplayer.get_unique_id())
		for peer_id in multiplayer.get_peers():
			spawn_player(peer_id)
	else:
		NetworkManager.server_disconnected.connect(_on_server_disconnected)
		# Клиент НЕ шлёт request_spawn — сервер сам его заспавнит


func _on_peer_connected(peer_id: int):
	if not multiplayer.is_server():
		return
	print("[WORLD] Peer connected: ", peer_id)
	# Ждём немного, чтобы клиент успел загрузить World
	await get_tree().create_timer(0.5).timeout
	if not is_inside_tree():
		return
	if not player_container.has_node(str(peer_id)):
		spawn_player(peer_id)


func _on_peer_disconnected(id: int):
	print("[WORLD] Peer disconnected: ", id)
	var p = player_container.get_node_or_null(str(id))
	if p:
		var sync = p.get_node_or_null("MultiplayerSynchronizer")
		if sync:
			sync.public_visibility = false
			sync.set_process_mode(Node.PROCESS_MODE_DISABLED)
		p.queue_free()


func _on_server_disconnected():
	print("[WORLD] Host disconnected, returning to lobby")
	await get_tree().create_timer(1.0).timeout
	if is_inside_tree():
		get_tree().change_scene_to_file("res://serverres/SUI/lobby.tscn")


func spawn_player(peer_id: int):
	if player_container.has_node(str(peer_id)):
		return
	
	var player_scene = preload("res://scenes/objects/playerRC.tscn")
	var player = player_scene.instantiate()
	player.name = str(peer_id)
	
	player_container.add_child(player)
	var slot = player_container.get_child_count() - 1
	force_position.rpc(peer_id, _spawn_point(slot), 0.0)
	
	if peer_id != multiplayer.get_unique_id():
		send_score_to.rpc_id(peer_id, match_score.scores)
	else:
		_update_scoreboard()


## Marker2D из группы "spawn_point", а без них две исходные точки (слева и справа)
func _spawn_point(slot: int) -> Vector2:
	var points: Array[Vector2] = []
	for marker in get_tree().get_nodes_in_group("spawn_point"):
		points.append(player_container.to_local(marker.global_position))
	if points.is_empty():
		points = [Vector2(-spawn_distance, 0), Vector2(spawn_distance, 0)]
	# Если игроков больше, чем точек, ставим их рядом со смещением по вертикали
	var round_index := int(slot / points.size())
	var step := int((round_index + 1) / 2.0)
	var side := 1.0 if round_index % 2 == 1 else -1.0
	return points[slot % points.size()] + Vector2(0, 20.0 * step * side)


@rpc("authority", "call_local", "reliable")
func force_position(peer_id: int, pos: Vector2, rot: float):
	var p = player_container.get_node_or_null(str(peer_id))
	if p:
		p.teleport(pos, rot)


@rpc("authority", "call_remote", "reliable")
func send_score_to(scores: Dictionary):
	match_score.scores = scores
	_update_scoreboard()


func register_kill(killer_id: int, victim_id: int):
	if not multiplayer.is_server():
		return
	if match_ended:
		return
	
	print("[MATCH] Kill: ", killer_id, " -> ", victim_id)
	
	if killer_id == 0 or killer_id == victim_id:
		_respawn_later(victim_id)
		return
	
	var winner_reached_max = match_score.add_win(killer_id)
	print("[MATCH] Score: ", match_score.scores)
	
	sync_score.rpc(match_score.scores)
	
	if winner_reached_max:
		end_match(killer_id)
	else:
		_respawn_later(victim_id)


func _respawn_later(peer_id: int):
	await get_tree().create_timer(respawn_delay).timeout
	if match_ended or not is_inside_tree():
		return
	var p = player_container.get_node_or_null(str(peer_id))
	if p:
		force_position.rpc(peer_id, _spawn_point(randi() % 16), 0.0)
		p.combat.server_respawn()


@rpc("authority", "call_local", "reliable")
func sync_score(scores: Dictionary):
	print("[WORLD] sync_score on peer ", multiplayer.get_unique_id(), " -> ", scores)
	match_score.scores = scores
	_update_scoreboard()


func _update_scoreboard():
	var local_id = multiplayer.get_unique_id()
	var local_player = player_container.get_node_or_null(str(local_id))
	if not local_player:
		return
	
	var hud_layer = local_player.get_node_or_null("HudLayer")
	if not hud_layer:
		return
	
	for child in hud_layer.find_children("*", "Control", true, false):
		if child.has_method("update_score"):
			child.update_score(match_score.scores)
			return


func end_match(winner_id: int):
	match_ended = true
	match_active = false
	print("[MATCH] Match over! Winner: ", winner_id)
	show_match_end.rpc(winner_id)
	
	await get_tree().create_timer(3.0).timeout
	if not is_inside_tree():
		return
	
	return_to_lobby_remote.rpc()
	await get_tree().create_timer(0.3).timeout
	return_to_lobby_local()


@rpc("authority", "call_local", "reliable")
func show_match_end(winner_id: int):
	var local_id = multiplayer.get_unique_id()
	var local_player = player_container.get_node_or_null(str(local_id))
	if not local_player:
		return
	
	var hud_layer = local_player.get_node_or_null("HudLayer")
	if not hud_layer:
		return
	
	for child in hud_layer.find_children("*", "Control", true, false):
		if child.has_method("show_match_end"):
			child.show_match_end(winner_id, local_id)
			return


@rpc("authority", "call_remote", "reliable")
func return_to_lobby_remote():
	return_to_lobby_local()


func return_to_lobby_local():
	print("[WORLD] Returning to lobby on peer ", multiplayer.get_unique_id())
	
	for p in player_container.get_children():
		var sync = p.get_node_or_null("MultiplayerSynchronizer")
		if sync:
			sync.public_visibility = false
			sync.set_process_mode(Node.PROCESS_MODE_DISABLED)
	
	await get_tree().physics_frame
	await get_tree().physics_frame
	
	if NetworkManager:
		NetworkManager.disconnect_all()
	
	if is_inside_tree():
		get_tree().change_scene_to_file("res://serverres/SUI/lobby.tscn")
