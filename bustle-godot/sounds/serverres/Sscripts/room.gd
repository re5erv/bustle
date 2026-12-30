extends Control
## Комната ожидания: хост нажимает «Начать» (или матч стартует при полной комнате).

const PLAYER_LABEL := preload("res://serverres/SUI/playerlabel.tscn")
const MIN_PLAYERS := 2

@onready var server_name_label: Label = $MarginContainer/VBoxContainer/ServerName
@onready var status_label: Label = $MarginContainer/VBoxContainer/StatusLabel
@onready var player_list: Container = $MarginContainer/VBoxContainer/PlayerContainer
@onready var buttons: Container = $MarginContainer/VBoxContainer/HBoxContainer
@onready var leave_button: Button = $MarginContainer/VBoxContainer/HBoxContainer/LeaveButton

var _start_button: Button
var _starting := false


func _ready() -> void:
	leave_button.pressed.connect(_leave)
	NetworkManager.server_disconnected.connect(_leave)
	multiplayer.peer_connected.connect(_refresh)
	multiplayer.peer_disconnected.connect(_refresh)
	if multiplayer.is_server():
		server_name_label.text = NetworkManager.server_name
		_start_button = Button.new()
		_start_button.text = "Начать"
		_start_button.pressed.connect(_start)
		buttons.add_child(_start_button)
	elif NetworkManager.lobby:
		server_name_label.text = NetworkManager.lobby.get_attribute_value("name", "Комната")
	_refresh()


func _refresh(_id := 0) -> void:
	for child in player_list.get_children():
		child.queue_free()
	var ids := Array(multiplayer.get_peers())
	ids.append(multiplayer.get_unique_id())
	ids.sort()
	for id in ids:
		var entry := PLAYER_LABEL.instantiate()
		player_list.add_child(entry)
		if entry.has_method("setup"):
			entry.setup("Игрок %d" % id, id == 1)
	status_label.text = "Игроков: %d/%d" % [ids.size(), NetworkManager.MAX_PLAYERS]
	if _start_button:
		_start_button.disabled = ids.size() < MIN_PLAYERS
		if ids.size() >= NetworkManager.MAX_PLAYERS:
			_start()


func _start() -> void:
	if _starting:
		return
	_starting = true
	_start_button.disabled = true
	NetworkManager.start_match()


func _leave() -> void:
	NetworkManager.disconnect_all()
	get_tree().change_scene_to_file("res://serverres/SUI/lobby.tscn")
