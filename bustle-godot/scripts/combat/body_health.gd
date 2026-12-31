extends Node
## Здоровье по конечностям для игроков и ботов. Считает хост, остальным рассылается состояние.

signal changed
signal died(killer_id: int)
signal hit_taken(from: Vector2)

const PARTS: Array[String] = ["head", "torso", "arm_l", "arm_r", "leg_l", "leg_r"]
const SYNC_INTERVAL := 0.25

var hp := 100.0
var limbs: Dictionary = {}
var bleeding: Dictionary = {}   # часть -> true
var bandaged: Dictionary = {}   # часть -> секунд до нормализации
var legs_were_hurt := false
var concussion := 0.0           # 0..1
var ringing := false            # остаток после адреналина
var fainted := 0.0
var dead := false

var _adrenaline := false
var _last_attacker := 0
var _dirty := false
var _timer := 0.0


func _ready() -> void:
	reset_local()


func part_max(part: String) -> float:
	return Balance.value("limb_%s_hp" % part.get_slice("_", 0), 50.0)


func ratio(part: String) -> float:
	return clampf(limbs.get(part, 0.0) / part_max(part), 0.0, 1.0)


func is_broken(part: String) -> bool:
	return ratio(part) < Balance.value("med_broken_threshold")


func must_crawl() -> bool:
	return fainted > 0.0 or (is_broken("leg_l") and is_broken("leg_r")
		and not (bandaged.has("leg_l") and bandaged.has("leg_r")))


func speed_multiplier() -> float:
	var left := is_broken("leg_l")
	var right := is_broken("leg_r")
	if left and right:
		return Balance.value("move_leg_both_bandaged", 0.45)
	if left or right:
		return Balance.value("move_leg_one", 0.65)
	return Balance.value("move_leg_residual", 0.9) if legs_were_hurt else 1.0


func arm_damage() -> float:
	return 1.0 - (ratio("arm_l") + ratio("arm_r")) * 0.5


func reset_local() -> void:
	hp = Balance.value("player_max_hp", 100.0)
	for part in PARTS:
		limbs[part] = part_max(part)
	bleeding.clear()
	bandaged.clear()
	legs_were_hurt = false
	concussion = 0.0
	ringing = false
	fainted = 0.0
	dead = false
	_adrenaline = false
	_last_attacker = 0


# ================== ХОСТ ==================

func server_hit(part: String, damage: float, attacker: int, from: Vector2) -> void:
	if not multiplayer.is_server() or dead:
		return
	if attacker != 0:
		_last_attacker = attacker
	limbs[part] = maxf(limbs[part] - damage, 0.0)
	# Урон сверх прочности конечности не уходит в общий запас
	hp = maxf(hp - minf(damage, part_max(part)), 0.0)
	if damage > 0.0 and part != "head":
		bleeding[part] = true
		bandaged.erase(part)
		if part.begins_with("leg") and is_broken(part):
			legs_were_hurt = true
	_rpc_hit_direction.rpc(from)
	_check_death()
	_push()


func server_damage_raw(damage: float, attacker: int = 0) -> void:
	if not multiplayer.is_server() or dead:
		return
	if attacker != 0:
		_last_attacker = attacker
	hp = maxf(hp - damage, 0.0)
	_check_death()
	_push()


func server_heal(amount: float) -> void:
	if multiplayer.is_server() and not dead:
		hp = minf(hp + amount, Balance.value("player_max_hp", 100.0))
		_push()


func server_concuss(strength: float) -> void:
	if multiplayer.is_server() and not dead:
		concussion = maxf(concussion, clampf(strength, 0.0, 1.0))
		_push()


