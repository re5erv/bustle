extends AudioStreamPlayer

func _ready():
	finished.connect(_on_finished)
	play()  # ← ЗАПУСКАЕМ СРАЗУ

func _on_finished():
	if playing:
		play()

func play_music(path: String):
	stream = load(path)
	play()

func stop_music():
	stop()
