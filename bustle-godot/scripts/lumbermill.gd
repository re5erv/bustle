extends Sprite2D

@export var money_per_log: int = 20
@onready var area = $Area2D

func _ready():
	if area:
		area.area_entered.connect(_on_area_entered)

func _on_area_entered(area_entered):
	var parent = area_entered.get_parent()
	if parent and parent.is_in_group("item_pickup") and parent.item_name == "Timber":
		var players = get_tree().get_nodes_in_group("player")
		if players.size() > 0:
			var player = players[0]
			player.stats.moneys += money_per_log
			player.stats.total_moneys += money_per_log
			player.play_cash_sound()
		
		parent.queue_free()
