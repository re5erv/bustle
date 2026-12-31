extends Node
## Конфликт: таймер, фракции, жизни, казна, выборы, облигации, победитель. Считает хост.

var factions: Array[String] = ["Basters", "Barbars"]

var time_left := 1800.0
var treasury: Array = [0, 0]
var leaders: Array = [0, 0]
var alive: Array = [0, 0]
var ended := false

var _elapsed := 0.0
var _sync_timer := 0.0
var _salary_timer := 0.0
var _election_done := false
var _lives: Dictionary = {}
var _votes: Dictionary = {}
var _bonds: Dictionary = {}
var _joined := 0


func _ready() -> void:
	add_to_group("session")
	time_left = Balance.value("session_duration", 1800.0)


func player_name(id: int) -> String:
	return "нет" if id == 0 else "Игрок %d" % id


func server_add_player(player: Node) -> void:
	player.rpc_set_faction.rpc(_joined % 2)
	_joined += 1
	_lives[player.name.to_int()] = int(Balance.value("lives_per_session", 1.0))


func server_add_treasury(faction: int, amount: int) -> void:
	treasury[faction] += amount


func server_player_died(victim: int, killer: int) -> void:
	var world := get_parent()
	world.register_kill(killer, victim)
	var killer_node: Node = world.find_player(killer)
	if killer_node and killer != victim:
		killer_node.inventory.add_kill()
	_lives[victim] = _lives.get(victim, 1) - 1
	if world.sandbox or _lives[victim] > 0:
		world.respawn_later(victim)


func _process(delta: float) -> void:
	if not multiplayer.is_server() or ended:
		return
	var world := get_parent()
	_elapsed += delta
	if not world.sandbox:
		time_left = maxf(time_left - delta, 0.0)
	_salary_timer += delta
	if _salary_timer >= Balance.value("salary_interval", 60.0):
		_salary_timer = 0.0
		_pay_salary()
	if not _election_done and _elapsed >= Balance.value("election_time", 120.0):
		_election_done = true
		_count_votes()
	_sync_timer += delta
	if _sync_timer < 1.0:
		return
	_sync_timer = 0.0
	alive = [0, 0]
	for node in get_tree().get_nodes_in_group("player") + get_tree().get_nodes_in_group("bot"):
		if not node.dead:
			alive[node.faction] += 1
	_rpc_sync.rpc(time_left, treasury, leaders, alive)
	if not world.sandbox and _elapsed > 10.0 and (time_left <= 0.0 or alive[0] == 0 or alive[1] == 0):
		_finish()


@rpc("authority", "call_remote", "reliable")
func _rpc_sync(t: float, money: Array, chiefs: Array, living: Array) -> void:
	time_left = t
	treasury = money
	leaders = chiefs
	alive = living


func _sender_player() -> Node:
	return get_parent().find_player(multiplayer.get_remote_sender_id()) if multiplayer.is_server() else null


@rpc("any_peer", "call_local", "reliable")
func rpc_vote(candidate: int) -> void:
	var voter := _sender_player()
	var target: Node = get_parent().find_player(candidate)
	if voter and target and voter.faction == target.faction and not _election_done:
		_votes[voter.name.to_int()] = candidate


@rpc("any_peer", "call_local", "reliable")
func rpc_bond() -> void:
	var player := _sender_player()
	var cost := Catalog.price("bond")
	if player == null or player.dead or player.stats.moneys < cost:
		return
	player.stats.moneys -= cost
	treasury[player.faction] += cost
	_bonds[player.name.to_int()] = _bonds.get(player.name.to_int(), 0) + 1
	player.inventory.push_state()


func _count_votes() -> void:
	for side in 2:
		var tally: Dictionary = {}
		for voter in _votes:
			var node: Node = get_parent().find_player(_votes[voter])
			if node and node.faction == side:
				tally[_votes[voter]] = tally.get(_votes[voter], 0) + 1
		for id in tally:
			if tally[id] > tally.get(leaders[side], 0):
				leaders[side] = id


## Жалование платится, только когда у фракции есть избранный лидер
func _pay_salary() -> void:
	var amount := int(Balance.value("salary_amount"))
	for player in get_tree().get_nodes_in_group("player"):
		if player.military and not player.dead and leaders[player.faction] != 0 and treasury[player.faction] >= amount:
			treasury[player.faction] -= amount
			player.inventory.add_money(amount)


func _finish() -> void:
	ended = true
	var score: Array = [alive[0] * 1000000 + treasury[0], alive[1] * 1000000 + treasury[1]]
	if alive[0] > 0 and alive[1] > 0:
		score = treasury.duplicate()
		for player in get_tree().get_nodes_in_group("player"):
			score[player.faction] += player.stats.moneys
	var winner := 0 if score[0] >= score[1] else 1
	for player in get_tree().get_nodes_in_group("player"):
		var id: int = player.name.to_int()
		var money: float = player.stats.moneys + _bonds.get(id, 0) * Catalog.price("bond") * Balance.value("bond_rate")
		_rpc_points.rpc_id(id, int(money * Balance.value("points_rate")))
	get_parent().end_match(winner)


## Межсессионные очки сохраняются у игрока
@rpc("authority", "call_local", "reliable")
func _rpc_points(points: int) -> void:
	var config := ConfigFile.new()
	config.load("user://profile.cfg")
	config.set_value("profile", "points", config.get_value("profile", "points", 0) + points)
	config.save("user://profile.cfg")
