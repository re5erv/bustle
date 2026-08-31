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
	if body.is_in_group("player") or body.is_in_group("enemies") or body.is_in_group("friendlies"):
		print("niggergs")
		victim = body
		explode()

func explode():
	exploded = true
	animated_sprite.play("Boom")
	$Boom.play()
	
	await get_tree().create_timer(0.3).timeout
	
	# Убиваем того, кто наступил
	if victim and victim.has_method("die"):
		victim.die()
	
	timer.start()

func _on_timer_timeout():
	queue_free()
