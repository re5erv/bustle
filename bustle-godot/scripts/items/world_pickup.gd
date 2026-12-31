extends Node2D
## Предмет на земле без отдельной сцены. Задайте "icon" в catalog.json, и заглушка заменится картинкой.


func _ready() -> void:
	var payload: Dictionary = get_meta("payload", {})
	var type: String = payload.get("type", "resource")
	var id: String = payload.get("id", "")
	add_to_group("weapon_pickup" if type == "weapon" else "item_pickup")
	var section: String = {"weapon": "weapons", "gear": "gear"}.get(type, "resources")
	var info: Dictionary = Catalog.entry(section, id)
	var icon: String = info.get("icon", "")
	if icon != "":
		var sprite := Sprite2D.new()
		sprite.texture = load(icon)
		add_child(sprite)
		return
	var box := Polygon2D.new()
	var half := Vector2(float(info.get("length", 10)) * 0.5, 3.0)
	box.polygon = PackedVector2Array([-half, Vector2(half.x, -half.y), half, Vector2(-half.x, half.y)])
	box.color = Color(String(info.get("color", "555555")))
	add_child(box)
	var label := Label.new()
	label.text = info.get("name", id)
	label.scale = Vector2.ONE * 0.25
	label.position = Vector2(-10, 4)
	add_child(label)
