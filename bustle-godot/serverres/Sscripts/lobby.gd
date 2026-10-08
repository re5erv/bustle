extends Control

@onready var server_list = $MarginContainer/VBoxContainer/ScrollContainer/ServerList
@onready var host_button = $MarginContainer/VBoxContainer/HBoxContainer/Host
@onready var refresh_button = $MarginContainer/VBoxContainer/HBoxContainer/Refresh
@onready var menu_button = $MarginContainer/VBoxContainer/HBoxContainer/Menu
@onready var status_label = $MarginContainer/VBoxContainer/HBoxContainer2/StatusLabel
@onready var support_button = $MarginContainer/VBoxContainer/HBoxContainer2/MailReserv

const MASTER_URL = "https://ms-bustle.reservdev.ru"
const SERVER_ENTRY = preload("res://serverres/SUI/server_entry.tscn")
const ROOM_SCENE = "res://serverres/SUI/room.tscn"
const RADMIN_URL = "https://radmin-vpn.com/"
const SUPPORT_EMAIL = "dev@reservdev.ru"

var is_loading = false

func _ready():
	host_button.pressed.connect(_on_host_pressed)
	refresh_button.pressed.connect(_on_refresh_pressed)
	menu_button.pressed.connect(_on_menu_pressed)
	support_button.pressed.connect(_on_support_pressed)
	support_button.visible = false
	
	NetworkManager.connection_failed.connect(_on_connection_failed)
	NetworkManager.signaling_ready.connect(_on_signaling_ready, CONNECT_ONE_SHOT)
	NetworkManager.webrtc_ready.connect(_on_webrtc_ready, CONNECT_ONE_SHOT)
	NetworkManager.client_connected.connect(_on_client_connected, CONNECT_ONE_SHOT)
	
	_on_refresh_pressed()

func _on_refresh_pressed():
	if is_loading: return
	is_loading = true
	status_label.text = "Loading servers..."
	support_button.visible = false
	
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
		status_label.text = "Server not responding. Reserv might have forgotten to turn it on."
		support_button.visible = true
		return
	
	var response = JSON.parse_string(body.get_string_from_utf8())
	if response == null or not response.has("servers"):
		status_label.text = "Invalid response from server."
		support_button.visible = true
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

func _on_support_pressed():
	var to = "dev@reservdev.ru"
	var subject = "Bustle: server not responding"
	var body = "Hi Reserv, the server is not responding. Please check the server."
			
	var url = "https://mail.google.com/mail/?view=cm&fs=1"
	url += "&to=" + to.uri_encode()
	url += "&su=" + subject.uri_encode()
	url += "&body=" + body.uri_encode()
			
	OS.shell_open(url)

# ================== JOIN ==================

func _on_server_join(server_data):
	var server_name = server_data.get("name", "server")
	var mode = server_data.get("mode", "webrtc")
	var room_id = server_data.get("room", "")
	var server_ip = server_data.get("ip", "")
	
	status_label.text = "Joining " + server_name + " (" + mode + ")..."
	print("[LOBBY] Join: name=", server_name, " mode=", mode, " ip=", server_ip)
	
	match mode:
		"webrtc":
			NetworkManager.start_webrtc(false, room_id)
		"enet":
			if server_ip == "":
				status_label.text = "Server didn't provide IP"
				return
			NetworkManager.start_client(server_ip)
		"lan":
			if server_ip == "":
				status_label.text = "LAN server IP missing"
				return
			NetworkManager.start_client(server_ip)
		"radmin":
			_show_radmin_dialog(server_data)
		_:
			status_label.text = "Unknown server mode: " + mode

const RADMIN_DIALOG = preload("res://scenes/ui/RadminDialog.tscn")

func _show_radmin_dialog(server_data):
	var dialog = RADMIN_DIALOG.instantiate()
	add_child(dialog)
	dialog.setup(server_data)
	
	dialog.connect_confirmed.connect(func(ip):
		print("[LOBBY] Radmin confirmed, connecting to ", ip)
		NetworkManager.start_client(ip)
	)
	
	dialog.cancelled.connect(func():
		print("[LOBBY] Radmin cancelled")
	)

# ================== HOST / MENU ==================

func _on_host_pressed():
	get_tree().change_scene_to_file("res://serverres/SUI/hostmenu.tscn")

func _on_menu_pressed():
	get_tree().change_scene_to_file("res://scenes/levels/main_menu.tscn")

# ================== NETWORK SIGNALS ==================

func _on_signaling_ready():
	if NetworkManager.is_host and NetworkManager.host_mode == NetworkManager.HostMode.WEBRTC:
		status_label.text = "Room opened!"
		await get_tree().create_timer(0.3).timeout
		get_tree().change_scene_to_file(ROOM_SCENE)

func _on_webrtc_ready():
	if not NetworkManager.is_host:
		status_label.text = "Connected!"
		await get_tree().create_timer(0.3).timeout
		get_tree().change_scene_to_file(ROOM_SCENE)

func _on_client_connected():
	status_label.text = "Connected!"
	await get_tree().create_timer(0.3).timeout
	get_tree().change_scene_to_file(ROOM_SCENE)

func _on_connection_failed():
	status_label.text = "Connection failed"
