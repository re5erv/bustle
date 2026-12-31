extends Node
## PlayerCombat: стрельба, перезарядка, кобура, ближний бой, смерть.

const Ballistics := preload("res://scripts/combat/ballistics.gd")
const Resolver := preload("res://scripts/combat/hit_resolver.gd")
const DataGun := preload("res://scripts/DataGun.gd")

var current_datagun: Node = null
var is_reloading := false
var _holster_busy := false
var _melee_ready := true
var _cooldown := 0.0
var _empty_cooldown := 0.0
var _last_host_shot := 0
var _p: CharacterBody2D
var _inv: Node


func setup(player: CharacterBody2D, inventory: Node) -> void:
	_p = player
	_inv = inventory
	_p.health.died.connect(_on_died)


func weapon_speed() -> float:
	if current_datagun == null:
		return 1.0
	return Catalog.weapon_stats(current_datagun.gun_name, current_datagun.attachments)["speed"]


func tick(delta: float) -> void:
	_cooldown = maxf(_cooldown - delta, 0.0)
	_empty_cooldown = maxf(_empty_cooldown - delta, 0.0)
	if _p.is_dialog_open or _p.health.fainted > 0.0:
		return
	if _p.vehicle:
		if _p.vehicle.is_driver(multiplayer.get_unique_id()):
			if Input.is_action_pressed("shoot") and _p.vehicle.has_turret() and _cooldown <= 0.0:
				_cooldown = 0.05
				var aim := _p.global_position.direction_to(_p.get_global_mouse_position()).angle() + PI / 2.0
				_p.vehicle.rpc_fire_request.rpc_id(1, aim)
			return
		if not _p.vehicle.info["civilian"]:
			return
	if Input.is_action_just_pressed("holster"):
		toggle_holster()
	if Input.is_action_just_pressed("reload"):
		reload()
	var weapon: String = _p.stats.current_weapon
	if not Input.is_action_pressed("shoot") or weapon == "" or is_reloading or _holster_busy or _p.is_carrying_item:
		return
	if weapon == "Axe":
		_melee()
	elif current_datagun and current_datagun.ammo_in_mag > 0:
		if _cooldown <= 0.0:
			_shoot()
	elif _empty_cooldown <= 0.0:
		_empty_cooldown = 0.3
		_p.Torso_sprite.speed_scale = 1.0
		_p.Torso_sprite.play("EmptyUzi")
		_p.get_node("Empty").play()

# ================== СТРЕЛЬБА ==================

func _resolve_torso_anim(base_anim: String) -> String:
	var prefix: String = ["", "Crouch_", "Prone_"][_p.net_stance]
	var variant := prefix + base_anim
	if _p.Torso_sprite.sprite_frames and _p.Torso_sprite.sprite_frames.has_animation(variant):
		return variant
	return base_anim


func _play_shoot_anim(weapon_id: String, rate: float) -> void:
	var base_anim := "Shoot" + String(Catalog.entry("weapons", weapon_id).get("anim", "Uzi"))
	var anim_name := _resolve_torso_anim(base_anim)
	var sprite: AnimatedSprite2D = _p.Torso_sprite
	var frames: SpriteFrames = sprite.sprite_frames
	var speed := 1.0
	if frames and frames.has_animation(anim_name):
		var count: int = frames.get_frame_count(anim_name)
		var fps: float = frames.get_animation_speed(anim_name)
		if count > 0 and fps > 0.0 and rate > 0.0:
			var total_dur := 0.0
			for i in count:
				total_dur += frames.get_frame_duration(anim_name, i) / fps
			speed = maxf(total_dur / rate, 0.5)
	sprite.stop()
	sprite.speed_scale = speed
	sprite.play(anim_name)
	sprite.frame = 0
	sprite.frame_progress = 0.0


func _shoot() -> void:
	var gun := current_datagun
	var stats: Dictionary = Catalog.weapon_stats(gun.gun_name, gun.attachments)
	var rate := float(stats["rate"])
	_cooldown = rate
	gun.ammo_in_mag -= 1
	_play_shoot_anim(gun.gun_name, rate)
	var spread: float = stats["spread"]
	if _p.stance == Resolver.Stance.PRONE:
		spread *= stats["prone_spread"]
	var arms: float = _p.health.arm_damage()
	spread *= 1.0 + arms * Balance.value("med_arm_spread", 3.0)
	var jitter := deg_to_rad(Balance.value("med_arm_jitter", 5.0)) * arms * signf(randf() - 0.5)
	var from: Vector2 = _p.global_position if _p.vehicle else _p.get_node("ShootPos").global_position
	_rpc_fire.rpc(from, _p.rotation + randf_range(-spread, spread) + jitter, gun.gun_name, gun.attachments)
	await get_tree().create_timer(rate + 0.02).timeout
	if not _p.dead and not Input.is_action_pressed("shoot") and current_datagun == gun and not is_reloading:
		_p.Torso_sprite.speed_scale = 1.0
		var idle_base := "Larp" + String(Catalog.entry("weapons", gun.gun_name).get("anim", "Uzi"))
		_p.Torso_sprite.play(_resolve_torso_anim(idle_base))


