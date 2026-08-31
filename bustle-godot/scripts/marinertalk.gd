extends Control

@onready var buy_button = $Buy
@onready var exit_button = $Exit

var player = null
var face_number = 1
var ticket_price = 2000

func _ready():
	process_mode = PROCESS_MODE_ALWAYS
	
	player = get_tree().get_first_node_in_group("player")
	
	if player and player.has_method("play_talk_sound"):
		player.play_talk_sound()
	
	if player and player.has_method("set_dialog_open"):
		player.set_dialog_open(true)
	
	buy_button.pressed.connect(_on_buy_ticket_pressed)
	exit_button.pressed.connect(_on_exit_pressed)
	
	get_tree().paused = true

func _on_buy_ticket_pressed():
	if not player:
		return
	
	if player.stats.moneys >= ticket_price:
		player.stats.moneys -= ticket_price
		player.play_ship_sound()  # ← звук корабля
		
		_on_exit_pressed()
		
		var final_scene = preload("res://scenes/ui/FinalScene.tscn").instantiate()
		player.add_child(final_scene)
		get_tree().paused = true
		
		# Время
		var time_seconds = int(player.time_played)
		var minutes = int(time_seconds / 60.0)
		var seconds = int(time_seconds % 60)
		var time_string = "%02d:%02d" % [minutes, seconds]
		
		var final_mud = final_scene.get_node_or_null("VBoxContainer/FinalMud")
		if final_mud:
			final_mud.text = "You escaped after " + time_string
	else:
		print("Недостаточно денег! Нужно: ", ticket_price)
		player.play_error_sound()

func _on_exit_pressed():
	if player and player.has_method("set_dialog_open"):
		player.set_dialog_open(false)
	
	get_tree().paused = false
	get_parent().queue_free()
