extends Control

@onready var join_button = $Buy
@onready var exit_button = $Exit

var player = null
var face_number = 1

func _ready():
	process_mode = PROCESS_MODE_ALWAYS
	
	player = get_tree().get_first_node_in_group("local_player")
	
	if player and player.has_method("play_talk_sound"):
		player.play_talk_sound()
	
	if player and player.has_method("set_dialog_open"):
		player.set_dialog_open(true)
	
	join_button.pressed.connect(_on_join_pressed)
	exit_button.pressed.connect(_on_exit_pressed)
	

func _on_join_pressed():
	if player:
		player.buy("enlist")
		_on_exit_pressed()

func _on_exit_pressed():
	if player and player.has_method("set_dialog_open"):
		player.set_dialog_open(false)
	
	get_parent().queue_free()
