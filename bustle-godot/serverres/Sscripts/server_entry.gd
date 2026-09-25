extends PanelContainer

@onready var name_label = $MarginContainer/VBoxContainer/NameLabel
@onready var players_label = $MarginContainer/VBoxContainer/PlayersLabel
@onready var join_button = $MarginContainer/VBoxContainer/JoinButton

var server_data: Dictionary = {}

signal join_pressed(server_data)

func setup(data: Dictionary):
	server_data = data
	name_label.text = data.get("name", "Unnamed")
	var players = int(data.get("players", 0))
	var max_players = int(data.get("max_players", 32))
	players_label.text = str(players) + "/" + str(max_players)
	join_button.pressed.connect(_on_join_pressed)

func _on_join_pressed():
	join_pressed.emit(server_data)
