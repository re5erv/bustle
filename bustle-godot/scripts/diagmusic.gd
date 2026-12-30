extends AudioStreamPlayer

func _ready():
	process_mode = PROCESS_MODE_ALWAYS
	stream = load("res://sounds/music/Wildsavageryloop1.mp3")
	playing = false

func _process(_delta):
	# Музыка диалога: дерево больше не ставится на паузу
	var p = get_tree().get_first_node_in_group("local_player")
	var talking = p != null and p.is_dialog_open
	if talking and not playing:
		play()
	elif not talking and playing:
		stop()
