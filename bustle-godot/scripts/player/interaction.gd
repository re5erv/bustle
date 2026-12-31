extends Node
## PlayerInteraction: предметы и станции (E), разговор (T), техника (F, G), меню (N, J).

const Menus := preload("res://scripts/ui/menus.gd")
const RANGE := 30.0
const TALKS := {
	"Civil": "BarCivTalk", "FoodTrader": "FoodTraderTalk", "Psycho": "PsychoTalk",
	"AmmoTrader": "GunTrnotStrikerTalk", "GunTrader": "GunTraderTalk", "Mariner": "MarinerTalk",
	"ToolTrader": "ToolTraderTalk", "AllyWar": "AllyWarTalk", "Recruiter": "RecruiterTalk",
	"AidTrader": "AidTraderTalk",
}

var _p: CharacterBody2D
var _combat: Node
var _inv: Node


func setup(player: CharacterBody2D, combat: Node, inventory: Node) -> void:
	_p = player
	_combat = combat
	_inv = inventory


func tick() -> void:
	if _p.is_dialog_open or _p.health.fainted > 0.0:
		return
	if Input.is_action_just_pressed("exit"):
		# Дерево не ставим на паузу: у хоста остановился бы весь матч
		_p.add_child(preload("res://scenes/ui/PauseMenu.tscn").instantiate())
	elif Input.is_action_just_pressed("vehicle"):
		_vehicle()
	elif Input.is_action_just_pressed("repair"):
		var target := _nearest("vehicle", 60.0)
		if target:
			target.rpc_repair.rpc_id(1)
	elif Input.is_action_just_pressed("arsenal"):
		Menus.arsenal(_p)
	elif Input.is_action_just_pressed("government"):
		Menus.government(_p)
	elif _p.vehicle:
		return
	elif Input.is_action_just_pressed("interact"):
		_interact()
	elif Input.is_action_just_pressed("talk"):
		_talk()


func _nearest(group: String, reach: float = RANGE) -> Node2D:
	var best: Node2D = null
	var best_dist := reach
	for node in get_tree().get_nodes_in_group(group):
		var d: float = _p.global_position.distance_to(node.global_position)
		if d < best_dist:
			best = node
			best_dist = d
	return best


func _vehicle() -> void:
	if _p.vehicle:
		_p.vehicle.rpc_exit.rpc_id(1)
		return
	var target := _nearest("vehicle", 55.0)
	if target:
		target.rpc_enter.rpc_id(1)


func _interact() -> void:
	var item := _nearest("item_pickup")
	if item and _p.stats.current_weapon == "" and not _p.is_carrying_item:
		_inv.try_pickup(item)
		return
	var weapon := _nearest("weapon_pickup")
	if weapon and not _p.is_carrying_item:
		_inv.try_pickup(weapon)
		return
	var station := _nearest("station", 40.0)
	if station and station.station_type != "hospital":
		station.interact(_p)
	elif _p.stats.current_weapon != "":
		_combat.drop_weapon()
	elif _p.is_carrying_item:
		_inv.drop_item()


func _talk() -> void:
	var npc := _nearest("talkative")
	if npc == null or (npc.has_method("is_alive") and not npc.is_alive()):
		return
	if (npc.is_in_group("AllyWar") or npc.is_in_group("Recruiter")) and not _p.innocent:
		return
	if npc.is_in_group("Recruiter") and _p.military:
		return
	for group in TALKS:
		if not npc.is_in_group(group):
			continue
		var ui: Node = load("res://scenes/ui/%s.tscn" % TALKS[group]).instantiate()
		_p.add_child(ui)
		var control := ui.get_node_or_null("Control")
		if control == null:
			return
		var face := npc.get_node_or_null("Face")
		if face:
			if control.has_method("set_face"):
				control.set_face(face.face)
			else:
				control.face_number = face.face
		if group == "Psycho" and control.has_method("set_psycho"):
			control.set_psycho(npc)
		return
