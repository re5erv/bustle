extends Node2D
## Рабочая точка. Перетащите сцену из scenes/stations на карту и задайте texture.

const Menus := preload("res://scripts/ui/menus.gd")
const LOOK := {"farm": ["Ферма", "a89a3a"], "mine": ["Шахта", "6a6a72"], "oil_pump": ["Нефтекачка", "303040"],
	"factory": ["Завод", "8a4a3a"], "workbench": ["Верстак", "6a5030"], "hospital": ["Госпиталь", "b0c8c8"]}

@export_enum("farm", "mine", "oil_pump", "factory", "workbench", "hospital") var station_type: String = "farm"
@export var texture: Texture2D


func _ready() -> void:
	add_to_group("station")
	if texture:
		var sprite := Sprite2D.new()
		sprite.texture = texture
		add_child(sprite)
		return
	var box := Polygon2D.new()
	box.polygon = PackedVector2Array([Vector2(-14, -14), Vector2(14, -14), Vector2(14, 14), Vector2(-14, 14)])
	box.color = Color(String(LOOK[station_type][1]))
	add_child(box)
	var label := Label.new()
	label.text = LOOK[station_type][0]
	label.scale = Vector2.ONE * 0.3
	label.position = Vector2(-14, 15)
	add_child(label)


## Вызывается локально у игрока, нажавшего E
func interact(player: Node) -> void:
	match station_type:
		"factory": Menus.factory(player, self)
		"workbench": Menus.arsenal(player)
		_: player.inventory.work(self)
