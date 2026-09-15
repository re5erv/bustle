extends AudioStreamPlayer

func _ready():
	process_mode = PROCESS_MODE_ALWAYS
	stream = load("res://sounds/music/Wildsavageryloop1.mp3")
	playing = false

func _process(_delta):
	if get_tree().paused and not playing:
		play()
	elif not get_tree().paused and playing:
		stop()
