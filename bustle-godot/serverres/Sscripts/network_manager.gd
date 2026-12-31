extends Node
## EOS P2P: анонимный вход по Device ID, лобби и EOSGMultiplayerPeer (listen server).
## Старая ENet/WebRTC/Radmin логика: res://serverres/legacy/

const MAX_PLAYERS := 32
const SOCKET := "BustleGame"
const BUCKET := "bustle:v1"
const WORLD_SCENE := "res://scenes/levels/Prevworld.tscn"
const LOBBY_SCENE := "res://serverres/SUI/lobby.tscn"
const CONNECT_TIMEOUT := 15.0

signal server_started
signal client_connected
signal connection_failed
signal server_disconnected
signal online_ready(ok: bool)

var server_name := "Bustle"
var is_online := false
var lobby: HLobby = null
var _peer: EOSGMultiplayerPeer = null
var _logging_in := false
var _attempt := 0
var _ready_peers: Array[int] = []
var _closed_ids: Array[String] = [] # свои закрытые лобби: поиск EOS забывает их не сразу
var last_error := ""


func _ready() -> void:
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_failed)
	multiplayer.server_disconnected.connect(_on_server_lost)
	ensure_online()


# ================== ВХОД ==================

func ensure_online() -> bool:
	if is_online:
		return true
	if _logging_in:
		return await online_ready
	_logging_in = true
	var ok: bool = await HPlatform.setup_eos_async(_credentials())
	if ok and not HAuth.is_logged_in():
		# Только для теста на одном ПК: вторая копия запускается с аргументом --new-id
		if OS.is_debug_build() and "--new-id" in OS.get_cmdline_args() + OS.get_cmdline_user_args():
			await get_tree().create_timer(4.0).timeout # первая копия должна успеть войти
			await HAuth.delete_device_id_async()
		var nick: String = PlayerData.nickname if PlayerData.nickname != "" else "Player%d" % (randi() % 10000)
		ok = await HAuth.login_anonymous_async(Catalog.sanitize_nick(nick).left(32))
	is_online = ok
	_logging_in = false
	online_ready.emit(ok)
	return ok


## Берёт ключи из класса EOSKeys (константы PRODUCT_ID, CLIENT_ID и т.д.),
## а если его нет — из Project Settings (eosg/credentials/*).
func _credentials() -> HCredentials:
	for info in ProjectSettings.get_global_class_list():
		if info["class"] != &"EOSKeys":
			continue
		var constants: Dictionary = load(info["path"]).get_script_constant_map()
		var creds := HCredentials.from_project_settings()
		for key in constants:
			var field := String(key).to_lower()
			if field in ["product_name", "product_version", "product_id", "sandbox_id",
					"deployment_id", "client_id", "client_secret", "encryption_key"]:
				creds.set(field, str(constants[key]))
		return creds
	return null


# ================== ХОСТ / ПОИСК / ВХОД ==================

func host_game() -> bool:
	disconnect_all()
	if not await ensure_online():
		return false
	server_name = "Комната %s" % (PlayerData.nickname if PlayerData.nickname != "" else str(randi() % 10000))
	lobby = await HLobbies.create_lobby_async({
		bucket_id = BUCKET,
		max_players = MAX_PLAYERS,
		permission_level = EOS.Lobby.LobbyPermissionLevel.PublicAdvertised,
		presence_enabled = false,
		allow_host_migration = false,
		attributes = {name = server_name, started = false},
	})
	if lobby == null:
		return false
	_peer = EOSGMultiplayerPeer.new()
	if _peer.create_server(SOCKET) != OK:
		disconnect_all()
		return false
	multiplayer.multiplayer_peer = _peer
	get_tree().set_auto_accept_quit(false)
	server_started.emit()
	return true


func find_games() -> Array:
	if not await ensure_online():
		return []
	var found: Array = await HLobbies.search_by_bucket_id_async(BUCKET)
	return found.filter(func(l): return not l.lobby_id in _closed_ids \
		and l.owner_product_user_id != HAuth.product_user_id \
		and not l.get_attribute_value("started", false) and l.available_slots > 0)


func join_game(target: HLobby) -> void:
	disconnect_all()
	last_error = ""
	if target.owner_product_user_id == HAuth.product_user_id:
		last_error = "Это ваша же комната: у обеих копий игры один ID"
		connection_failed.emit()
		return
	# Если с прошлого раза числимся в этом лобби, сначала выходим
	var stale: HLobby = HLobbies.get_lobby(target.lobby_id)
	if stale:
		await stale.leave_async()
	lobby = await HLobbies.join_async(target)
	if lobby == null:
		last_error = "Комната уже закрыта или недоступна"
		connection_failed.emit()
		return
	_peer = EOSGMultiplayerPeer.new()
	if _peer.create_client(SOCKET, lobby.owner_product_user_id) != OK:
		_on_failed()
		return
	multiplayer.multiplayer_peer = _peer
	_attempt += 1
	var attempt := _attempt
	await get_tree().create_timer(CONNECT_TIMEOUT).timeout
	if attempt == _attempt and _peer and _peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		_on_failed()


func disconnect_all() -> void:
	_attempt += 1
	_ready_peers.clear()
	if _peer:
		_peer.close()
		_peer = null
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	get_tree().set_auto_accept_quit(true)
	if lobby:
		var old := lobby
		lobby = null
		if old.is_owner():
			_closed_ids.append(old.lobby_id)
			old.destroy_async()
		else:
			old.leave_async()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if lobby and lobby.is_owner():
			await lobby.destroy_async()
		get_tree().quit()


func _on_connected() -> void:
	client_connected.emit()


func _on_failed() -> void:
	disconnect_all()
	connection_failed.emit()


func _on_server_lost() -> void:
	disconnect_all()
	server_disconnected.emit()


# ================== СТАРТ МАТЧА ==================
# RPC живут в autoload: он есть у всех пиров независимо от текущей сцены.

func start_match() -> void:
	if not multiplayer.is_server():
		return
	_peer.refuse_new_connections = true
	if lobby:
		lobby.add_attribute("started", true)
		await lobby.update_async()
	_ready_peers.clear()
	_rpc_load_world.rpc()
	# Ждём, пока клиенты загрузят мир (не дольше 10 секунд)
	var deadline := Time.get_ticks_msec() + 10000
	while Time.get_ticks_msec() < deadline:
		if Array(multiplayer.get_peers()).all(func(id): return id in _ready_peers):
			break
		await get_tree().process_frame
	get_tree().change_scene_to_file(WORLD_SCENE)


@rpc("authority", "call_remote", "reliable")
func _rpc_load_world() -> void:
	get_tree().change_scene_to_file(WORLD_SCENE)
	await get_tree().scene_changed
	_rpc_world_ready.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_world_ready() -> void:
	if multiplayer.is_server():
		_ready_peers.append(multiplayer.get_remote_sender_id())
