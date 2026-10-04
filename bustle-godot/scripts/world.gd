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
	
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	
	if multiplayer.is_server():
		await get_tree().create_timer(1.5).timeout
		spawn_player(multiplayer.get_unique_id())
	else:
		NetworkManager.server_disconnected.connect(_on_server_disconnected)
		await get_tree().create_timer(1.5).timeout
		request_spawn.rpc_id(1)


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
	get_tree().change_scene_to_file("res://serverres/SUI/lobby.tscn")


@rpc("any_peer", "call_remote", "reliable")
func request_spawn():
	if not multiplayer.is_server():
		return
	var sender = multiplayer.get_remote_sender_id()
	if not player_container.has_node(str(sender)):
		spawn_player(sender)


func spawn_player(peer_id: int):
	if player_container.has_node(str(peer_id)):
		return
	
	var player_scene = preload("res://scenes/objects/playerRC.tscn")
	var player = player_scene.instantiate()
	player.name = str(peer_id)
	
	var spawn_pos: Vector2
	var spawn_rot: float
	if peer_id == 1:
		spawn_pos = Vector2(-spawn_distance, 0)
		spawn_rot = PI / 2.0
	else:
		spawn_pos = Vector2(spawn_distance, 0)
		spawn_rot = -PI / 2.0
	
	player.position = spawn_pos
	player.rotation = spawn_rot
	
	player_container.add_child(player)
	player.set_multiplayer_authority(peer_id)
	
	force_position.rpc(peer_id, spawn_pos, spawn_rot)
	
	if multiplayer.is_server():
		if peer_id != multiplayer.get_unique_id():
			send_score_to.rpc_id(peer_id, match_score.scores)
		else:
			_update_scoreboard()


@rpc("authority", "call_local", "reliable")
func force_position(peer_id: int, pos: Vector2, rot: float):
	var p = player_container.get_node_or_null(str(peer_id))
	if p:
		p.position = pos
		p.rotation = rot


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
	
	var winner_reached_max = match_score.add_win(killer_id)
	print("[MATCH] Score: ", match_score.scores)
	
	sync_score.rpc(match_score.scores)
	
	if winner_reached_max:
		end_match(killer_id)
	else:
		await get_tree().create_timer(respawn_delay).timeout
		respawn_all()

func respawn_all():
	if not multiplayer.is_server():
		return
	if match_ended:
		return
	
	print("[MATCH] Respawning all players")
	
	for child in player_container.get_children():
		var pid = child.name.to_int()
		var spawn_pos: Vector2
		var spawn_rot: float
		if pid == 1:
			spawn_pos = Vector2(-spawn_distance, 0)
			spawn_rot = PI / 2.0
		else:
			spawn_pos = Vector2(spawn_distance, 0)
			spawn_rot = -PI / 2.0
		
		child.position = spawn_pos
		child.rotation = spawn_rot
		force_position.rpc(pid, spawn_pos, spawn_rot)
		
		if child.dead:
			if child.has_method("_reset_state"):
				child._reset_state.rpc()


@rpc("any_peer", "call_remote", "reliable")
func request_respawn():
	request_spawn.rpc_id(1)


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
	
	get_tree().change_scene_to_file("res://serverres/SUI/lobby.tscn")
