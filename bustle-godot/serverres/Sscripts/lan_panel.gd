extends PanelContainer

@onready var radmin_panel: Control = $MarginContainer/Radmin
@onready var lan_panel_node: Control = $MarginContainer/LAN
@onready var lan_checkbox: CheckBox = $MarginContainer/Swith/CheckBox

# Кнопки Radmin
@onready var download_btn: Button = $MarginContainer/Radmin/HBoxContainer/MarginContainer/VBoxContainer/HBoxContainer/DownRadmin
@onready var host_btn_radmin: Button = $MarginContainer/Radmin/HBoxContainer/MarginContainer/VBoxContainer/HostButton
@onready var network_name: LineEdit = $MarginContainer/Radmin/HBoxContainer/RadminData/MarginContainer/VBoxContainer/LineEdit
@onready var network_pass: LineEdit = $MarginContainer/Radmin/HBoxContainer/RadminData/MarginContainer/VBoxContainer/LineEdit2

# LAN кнопка
@onready var host_btn_lan: Button = $MarginContainer/LAN/HBoxContainer/MarginContainer/VBoxContainer/HostButton

const RADMIN_URL := "https://radmin-vpn.com/"

func _ready():
	lan_checkbox.toggled.connect(_on_lan_toggled)
	download_btn.pressed.connect(_on_download_pressed)
	host_btn_radmin.pressed.connect(_on_host_radmin_pressed)
	host_btn_lan.pressed.connect(_on_host_lan_pressed)
	
	_update_visibility(lan_checkbox.button_pressed)

func _on_lan_toggled(pressed: bool):
	_update_visibility(pressed)

func _update_visibility(is_lan_mode: bool):
	radmin_panel.visible = not is_lan_mode
	lan_panel_node.visible = is_lan_mode

func _on_download_pressed():
	OS.shell_open(RADMIN_URL)

func _on_host_radmin_pressed():
	var net_name = network_name.text.strip_edges()
	var net_pass = network_pass.text.strip_edges()
	
	if net_name == "" or net_pass == "":
		network_name.modulate = Color(1, 0.4, 0.4)
		network_pass.modulate = Color(1, 0.4, 0.4)
		return
	
	get_node("/root/NetworkManager").host_mode = get_node("/root/NetworkManager").HostMode.RADMIN
	get_node("/root/NetworkManager").radmin_network = net_name
	get_node("/root/NetworkManager").radmin_password = net_pass
	get_node("/root/NetworkManager").server_name = "Radmin: " + net_name
	get_node("/root/NetworkManager").start_host()
	get_tree().change_scene_to_file("res://serverres/SUI/room.tscn")

func _on_host_lan_pressed():
	get_node("/root/NetworkManager").host_mode = get_node("/root/NetworkManager").HostMode.LAN
	get_node("/root/NetworkManager").server_name = "LAN Game"
	get_node("/root/NetworkManager").start_host()
	get_tree().change_scene_to_file("res://serverres/SUI/room.tscn")
