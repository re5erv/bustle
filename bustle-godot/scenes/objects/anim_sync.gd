extends Node

@export var anim_index: int = 0
var last_anim: String = ""
var anim_map: Dictionary = {}
var index_map: Dictionary = {}

@onready var torso = get_parent().get_node("Torso")

func _ready():
	var anim_names = torso.sprite_frames.get_animation_names()
	for i in range(anim_names.size()):
		anim_map[anim_names[i]] = i
		index_map[i] = anim_names[i]

func _process(_delta):
	var current = torso.animation
	if current != last_anim:
		last_anim = current
		if anim_map.has(current):
			anim_index = anim_map[current]

func apply_from_index():
	var anim_name = index_map.get(anim_index, "Larp")
	if torso.animation != anim_name:
		torso.play(anim_name)
