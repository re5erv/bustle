extends Sprite2D

@export var money_per_log: int = 20
@onready var area = $Area2D

func _ready():
	if area:
		area.area_entered.connect(_on_area_entered)

func _on_area_entered(area_entered):
	if not multiplayer.is_server():
		return
	var parent = area_entered.get_parent()
	if parent and parent.is_in_group("item_pickup") and parent.item_name == "Timber":
		var p = preload("res://scripts/net/npc_net_sync.gd").nearest_player(self)
		if p:
			p.inventory.add_money(money_per_log)
		_remove.rpc(parent.get_path())


@rpc("authority", "call_local", "reliable")
func _remove(path: NodePath):
	var log_node = get_node_or_null(path)
	if log_node:
		log_node.queue_free()
