extends Control

@onready var server_list = $MarginContainer/VBoxContainer/ScrollContainer/ServerList
@onready var host_button = $MarginContainer/VBoxContainer/HBoxContainer/HostButton
@onready var refresh_button = $MarginContainer/VBoxContainer/HBoxContainer/RefreshButton
@onready var status_label = $MarginContainer/VBoxContainer/StatusLabel

const MASTER_URL = "https://ms-bustle.reservdev.ru"
const SERVER_ENTRY = preload("res://serverres/SUI/server_entry.tscn")
const ROOM_SCENE = "res://serverres/SUI/room.tscn"

var is_loading = false

func _ready():
	host_button.pressed.connect(_on_host_pressed)
	refresh_button.pressed.connect(_on_refresh_pressed)
	
	NetworkManager.webrtc_ready.connect(_on_webrtc_ready, CONNECT_ONE_SHOT)
	NetworkManager.connection_failed.connect(_on_connection_failed)
	
	_on_refresh_pressed()

func _on_refresh_pressed():
	if is_loading: return
	is_loading = true
	status_label.text = "Loading servers..."
	
	for child in server_list.get_children():
		child.queue_free()
	
	var http = HTTPRequest.new()
	http.timeout = 5.0
	add_child(http)
	http.request_completed.connect(_on_servers_received.bind(http))
	http.request(MASTER_URL + "/servers")

func _on_servers_received(_result, response_code, _headers, body, http):
	http.queue_free()
	is_loading = false
	
	if response_code != 200:
		status_label.text = "Server not responding"
		return
	
	var response = JSON.parse_string(body.get_string_from_utf8())
	if response == null or not response.has("servers"):
		status_label.text = "Invalid response"
		return
	
	var servers = response["servers"]
	if servers.size() == 0:
		status_label.text = "No servers online. Host your own!"
		return
	
	status_label.text = "Found " + str(servers.size()) + " servers"
	
	for server in servers:
		var entry = SERVER_ENTRY.instantiate()
		server_list.add_child(entry)
		entry.setup(server)
		entry.join_pressed.connect(_on_server_join)

func _on_server_join(server_data):
	var server_name = server_data.get("name", "server")
	var room_id = server_data.get("room", "room_" + server_name)
	status_label.text = "Joining " + server_name + "..."
	print("Joining room: ", room_id)
	
	NetworkManager.start_webrtc(false, room_id)

func _on_host_pressed():
	print("=== HOST PRESSED ===")
	status_label.text = "Hosting..."
	
	# Регистрируем на мастере
	NetworkManager.start_server("Reserv's Server")
	
	# Запускаем WebRTC как хост
	NetworkManager.start_webrtc(true, NetworkManager.current_room)

func _on_webrtc_ready():
	status_label.text = "Connected! Loading room..."
	await get_tree().create_timer(0.5).timeout
	get_tree().change_scene_to_file(ROOM_SCENE)

func _on_connection_failed():
	status_label.text = "Connection failed"
