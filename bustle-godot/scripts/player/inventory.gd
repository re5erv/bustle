extends Node
## PlayerInventory: деньги, расходники, обвесы, покупки, работа, предметы.
## Хост владеет деньгами и инвентарём, владелец — патронами и оружием в руках.

signal purchased(item_id: String)
signal work_started(seconds: float)

const WorldPickup := preload("res://scripts/items/world_pickup.gd")
const SCENE_PICKUPS := {
	"Uzi": "res://scenes/objects/UziPick.tscn",
	"Axe": "res://scenes/objects/AxePick.tscn",
	"Timber": "res://scenes/objects/TimberPick.tscn",
}
const ALIASES := {"uzi": "Uzi", "axe": "Axe"} # старые id из диалогов
const HUNGER_INTERVAL := 10.0
const REACH := 45.0

static var _counter := 0

var carried_item := ""
var consumables: Dictionary = {}
var attachments: Array = []
var speed_multiplier := 1.0

var _host_carried := ""
var _work_station: Node2D = null
var _work_left := 0.0
var _hunger_timer := 0.0
var _p: CharacterBody2D
var _combat: Node


func setup(player: CharacterBody2D, combat: Node) -> void:
	_p = player
	_combat = combat
	_update_speed()


func _update_speed() -> void:
	speed_multiplier = 0.5 if carried_item != "" else 1.0
	for slot in _p.gear:
		speed_multiplier *= Balance.value("gear_%s_speed" % _p.gear[slot]["id"], 1.0)


func _physics_process(delta: float) -> void:
	if _p == null:
		return
	if is_multiplayer_authority() and not _p.dead and not _p.is_dialog_open:
		_use_hotkeys()
	if not multiplayer.is_server() or _p.dead:
		return
	var moving := _p.position.distance_to(_p.get_meta("last_pos", _p.position)) > 0.2
	_p.set_meta("last_pos", _p.position)
	_p.health.server_tick(delta, _p.stance, moving, _near_station("hospital"))
	_tick_work(delta)
	if _p.satisfied:
		_hunger_timer += delta
		if _hunger_timer >= HUNGER_INTERVAL:
			_hunger_timer = 0.0
			_p.stats.hunger = maxi(_p.stats.hunger - 1, 0)
			push_state()
			if _p.stats.hunger == 0:
				_p.health.server_damage_raw(5.0)


func _use_hotkeys() -> void:
	for item in ["bandage", "medkit", "adrenaline", "painkiller"]:
		if Input.is_action_just_pressed("use_" + item) and consumables.get(item, 0) > 0:
			_rpc_request_use.rpc_id(1, item)


func _near_station(type: String) -> bool:
	for station in get_tree().get_nodes_in_group("station"):
		if station.station_type == type and _p.global_position.distance_to(station.global_position) <= REACH:
			return true
	return false


func _from_owner() -> bool:
	return multiplayer.is_server() and multiplayer.get_remote_sender_id() == get_multiplayer_authority() and not _p.dead


# ================== ПОКУПКИ ==================

func buy(item_id: String) -> void:
	_rpc_request_buy.rpc_id(1, item_id)


@rpc("any_peer", "call_local", "reliable")
func _rpc_request_buy(item_id: String) -> void:
	if not _from_owner() or not Balance.has_key("price_" + item_id):
		return
	var id: String = ALIASES.get(item_id, item_id)
	var cost := Catalog.price(item_id)
	var owner_id := get_multiplayer_authority()
	if _p.stats.moneys < cost or (id == "enlist" and _p.military) or (id in attachments):
		_rpc_buy_result.rpc_id(owner_id, item_id, false)
		return
	_p.stats.moneys -= cost
	if not Catalog.entry("weapons", id).is_empty():
		_spawn_at_feet({"type": "weapon", "id": id, "data": {}})
	elif not Catalog.entry("gear", id).is_empty():
		server_equip_gear(id, int(Balance.value("gear_condition_steps", 3.0)))
	elif not Catalog.entry("attachments", id).is_empty():
		attachments.append(id)
	elif not Catalog.entry("items", id).is_empty():
		consumables[id] = consumables.get(id, 0) + 1
	else:
		match id:
			"food": _p.stats.hunger = mini(_p.stats.hunger + 20, 100)
			"aid": _p.health.server_heal(50.0)
			"enlist":
				_rpc_enlist.rpc()
				_p.stats.moneys += 150
	push_state()
	_rpc_buy_result.rpc_id(owner_id, item_id, true)


@rpc("any_peer", "call_local", "reliable")
func _rpc_buy_result(item_id: String, ok: bool) -> void:
	if multiplayer.get_remote_sender_id() != 1:
		return
	if not ok:
		_p.play_error_sound()
		return
	match item_id:
		"ammo": _p.stats.ammo_in_pocket += int(Balance.value("ammo_pack_size", 64.0))
		"ticket": _p.play_ship_sound()
		"enlist": _p.play_apply_sound()
		_: _p.play_cash_sound()
	purchased.emit(item_id)


