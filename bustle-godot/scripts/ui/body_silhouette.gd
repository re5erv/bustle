extends Control
## Силуэт ранений. Здоровые зоны скрыты, красный — ранение, жёлтый — перебинтовано, но не зажило.
## Имя узла "arm_l_2" означает: часть arm_l, сегмент 2. Двигайте сегменты прямо в редакторе
## (зелёный цвет виден только там, в игре он заменяется).

const RED := Color(0.85, 0.12, 0.1)
const YELLOW := Color(0.98, 0.76, 0.08)
const POSES: Array[String] = ["Standing", "Crouching", "Prone"]


func _ready() -> void:
	for pose in POSES:
		for segment in get_node(pose).get_children():
			segment.visible = false


func refresh(stance: int, health: Node) -> void:
	for i in POSES.size():
		get_node(POSES[i]).visible = i == stance
	for segment in get_node(POSES[stance]).get_children():
		var segment_name := String(segment.name)
		var part: String = segment_name.left(segment_name.rfind("_"))
		var wounded: bool = health.bleeding.has(part) or (part == "head" and health.ratio(part) < 1.0)
		var bandaged: bool = health.bandaged.has(part)
		segment.visible = wounded or bandaged
		segment.self_modulate = RED if wounded else YELLOW
