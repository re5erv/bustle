extends Control

@onready var server_name_label: Label = $MarginContainer/VBoxContainer/ServerName
@onready var status_label: Label = $MarginContainer/VBoxContainer/StatusLabel
@onready var player_list: Container = $MarginContainer/VBoxContainer/PlayerContainer
@onready var leave_button: Button = $MarginContainer/VBoxContainer/HBoxContainer/LeaveButton
@onready var countdown_label: Label = $MarginContainer/CountdownLabel

const PLAYER_LABEL = preload("res://serverres/SUI/playerlabel.tscn")
const WORLD_SCENE = "res://scenes/levels/Prevworld.tscn"

var players_in_room: Array = []
var max_players: int = 2
var countdown_active: bool = false


func _ready():
	leave_button.pressed.connect(_on_leave_pressed)
	countdown_label.text = ""
	
	if multiplayer.is_server():
		server_name_label.text = NetworkManager.server_name
		multiplayer.peer_connected.connect(_on_peer_connected)
		multiplayer.peer_disconnected.connect(_on_peer_disconnected)
		add_player_to_room(multiplayer.get_unique_id())
	else:
		server_name_label.text = "Connected"
		NetworkManager.server_disconnected.connect(_on_server_disconnected)
		await get_tree().create_timer(1.0).timeout
		if not is_inside_tree():
			return
		if multiplayer.multiplayer_peer != null and multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
			request_room_state.rpc_id(1)
		else:
			multiplayer.connected_to_server.connect(_on_connected, CONNECT_ONE_SHOT)


func _on_connected():
	request_room_state.rpc_id(1)


func _on_server_disconnected():
	print("[ROOM] Host disconnected, returning to lobby")
	countdown_active = false
	if is_instance_valid(countdown_label):
		countdown_label.text = ""
	if is_instance_valid(status_label):
		status_label.text = "Host disconnected!"
	
	await get_tree().create_timer(1.0).timeout
	if is_inside_tree():
		get_tree().change_scene_to_file("res://serverres/SUI/lobby.tscn")


func _on_peer_connected(peer_id: int):
	print("[ROOM] Peer connected: ", peer_id)
	add_player_to_room(peer_id)


func _on_peer_disconnected(peer_id: int):
	remove_player_from_room(peer_id)


func add_player_to_room(peer_id: int):
	if peer_id in players_in_room:
		return
	
	if players_in_room.size() >= max_players:
		if multiplayer.is_server() and peer_id != multiplayer.get_unique_id():
			print("[ROOM] Room full, kicking ", peer_id)
			multiplayer.multiplayer_peer.disconnect_peer(peer_id)
		return
	
	players_in_room.append(peer_id)
	print("[ROOM] add_player_to_room: ", peer_id, " size=", players_in_room.size())
	
	if peer_id != multiplayer.get_unique_id():
		await get_tree().create_timer(1.5).timeout
		if not is_inside_tree():
			return
	
	if multiplayer.is_server():
		NetworkManager.update_player_count()
	
	sync_room_state.rpc(players_in_room)
	check_start()


func remove_player_from_room(peer_id: int):
	players_in_room.erase(peer_id)
	print("[ROOM] remove_player_from_room: ", peer_id, " size=", players_in_room.size())
	
	if multiplayer.is_server():
		NetworkManager.update_player_count()
	
	sync_room_state.rpc(players_in_room)
	cancel_start()


func check_start():
	if players_in_room.size() >= max_players and not countdown_active:
		countdown_active = true
		start_countdown.rpc()


func cancel_start():
	countdown_active = false
	cancel_countdown.rpc()


@rpc("any_peer", "call_remote", "reliable")
func request_room_state():
	if not multiplayer.is_server():
		return
	var sender = multiplayer.get_remote_sender_id()
	room_state_to_client.rpc_id(sender, players_in_room)


@rpc("authority", "call_local", "reliable")
func room_state_to_client(state: Array):
	print("[ROOM] Client received state: ", state)
	players_in_room = state
	_update_ui()


@rpc("authority", "call_local", "reliable")
func sync_room_state(state: Array):
	players_in_room = state
	_update_ui()


@rpc("authority", "call_local", "reliable")
func start_countdown():
	print("[ROOM] start_countdown on peer ", multiplayer.get_unique_id())
	countdown_active = true
	_run_countdown()


@rpc("authority", "call_local", "reliable")
func cancel_countdown():
	print("[ROOM] cancel_countdown on peer ", multiplayer.get_unique_id())
	countdown_active = false
	countdown_label.text = ""
	status_label.text = "Waiting for players… %d/%d" % [players_in_room.size(), max_players]


func _run_countdown():
	for i in range(10, 0, -1):
		if not countdown_active:
			countdown_label.text = ""
			return
		countdown_label.text = str(i)
		status_label.text = "Starting in %d…" % i
		await get_tree().create_timer(1.0).timeout
		if not is_inside_tree():
			return
	
	if countdown_active and is_inside_tree():
		countdown_label.text = "FIGHT!"
		await get_tree().create_timer(0.5).timeout
		if not is_inside_tree():
			return
		_start_game()


func _start_game():
	if not multiplayer.is_server():
		return
	# Сервер шлёт команду клиентам (без call_local)
	start_game.rpc()
	# Ждём, чтобы клиент загрузил World ПЕРВЫМ
	await get_tree().create_timer(1.0).timeout
	if not is_inside_tree():
		return
	_do_change_scene()


@rpc("authority", "call_remote", "reliable")
func start_game():
	print("[ROOM] start_game RPC on peer ", multiplayer.get_unique_id())
	# Клиент грузит World сразу
	_do_change_scene()


func _do_change_scene():
	if not is_inside_tree():
		return
	
	if multiplayer.peer_connected.is_connected(_on_peer_connected):
		multiplayer.peer_connected.disconnect(_on_peer_connected)
	if multiplayer.peer_disconnected.is_connected(_on_peer_disconnected):
		multiplayer.peer_disconnected.disconnect(_on_peer_disconnected)
	
	get_tree().change_scene_to_file(WORLD_SCENE)


func _update_ui():
	for child in player_list.get_children():
		child.queue_free()
	
	for peer_id in players_in_room:
		var entry = PLAYER_LABEL.instantiate()
		player_list.add_child(entry)
		if entry.has_method("setup"):
			entry.setup("Player " + str(peer_id), peer_id == 1)
	
	status_label.text = "Waiting for players… %d/%d" % [players_in_room.size(), max_players]


func _on_leave_pressed():
	if multiplayer.peer_connected.is_connected(_on_peer_connected):
		multiplayer.peer_connected.disconnect(_on_peer_connected)
	if multiplayer.peer_disconnected.is_connected(_on_peer_disconnected):
		multiplayer.peer_disconnected.disconnect(_on_peer_disconnected)
	
	NetworkManager.disconnect_all()
	get_tree().change_scene_to_file("res://serverres/SUI/lobby.tscn")
