extends Control

@onready var buy_button = $Panel/VBoxContainer/Buy
var player = null

func _ready():
	player = get_parent().get_parent()
	buy_button.pressed.connect(_on_buy_food_pressed)

func _on_buy_food_pressed():
	if not player:
		return
	if player.stats.moneys >= 10:
		player.stats.moneys -= 10
		player.stats.hunger = min(player.stats.hunger + 20, 100)
		player.play_cash_sound()
	else:
		print("Недостаточно денег!")
