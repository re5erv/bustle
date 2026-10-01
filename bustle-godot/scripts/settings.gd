extends CanvasLayer

@onready var music_check: CheckBox = $Panel/MarginContainer/CheckBox
@onready var back_button: Button = $Panel/MarginContainer/Button

func _ready() -> void:
	music_check.button_pressed = AudioManager.music_enabled
	music_check.toggled.connect(_on_music_toggled)
	back_button.pressed.connect(_on_back_pressed)

func _on_music_toggled(pressed: bool) -> void:
	AudioManager.set_music_enabled(pressed)

func _on_back_pressed() -> void:
	queue_free()
