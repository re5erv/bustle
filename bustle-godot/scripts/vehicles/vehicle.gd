extends CharacterBody2D
## Техника. Хост считает движение, модули и рикошеты. Нос машины смотрит вверх (-Y).

const Ballistics := preload("res://scripts/combat/ballistics.gd")
const Resolver := preload("res://scripts/combat/hit_resolver.gd")

@export_enum("civ_car", "mil_car", "civ_truck", "mil_truck", "apc", "tank", "tank_destroyer") var vehicle_id: String = "civ_car"

var info: Dictionary = {}
var half := Vector2(10, 17)
var hp := 100.0
var engine := 100.0
var wheels := 100.0 # колёса или гусеницы
var fuel_leak := false
var destroyed := false
var occupants: Array = [] # первый — водитель

var _throttle := 0.0
var _steer := 0.0
var _input_age := 1.0
var _last_shot := 0
var _timer := 0.0
var _net_pos := Vector2.ZERO
var _net_rot := 0.0
var _body: CanvasItem


func _ready() -> void:
	add_to_group("vehicle")
	info = Catalog.entry("vehicles", vehicle_id)
	half = Vector2(info["size"][0], info["size"][1]) * 0.5
	hp = Balance.value("veh_%s_hp" % vehicle_id, 100.0)
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = half * 2.0
	shape.shape = rect
	add_child(shape)
	_build_look()
	_net_pos = position
	_net_rot = rotation


func _build_look() -> void:
	if info["texture"] != "":
		var sprite := Sprite2D.new()
		sprite.texture = load(info["texture"])
		_body = sprite
		add_child(sprite)
		return
	var hull := Polygon2D.new()
	hull.polygon = PackedVector2Array([-half, Vector2(half.x, -half.y), half, Vector2(-half.x, half.y)])
	hull.color = Color(String(info["color"]))
	_body = hull
	add_child(hull)
	var nose := Polygon2D.new() # метка переда
	nose.polygon = PackedVector2Array([Vector2(-half.x * 0.6, -half.y + 4), Vector2(0, -half.y + 1), Vector2(half.x * 0.6, -half.y + 4)])
	nose.color = Color(0.9, 0.9, 0.8)
	hull.add_child(nose)


func is_driver(id: int) -> bool:
	return not occupants.is_empty() and occupants[0] == id


func has_turret() -> bool:
	return info["turret"] != "" and not destroyed


func _find(id: int) -> Node:
	for p in get_tree().get_nodes_in_group("player"):
		if p.name.to_int() == id:
			return p
	return null


func _physics_process(delta: float) -> void:
	if not multiplayer.is_server():
		var w := 1.0 - exp(-15.0 * delta)
		position = position.lerp(_net_pos, w)
		rotation = lerp_angle(rotation, _net_rot, w)
		return
	_input_age += delta
	if _input_age > 0.3 or destroyed or occupants.is_empty():
		_throttle = 0.0
		_steer = 0.0
	var speed := Balance.value("veh_%s_speed" % vehicle_id, 100.0) * (engine / 100.0) * (wheels / 100.0)
	var turn: float = _steer * 2.0 * delta
	if not info["tracked"]:
		turn *= signf(_throttle) # колёсная не крутится на месте
	rotation += turn * (wheels / 100.0)
	velocity = Vector2.UP.rotated(rotation) * _throttle * speed
	move_and_slide()
	for id in occupants.duplicate():
		var p := _find(id)
		if p == null or p.dead:
			_remove(id)
	_timer += delta
	if _timer >= 0.05 and not multiplayer.get_peers().is_empty():
		_timer = 0.0
		_rpc_transform.rpc(position, rotation)


@rpc("authority", "call_remote", "unreliable_ordered")
func _rpc_transform(pos: Vector2, rot: float) -> void:
	_net_pos = pos
	_net_rot = rot


# ================== ПОСАДКА ==================

@rpc("any_peer", "call_local", "reliable")
func rpc_enter() -> void:
	if not multiplayer.is_server() or destroyed:
		return
	var id := multiplayer.get_remote_sender_id()
	var p := _find(id)
	if p == null or p.dead or p.vehicle or id in occupants or occupants.size() >= int(info["seats"]):
		return
	if p.global_position.distance_to(global_position) > 70.0:
		return
	occupants.append(id)
	_push()


@rpc("any_peer", "call_local", "reliable")
func rpc_exit() -> void:
	if multiplayer.is_server():
		_remove(multiplayer.get_remote_sender_id())


func _remove(id: int) -> void:
	if id in occupants:
		occupants.erase(id)
		_push()


@rpc("any_peer", "call_local", "unreliable_ordered")
func rpc_input(throttle: float, steer: float) -> void:
	if multiplayer.is_server() and is_driver(multiplayer.get_remote_sender_id()):
		_throttle = clampf(throttle, -0.5, 1.0)
		_steer = clampf(steer, -1.0, 1.0)
		_input_age = 0.0


