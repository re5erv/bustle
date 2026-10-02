extends Node

const PORT: int = 42069
const MAX_PLAYERS: int = 32
const MASTER_URL: String = "https://ms-bustle.reservdev.ru"

var peer: ENetMultiplayerPeer = null
var server_name: String = "My Server"
var heartbeat_timer: Timer = null

var pending_ip: String = ""

signal server_started
signal client_connected
signal connection_failed
signal player_connected(peer_id)
signal player_disconnected(peer_id)

func start_server(_name: String = "My Server") -> void:
	# Закрываем старый peer, если он был
	if peer != null:
		print("WARN: start_server called, closing old peer.")
		peer.close()
		peer = null
		multiplayer.multiplayer_peer = null
	
	server_name = _name
	peer = ENetMultiplayerPeer.new()
	var error = peer.create_server(PORT, MAX_PLAYERS)
	
	if error != OK:
		print("Ошибка создания сервера: ", error)
		peer = null
		return
	
	multiplayer.multiplayer_peer = peer
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	
	print("Сервер запущен на порту ", PORT)
	server_started.emit()
	
	_register_on_master()
	_start_heartbeat()

func start_client(ip: String) -> void:
	# Закрываем старый peer, если он был
	if peer != null:
		print("WARN: start_client called, closing old peer.")
		peer.close()
		peer = null
		multiplayer.multiplayer_peer = null
	
	peer = ENetMultiplayerPeer.new()
	var error = peer.create_client(ip, PORT)
	
	if error != OK:
		print("Ошибка подключения: ", error)
		peer = null
		connection_failed.emit()
		return
	
	multiplayer.multiplayer_peer = peer
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	
	print("Подключение к ", ip, ":", PORT)

func disconnect_all() -> void:
	if peer:
		_unregister_from_master()
		peer.close()
		peer = null
	multiplayer.multiplayer_peer = null
	
	if heartbeat_timer:
		heartbeat_timer.stop()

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
	if peer == null:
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
	
	if peer == null:
		print("[NET] no peer, quitting")
		get_tree().quit()
		return
	
	var http = HTTPClient.new()
	var err = http.connect_to_host("127.0.0.1", 42070)
	if err != OK:
		print("[NET] connect_to_host failed: ", err)
		get_tree().quit()
		return
	
	# Ждём соединения
	while http.get_status() == HTTPClient.STATUS_CONNECTING or http.get_status() == HTTPClient.STATUS_RESOLVING:
		http.poll()
		OS.delay_msec(10)
	
	if http.get_status() != HTTPClient.STATUS_CONNECTED:
		print("[NET] not connected, status: ", http.get_status())
		get_tree().quit()
		return
	
	# Шлём POST /unregister
	var body = JSON.stringify({"ip": "127.0.0.1", "port": PORT})
	var headers = ["Content-Type: application/json"]
	http.request(HTTPClient.METHOD_POST, "/unregister", headers, body)
	
	# Ждём завершения запроса
	while http.get_status() == HTTPClient.STATUS_REQUESTING:
		http.poll()
		OS.delay_msec(10)
	
	if http.has_response():
		print("[NET] unregister response: ", http.get_response_code())
	else:
		print("[NET] no response from master")
	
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
