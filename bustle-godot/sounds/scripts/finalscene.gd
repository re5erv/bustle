extends Control

@onready var final_mud = $"../VBoxContainer/FinalMud"
@onready var total_moneys = $"../VBoxContainer/TotalMoneys"
@onready var total_kills = $"../VBoxContainer/TotalKills"
@onready var exit_button = $Exit

func _ready():
	var players = get_tree().get_nodes_in_group("local_player")
	if players.size() > 0:
		var player = players[0]
		
		# Время
		var time_seconds = int(player.time_played)
		var minutes = int(time_seconds / 60.0)  # ← деление с float
		var seconds = int(time_seconds % 60)
		var time_string = "%02d:%02d" % [minutes, seconds]
		
		# Статус + время
		if player.dead:
			final_mud.text = "You died after " + time_string
		else:
			final_mud.text = "You escaped after " + time_string
		
		# Деньги
		total_moneys.text = "Total money: " + str(player.stats.total_moneys) + "$"
		
		# Убийства
		total_kills.text = "Total kills: " + str(player.stats.total_kills)
	
	exit_button.pressed.connect(_on_exit_pressed)

func _on_exit_pressed():
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/levels/main_menu.tscn")
