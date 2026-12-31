extends Control

@onready var buy_button = $Buy
@onready var exit_button = $Exit

var player = null
var face_number = 1
var ticket_price = 2000

func _ready():
	process_mode = PROCESS_MODE_ALWAYS
	
	player = get_tree().get_first_node_in_group("local_player")
	
	if player and player.has_method("play_talk_sound"):
		player.play_talk_sound()
	
	if player and player.has_method("set_dialog_open"):
		player.set_dialog_open(true)
	
	buy_button.pressed.connect(_on_buy_ticket_pressed)
	exit_button.pressed.connect(_on_exit_pressed)
	

func _on_buy_ticket_pressed():
	if not player:
		return
	if not player.inventory.purchased.is_connected(_on_purchased):
		player.inventory.purchased.connect(_on_purchased)
	player.buy("ticket")


func _on_purchased(item_id: String):
	if item_id != "ticket":
		return
	var final_scene = preload("res://scenes/ui/FinalScene.tscn").instantiate()
	player.add_child(final_scene)
	var t = int(player.time_played)
	var final_mud = final_scene.get_node_or_null("VBoxContainer/FinalMud")
	if final_mud:
		final_mud.text = "You escaped after %02d:%02d" % [floori(t / 60.0), t % 60]
	_on_exit_pressed()

func _on_exit_pressed():
	if player and player.has_method("set_dialog_open"):
		player.set_dialog_open(false)
	
	get_parent().queue_free()
