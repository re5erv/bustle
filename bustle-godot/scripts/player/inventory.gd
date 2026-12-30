extends Node
## PlayerInventory: деньги, еда, патроны, аптечки, покупки, предметы.
## Деньги, голод и здоровье меняет только хост; всё передаётся по событию.

signal purchased(item_id: String)

const PRICES := {"food": 10, "aid": 30, "ammo": 20, "uzi": 100, "axe": 20, "ticket": 2000, "enlist": 0}
const PICKUPS := {
	"Uzi": "res://scenes/objects/UziPick.tscn",
	"Axe": "res://scenes/objects/AxePick.tscn",
	"Timber": "res://scenes/objects/TimberPick.tscn",
}
const HUNGER_INTERVAL := 10.0

static var _counter := 0

var carried_item := ""
var speed_multiplier := 1.0
var _hunger_timer := 0.0
var _p: CharacterBody2D
var _combat: Node


func setup(player: CharacterBody2D, combat: Node) -> void:
	_p = player
	_combat = combat


func _physics_process(delta: float) -> void:
	if not multiplayer.is_server() or _p == null or _p.dead or not _p.satisfied:
		return
	_hunger_timer += delta
	if _hunger_timer >= HUNGER_INTERVAL:
		_hunger_timer = 0.0
		_p.stats.hunger = maxi(_p.stats.hunger - 1, 0)
		push_state()
		if _p.stats.hunger == 0:
			_combat.server_kill()


# ================== ЭКОНОМИКА ==================

func buy(item_id: String) -> void:
	_rpc_request_buy.rpc_id(1, item_id)


@rpc("any_peer", "call_local", "reliable")
func _rpc_request_buy(item_id: String) -> void:
	if not multiplayer.is_server() or multiplayer.get_remote_sender_id() != get_multiplayer_authority():
		return
	if _p.dead or not PRICES.has(item_id):
		return
	if _p.stats.moneys < PRICES[item_id] or (item_id == "enlist" and _p.military):
		_rpc_buy_result.rpc_id(get_multiplayer_authority(), item_id, false)
		return
	_p.stats.moneys -= PRICES[item_id]
	match item_id:
		"food": _p.stats.hunger = mini(_p.stats.hunger + 20, 100)
		"aid": _combat.server_heal(50)
		"uzi": _rpc_spawn_pickup.rpc("Uzi", _new_name(), _p.global_position + Vector2(0, 10), 0.0, 0)
		"axe": _rpc_spawn_pickup.rpc("Axe", _new_name(), _p.global_position + Vector2(0, 10), 0.0, 0)
		"enlist":
			_rpc_enlist.rpc()
			add_money(150)
	push_state()
	_rpc_buy_result.rpc_id(get_multiplayer_authority(), item_id, true)


@rpc("any_peer", "call_local", "reliable")
func _rpc_buy_result(item_id: String, ok: bool) -> void:
	if multiplayer.get_remote_sender_id() != 1:
		return
	if not ok:
		_p.play_error_sound()
		return
	match item_id:
		"ammo": _p.stats.ammo_in_pocket += 64
		"ticket": _p.play_ship_sound()
		"enlist": _p.play_apply_sound()
	if item_id in ["food", "aid", "ammo", "uzi", "axe"]:
		_p.play_cash_sound()
	purchased.emit(item_id)


@rpc("any_peer", "call_local", "reliable")
func _rpc_enlist() -> void:
	if multiplayer.get_remote_sender_id() != 1:
		return
	_p.military = true
	_p.Torso_sprite.sprite_frames = load("res://SpriteFrames/RW1.tres")
	_p.Legs_sprite.sprite_frames = load("res://SpriteFrames/RWL1.tres")


## Только на хосте
func add_money(amount: int) -> void:
	_p.stats.moneys += amount
	_p.stats.total_moneys += amount
	push_state()


## Только на хосте
func add_kill() -> void:
	_p.stats.total_kills += 1
	push_state()


