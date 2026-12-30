extends Node
## PlayerInteraction: подбор (E), разговор (T), пауза.
## Дистанция по группам, как раньше: у подбираемых предметов нет Area2D.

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
	if Input.is_action_just_pressed("exit"):
		# Дерево не ставим на паузу: у хоста это остановило бы весь матч
		_p.add_child(preload("res://scenes/ui/PauseMenu.tscn").instantiate())
	if _p.is_dialog_open:
		return
	if Input.is_action_just_pressed("interact"):
		_interact()
	if Input.is_action_just_pressed("talk"):
		_talk()


func _nearest(group: String) -> Node2D:
	var best: Node2D = null
	var best_dist := RANGE
	for node in get_tree().get_nodes_in_group(group):
		var d: float = _p.global_position.distance_to(node.global_position)
		if d < best_dist:
			best = node
			best_dist = d
	return best


func _interact() -> void:
	var item := _nearest("item_pickup")
	if item and _p.stats.current_weapon == "":
		_inv.try_pickup(item)
		return
	var weapon := _nearest("weapon_pickup")
	if weapon and not _p.is_carrying_item:
		_inv.try_pickup(weapon)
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
