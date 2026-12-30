extends Node
## PlayerCombat: стрельба, перезарядка, кобура, топор, урон и смерть.
## Патроны считает владелец, урон и смерть решает только хост.

signal died(killer_id: int)

const Ballistics := preload("res://scripts/combat/ballistics.gd")
const FIRE_RATE := 0.08
const SPREAD := 0.04 # разброс в радианах

var current_datagun: Node = null
var is_reloading := false
var _holster_busy := false
var _axe_ready := true
var _empty_busy := false
var _cooldown := 0.0
var _last_host_shot := 0
var _last_damage_from := 0
var _p: CharacterBody2D
var _inv: Node


func setup(player: CharacterBody2D, inventory: Node) -> void:
	_p = player
	_inv = inventory


func tick(delta: float) -> void:
	_cooldown = maxf(_cooldown - delta, 0.0)
	if _p.is_dialog_open:
		return
	if Input.is_action_just_pressed("holster"):
		toggle_holster()
	if Input.is_action_just_pressed("reload"):
		reload()
	var weapon: String = _p.stats.current_weapon
	if not Input.is_action_pressed("shoot") or weapon == "" or is_reloading or _holster_busy or _p.is_carrying_item:
		return
	if weapon == "Axe":
		_axe_attack()
	elif current_datagun and current_datagun.ammo_in_mag > 0:
		if _cooldown <= 0.0:
			_shoot()
	else:
		_click_empty()


# ================== СТРЕЛЬБА ==================

func _shoot() -> void:
	_cooldown = FIRE_RATE
	current_datagun.ammo_in_mag -= 1
	_p.Torso_sprite.play("ShootUzi")
	_p.get_node("ShootSound").play()
	# Разброс считает стрелок, поэтому трассер у всех одинаковый
	_rpc_fire.rpc(_p.get_node("ShootPos").global_position, _p.rotation + randf_range(-SPREAD, SPREAD))
	await get_tree().create_timer(0.1).timeout
	if not _p.dead and not Input.is_action_pressed("shoot") and _p.stats.current_weapon == "Uzi":
		_p.Torso_sprite.play("Uzi")


@rpc("any_peer", "call_local", "unreliable")
func _rpc_fire(pos: Vector2, angle: float) -> void:
	var sender := multiplayer.get_remote_sender_id()
	if sender != get_multiplayer_authority() or _p.dead:
		return
	if multiplayer.is_server():
		# Античит: темп огня и позиция дула
		var now := Time.get_ticks_msec()
		if now - _last_host_shot < 40 or pos.distance_to(_p.global_position) > 64.0:
			return
		_last_host_shot = now
	if sender != multiplayer.get_unique_id():
		_p.get_node("ShootSound").play()
	Ballistics.fire(_p, pos, angle, sender, false)


func _click_empty() -> void:
	if _empty_busy:
		return
	_empty_busy = true
	_p.Torso_sprite.play("EmptyUzi")
	_p.get_node("Empty").play()
	await get_tree().create_timer(0.3).timeout
	_empty_busy = false


func reload() -> void:
	var gun := current_datagun
	if is_reloading or _p.is_carrying_item or gun == null or _p.stats.current_weapon == "":
		return
	if gun.ammo_in_mag >= gun.in_mag_max or _p.stats.ammo_in_pocket <= 0:
		return
	is_reloading = true
	_p.Torso_sprite.play("ReloadUzi")
	_p.get_node("ReloadSound").play()
	await _p.Torso_sprite.animation_finished
	# Пока шла анимация, оружие могли выбросить или игрок умер
	if is_reloading and gun == current_datagun and not _p.dead:
		var taken: int = mini(gun.in_mag_max - gun.ammo_in_mag, _p.stats.ammo_in_pocket)
		gun.ammo_in_mag += taken
		_p.stats.ammo_in_pocket -= taken
		_p.Torso_sprite.play("LarpUzi")
	is_reloading = false


# ================== ТОПОР ==================

func _axe_attack() -> void:
	if not _axe_ready:
		return
	_axe_ready = false
	_p.Torso_sprite.play("ShootAxe")
	var hit := false
	for tree in get_tree().get_nodes_in_group("trees"):
		if _p.global_position.distance_to(tree.global_position) < 25.0:
			_rpc_hit_tree.rpc(tree.get_path())
			hit = true
	if not hit:
		_p.get_node("ProAxe").play()
	await get_tree().create_timer(0.5).timeout
	if not _p.dead:
		_p.Torso_sprite.play("LarpAxe")
	await get_tree().create_timer(0.5).timeout
	_axe_ready = true


@rpc("any_peer", "call_local", "reliable")
func _rpc_hit_tree(path: NodePath) -> void:
	if multiplayer.get_remote_sender_id() != get_multiplayer_authority():
		return
	var tree := get_node_or_null(path)
	if tree and tree.has_method("take_damage"):
		tree.take_damage(1)


# ================== КОБУРА И ОРУЖИЕ ==================

