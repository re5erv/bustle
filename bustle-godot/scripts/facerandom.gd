extends Node

@export var face: int = 1

func _ready():
	randomize()
	face = randi_range(1, 3)
	print("Лицо NPC сгенерировано: ", face)
