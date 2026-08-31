extends Sprite2D

var textures = [
	"res://textures/basetexs/Deads/DeadRC.png",
	"res://textures/basetexs/Deads/DeadMariner.png",
	"res://textures/basetexs/Deads/DeadRW.png",
	"res://textures/basetexs/Deads/DeadStriker.png",
	"res://textures/basetexs/Deads/DeadSW.png"
]

var timer = 0.0
var change_interval = 0.43  # 140 BPM
var last_index = -1

func _ready():
	randomize()
	set_random_texture()

func _process(delta):
	timer += delta
	if timer >= change_interval:
		timer = 0.0
		set_random_texture()

func set_random_texture():
	var random_index = last_index
	while random_index == last_index:
		random_index = randi() % textures.size()
	
	last_index = random_index
	var path = textures[random_index]
	if ResourceLoader.exists(path):
		texture = load(path)
