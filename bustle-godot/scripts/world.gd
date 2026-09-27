extends Node2D

@onready var player_container = $PlayerContainer

func _ready():
	print("=== World._ready ===")
	print("  is_server: ", multiplayer.is_server())
	print("  my_id: ", multiplayer.get_unique_id())
	print("  pending_ip: ", NetworkManager.pending_ip)
	
	# ВАЖНО: сначала проверяем pending_ip — это клиент, который ещё не подключился.
	# multiplayer.is_server() до установки peer возвращает true, поэтому
	# проверять его первым нельзя.
	if NetworkManager.pending_ip != "":
		print("  -> client mode: connecting to ", NetworkManager.pending_ip)
		NetworkManager.client_connected.connect(_on_connected_to_server, CONNECT_ONE_SHOT)
		NetworkManager.start_client(NetworkManager.pending_ip)
		NetworkManager.pending_ip = ""
	elif multiplayer.is_server():
		print("  -> host mode: spawning self")
		spawn_player(multiplayer.get_unique_id())
	else:
		# Уже подключён (перезаход в World)
		request_spawn.rpc_id(1)



func _on_connected_to_server():
	request_spawn.rpc_id(1)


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
