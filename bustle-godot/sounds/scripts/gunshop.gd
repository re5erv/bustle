extends Control

@onready var buy_button = $Buy
@onready var buy2_button = $Buy2
@onready var exit_button = $Exit

var player = null
var face_number = 1
var gun_price = 100
var ammo_price = 20

func _ready():
	process_mode = PROCESS_MODE_ALWAYS
	
	player = get_tree().get_first_node_in_group("local_player")
	
	if player and player.has_method("play_talk_sound"):
		player.play_talk_sound()
	
	if player and player.has_method("set_dialog_open"):
		player.set_dialog_open(true)
	
	buy_button.pressed.connect(_on_buy_gun_pressed)
	buy2_button.pressed.connect(_on_buy_ammo_pressed)
	exit_button.pressed.connect(_on_exit_pressed)
	

func _on_buy_gun_pressed():
	if player:
		player.buy("uzi")

func _on_buy_ammo_pressed():
	if player:
		player.buy("ammo")

func _on_exit_pressed():
	if player and player.has_method("set_dialog_open"):
		player.set_dialog_open(false)
	
	get_parent().queue_free()
