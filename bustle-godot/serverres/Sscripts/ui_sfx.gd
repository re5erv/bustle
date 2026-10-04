extends Node

var click_player: AudioStreamPlayer
var hover_player: AudioStreamPlayer

const CLICK_SOUND := preload("res://sounds/clicks/ClickBustle.ogg")
const HOVER_SOUND := preload("res://sounds/clicks/focus.ogg")

const CLICK_VOLUME_DB := -5.0
const HOVER_VOLUME_DB := -12.0

func _ready():
	click_player = AudioStreamPlayer.new()
	click_player.stream = CLICK_SOUND
	click_player.bus = "Master"
	click_player.volume_db = CLICK_VOLUME_DB
	add_child(click_player)
	
	hover_player = AudioStreamPlayer.new()
	hover_player.stream = HOVER_SOUND
	hover_player.bus = "Master"
	hover_player.volume_db = HOVER_VOLUME_DB
	add_child(hover_player)
	
	# Подключаемся к сигналу добавления узлов
	get_tree().node_added.connect(_on_node_added)
	# Обрабатываем существующие кнопки
	_scan_tree(get_tree().root)

func _scan_tree(node: Node):
	if node is Button:
		_connect_button(node)
	for child in node.get_children():
		_scan_tree(child)

func _on_node_added(node: Node):
	if node is Button:
		_connect_button(node)

func _connect_button(btn: Button):
	if btn.has_meta("ui_sfx_connected"):
		return
	btn.set_meta("ui_sfx_connected", true)
	
	btn.pressed.connect(_play_click)
	btn.mouse_entered.connect(_play_hover)

func _play_click():
	if click_player and click_player.stream:
		click_player.play()

func _play_hover():
	if hover_player and hover_player.stream:
		hover_player.play()
