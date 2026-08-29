extends Control

@onready var exit_button = $Exit
@onready var face_sprite = $TraderFace/Face

var player = null
var face_number = 1

func _ready():
	process_mode = PROCESS_MODE_ALWAYS
	
	exit_button.pressed.connect(_on_exit_pressed)
	player = get_tree().get_first_node_in_group("player")
	
	if player and player.has_method("play_talk_sound"):
		player.play_talk_sound()
	
	if player and player.has_method("set_dialog_open"):
		player.set_dialog_open(true)
		
	get_tree().paused = true

func _on_exit_pressed():
	if player and player.has_method("set_dialog_open"):
		player.set_dialog_open(false)
	
	get_tree().paused = false
	get_parent().queue_free()
