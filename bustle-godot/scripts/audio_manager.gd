extends Node

var music_enabled: bool = true

func _ready() -> void:
	load_settings()
	_apply_mute()

func set_music_enabled(enabled: bool) -> void:
	music_enabled = enabled
	_apply_mute()
	save_settings()

func _apply_mute() -> void:
	var idx = AudioServer.get_bus_index("Music")
	if idx == -1:
		push_warning("Bus 'Music' not found in AudioServer. Create it in Audio panel.")
		return
	AudioServer.set_bus_mute(idx, not music_enabled)

func save_settings() -> void:
	var cfg = ConfigFile.new()
	cfg.set_value("audio", "music_enabled", music_enabled)
	cfg.save("user://settings.cfg")

func load_settings() -> void:
	var cfg = ConfigFile.new()
	if cfg.load("user://settings.cfg") == OK:
		music_enabled = cfg.get_value("audio", "music_enabled", true)
