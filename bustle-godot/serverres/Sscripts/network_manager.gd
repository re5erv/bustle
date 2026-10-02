extends Node

const PORT: int = 42069
const MAX_PLAYERS: int = 32
const MASTER_URL: String = "https://ms-bustle.reservdev.ru"

var peer: ENetMultiplayerPeer = null
var server_name: String = "My Server"
var heartbeat_timer: Timer = null

var pending_ip: String = ""

var webrtc_client: Node = null
var current_room: String = ""

signal server_started
signal client_connected
signal connection_failed
signal player_connected(peer_id)
signal player_disconnected(peer_id)
signal webrtc_ready()

func start_server(_name: String = "My Server") -> void:
	# Закрываем старый peer, если он был
	if peer != null:
		print("WARN: start_server called, closing old peer.")
		peer.close()
		peer = null
	
	server_name = _name
	current_room = "room_" + str(Time.get_ticks_msec())
	
	print("Сервер зарегистрирован как: ", current_room)
	server_started.emit()
	
	# Регистрируем на мастере (для списка серверов)
	_register_on_master()
	_start_heartbeat()

func start_client(ip: String) -> void:
	# Убираем старую логику — подключение через WebRTC
	pending_ip = ip

func disconnect_all() -> void:
	if webrtc_client != null:
		webrtc_client.queue_free()
		webrtc_client = null
	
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
	
	webrtc_client.signaling_ready.connect(func():
		print("[NET] Signaling ready")
	)
	webrtc_client.webrtc_ready.connect(func():
		print("[NET] WebRTC ready")
		webrtc_ready.emit()
	)
	webrtc_client.webrtc_failed.connect(func(reason):
		print("[NET] WebRTC failed: ", reason)
		connection_failed.emit()
	)
	webrtc_client.peer_left.connect(func(peer_id):
		print("[NET] Peer left: ", peer_id)
	)
	
	current_room = room_or_name
	webrtc_client.connect_signaling(room_or_name, is_host_role)
	
	if is_host_role:
		webrtc_client.start_webrtc_host()

# ================== АВТО-UNREGISTER ПРИ ВЫХОДЕ ==================

func _notification(what):
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_unregister_and_quit()

# ================== МАСТЕР-СЕРВЕР ==================

func _register_on_master():
	var http = HTTPRequest.new()
	add_child(http)
	http.request_completed.connect(func(_r, _c, _h, _b): http.queue_free())
	
	var data = {
		"ip": "127.0.0.1",
		"port": PORT,
		"name": server_name,
		"room": current_room,
		"players": 1,
		"max_players": MAX_PLAYERS,
		"priority": 0
	}
	
	var headers = ["Content-Type: application/json"]
	var body = JSON.stringify(data)
	http.request(MASTER_URL + "/register", headers, HTTPClient.METHOD_POST, body)

func _start_heartbeat():
	heartbeat_timer = Timer.new()
	heartbeat_timer.wait_time = 5.0
	heartbeat_timer.autostart = true
	heartbeat_timer.timeout.connect(_send_heartbeat)
	add_child(heartbeat_timer)

func _send_heartbeat():
	var http = HTTPRequest.new()
	add_child(http)
	http.request_completed.connect(func(_r, _c, _h, _b): http.queue_free())
	
	var data = {
		"ip": "127.0.0.1",
		"port": PORT,
		"players": multiplayer.get_peers().size() + 1
	}
	
	var headers = ["Content-Type: application/json"]
	var body = JSON.stringify(data)
	http.request(MASTER_URL + "/heartbeat", headers, HTTPClient.METHOD_POST, body)

func _unregister_from_master():
	if peer == null and webrtc_client == null:
		return
	
	var http = HTTPRequest.new()
	add_child(http)
	http.request_completed.connect(func(_r, _c, _h, _b): http.queue_free())
	
	var data = {"ip": "127.0.0.1", "port": PORT}
	var headers = ["Content-Type: application/json"]
	var body = JSON.stringify(data)
	http.request(MASTER_URL + "/unregister", headers, HTTPClient.METHOD_POST, body)

func _unregister_and_quit():
	print("[NET] Closing, sending unregister...")
	
	var http = HTTPClient.new()
	var err = http.connect_to_host("127.0.0.1", 42070)
	if err != OK:
		get_tree().quit()
		return
	
	while http.get_status() == HTTPClient.STATUS_CONNECTING or http.get_status() == HTTPClient.STATUS_RESOLVING:
		http.poll()
		OS.delay_msec(10)
	
	if http.get_status() != HTTPClient.STATUS_CONNECTED:
		get_tree().quit()
		return
	
	var body = JSON.stringify({"ip": "127.0.0.1", "port": PORT})
	var headers = ["Content-Type: application/json"]
	http.request(HTTPClient.METHOD_POST, "/unregister", headers, body)
	
	while http.get_status() == HTTPClient.STATUS_REQUESTING:
		http.poll()
		OS.delay_msec(10)
	
	get_tree().quit()

# ================== СИГНАЛЫ ==================

func _on_peer_connected(peer_id: int):
	print("Игрок подключился: ", peer_id)
	player_connected.emit(peer_id)

func _on_peer_disconnected(peer_id: int):
	print("Игрок отключился: ", peer_id)
	player_disconnected.emit(peer_id)

func _on_connected_to_server():
	print("Подключились! Мой peer_id: ", multiplayer.get_unique_id())
	client_connected.emit()

func _on_connection_failed():
	print("Не удалось подключиться")
	peer = null
	connection_failed.emit()

func _on_server_disconnected():
	print("Сервер отключился")
	peer = null
