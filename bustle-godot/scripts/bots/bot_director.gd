extends Node
## Заполняет матч ботами. Создаются у всех пиров с одинаковыми именами, думают только на хосте.

const Bot := preload("res://scripts/bots/bot.gd")
const SIMPLE := ["Джон", "Петя", "Макс", "Олег", "Иван", "Сэм"]
const BASES := ["Nagibator", "Shadow", "Killer", "Wolf", "Ghost", "Sniper"]
const SUFFIXES := ["_Pro", "_YT", "_228", "Xx"]


func generate_nick() -> String:
	var nick: String = BASES.pick_random()
	if randf() < 0.5:
		nick += SUFFIXES.pick_random()
	return nick + str(randi_range(10, 999))


## Только хост. fill < 0 — взять из balance.json
func spawn_all(fill: int, players: int, center: Vector2, distance: float) -> void:
	if fill < 0:
		fill = int(Balance.value("bots_fill_target"))
	if fill == 0:
		return
	var free := maxi(fill - players, 0)
	var second := mini(int(Balance.span("bots_wave2_per_player", 3.0)), free)
	var list: Array = []
	for i in free:
		var wave := 2 if i < second else 1
		var nick := generate_nick() if wave == 2 else "[БОТ] %s" % SIMPLE.pick_random()
		var faction := (players + i) % 2
		var side := -1.0 if faction == 0 else 1.0
		var pos := center + Vector2(side * distance, randf_range(-90, 90))
		list.append([i + 1, wave, faction, nick, pos])
	_rpc_spawn.rpc(list)


@rpc("authority", "call_local", "reliable")
func _rpc_spawn(list: Array) -> void:
	for data in list:
		var bot := Bot.new()
		bot.name = "Bot%d" % data[0]
		bot.bot_id = -data[0]
		bot.wave = data[1]
		bot.faction = data[2]
		bot.nick = data[3]
		bot.position = data[4]
		get_parent().add_child(bot)