@rpc("any_peer", "call_local", "reliable")
func _rpc_enlist() -> void:
	if multiplayer.get_remote_sender_id() != 1:
		return
	_p.military = true
	_p.Torso_sprite.sprite_frames = load("res://SpriteFrames/torso/RW1.tres")
	_p.Legs_sprite.sprite_frames = load("res://SpriteFrames/legs/RWL1.tres")


@rpc("any_peer", "call_local", "reliable")
func _rpc_request_use(item: String) -> void:
	if _from_owner() and consumables.get(item, 0) > 0 and _p.health.server_treat(item):
		consumables[item] -= 1
		push_state()


## Только на хосте. Используется ремонтом техники.
func server_consume(item: String) -> bool:
	if consumables.get(item, 0) <= 0:
		return false
	consumables[item] -= 1
	push_state()
	return true


# ================== СНАРЯЖЕНИЕ (меняет хост) ==================

func server_equip_gear(id: String, condition: int) -> void:
	var slot: String = Catalog.entry("gear", id).get("slot", "")
	if slot == "":
		return
	var gear: Dictionary = _p.gear.duplicate(true)
	if gear.has(slot):
		_spawn_at_feet({"type": "gear", "id": gear[slot]["id"], "data": {"cond": gear[slot]["cond"]}})
	gear[slot] = {"id": id, "cond": condition}
	_rpc_gear.rpc(gear)


func server_wear(slot: String) -> void:
	if not _p.gear.has(slot):
		return
	var gear: Dictionary = _p.gear.duplicate(true)
	gear[slot]["cond"] -= 1
	if gear[slot]["cond"] <= 0:
		gear.erase(slot)
	_rpc_gear.rpc(gear)


@rpc("any_peer", "call_local", "reliable")
func _rpc_gear(gear: Dictionary) -> void:
	if multiplayer.get_remote_sender_id() != 1:
		return
	_p.gear = gear
	_p.get_node("Gear").refresh()
	_update_speed()


# ================== ДЕНЬГИ ==================

func add_money(amount: int) -> void: # хост
	_p.stats.moneys += amount
	_p.stats.total_moneys += amount
	push_state()

func add_kill() -> void: # хост
	_p.stats.total_kills += 1
	push_state()
	_rpc_kill_credit.rpc_id(get_multiplayer_authority())


@rpc("any_peer", "call_local", "reliable")
func _rpc_kill_credit() -> void:
	if multiplayer.get_remote_sender_id() == 1 and _combat.current_datagun:
		_combat.current_datagun.kill_count += 1


func push_state() -> void:
	var s: Node = _p.stats
	_rpc_state.rpc_id(get_multiplayer_authority(), s.moneys, s.total_moneys, s.total_kills, s.hunger, consumables, attachments)


@rpc("any_peer", "call_local", "reliable")
func _rpc_state(money: int, total: int, kills: int, hunger: int, items: Dictionary, atts: Array) -> void:
	if multiplayer.get_remote_sender_id() != 1:
		return
	_p.stats.moneys = money
	_p.stats.total_moneys = total
	_p.stats.total_kills = kills
	_p.stats.hunger = hunger
	consumables = items.duplicate()
	attachments = atts.duplicate()


# ================== РАБОТА И СДАЧА СЫРЬЯ ==================

func work(station: Node) -> void:
	_rpc_request_work.rpc_id(1, station.get_path())


@rpc("any_peer", "call_local", "reliable")
func _rpc_request_work(path: NodePath) -> void:
	var station := get_node_or_null(path) as Node2D
	if not _from_owner() or station == null or not station.is_in_group("station") or _host_carried != "":
		return
	if _p.global_position.distance_to(station.global_position) > REACH or _work_station:
		return
	_work_station = station
	_work_left = Balance.value("work_%s_time" % station.station_type.get_slice("_", 0), 5.0)
	_rpc_work_started.rpc_id(get_multiplayer_authority(), _work_left)


@rpc("any_peer", "call_local", "reliable")
func _rpc_work_started(seconds: float) -> void:
	if multiplayer.get_remote_sender_id() == 1:
		work_started.emit(seconds)


func _tick_work(delta: float) -> void:
	if _work_station == null:
		return
	if _p.global_position.distance_to(_work_station.global_position) > REACH:
		_work_station = null
		_rpc_work_started.rpc_id(get_multiplayer_authority(), 0.0)
		return
	_work_left -= delta
	if _work_left > 0.0:
		return
	var product: String = {"farm": "crop", "mine": "ore", "oil_pump": "oil"}.get(_work_station.station_type, "")
	_work_station = null
	if product == "":
		_server_earn(int(Balance.value("pay_factory")))
	else:
		_server_receive({"type": "resource", "id": product, "data": {}})