func _push() -> void:
	_rpc_state.rpc(hp, engine, wheels, fuel_leak, destroyed, occupants)


@rpc("authority", "call_local", "reliable")
func _rpc_state(new_hp: float, new_engine: float, new_wheels: float, leak: bool, dead: bool, list: Array) -> void:
	hp = new_hp
	engine = new_engine
	wheels = new_wheels
	fuel_leak = leak
	destroyed = dead
	occupants = list.duplicate()
	if _body:
		_body.modulate = Color(0.25, 0.22, 0.2) if destroyed else Color.WHITE
	for p in get_tree().get_nodes_in_group("player"):
		var inside: bool = p.name.to_int() in occupants
		if inside and p.vehicle != self:
			p.vehicle = self
			p.net_stance = 0
			p.get_node("CollisionShape2D").set_deferred("disabled", true)
		elif not inside and p.vehicle == self:
			p.vehicle = null
			if not p.dead:
				p.get_node("CollisionShape2D").set_deferred("disabled", false)
				if p.is_multiplayer_authority():
					p.global_position = global_position + Vector2(half.x + 12.0, 0).rotated(rotation)
					p.net_position = p.position


# ================== ОРУДИЕ ==================

@rpc("any_peer", "call_local", "unreliable")
func rpc_fire_request(angle: float) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not multiplayer.is_server() or not is_driver(id) or not has_turret():
		return
	var now := Time.get_ticks_msec()
	if now - _last_shot < float(Catalog.weapon_stats(info["turret"])["rate"]) * 1000.0:
		return
	_last_shot = now
	var from := global_position + Vector2.UP.rotated(angle) * (half.y + 4.0)
	_rpc_turret.rpc(from, angle, id)


@rpc("authority", "call_local", "reliable")
func _rpc_turret(from: Vector2, angle: float, shooter_id: int) -> void:
	Ballistics.fire(self, from, angle, shooter_id, false, info["turret"])


# ================== УРОН ==================

func server_hit(stats: Dictionary, point: Vector2, dir: Vector2, dist: float, attacker: int = 0) -> void:
	if not multiplayer.is_server() or destroyed:
		return
	var local := to_local(point)
	var face := "side"
	var normal := Vector2(signf(local.x), 0)
	if absf(local.y) / half.y > absf(local.x) / half.x:
		face = "front" if local.y < 0.0 else "rear"
		normal = Vector2(0, signf(local.y))
	var armor := Balance.value("veh_%s_%s" % [vehicle_id, face])
	var pen: float = stats["pen"]
	if dist < Balance.value("crouch_close_range"):
		pen *= Balance.value("veh_close_pen_bonus", 1.0)
	# Острый угол увеличивает приведённую броню. Очень тонкая броня пробивается всегда.
	var cosine := maxf(absf(dir.dot(normal.rotated(rotation))), 0.25)
	if armor > 0.0 and pen < armor * 2.0 and pen < armor / cosine:
		return # рикошет
	hp -= float(stats["damage"]) * (1.0 if armor <= 0.0 else clampf(pen / armor - 0.5, 0.2, 1.0))
	if face == "front":
		engine = maxf(engine - stats["damage"] * 0.8, 0.0)
	elif face == "side":
		wheels = maxf(wheels - stats["damage"] * 0.8, 0.0)
		if info["ammo_rack"] and randf() < Balance.value("veh_ammo_rack_chance"):
			_explode(attacker)
			return
	# Бензобак в задней трети: первое пробитие может дать только течь, второе — всегда взрыв
	if local.y > half.y * 0.33:
		if fuel_leak or randf() >= Balance.value("veh_fuel_tank_safe_chance"):
			_explode(attacker)
			return
		fuel_leak = true
	if armor <= 0.0 and not occupants.is_empty() and randf() < Balance.value("veh_occupant_hit_chance"):
		var victim := _find(occupants.pick_random())
		if victim:
			Resolver.apply(victim, stats, attacker, point - dir * 10.0)
	if hp <= 0.0:
		_explode(attacker)
	else:
		_push()


func _explode(attacker: int) -> void:
	hp = 0.0
	destroyed = true
	for id in occupants:
		var p := _find(id)
		if p:
			p.health.server_kill(attacker)
	occupants.clear()
	_push()


@rpc("any_peer", "call_local", "reliable")
func rpc_repair() -> void:
	if not multiplayer.is_server() or destroyed:
		return
	var p := _find(multiplayer.get_remote_sender_id())
	if p == null or p.dead or p.global_position.distance_to(global_position) > 75.0:
		return
	if p.inventory.server_consume("repair_kit"):
		hp = Balance.value("veh_%s_hp" % vehicle_id, 100.0)
		engine = 100.0
		wheels = 100.0
		fuel_leak = false
		_push()
