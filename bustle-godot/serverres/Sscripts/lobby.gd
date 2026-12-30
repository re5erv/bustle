extends Control
## Две кнопки: «Создать комнату» и «Найти игру».

const ROOM_SCENE := "res://serverres/SUI/room.tscn"

@onready var server_list = $MarginContainer/VBoxContainer/ScrollContainer/ServerList
@onready var host_button: Button = $MarginContainer/VBoxContainer/HBoxContainer/Host
@onready var find_button: Button = $MarginContainer/VBoxContainer/HBoxContainer/Refresh
@onready var menu_button: Button = $MarginContainer/VBoxContainer/HBoxContainer/Menu
@onready var status_label: Label = $MarginContainer/VBoxContainer/HBoxContainer2/StatusLabel
@onready var support_button: Button = $MarginContainer/VBoxContainer/HBoxContainer2/MailReserv


func _ready() -> void:
	host_button.text = "Создать комнату"
	find_button.text = "Найти игру"
	support_button.visible = false
	host_button.pressed.connect(_on_host)
	find_button.pressed.connect(_on_find)
	menu_button.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/levels/main_menu.tscn"))
	NetworkManager.client_connected.connect(_go_to_room)
	NetworkManager.connection_failed.connect(_on_failed)
	_on_find()


func _busy(value: bool, text := "") -> void:
	host_button.disabled = value
	find_button.disabled = value
	for button in server_list.get_children():
		button.disabled = value
	if text != "":
		status_label.text = text


func _on_host() -> void:
	_busy(true, "Создаём комнату...")
	var ok: bool = await NetworkManager.host_game()
	if not is_inside_tree():
		return
	if ok:
		_go_to_room()
	else:
		_busy(false, "Не удалось создать комнату. Проверьте интернет.")


func _on_find() -> void:
	_busy(true, "Ищем игры...")
	for child in server_list.get_children():
		child.queue_free()
	var lobbies: Array = await NetworkManager.find_games()
	if not is_inside_tree():
		return
	for found in lobbies:
		var button := Button.new()
		button.text = "%s   (свободно мест: %d)" % [found.get_attribute_value("name", "Комната"), found.available_slots]
		button.pressed.connect(_on_join.bind(found))
		server_list.add_child(button)
	if not NetworkManager.is_online:
		_busy(false, "Нет связи с сервисом. Проверьте интернет.")
	else:
		_busy(false, "Найдено игр: %d" % lobbies.size() if lobbies else "Открытых игр нет. Создайте свою!")


func _on_join(found: HLobby) -> void:
	_busy(true, "Подключаемся...")
	NetworkManager.join_game(found)


func _go_to_room() -> void:
	get_tree().change_scene_to_file(ROOM_SCENE)


func _on_failed() -> void:
	var reason: String = NetworkManager.last_error
	await _on_find() # убираем из списка устаревшие комнаты
	if is_inside_tree():
		status_label.text = reason if reason != "" else "Не удалось подключиться"