## Возвращает true, если предмет пригодился
func server_treat(item: String) -> bool:
	if not multiplayer.is_server() or dead:
		return false
	match item:
		"bandage":
			for part in ["leg_l", "leg_r", "torso", "arm_l", "arm_r"]:
				if not bleeding.has(part):
					continue
				bleeding.erase(part)
				bandaged[part] = Balance.span("med_recovery_time", 90.0)
				if part == "torso":
					var cap := part_max(part) * Balance.value("med_torso_bandage_cap", 0.5)
					limbs[part] = maxf(limbs[part], minf(limbs[part] + cap * 0.5, cap))
				_push()
				return true
			return false
		"medkit":
			# Кровь останавливается, конечности заживают как после бинта; торс и голова сразу
			for part in bleeding.keys():
				bandaged[part] = Balance.span("med_recovery_time", 90.0)
			bleeding.clear()
			bandaged.erase("torso")
			limbs["torso"] = part_max("torso")
			limbs["head"] = part_max("head")
			server_heal(Balance.value("med_medkit_heal", 50.0))
		"adrenaline":
			_adrenaline = true
		"painkiller":
			ringing = false
		_:
			return false
	_push()
	return true


func server_tick(delta: float, stance: int, moving: bool, in_hospital: bool) -> void:
	if not multiplayer.is_server() or dead:
		return
	for part in bleeding.keys():
		hp = maxf(hp - Balance.value("med_bleed_" + part.get_slice("_", 0)) * delta, 0.0)
		_dirty = true
	for part in bandaged.keys():
		if bandaged[part] <= 0.0 or part == "torso":
			continue
		bandaged[part] -= delta
		if bandaged[part] <= 0.0:
			limbs[part] = maxf(limbs[part], part_max(part) * Balance.value("med_residual_cap", 0.8))
			bandaged.erase(part) # зажило: жёлтый гаснет
			_dirty = true
	if concussion > 0.0:
		var time := Balance.value("med_concussion_" + ["stand", "crouch", "prone"][stance], 15.0)
		if _adrenaline:
			time = Balance.value("med_adrenaline_time", 3.0)
		elif in_hospital:
			time /= Balance.value("med_hospital_mult", 3.0)
		concussion = maxf(concussion - delta / maxf(time, 0.1), 0.0)
		if moving and fainted <= 0.0 and not _adrenaline and randf() < Balance.value("med_faint_chance") * delta:
			fainted = Balance.value("med_faint_time", 4.0)
		if concussion == 0.0 and _adrenaline:
			ringing = true
			_adrenaline = false
		_dirty = true
	if fainted > 0.0:
		fainted = maxf(fainted - delta, 0.0)
		_dirty = true
	_check_death()
	_timer += delta
	if _dirty and _timer >= SYNC_INTERVAL:
		_push()


func server_kill(attacker: int = 0) -> void:
	server_damage_raw(99999.0, attacker)


func server_reset() -> void:
	if multiplayer.is_server():
		reset_local()
		_push()


func _check_death() -> void:
	if hp <= 0.0 or limbs["head"] <= 0.0 or limbs["torso"] <= 0.0:
		hp = 0.0


func _push() -> void:
	_dirty = false
	_timer = 0.0
	_rpc_state.rpc([hp, limbs, bleeding, bandaged, legs_were_hurt, concussion, ringing, fainted, _last_attacker])


@rpc("any_peer", "call_local", "reliable")
func _rpc_state(s: Array) -> void:
	if multiplayer.get_remote_sender_id() != 1:
		return
	hp = s[0]
	limbs = s[1].duplicate()
	bleeding = s[2].duplicate()
	bandaged = s[3].duplicate()
	legs_were_hurt = s[4]
	concussion = s[5]
	ringing = s[6]
	fainted = s[7]
	changed.emit()
	if hp <= 0.0 and not dead:
		dead = true
		died.emit(s[8])
	elif hp > 0.0:
		dead = false


@rpc("any_peer", "call_local", "unreliable")
func _rpc_hit_direction(from: Vector2) -> void:
	if multiplayer.get_remote_sender_id() == 1:
		hit_taken.emit(from)
