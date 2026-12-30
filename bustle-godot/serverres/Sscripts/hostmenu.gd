extends Control

@onready var rtc_button: Button = $MarginContainer/VBoxContainer/HBoxContainer/RTC
@onready var enet_button: Button = $MarginContainer/VBoxContainer/HBoxContainer/ENet
@onready var lan_button: Button = $MarginContainer/VBoxContainer/HBoxContainer/LAN

@onready var rtc_panel: PanelContainer = $MarginContainer/VBoxContainer/RTCPanel
@onready var enet_panel: PanelContainer = $MarginContainer/VBoxContainer/ENetPanel
@onready var lan_panel: PanelContainer = $MarginContainer/VBoxContainer/LANPanel

@onready var leave_button: Button = $MarginContainer/VBoxContainer/LeaveButtonContainer/LeaveButton
@onready var donate_button: Button = $MarginContainer/VBoxContainer/RTCPanel/MarginContainer/VBoxContainer/LeaveButton

# Кнопки START HOSTING на каждой вкладке — проверь пути под свою сцену!
@onready var host_btn_rtc: Button = $MarginContainer/VBoxContainer/RTCPanel/MarginContainer/VBoxContainer/LeaveButton
@onready var host_btn_enet: Button = $MarginContainer/VBoxContainer/ENetPanel/MarginContainer/VBoxContainer/HBoxContainer/MarginContainer/VBoxContainer/LeaveButton
@onready var ip_checker: Panel = $MarginContainer/VBoxContainer/ENetPanel/MarginContainer/VBoxContainer/HBoxContainer/IPChecker

const COLOR_ACTIVE := Color(1.0, 0.42, 0.0)
const COLOR_INACTIVE := Color(1, 1, 1)
const BOOSTY_URL := "https://boosty.to/re5erv/single-payment/donation/832403/target"

func _ready():
	rtc_button.pressed.connect(func(): _select_tab("rtc"))
	enet_button.pressed.connect(func(): _select_tab("enet"))
	lan_button.pressed.connect(func(): _select_tab("lan"))
	leave_button.pressed.connect(_on_leave_pressed)
	
	if donate_button:
		donate_button.pressed.connect(_on_donate_pressed)

	if host_btn_enet:
		host_btn_enet.pressed.connect(_on_host_enet_pressed)
	
	_select_tab("rtc")

func _select_tab(mode: String):
	rtc_panel.visible = (mode == "rtc")
	enet_panel.visible = (mode == "enet")
	lan_panel.visible = (mode == "lan")
	
	rtc_button.button_pressed = (mode == "rtc")
	enet_button.button_pressed = (mode == "enet")
	lan_button.button_pressed = (mode == "lan")
	
	_update_button_color(rtc_button, mode == "rtc")
	_update_button_color(enet_button, mode == "enet")
	_update_button_color(lan_button, mode == "lan")
	
	if mode == "enet" and ip_checker and ip_checker.has_method("start_scan"):
		ip_checker.start_scan()

func _update_button_color(btn: Button, active: bool):
	btn.add_theme_color_override("font_color", COLOR_ACTIVE if active else COLOR_INACTIVE)

func _on_leave_pressed():
	get_tree().change_scene_to_file("res://serverres/SUI/lobby.tscn")

func _on_donate_pressed():
	OS.shell_open(BOOSTY_URL)

# ================== ЗАПУСК ХОСТА ==================

func _on_host_rtc_pressed():
	get_node("/root/NetworkManager").host_mode = get_node("/root/NetworkManager").HostMode.WEBRTC
	get_node("/root/NetworkManager").start_host()
	await get_tree().create_timer(0.5).timeout
	get_tree().change_scene_to_file("res://serverres/SUI/room.tscn")

func _on_host_enet_pressed():
	get_node("/root/NetworkManager").host_mode = get_node("/root/NetworkManager").HostMode.ENET
	get_node("/root/NetworkManager").start_host()
	get_tree().change_scene_to_file("res://serverres/SUI/room.tscn")
