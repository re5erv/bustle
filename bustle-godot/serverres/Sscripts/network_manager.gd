extends Node

const PORT: int = 42069
const MAX_PLAYERS: int = 2
const MASTER_URL: String = "https://ms-bustle.reservdev.ru"

enum HostMode { WEBRTC, ENET, LAN, RADMIN }

var host_mode: HostMode = HostMode.WEBRTC
var radmin_network: String = ""
var radmin_password: String = ""
var registered_ip: String = "127.0.0.1"

var peer: ENetMultiplayerPeer = null
var server_name: String = "My Server"
var heartbeat_timer: Timer = null

var webrtc_client: Node = null
var current_room: String = ""
var is_host: bool = false

signal server_started
signal client_connected
signal connection_failed
signal player_connected(peer_id)
signal player_disconnected(peer_id)
signal webrtc_ready()
signal signaling_ready()
signal server_disconnected()

# ================== ЗАПУСК ХОСТА ==================

func start_host() -> void:
	match host_mode:
		HostMode.WEBRTC:
			print("[NET] Host: WebRTC")
			current_room = "room_" + str(Time.get_ticks_msec())
			server_name = "Reserv's Server"
			_register_on_master("webrtc", "")
			_start_heartbeat()
			start_webrtc(true, current_room)
		
		HostMode.ENET:
			print("[NET] Host: ENet")
			server_name = "ENet Server"
			start_enet_server("enet", "")
		
		HostMode.LAN:
			print("[NET] Host: LAN")
			server_name = "LAN Game"
			start_enet_server("lan", _get_lan_ip())
		
		HostMode.RADMIN:
			print("[NET] Host: Radmin")
			server_name = "Radmin: " + radmin_network
			start_enet_server("radmin", _get_radmin_ip())

# ================== ENET ==================

func start_enet_server(mode_name: String, bind_ip: String = "") -> void:
	if peer != null:
		peer.close()
		peer = null
	
	peer = ENetMultiplayerPeer.new()
	var error = peer.create_server(PORT, MAX_PLAYERS)
	
	if error != OK:
		print("[NET] ENet server error: ", error)
		peer = null
		connection_failed.emit()
		return
	
	multiplayer.multiplayer_peer = peer
	
	if multiplayer.peer_connected.is_connected(_on_peer_connected):
		multiplayer.peer_connected.disconnect(_on_peer_connected)
	if multiplayer.peer_disconnected.is_connected(_on_peer_disconnected):
		multiplayer.peer_disconnected.disconnect(_on_peer_disconnected)
	
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	
	print("[NET] ENet server on port ", PORT, " mode=", mode_name, " ip=", bind_ip)
	server_started.emit()
	
	_register_on_master(mode_name, bind_ip)
	_start_heartbeat()

func start_client(ip: String) -> void:
	if peer != null:
		peer.close()
		peer = null
	
	peer = ENetMultiplayerPeer.new()
	var error = peer.create_client(ip, PORT)
	
	if error != OK:
		print("[NET] Client error: ", error)
		peer = null
		connection_failed.emit()
		return
	
	multiplayer.multiplayer_peer = peer
	
	if multiplayer.connected_to_server.is_connected(_on_connected_to_server):
		multiplayer.connected_to_server.disconnect(_on_connected_to_server)
	if multiplayer.connection_failed.is_connected(_on_connection_failed):
		multiplayer.connection_failed.disconnect(_on_connection_failed)
	if multiplayer.server_disconnected.is_connected(_on_server_disconnected):
		multiplayer.server_disconnected.disconnect(_on_server_disconnected)
	
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	
	print("[NET] Connecting to ", ip, ":", PORT)

func disconnect_all() -> void:
	if webrtc_client != null:
		webrtc_client.queue_free()
		webrtc_client = null
	
	if peer != null and multiplayer.multiplayer_peer != null and multiplayer.is_server():
		_unregister_from_master()
	
	if peer:
		peer.close()
		peer = null
	multiplayer.multiplayer_peer = null
	
	if heartbeat_timer:
		heartbeat_timer.stop()

# ================== WEBRTC ==================

func start_webrtc(is_host_role: bool, room_or_name: String) -> void:
	if webrtc_client != null:
		webrtc_client.queue_free()
		webrtc_client = null
	
	webrtc_client = preload("res://serverres/Sscripts/webrtc_client.gd").new()
	webrtc_client.name = "WebRTCClient"
	add_child(webrtc_client)
	
	is_host = is_host_role
	
	webrtc_client.signaling_ready.connect(func():
		signaling_ready.emit()
	)
	webrtc_client.webrtc_ready.connect(func():
		webrtc_ready.emit()
	)
	webrtc_client.webrtc_failed.connect(func(reason):
		print("[NET] WebRTC failed: ", reason)
		connection_failed.emit()
	)
	
	current_room = room_or_name
	webrtc_client.connect_signaling(room_or_name, is_host_role)
	
	if is_host_role:
		webrtc_client.start_webrtc_host()

# ================== IP ==================

func _get_lan_ip() -> String:
	for ip in IP.get_local_addresses():
		if ip.begins_with("192.168.") or ip.begins_with("10.") or ip.begins_with("172."):
			return ip
	return "127.0.0.1"

func _get_radmin_ip() -> String:
	for ip in IP.get_local_addresses():
		if ip.begins_with("26."):
			return ip
	return ""