func toggle_holster() -> void:
	if _holster_busy or _p.is_carrying_item:
		return
	var holster: Node = _p.holster
	var in_hand: String = _p.stats.current_weapon
	var stored: String = holster.holsted_weapon
	if in_hand == "" and stored == "":
		return
	_holster_busy = true
	is_reloading = false

	if in_hand != "" and stored == "":
		# Убрать в кобуру
		_p.Torso_sprite.play("Holst" + in_hand)
		await _p.Torso_sprite.animation_finished
		if current_datagun:
			current_datagun.reparent(holster, false)
		current_datagun = null
		_p.stats.current_weapon = ""
		_rpc_holster.rpc(in_hand)
		_p.Torso_sprite.play("Larp")
	else:
		# Достать (если в руках уже есть оружие — оно падает)
		if in_hand != "":
			drop_weapon()
		_rpc_holster.rpc("")
		_p.stats.current_weapon = stored
		_p.Torso_sprite.play("UnHolst" + stored)
		await _p.Torso_sprite.animation_finished
		var gun: Node = holster.get_node_or_null("DataGunNode")
		if gun:
			gun.reparent(_p, false)
			current_datagun = gun
		_p.Torso_sprite.play("LarpAxe" if stored == "Axe" else "LarpUzi")
	_holster_busy = false


@rpc("any_peer", "call_local", "reliable")
func _rpc_holster(weapon: String) -> void:
	if multiplayer.get_remote_sender_id() == get_multiplayer_authority():
		_p.holster.set_holsted(weapon)


func equip(weapon: String, ammo: int) -> void:
	current_datagun = null
	if weapon != "Axe":
		var gun: Node = preload("res://scripts/DataGun.gd").new()
		gun.name = "DataGunNode"
		gun.gun_name = weapon
		gun.ammo_in_mag = ammo
		gun.in_mag_max = 32
		gun.edited = true
		_p.add_child(gun, true)
		current_datagun = gun
	_p.stats.current_weapon = weapon
	is_reloading = false
	_axe_ready = true


func drop_weapon() -> void:
	var weapon: String = _p.stats.current_weapon
	if weapon == "":
		return
	var ammo := 0
	if current_datagun:
		ammo = current_datagun.ammo_in_mag
		_p.remove_child(current_datagun)
		current_datagun.queue_free()
		current_datagun = null
	_p.stats.current_weapon = ""
	is_reloading = false
	_p.Torso_sprite.play("Larp")
	_inv.drop(weapon, ammo)


# ================== УРОН И СМЕРТЬ (решает хост) ==================

func server_damage(dmg: int, from_id: int = 0) -> void:
	if not multiplayer.is_server() or _p.dead:
		return
	if from_id != 0:
		_last_damage_from = from_id
	_rpc_health.rpc(maxi(_p.stats.health - dmg, 0))


func server_heal(amount: int) -> void:
	if multiplayer.is_server() and not _p.dead:
		_rpc_health.rpc(mini(_p.stats.health + amount, _p.stats.max_health))


func server_kill() -> void:
	server_damage(_p.stats.health)


func server_respawn() -> void:
	if multiplayer.is_server():
		_rpc_reset.rpc()


@rpc("any_peer", "call_local", "reliable")
func _rpc_health(value: int) -> void:
	if multiplayer.get_remote_sender_id() != 1:
		return
	if value < _p.stats.health:
		_p.play_hit_sound()
	_p.stats.health = value
	update_hp_color()
	if value <= 0 and not _p.dead:
		_die()


func _die() -> void:
	_p.dead = true
	is_reloading = false
	_p.Torso_sprite.play("Dead")
	_p.Legs_sprite.play("Larp")
	_p.Torso_sprite.modulate = Color.WHITE
	_p.Legs_sprite.modulate = Color.WHITE
	_p.z_index = 0
	_p.get_node("Step").stop()
	died.emit(_last_damage_from)
	if multiplayer.is_server():
		var world := get_tree().current_scene
		if world and world.has_method("register_kill"):
			world.register_kill(_last_damage_from, _p.name.to_int())


@rpc("any_peer", "call_local", "reliable")
func _rpc_reset() -> void:
	if multiplayer.get_remote_sender_id() != 1:
		return
	_p.dead = false
	_last_damage_from = 0
	_axe_ready = true
	is_reloading = false
	_holster_busy = false
	_empty_busy = false
	_p.stats.health = _p.stats.max_health
	_p.stats.hunger = 100
	_p.stats.ammo_in_pocket = 90
	if current_datagun:
		current_datagun.ammo_in_mag = current_datagun.in_mag_max
	update_hp_color()
	var weapon: String = _p.stats.current_weapon
	_p.Torso_sprite.play("LarpAxe" if weapon == "Axe" else ("LarpUzi" if weapon != "" else "Larp"))
	_p.Legs_sprite.play("Larp")
	_p.z_index = 1


func update_hp_color() -> void:
	var hp := float(_p.stats.health) / float(_p.stats.max_health)
	var k := 1.0 - (0.1 + (1.0 - hp) * 0.5) * 0.5
	_p.Torso_sprite.modulate = Color(1.0, k, k)
	_p.Legs_sprite.modulate = Color(1.0, k, k)
