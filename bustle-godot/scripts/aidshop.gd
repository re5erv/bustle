extends Control

@onready var buy_button = $Buy
@onready var exit_button = $Exit

var player = null
var face_number = 1

func _ready():
	process_mode = PROCESS_MODE_ALWAYS
	
	player = get_tree().get_first_node_in_group("player")
	
	if player and player.has_method("play_talk_sound"):
		player.play_talk_sound()
	
	if player and player.has_method("set_dialog_open"):
		player.set_dialog_open(true)
	
	buy_button.pressed.connect(_on_buy_food_pressed)
	exit_button.pressed.connect(_on_exit_pressed)
	
	get_tree().paused = true

func _on_buy_food_pressed():
	if not player:
		return
	if player.stats.moneys >= 30:
		player.stats.moneys -= 30
		player.stats.health = min(player.stats.health + 50, 100)
		player.play_cash_sound()
		player.update_hp_color()
	else:
		print("Недостаточно денег!")
		player.play_error_sound()

func _on_exit_pressed():
	if player and player.has_method("set_dialog_open"):
		player.set_dialog_open(false)
	
	get_tree().paused = false
	get_parent().queue_free()
