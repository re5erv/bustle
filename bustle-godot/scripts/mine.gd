extends Area2D

@onready var animated_sprite = $AnimatedSprite2D
@onready var timer = $Timer

var exploded = false
var victim = null

func _ready():
	body_entered.connect(_on_body_entered)
	animated_sprite.play("default")

func _on_body_entered(body):
	if exploded:
		return
	if body.is_in_group("player") or body.is_in_group("enemies") or body.is_in_group("friendlies") or body.is_in_group("Psycho") or body.is_in_group("vincible"):
		print("nipgergs")
		victim = body
		explode()

func explode():
	exploded = true
	animated_sprite.play("Boom")
	$Boom.play()
	
	await get_tree().create_timer(0.3).timeout
	
	if victim:
		if victim.is_in_group("player"):
			victim.die()  # игрок без параметров
		else:
			if victim.has_method("die"):
				victim.die(true)  # все остальные с параметром
	
	timer.start()

func _on_timer_timeout():
	queue_free()
