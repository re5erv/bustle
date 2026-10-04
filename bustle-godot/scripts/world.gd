extends Node2D

@onready var player_container = $PlayerContainer

func _ready():
	print("=== World._ready ===")
	print("  is_server: ", multiplayer.is_server())
	print("  my_id: ", multiplayer.get_unique_id())
	
	if multiplayer.is_server():
		await get_tree().create_timer(1.5).timeout
		spawn_player(multiplayer.get_unique_id())
	else:
		NetworkManager.server_disconnected.connect(_on_server_disconnected)
		await get_tree().create_timer(1.5).timeout
		request_spawn.rpc_id(1)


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
	print("=== spawn_player: ", peer_id, " ===")
	var player_scene = preload("res://scenes/objects/playerRC.tscn")
	var player = player_scene.instantiate()
	player.name = str(peer_id)
	player.set_multiplayer_authority(peer_id)
	player_container.add_child(player)
	
	var offset = Vector2(randf_range(-20, 20), randf_range(-20, 20))
	player.global_position = player_container.position + offset
