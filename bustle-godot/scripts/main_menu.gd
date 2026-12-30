extends Control

const SANDBOX_SCENE := "res://scenes/levels/sandbox.tscn"
const ALMANAC_SCENE := preload("res://scenes/ui/Almanac.tscn")

@onready var coop_button: Button = $VBoxContainer/Coop
@onready var almanac_button: Button = $VBoxContainer/Almanac
@onready var exit_button: Button = $VBoxContainer/Exit3
@onready var settings_button: Button = $VBoxContainer/Settings
@onready var music: AudioStreamPlayer = $Music


func _ready() -> void:
	if music and not music.playing:
		music.play()

	coop_button.pressed.connect(_on_coop_pressed)
	almanac_button.pressed.connect(_on_almanac_pressed)
	exit_button.pressed.connect(_on_exit_pressed)
	settings_button.pressed.connect(_on_settings_pressed)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.ctrl_pressed and event.keycode == KEY_T:
			get_viewport().set_input_as_handled()
			_start_sandbox()


func _start_sandbox() -> void:
	var net := get_node_or_null("/root/NetworkManager")
	if net:
		net.disconnect_all()
	get_tree().change_scene_to_file(SANDBOX_SCENE)


func _on_coop_pressed() -> void:
	get_tree().change_scene_to_file("res://serverres/SUI/lobby.tscn")


func _on_almanac_pressed() -> void:
	add_child(ALMANAC_SCENE.instantiate())


func _on_exit_pressed() -> void:
	get_tree().quit()


func _on_settings_pressed() -> void:
	var settings := preload("res://scenes/ui/settings.tscn").instantiate()
	add_child(settings)
