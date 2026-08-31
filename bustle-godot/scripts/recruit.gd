extends Control

@onready var join_button = $Buy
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
	
	join_button.pressed.connect(_on_join_pressed)
	exit_button.pressed.connect(_on_exit_pressed)
	
	get_tree().paused = true

func _on_join_pressed():
	if not player:
		return
	
	# Проверяем, не военный ли уже
	if player.military:
		print("Ты уже военный!")
		player.play_error_sound()
		return
	
	# Даём 150 денег
	player.stats.moneys += 150
	player.stats.total_moneys += 150
	player.play_apply_sound()
	
	# Меняем спрайты на военные
	player.Torso_sprite.sprite_frames = load("res://SpriteFrames/RW1.tres")
	player.Legs_sprite.sprite_frames = load("res://SpriteFrames/RWL1.tres")
	
	# Включаем галочку military
	player.military = true
	
	print("Ты стал военным! +150$")
	player.military_music_sound()
	
	# Закрываем диалог
	_on_exit_pressed()

func _on_exit_pressed():
	if player and player.has_method("set_dialog_open"):
		player.set_dialog_open(false)
	
	get_tree().paused = false
	get_parent().queue_free()
