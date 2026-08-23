extends CharacterBody2D

var pos: Vector2
var dir: float
var speed = 500

func _ready():
	global_position = pos
	rotation = dir

func _physics_process(_delta):
	velocity = Vector2(0, -speed).rotated(rotation)
	move_and_slide()
