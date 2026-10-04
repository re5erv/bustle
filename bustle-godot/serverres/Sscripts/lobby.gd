extends Control

@onready var server_list = $MarginContainer/VBoxContainer/ScrollContainer/ServerList
@onready var host_button = $MarginContainer/VBoxContainer/HBoxContainer/Host
@onready var refresh_button = $MarginContainer/VBoxContainer/HBoxContainer/Refresh
@onready var menu_button = $MarginContainer/VBoxContainer/HBoxContainer/Menu
@onready var status_label = $MarginContainer/VBoxContainer/StatusLabel

const MASTER_URL = "https://ms-bustle.reservdev.ru"
const SERVER_ENTRY = preload("res://serverres/SUI/server_entry.tscn")
const ROOM_SCENE = "res://serverres/SUI/room.tscn"
const RADMIN_URL = "https://radmin-vpn.com/"

var is_loading = false

func _ready():
	host_button.pressed.connect(_on_host_pressed)
	refresh_button.pressed.connect(_on_refresh_pressed)
	menu_button.pressed.connect(_on_menu_pressed)
	
	NetworkManager.connection_failed.connect(_on_connection_failed)
	NetworkManager.signaling_ready.connect(_on_signaling_ready, CONNECT_ONE_SHOT)
	NetworkManager.webrtc_ready.connect(_on_webrtc_ready, CONNECT_ONE_SHOT)
	NetworkManager.client_connected.connect(_on_client_connected, CONNECT_ONE_SHOT)
	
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

# ================== JOIN — выбор по mode ==================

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
				status_label.text = "❌ Server didn't provide IP"
				return
			NetworkManager.start_client(server_ip)
		
		"lan":
			if server_ip == "":
				status_label.text = "❌ LAN server IP missing"
				return
			NetworkManager.start_client(server_ip)
		
		"radmin":
			_show_radmin_dialog(server_data)
		
		_:
			status_label.text = "Unknown server mode: " + mode

func _show_radmin_dialog(server_data):
	var net_name = server_data.get("radmin_network", "")
	var net_pass = server_data.get("radmin_password", "")
	var radmin_ip = server_data.get("ip", "")
	
	var dialog = AcceptDialog.new()
	dialog.title = "Radmin VPN"
	dialog.dialog_text = "Connect to Radmin VPN:\n\nNetwork: " + net_name + "\nPassword: " + net_pass + "\n\nAfter connecting, click OK."
	dialog.ok_button_text = "I'm connected"
	
	var copy_name_btn = Button.new()
	copy_name_btn.text = "Copy Network Name"
	copy_name_btn.pressed.connect(func(): DisplayServer.clipboard_set(net_name))
	dialog.add_child(copy_name_btn)
	
	var copy_pass_btn = Button.new()
	copy_pass_btn.text = "Copy Password"
	copy_pass_btn.pressed.connect(func(): DisplayServer.clipboard_set(net_pass))
	dialog.add_child(copy_pass_btn)
	
	var open_radmin_btn = Button.new()
	open_radmin_btn.text = "Download Radmin VPN"
	open_radmin_btn.pressed.connect(func(): OS.shell_open(RADMIN_URL))
	dialog.add_child(open_radmin_btn)
	
	dialog.confirmed.connect(func():
		print("[LOBBY] Radmin confirmed, connecting to ", radmin_ip)
		NetworkManager.start_client(radmin_ip)
		dialog.queue_free()
	)
	
	dialog.canceled.connect(func(): dialog.queue_free())
	
	add_child(dialog)
	dialog.popup_centered()

# ================== HOST / MENU ==================

func _on_host_pressed():
	get_tree().change_scene_to_file("res://serverres/SUI/hostmenu.tscn")

func _on_menu_pressed():
	get_tree().change_scene_to_file("res://scenes/levels/main_menu.tscn")

# ================== СИГНАЛЫ ОТ NETWORK ==================

func _on_signaling_ready():
	# Хост WebRTC идёт в Room сразу
	if NetworkManager.is_host and NetworkManager.host_mode == NetworkManager.HostMode.WEBRTC:
		status_label.text = "Room opened!"
		await get_tree().create_timer(0.3).timeout
		get_tree().change_scene_to_file(ROOM_SCENE)

func _on_webrtc_ready():
	# Клиент WebRTC идёт в Room после P2P
	if not NetworkManager.is_host:
		status_label.text = "Connected!"
		await get_tree().create_timer(0.3).timeout
		get_tree().change_scene_to_file(ROOM_SCENE)

func _on_client_connected():
	# Клиент ENet/LAN/Radmin подключился
	status_label.text = "Connected!"
	await get_tree().create_timer(0.3).timeout
	get_tree().change_scene_to_file(ROOM_SCENE)

func _on_connection_failed():
	status_label.text = "Connection failed"