# ================== МАСТЕР ==================

func _register_on_master(mode: String, server_ip: String = "") -> void:
	registered_ip = server_ip if server_ip != "" else "127.0.0.1"
	
	var http = HTTPRequest.new()
	add_child(http)
	http.request_completed.connect(func(_r, _c, _h, _b): http.queue_free())
	
	var data = {
		"ip": registered_ip,
		"port": PORT,
		"name": server_name,
		"room": current_room,
		"mode": mode,
		"radmin_network": radmin_network,
		"radmin_password": radmin_password,
		"players": 1,
		"max_players": MAX_PLAYERS,
		"priority": 0
	}
	
	var headers = ["Content-Type: application/json"]
	var body = JSON.stringify(data)
	http.request(MASTER_URL + "/register", headers, HTTPClient.METHOD_POST, body)
	print("[NET] Registered: mode=", mode, " ip=", registered_ip)

func _start_heartbeat():
	heartbeat_timer = Timer.new()
	heartbeat_timer.wait_time = 3.0
	heartbeat_timer.autostart = true
	heartbeat_timer.timeout.connect(_send_heartbeat)
	add_child(heartbeat_timer)

func _send_heartbeat():
	var http = HTTPRequest.new()
	add_child(http)
	http.request_completed.connect(func(_r, _c, _h, _b): http.queue_free())
	
	var data = {
		"ip": registered_ip,
		"port": PORT,
		"players": multiplayer.get_peers().size() + 1
	}
	
	var headers = ["Content-Type: application/json"]
	var body = JSON.stringify(data)
	http.request(MASTER_URL + "/heartbeat", headers, HTTPClient.METHOD_POST, body)

func update_player_count() -> void:
	if multiplayer.multiplayer_peer == null or not multiplayer.is_server():
		return
	
	var http = HTTPRequest.new()
	add_child(http)
	http.request_completed.connect(func(_r, _c, _h, _b): http.queue_free())
	
	var data = {
		"ip": registered_ip,
		"port": PORT,
		"players": multiplayer.get_peers().size() + 1
	}
	
	var headers = ["Content-Type: application/json"]
	var body = JSON.stringify(data)
	http.request(MASTER_URL + "/heartbeat", headers, HTTPClient.METHOD_POST, body)
	print("[NET] Player count updated: ", data["players"])

func start_match_and_unlist() -> void:
	if multiplayer.multiplayer_peer == null or not multiplayer.is_server():
		return
	
	var http = HTTPRequest.new()
	add_child(http)
	http.request_completed.connect(func(_r, _c, _h, _b): http.queue_free())
	
	var data = {"ip": registered_ip, "port": PORT}
	var headers = ["Content-Type: application/json"]
	var body = JSON.stringify(data)
	http.request(MASTER_URL + "/start_match", headers, HTTPClient.METHOD_POST, body)
	print("[NET] Server unlisted from master: match started")

func _unregister_from_master():
	if peer == null and webrtc_client == null:
		return
	
	var http = HTTPRequest.new()
	add_child(http)
	http.request_completed.connect(func(_r, _c, _h, _b): http.queue_free())
	
	var data = {"ip": registered_ip, "port": PORT}
	var headers = ["Content-Type: application/json"]
	var body = JSON.stringify(data)
	http.request(MASTER_URL + "/unregister", headers, HTTPClient.METHOD_POST, body)

func _unregister_and_quit():
	var http = HTTPClient.new()
	if http.connect_to_host("127.0.0.1", 42070) != OK:
		get_tree().quit()
		return
	
	while http.get_status() == HTTPClient.STATUS_CONNECTING or http.get_status() == HTTPClient.STATUS_RESOLVING:
		http.poll()
		OS.delay_msec(10)
	
	if http.get_status() != HTTPClient.STATUS_CONNECTED:
		get_tree().quit()
		return
	
	var body = JSON.stringify({"ip": registered_ip, "port": PORT})
	var headers = ["Content-Type: application/json"]
	http.request(HTTPClient.METHOD_POST, "/unregister", headers, body)
	
	while http.get_status() == HTTPClient.STATUS_REQUESTING:
		http.poll()
		OS.delay_msec(10)
	
	get_tree().quit()
	
var is_server_role: bool = false  # ← добавь это поле

func _notification(what):
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if is_server_role and peer != null:
			_unregister_and_quit()
		else:
			get_tree().quit()

# ================== СИГНАЛЫ ==================

func _on_peer_connected(peer_id: int):
	print("Игрок подключился: ", peer_id)
	player_connected.emit(peer_id)

func _on_peer_disconnected(peer_id: int):
	print("Игрок отключился: ", peer_id)
	player_disconnected.emit(peer_id)

func _on_connected_to_server():
	print("Подключились! peer_id: ", multiplayer.get_unique_id())
	client_connected.emit()

func _on_connection_failed():
	print("Не удалось подключиться")
	peer = null
	connection_failed.emit()

@rpc("authority", "call_local", "reliable")
func return_to_lobby():
	print("[WORLD] Returning to lobby")
	
	if NetworkManager:
		NetworkManager.disconnect_all()
	
	get_tree().change_scene_to_file("res://serverres/SUI/lobby.tscn")

func _on_server_disconnected():
	print("Сервер отключился")
	peer = null
	server_disconnected.emit()