func sell() -> void:
	_rpc_request_sell.rpc_id(1)


@rpc("any_peer", "call_local", "reliable")
func _rpc_request_sell() -> void:
	if not _from_owner() or _host_carried == "" or not _near_station("factory"):
		return
	_server_earn(int(Balance.value("pay_" + _host_carried)))
	_host_carried = ""
	_rpc_clear_hands.rpc_id(get_multiplayer_authority())


func _server_earn(amount: int) -> void:
	var tax := int(amount * Balance.value("tax_rate"))
	var session := get_tree().get_first_node_in_group("session")
	if session:
		session.server_add_treasury(_p.faction, tax)
	add_money(amount - tax)


@rpc("any_peer", "call_local", "reliable")
func _rpc_clear_hands() -> void:
	if multiplayer.get_remote_sender_id() == 1:
		carried_item = ""
		_update_speed()
		_p.play_cash_sound()


# ================== ПРЕДМЕТЫ ==================

func try_pickup(pickup: Node) -> void:
	_rpc_request_pickup.rpc_id(1, pickup.get_path())


@rpc("any_peer", "call_local", "reliable")
func _rpc_request_pickup(path: NodePath) -> void:
	var item := get_node_or_null(path) as Node2D
	if not _from_owner() or item == null or item.is_queued_for_deletion():
		return
	if _p.global_position.distance_to(item.global_position) > REACH:
		return
	var payload: Dictionary = item.get_meta("payload", {})
	if item.has_node("DataGunNode"):
		var gun := item.get_node("DataGunNode")
		var data: Dictionary = gun.to_dict()
		if payload.has("data"):
			data = payload["data"]
		payload = {"type": "weapon", "id": gun.gun_name, "data": data}
	elif payload.is_empty() and item.is_in_group("item_pickup"):
		payload = {"type": "resource", "id": item.item_name, "data": {}}
	if payload.is_empty():
		return
	_rpc_remove.rpc(path)
	if payload["type"] == "gear":
		server_equip_gear(payload["id"], payload["data"].get("cond", 1))
	else:
		_server_receive(payload)


func _server_receive(payload: Dictionary) -> void:
	if payload["type"] == "resource":
		_host_carried = payload["id"]
	_rpc_receive.rpc_id(get_multiplayer_authority(), payload)


@rpc("any_peer", "call_local", "reliable")
func _rpc_remove(path: NodePath) -> void:
	if multiplayer.get_remote_sender_id() != 1:
		return
	var item := get_node_or_null(path)
	if item:
		item.queue_free()


@rpc("any_peer", "call_local", "reliable")
func _rpc_receive(payload: Dictionary) -> void:
	if multiplayer.get_remote_sender_id() != 1:
		return
	if _p.stats.current_weapon != "":
		_combat.drop_weapon()
	if payload["type"] == "resource":
		carried_item = payload["id"]
		_update_speed()
	else:
		_combat.equip(payload["id"], payload["data"])


func drop_item() -> void:
	if carried_item == "":
		return
	var id := carried_item
	carried_item = ""
	_update_speed()
	drop({"type": "resource", "id": id, "data": {}})


func drop(payload: Dictionary) -> void:
	_rpc_request_drop.rpc_id(1, payload)


@rpc("any_peer", "call_local", "reliable")
func _rpc_request_drop(payload: Dictionary) -> void:
	if not _from_owner():
		return
	if payload.get("type") == "resource":
		if payload.get("id") != _host_carried:
			return
		_host_carried = ""
	_spawn_at_feet(payload)


func _spawn_at_feet(payload: Dictionary) -> void:
	_counter += 1
	var pos := _p.global_position + Vector2(20, 0).rotated(_p.rotation)
	_rpc_spawn_pickup.rpc("Pickup_%d" % _counter, pos, _p.rotation, payload)


@rpc("any_peer", "call_local", "reliable")
func _rpc_spawn_pickup(node_name: String, pos: Vector2, rot: float, payload: Dictionary) -> void:
	if multiplayer.get_remote_sender_id() != 1:
		return
	var id: String = payload["id"]
	var pickup: Node2D
	if SCENE_PICKUPS.has(id):
		pickup = load(SCENE_PICKUPS[id]).instantiate()
	else:
		pickup = WorldPickup.new()
	pickup.name = node_name # одинаковое имя у всех пиров = одинаковый путь
	pickup.set_meta("payload", payload)
	var gun := pickup.get_node_or_null("DataGunNode")
	if gun:
		gun.gun_name = id
		gun.from_dict(payload.get("data", {}))
	get_tree().current_scene.add_child(pickup)
	pickup.global_position = pos
	pickup.rotation = rot
