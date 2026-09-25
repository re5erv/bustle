extends Node2D

@onready var player_container = $PlayerContainer

func _ready():
	if multiplayer.is_server():
		multiplayer.peer_connected.connect(_on_peer_connected)
		spawn_player(multiplayer.get_unique_id())

func _on_peer_connected(peer_id: int):
	spawn_player(peer_id)

func spawn_player(peer_id: int):
	var player_scene = preload("res://scenes/objects/playerRC.tscn")
	var player = player_scene.instantiate()
	player.name = str(peer_id)
	player_container.add_child(player)
	
	var offset = Vector2(randf_range(-20, 20), randf_range(-20, 20))
	player.global_position = player_container.position + offset