func push_state() -> void:
	var s: Node = _p.stats
	_rpc_state.rpc_id(get_multiplayer_authority(), s.moneys, s.total_moneys, s.total_kills, s.hunger)


@rpc("any_peer", "call_local", "reliable")
func _rpc_state(money: int, total: int, kills: int, hunger: int) -> void:
	if multiplayer.get_remote_sender_id() != 1:
		return
	_p.stats.moneys = money
	_p.stats.total_moneys = total
	_p.stats.total_kills = kills
	_p.stats.hunger = hunger


# ================== ПРЕДМЕТЫ ==================

func try_pickup(pickup: Node) -> void:
	_rpc_request_pickup.rpc_id(1, pickup.get_path())


@rpc("any_peer", "call_local", "reliable")
func _rpc_request_pickup(path: NodePath) -> void:
	if not multiplayer.is_server() or multiplayer.get_remote_sender_id() != get_multiplayer_authority():
		return
	var item := get_node_or_null(path) as Node2D
	if item == null or item.is_queued_for_deletion() or _p.dead:
		return
	if _p.global_position.distance_to(item.global_position) > 40.0:
		return
	var kind := ""
	var ammo := 0
	if item.is_in_group("item_pickup"):
		kind = item.item_name
	elif item.is_in_group("weapon_pickup"):
		var gun := item.get_node_or_null("DataGunNode")
		kind = gun.gun_name if gun else item.weapon_name
		ammo = gun.ammo_in_mag if gun else 0
	if kind == "":
		return
	_rpc_remove.rpc(path)
	_rpc_receive.rpc_id(get_multiplayer_authority(), kind, ammo)


@rpc("any_peer", "call_local", "reliable")
func _rpc_remove(path: NodePath) -> void:
	if multiplayer.get_remote_sender_id() != 1:
		return
	var item := get_node_or_null(path)
	if item:
		item.queue_free()


@rpc("any_peer", "call_local", "reliable")
func _rpc_receive(kind: String, ammo: int) -> void:
	if multiplayer.get_remote_sender_id() != 1:
		return
	if kind == "Timber":
		if carried_item != "":
			drop_item()
		carried_item = kind
		speed_multiplier = 0.5
	else:
		if _p.stats.current_weapon != "":
			_combat.drop_weapon()
		_combat.equip(kind, ammo)


func drop_item() -> void:
	if carried_item == "":
		return
	var kind := carried_item
	carried_item = ""
	speed_multiplier = 1.0
	drop(kind, 0)


func drop(kind: String, ammo: int) -> void:
	_rpc_request_drop.rpc_id(1, kind, ammo)


@rpc("any_peer", "call_local", "reliable")
func _rpc_request_drop(kind: String, ammo: int) -> void:
	if not multiplayer.is_server() or multiplayer.get_remote_sender_id() != get_multiplayer_authority():
		return
	if PICKUPS.has(kind):
		var pos := _p.global_position + Vector2(20, 0).rotated(_p.rotation)
		_rpc_spawn_pickup.rpc(kind, _new_name(), pos, _p.rotation, clampi(ammo, 0, 32))


@rpc("any_peer", "call_local", "reliable")
func _rpc_spawn_pickup(kind: String, node_name: String, pos: Vector2, rot: float, ammo: int) -> void:
	if multiplayer.get_remote_sender_id() != 1 or not PICKUPS.has(kind):
		return
	var pickup: Node2D = load(PICKUPS[kind]).instantiate()
	pickup.name = node_name # одинаковое имя у всех пиров = одинаковый путь
	var gun := pickup.get_node_or_null("DataGunNode")
	if gun:
		gun.gun_name = kind
		gun.ammo_in_mag = ammo
		gun.in_mag_max = 32
		gun.edited = true
	get_tree().current_scene.add_child(pickup)
	pickup.global_position = pos
	pickup.rotation = rot


func _new_name() -> String:
	_counter += 1
	return "Pickup_%d" % _counter
