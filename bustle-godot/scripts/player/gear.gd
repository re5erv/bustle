extends Node
## Слои экипировки поверх тела. Есть "frames" в catalog.json — анимированный слой, нет — заглушка.

const Z := {"jacket": 1, "vest": 2, "gloves": 3, "head": 4, "weapon": 5}

var _p: CharacterBody2D
var _layers: Dictionary = {}
var _base_scale := Vector2.ONE
var _base_legs: SpriteFrames = null
var _weapon := ""
var _bandages: Dictionary = {}


func _ready() -> void:
	_p = get_parent()
	_base_scale = _p.Torso_sprite.scale


func set_weapon(id: String) -> void:
	_weapon = id
	refresh()


func refresh() -> void:
	for node in _layers.values():
		node.queue_free()
	_layers.clear()
	for slot in ["jacket", "vest", "gloves", "head"]:
		if _p.gear.has(slot):
			var info: Dictionary = Catalog.entry("gear", _p.gear[slot]["id"])
			_add_layer(slot, info.get("frames", ""), _shape(slot), Color(String(info.get("color", "555555"))))
	# Uzi и топор уже нарисованы в анимациях тела
	if _weapon != "" and _weapon != "Uzi" and _weapon != "Axe":
		var info: Dictionary = Catalog.entry("weapons", _weapon)
		var length := float(info.get("length", 10))
		_add_layer("weapon", info.get("frames", ""), [Rect2(2, -6 - length, 2, length)], Color(0.15, 0.15, 0.15))
	_refresh_pants()


func _shape(slot: String) -> Array:
	match slot:
		"head": return [Rect2(-3, -4, 6, 6)]
		"vest": return [Rect2(-5, -1, 10, 5)]
		"jacket": return [Rect2(-8, -1, 3, 5), Rect2(5, -1, 3, 5)]
		"gloves": return [Rect2(-6, -8, 2, 2), Rect2(3, -10, 2, 2)]
	return []


func _add_layer(slot: String, frames: String, rects: Array, color: Color) -> void:
	var layer: Node2D
	if frames != "":
		var sprite := AnimatedSprite2D.new()
		sprite.sprite_frames = load(frames)
		layer = sprite
	else:
		layer = Node2D.new()
		for r in rects:
			layer.add_child(_rect(r, color))
	layer.z_index = Z[slot]
	_p.Torso_sprite.add_child(layer)
	_layers[slot] = layer


func _rect(r: Rect2, color: Color) -> Polygon2D:
	var poly := Polygon2D.new()
	poly.polygon = PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
	poly.color = color
	return poly


## Штаны меняют SpriteFrames ног, без них — просто оттенок
func _refresh_pants() -> void:
	var legs: AnimatedSprite2D = _p.Legs_sprite
	var info: Dictionary = Catalog.entry("gear", _p.gear.get("pants", {}).get("id", ""))
	var path: String = info.get("legs_frames", "")
	if _base_legs:
		legs.sprite_frames = _base_legs
		_base_legs = null
	if path != "":
		_base_legs = legs.sprite_frames
		legs.sprite_frames = load(path)
	legs.self_modulate = Color(String(info["color"])) if path == "" and info.has("color") else Color.WHITE


func _process(_delta: float) -> void:
	var torso: AnimatedSprite2D = _p.Torso_sprite
	for layer in _layers.values():
		var sprite := layer as AnimatedSprite2D
		if sprite and sprite.sprite_frames.has_animation(torso.animation):
			sprite.animation = torso.animation
			sprite.frame = torso.frame
	# Заглушка стоек, пока нет отдельных анимаций Crouch_/Prone_
	var has_art := String(torso.animation).begins_with("Crouch_") or String(torso.animation).begins_with("Prone_")
	var factor := Vector2.ONE
	if not has_art and not _p.dead:
		factor = [Vector2.ONE, Vector2(0.85, 0.85), Vector2(0.8, 1.25)][_p.stance]
	torso.scale = _base_scale * factor
	torso.visible = _p.vehicle == null
	_update_bandages()


func _update_bandages() -> void:
	var spots := {"torso": Rect2(-4, 1, 8, 2), "arm_l": Rect2(-8, -2, 3, 2), "arm_r": Rect2(5, -2, 3, 2),
		"leg_l": Rect2(-4, 6, 3, 2), "leg_r": Rect2(1, 6, 3, 2)}
	for part in spots:
		var needed: bool = _p.health.bandaged.has(part)
		if needed and not _bandages.has(part):
			_bandages[part] = _rect(spots[part], Color(0.92, 0.9, 0.85))
			_bandages[part].z_index = 6
			_p.Torso_sprite.add_child(_bandages[part])
		elif not needed and _bandages.has(part):
			_bandages[part].queue_free()
			_bandages.erase(part)
