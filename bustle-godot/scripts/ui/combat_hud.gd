extends CanvasLayer
## Силуэт ранений, стойка, контузия, направление урона, таймер. 

const Silhouette := preload("res://scenes/ui/BodySilhouette.tscn")
const NAMES := {"head": "Голова", "torso": "Торс", "arm_l": "Л. рука", "arm_r": "П. рука", "leg_l": "Л. нога", "leg_r": "П. нога"}
const STANCE_NAMES := ["Стоя", "В присяде", "Лёжа"]

var _p: Node
var _silhouette: Control
var _info: Label
var _top: Label
var _inspect: Label
var _overlay: ColorRect
var _vignette: Panel
var _compass: Control
var _hits: Array = [] # [угол, секунд]
var _work_left := 0.0


func setup(player: Node) -> void:
	_p = player
	layer = 4
	_overlay = _full(ColorRect.new())
	_overlay.color = Color(0, 0, 0, 0)
	_vignette = _full(Panel.new())
	var style := StyleBoxFlat.new()
	style.draw_center = false
	style.border_color = Color(0.6, 0.0, 0.0, 0.45)
	style.set_border_width_all(40)
	_vignette.add_theme_stylebox_override("panel", style)
	_compass = _full(Control.new())
	_compass.draw.connect(_draw_hits)
	var body := Control.new()
	body.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	body.position += Vector2(16, -130)
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(body)
	_silhouette = Silhouette.instantiate()
	body.add_child(_silhouette)
	_info = _label(body, Vector2(0, 195))
	_inspect = _label(body, Vector2(210, 0))
	_top = _label(self, Vector2(0, 8))
	_top.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_top.grow_horizontal = Control.GROW_DIRECTION_BOTH
	player.health.hit_taken.connect(func(from: Vector2):
		_hits.append([player.global_position.direction_to(from).angle(), 1.5]))
	player.inventory.work_started.connect(func(seconds: float): _work_left = seconds)


func _full(control: Control) -> Control:
	control.set_anchors_preset(Control.PRESET_FULL_RECT)
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(control)
	return control


func _label(parent: Node, pos: Vector2) -> Label:
	var label := Label.new()
	label.position = pos
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label


func _process(delta: float) -> void:
	var health: Node = _p.health
	_silhouette.refresh(_p.stance, health)
	var items: Dictionary = _p.inventory.consumables
	_info.text = "%s\nB бинт: %d\nM аптечка: %d\n1 адреналин: %d\n2 обезбол.: %d\nG ремкомплект: %d" % [
		STANCE_NAMES[_p.stance], items.get("bandage", 0), items.get("medkit", 0), items.get("adrenaline", 0),
		items.get("painkiller", 0), items.get("repair_kit", 0)]
	_work_left = maxf(_work_left - delta, 0.0)
	var session := get_tree().get_first_node_in_group("session")
	if session:
		var t := int(session.time_left)
		_top.text = "%02d:%02d  %s  живы %d : %d" % [floori(t / 60.0), t % 60, session.factions[_p.faction], session.alive[0], session.alive[1]]
		if _work_left > 0.0:
			_top.text += "\nРабота: %d сек" % ceili(_work_left)
		if _p.vehicle:
			_top.text += "\nКорпус %d  мотор %d  ход %d%s" % [_p.vehicle.hp, _p.vehicle.engine, _p.vehicle.wheels, "  ТЕЧЬ!" if _p.vehicle.fuel_leak else ""]
		if _p.dead:
			_top.text += "\nНаблюдение за союзником"
	_inspect.visible = Input.is_action_pressed("inspect")
	if _inspect.visible:
		var lines: Array[String] = ["Общее: %d" % ceili(health.hp)]
		for part in NAMES:
			var mark := (" кровь" if health.bleeding.has(part) else "") + (" бинт" if health.bandaged.has(part) else "")
			lines.append("%s: %d/%d%s" % [NAMES[part], ceili(health.limbs[part]), health.part_max(part), mark])
		_inspect.text = "\n".join(lines)
	var pulse: float = health.concussion * (0.3 + 0.2 * sin(Time.get_ticks_msec() * 0.008))
	_overlay.color = Color(0, 0, 0, 0.95) if health.fainted > 0.0 else Color(0.8, 0.8, 0.85, pulse)
	_vignette.visible = health.ringing
	for hit in _hits:
		hit[1] -= delta
	_hits = _hits.filter(func(h): return h[1] > 0.0)
	_compass.queue_redraw()


func _draw_hits() -> void:
	for hit in _hits:
		_compass.draw_arc(_compass.size / 2.0, 90.0, hit[0] - 0.35, hit[0] + 0.35, 12, Color(0.9, 0.15, 0.1, minf(hit[1], 1.0)), 8.0)