@rpc("any_peer", "call_local", "unreliable")
func _rpc_fire(pos: Vector2, angle: float, weapon_id: String, attachments: Dictionary) -> void:
	var sender := multiplayer.get_remote_sender_id()
	if sender != get_multiplayer_authority() or _p.dead or Catalog.entry("weapons", weapon_id).is_empty():
		return
	var stats: Dictionary = Catalog.weapon_stats(weapon_id, attachments)
	if multiplayer.is_server():
		var now := Time.get_ticks_msec()
		if now - _last_host_shot < float(stats["rate"]) * 500.0 or pos.distance_to(_p.global_position) > 64.0:
			return
		_last_host_shot = now
	var sound: AudioStreamPlayer = _p.get_node("ShootSound")
	sound.volume_db = stats["volume"]
	sound.play()
	Ballistics.fire(_p, pos, angle, sender, false, weapon_id, attachments)


func reload() -> void:
	var gun := current_datagun
	if is_reloading or gun == null or _p.stats.current_weapon == "" or _p.is_carrying_item:
		return
	if gun.ammo_in_mag >= gun.in_mag_max or _p.stats.ammo_in_pocket <= 0:
		return
	is_reloading = true
	_p.Torso_sprite.speed_scale = 1.0
	_p.Torso_sprite.play(_resolve_torso_anim("ReloadUzi"))
	_p.get_node("ReloadSound").play()
	var time: float = Catalog.weapon_stats(gun.gun_name, gun.attachments)["reload"]
	if _p.gear.has("gloves"):
		time *= Balance.value("gear_gloves_reload", 0.9)
	await get_tree().create_timer(time).timeout
	if is_reloading and gun == current_datagun and not _p.dead:
		var taken: int = mini(gun.in_mag_max - gun.ammo_in_mag, _p.stats.ammo_in_pocket)
		gun.ammo_in_mag += taken
		_p.stats.ammo_in_pocket -= taken
		_p.Torso_sprite.play(_resolve_torso_anim("LarpUzi"))
	is_reloading = false

# ================== БЛИЖНИЙ БОЙ ==================

func _melee() -> void:
	if not _melee_ready:
		return
	_melee_ready = false
	_p.Torso_sprite.speed_scale = 1.0
	_p.Torso_sprite.play(_resolve_torso_anim("ShootAxe"))
	var hit := false
	for tree in get_tree().get_nodes_in_group("trees"):
		if _p.global_position.distance_to(tree.global_position) < 25.0:
			_rpc_hit_tree.rpc(tree.get_path())
			hit = true
	_rpc_melee.rpc_id(1)
	if not hit:
		_p.get_node("ProAxe").play()
	await get_tree().create_timer(Balance.value("w_Axe_rate", 0.9)).timeout
	if not _p.dead and _p.stats.current_weapon == "Axe":
		_p.Torso_sprite.play(_resolve_torso_anim("LarpAxe"))
	_melee_ready = true


@rpc("any_peer", "call_local", "reliable")
func _rpc_melee() -> void:
	if not multiplayer.is_server() or multiplayer.get_remote_sender_id() != get_multiplayer_authority() or _p.dead:
		return
	var reach := Balance.value("melee_range", 22.0)
	var stats: Dictionary = Catalog.weapon_stats("Axe")
	for target in get_tree().get_nodes_in_group("player") + get_tree().get_nodes_in_group("bot"):
		if target == _p or target.dead or _p.global_position.distance_to(target.global_position) > reach:
			continue
		if Vector2.UP.rotated(_p.rotation).dot(_p.global_position.direction_to(target.global_position)) < 0.4:
			continue
		if target.is_in_group("player") and target.faction == _p.faction:
			_p.set_innocent(false)
		if Vector2.UP.rotated(target.rotation).dot(target.global_position.direction_to(_p.global_position)) < -0.5:
			target.get_node("Health").server_kill(_p.name.to_int())
		else:
			Resolver.apply(target, stats, _p.name.to_int(), _p.global_position, "torso")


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
	_p.Torso_sprite.speed_scale = 1.0
	if in_hand != "" and stored == "":
		await _play_weapon_anim("Holst", in_hand)
		for old in holster.get_children():
			holster.remove_child(old)
			old.queue_free()
		if current_datagun:
			current_datagun.reparent(holster, false)
		current_datagun = null
		_p.stats.current_weapon = ""
		_rpc_holster.rpc(in_hand)
		_rpc_weapon_visual.rpc("")
		_p.Torso_sprite.play(_resolve_torso_anim("Larp"))
	else:
		var gun: Node = holster.get_node_or_null("DataGunNode")
		if in_hand != "":
			drop_weapon()
		_rpc_holster.rpc("")
		_rpc_weapon_visual.rpc(stored)
		_p.stats.current_weapon = stored
		await _play_weapon_anim("UnHolst", stored)
		if gun and gun.gun_name == stored:
			gun.reparent(_p, false)
			current_datagun = gun
		else:
			equip(stored, {})
		_p.Torso_sprite.play(_resolve_torso_anim("LarpAxe" if stored == "Axe" else "LarpUzi"))
	_holster_busy = false

