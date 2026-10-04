extends PanelContainer

@onready var name_label: Label = $MarginContainer/VBoxContainer/Name
@onready var pass_label: Label = $MarginContainer/VBoxContainer/Password

@onready var copy_name_btn: Button = $MarginContainer/VBoxContainer/HBoxName/Copy
@onready var copy_pass_btn: Button = $MarginContainer/VBoxContainer/HBoxPass/Copy
@onready var download_btn: Button = $MarginContainer/VBoxContainer/HBoxContainer/Download
@onready var ok_btn: Button = $MarginContainer/VBoxContainer/OK

signal connect_confirmed(radmin_ip: String)
signal cancelled()

var _net_name: String = ""
var _net_pass: String = ""
var _radmin_ip: String = ""

func setup(data: Dictionary) -> void:
	_net_name = data.get("radmin_network", "")
	_net_pass = data.get("radmin_password", "")
	_radmin_ip = data.get("ip", "")
	
	name_label.text = _net_name
	pass_label.text = _net_pass

func _ready():
	copy_name_btn.pressed.connect(_on_copy_name)
	copy_pass_btn.pressed.connect(_on_copy_pass)
	download_btn.pressed.connect(_on_download)
	ok_btn.pressed.connect(_on_ok)

func _on_copy_name():
	DisplayServer.clipboard_set(_net_name)
	print("[RADMIN] Copied name: ", _net_name)

func _on_copy_pass():
	DisplayServer.clipboard_set(_net_pass)
	print("[RADMIN] Copied password: ", _net_pass)

func _on_download():
	OS.shell_open("https://radmin-vpn.com/")

func _on_ok():
	connect_confirmed.emit(_radmin_ip)
	queue_free()
