extends CharacterBody2D

@onready var hit_area = $Area2D

var pos: Vector2
var dir: float
var speed = 500
var max_distance = 500
var start_pos: Vector2
var can_hit = true
var aim_accuracy = 0.05
var target_dir: float = 0

func _ready():
	global_position = pos
	rotation = dir
	start_pos = global_position
	target_dir = dir
	
	hit_area.body_entered.connect(_on_hit_area_body_entered)
	hit_area.area_entered.connect(_on_hit_area_area_entered)
	
	collision_layer = 0
	collision_mask = 0

func _physics_process(delta):
	if randf() < 0.95:
		target_dir += randf_range(-aim_accuracy, aim_accuracy)
	else:
		target_dir = dir
	
	target_dir = clamp(target_dir, dir - aim_accuracy, dir + aim_accuracy)
	
	rotation = target_dir
	
	position += Vector2(0, -speed).rotated(rotation) * delta
	
	if global_position.distance_to(start_pos) > max_distance:
		queue_free()

func _on_hit_area_body_entered(body):
	if not can_hit:
		return
	
	can_hit = false
	
	if body.is_in_group("player"):
		if body.has_method("play_collision_sound"):
			body.play_collision_sound()
		if body.has_method("take_damage"):
			body.take_damage(10)
		if body.has_method("play_hit_sound"):
			body.play_hit_sound()
	
	elif body.is_in_group("enemies"):
		if body.has_method("take_damage"):
			body.take_damage(10)
		if body.has_method("play_hit_sound"):
			body.play_hit_sound()
	
	else:
		# Любой другой объект (стены, деревья, здания, тайлы)
		var players = get_tree().get_nodes_in_group("player")
		for player in players:
			if player.has_method("play_collision_sound"):
				player.play_collision_sound()
	
	queue_free()

func _on_hit_area_area_entered(area):
	if not can_hit:
		return
	
	can_hit = false
	
	var parent = area.get_parent()
	if parent and parent.is_in_group("enemies"):
		if parent.has_method("take_damage"):
			parent.take_damage(10)
		if parent.has_method("play_hit_sound"):
			parent.play_hit_sound()
	
	else:
		# Любой другой объект
		var players = get_tree().get_nodes_in_group("player")
		for player in players:
			if player.has_method("play_collision_sound"):
				player.play_collision_sound()
	
	queue_free()