func _play_weapon_anim(prefix: String, weapon: String) -> void:
	var base := prefix + String(Catalog.entry("weapons", weapon).get("anim", "Uzi"))
	_p.Torso_sprite.play(_resolve_torso_anim(base))
	await _p.Torso_sprite.animation_finished


@rpc("any_peer", "call_local", "reliable")
func _rpc_holster(weapon: String) -> void:
	if multiplayer.get_remote_sender_id() == get_multiplayer_authority():
		_p.holster.set_holsted(weapon)


func equip(weapon: String, data: Dictionary) -> void:
	var gun: Node = DataGun.new()
	gun.name = "DataGunNode"
	gun.gun_name = weapon
	gun.from_dict(data)
	if gun.first_owner == "":
		gun.first_owner = PlayerData.nickname if PlayerData.nickname != "" else "Игрок %d" % multiplayer.get_unique_id()
	_p.add_child(gun, true)
	current_datagun = gun
	_p.stats.current_weapon = weapon
	_rpc_weapon_visual.rpc(weapon)
	is_reloading = false
	_melee_ready = true


func drop_weapon() -> void:
	var weapon: String = _p.stats.current_weapon
	if weapon == "":
		return
	var data: Dictionary = {}
	if current_datagun:
		data = current_datagun.to_dict()
		_p.remove_child(current_datagun)
		current_datagun.queue_free()
		current_datagun = null
	_p.stats.current_weapon = ""
	_rpc_weapon_visual.rpc("")
	is_reloading = false
	_p.Torso_sprite.speed_scale = 1.0
	_p.Torso_sprite.play(_resolve_torso_anim("Larp"))
	_inv.drop({"type": "weapon", "id": weapon, "data": data})


@rpc("any_peer", "call_local", "reliable")
func _rpc_weapon_visual(weapon: String) -> void:
	if multiplayer.get_remote_sender_id() == get_multiplayer_authority():
		_p.get_node("Gear").set_weapon(weapon)


# ================== СМЕРТЬ И РЕСПАУН ==================

func server_damage(dmg: int, from_id: int = 0) -> void:
	_p.health.server_damage_raw(dmg, from_id)

func server_heal(amount: int) -> void:
	_p.health.server_heal(amount)

func server_kill() -> void:
	_p.health.server_kill()

func server_respawn() -> void:
	if multiplayer.is_server():
		_p.health.server_reset()
		_rpc_reset.rpc()


func _on_died(killer_id: int) -> void:
	is_reloading = false
	_p.Torso_sprite.speed_scale = 1.0
	_p.Torso_sprite.play("Dead")
	_p.Legs_sprite.play("Larp")
	_p.z_index = 0
	_p.get_node("Step").stop()
	_p.get_node("CollisionShape2D").set_deferred("disabled", true)
	if multiplayer.is_server():
		var session := get_tree().get_first_node_in_group("session")
		if session:
			session.server_player_died(_p.name.to_int(), killer_id)


@rpc("any_peer", "call_local", "reliable")
func _rpc_reset() -> void:
	if multiplayer.get_remote_sender_id() != 1:
		return
	_melee_ready = true
	is_reloading = false
	_holster_busy = false
	_p.health.reset_local()
	_p.stats.health = ceili(_p.health.hp)
	_p.stats.hunger = 100
	_p.stats.ammo_in_pocket = 90
	_p.net_stance = 0
	_p.camera.top_level = false
	_p.get_node("CollisionShape2D").set_deferred("disabled", false)
	if current_datagun:
		current_datagun.ammo_in_mag = current_datagun.in_mag_max
	update_hp_color()
	var weapon: String = _p.stats.current_weapon
	_p.Torso_sprite.speed_scale = 1.0
	_p.Torso_sprite.play(_resolve_torso_anim("LarpAxe" if weapon == "Axe" else ("LarpUzi" if weapon != "" else "Larp")))
	_p.Legs_sprite.play("Larp")
	_p.z_index = 1


func update_hp_color() -> void:
	var lost: float = 1.0 - _p.health.hp / maxf(Balance.value("player_max_hp", 100.0), 1.0)
	var k: float = 1.0 - lost * 0.25
	_p.Torso_sprite.modulate = Color(1.0, k, k)
