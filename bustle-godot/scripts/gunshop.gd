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
	
	player = get_tree().get_first_node_in_group("player")
	
	if player and player.has_method("play_talk_sound"):
		player.play_talk_sound()
	
	if player and player.has_method("set_dialog_open"):
		player.set_dialog_open(true)
	
	buy_button.pressed.connect(_on_buy_gun_pressed)
	buy2_button.pressed.connect(_on_buy_ammo_pressed)
	exit_button.pressed.connect(_on_exit_pressed)
	
	get_tree().paused = true

func _on_buy_gun_pressed():
	if not player:
		return
	
	if player.stats.moneys >= gun_price:
		player.stats.moneys -= gun_price
		player.play_cash_sound()
		
		var gun_scene = preload("res://scenes/objects/UziPick.tscn")
		var gun = gun_scene.instantiate()
		gun.global_position = player.global_position + Vector2(0, 10)
		get_tree().current_scene.add_child(gun)
		
		print("Куплен Uzi!")
	else:
		print("Недостаточно денег! Нужно: ", gun_price)
		player.play_error_sound()

func _on_buy_ammo_pressed():
	if not player:
		return
	
	if player.stats.moneys >= ammo_price:
		player.stats.moneys -= ammo_price
		player.stats.ammo_in_pocket += 64
		player.play_cash_sound()
		print("Куплено 64 патрона! Всего: ", player.stats.ammo_in_pocket)
	else:
		print("Недостаточно денег! Нужно: ", ammo_price)
		player.play_error_sound()

func _on_exit_pressed():
	if player and player.has_method("set_dialog_open"):
		player.set_dialog_open(false)
	
	get_tree().paused = false
	get_parent().queue_free()
