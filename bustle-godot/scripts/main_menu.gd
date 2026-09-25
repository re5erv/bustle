extends Control

@onready var play_button = $VBoxContainer/Play
@onready var coop_button = $VBoxContainer/Coop
@onready var exit_button = $VBoxContainer/Exit3
@onready var tutor_button = $VBoxContainer/Tutor
@onready var music = $Music

func _ready():
	if music and not music.playing:
		music.play()
	
	play_button.pressed.connect(_on_play_pressed)
	coop_button.pressed.connect(_on_coop_pressed)
	exit_button.pressed.connect(_on_exit_pressed)
	tutor_button.pressed.connect(_on_tut_pressed)

func _on_play_pressed():
	get_tree().change_scene_to_file("res://scenes/levels/world.scn")
	

func _on_tut_pressed():
	get_tree().change_scene_to_file("res://scenes/levels/oldworld.tscn")

func _on_coop_pressed():
	get_tree().change_scene_to_file("res://serverres/SUI/lobby.tscn")
	

func _on_exit_pressed():
	get_tree().quit()
