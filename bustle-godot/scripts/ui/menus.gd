extends CanvasLayer
## Простое меню из кнопок: завод, арсенал, государство. Оформление замените на своё.

var _player: Node
var _title := ""
var _builder: Callable # возвращает Array из [текст, Callable]
var _box: VBoxContainer


static func _open(player: Node, title: String, builder: Callable) -> void:
	var menu: CanvasLayer = load("res://scripts/ui/menus.gd").new()
	menu._player = player
	menu._title = title
	menu._builder = builder
	player.add_child(menu)


func _ready() -> void:
	layer = 10
	_player.set_dialog_open(true)
	var panel := PanelContainer.new()
	panel.theme = preload("res://textures/themes/bustle_theme.tres")
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(panel)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(440, 480)
	panel.add_child(scroll)
	_box = VBoxContainer.new()
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_box)
	_rebuild()


func _rebuild() -> void:
	for child in _box.get_children():
		child.queue_free()
	var label := Label.new()
	label.text = "%s   (Esc: закрыть)" % _title
	_box.add_child(label)
	for option in _builder.call():
		var button := Button.new()
		button.text = option[0]
		button.pressed.connect(_press.bind(option[1]))
		_box.add_child(button)


func _press(action: Callable) -> void:
	action.call()
	await get_tree().create_timer(0.2).timeout # ждём ответ хоста
	if is_inside_tree() and not is_queued_for_deletion():
		_rebuild()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("exit"):
		get_viewport().set_input_as_handled()
		_close()


func _close() -> void:
	queue_free()
	# Флаг снимаем кадром позже, чтобы тот же Esc не открыл паузу
	var player := _player
	get_tree().create_timer(0.1).timeout.connect(func():
		if is_instance_valid(player):
			player.set_dialog_open(false))


static func _shop_entry(player: Node, id: String, label: String) -> Array:
	return ["%s: %d$" % [label, Catalog.price(id)], player.buy.bind(id)]


static func factory(player: Node, station: Node) -> void:
	_open(player, "Завод", func():
		var options: Array = []
		if player.carried_item != "":
			options.append(["Сдать: " + Catalog.title(player.carried_item), player.inventory.sell])
		else:
			options.append(["Отработать смену (не отходите)", player.inventory.work.bind(station)])
		for id in Catalog.data["weapons"]:
			if Catalog.data["weapons"][id]["class"] != "vehicle":
				options.append(_shop_entry(player, id, Catalog.title(id)))
		for section in ["items", "gear", "attachments"]:
			for id in Catalog.data[section]:
				options.append(_shop_entry(player, id, Catalog.title(id)))
		options.append(_shop_entry(player, "ammo", "Патроны"))
		return options)


static func arsenal(player: Node) -> void:
	_open(player, "Тактическая конфигурация", func():
		var gun: Node = player.current_datagun
		if gun == null or Catalog.entry("weapons", gun.gun_name)["slots"].is_empty():
			return [["Возьмите огнестрельное оружие", func(): pass]]
		var options: Array = [["%s | владелец: %s | убийств: %d | грязь %d%% | кровь %d%%" % [Catalog.title(gun.gun_name),
			gun.first_owner, gun.kill_count, int(gun.dirt_level * 100), int(gun.blood_level * 100)], func(): pass]]
		for slot in Catalog.entry("weapons", gun.gun_name)["slots"]:
			var current: String = gun.attachments.get(slot, "")
			var choices: Array = [""]
			for id in player.inventory.attachments:
				if Catalog.entry("attachments", id)["slot"] == slot:
					choices.append(id)
			var next: String = choices[(choices.find(current) + 1) % choices.size()]
			var slot_name: String = {"muzzle": "Наствольник", "under": "Подствольник", "sight": "Прицел", "mag": "Магазин", "stock": "Приклад"}[slot]
			options.append(["%s: %s" % [slot_name, Catalog.title(current) if current != "" else "пусто"], func():
				if next == "":
					gun.attachments.erase(slot)
				else:
					gun.attachments[slot] = next
				gun.in_mag_max = Catalog.weapon_stats(gun.gun_name, gun.attachments)["mag"]
				var extra: int = maxi(gun.ammo_in_mag - gun.in_mag_max, 0)
				gun.ammo_in_mag -= extra
				player.stats.ammo_in_pocket += extra])
		return options)


static func government(player: Node) -> void:
	var session := player.get_tree().get_first_node_in_group("session")
	if session == null:
		return
	_open(player, "Государство", func():
		var side: int = player.faction
		var options: Array = [["%s | казна: %d$ | лидер: %s" % [session.factions[side], session.treasury[side],
			session.player_name(session.leaders[side])], func(): pass]]
		if not PlayerData.is_citizen:
			options.append(["Мигрантам политика недоступна", func(): pass])
			return options
		options.append(["Купить облигацию: %d$" % Catalog.price("bond"), func(): session.rpc_bond.rpc_id(1)])
		for other in player.get_tree().get_nodes_in_group("player"):
			if other.faction == side:
				var id: int = other.name.to_int()
				options.append(["Голосовать: " + session.player_name(id), func(): session.rpc_vote.rpc_id(1, id)])
		return options)
