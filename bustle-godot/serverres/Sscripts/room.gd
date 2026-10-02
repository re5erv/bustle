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
		# Ждём немного, пока mp_peer готов
		await get_tree().create_timer(0.5).timeout
		add_player_to_room(multiplayer.get_unique_id())
	else:
		server_name_label.text = "Connected"
		# Клиент ждёт, пока WebRTC готов, потом просит состояние
		await get_tree().create_timer(1.0).timeout
		if multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
			request_room_state.rpc_id(1)
		else:
			# Подождём ещё
			multiplayer.connected_to_server.connect(_on_connected, CONNECT_ONE_SHOT)

func _on_connected():
	request_room_state.rpc_id(1)

func _on_peer_connected(peer_id: int):
	add_player_to_room(peer_id)

func _on_peer_disconnected(peer_id: int):
	remove_player_from_room(peer_id)

func add_player_to_room(peer_id: int):
	if peer_id in players_in_room:
		return
	players_in_room.append(peer_id)
	sync_room_state.rpc(players_in_room)
	check_start()

func remove_player_from_room(peer_id: int):
	players_in_room.erase(peer_id)
	sync_room_state.rpc(players_in_room)
	cancel_start()

func check_start():
	if players_in_room.size() >= max_players and not countdown_active:
		countdown_active = true
		start_countdown.rpc()

func cancel_start():
	if countdown_active:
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
	players_in_room = state
	_update_ui()

@rpc("authority", "call_local", "reliable")
func sync_room_state(state: Array):
	players_in_room = state
	_update_ui()

@rpc("authority", "call_local", "reliable")
func start_countdown():
	countdown_active = true
	_run_countdown()

@rpc("authority", "call_local", "reliable")
func cancel_countdown():
	countdown_active = false
	countdown_label.text = ""
	status_label.text = "Waiting for players… %d/%d" % [players_in_room.size(), max_players]

func _run_countdown():
	for i in range(3, 0, -1):
		if not countdown_active:
			return
		countdown_label.text = str(i)
		status_label.text = "Starting in %d…" % i
		await get_tree().create_timer(1.0).timeout
	
	if countdown_active:
		countdown_label.text = "FIGHT!"
		await get_tree().create_timer(0.5).timeout
		_start_game()

func _start_game():
	if multiplayer.is_server():
		start_game.rpc()

@rpc("authority", "call_local", "reliable")
func start_game():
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
	NetworkManager.disconnect_all()
	get_tree().change_scene_to_file("res://scenes/levels/main_menu.tscn")
