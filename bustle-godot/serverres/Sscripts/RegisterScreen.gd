extends Control

@onready var title = $VBoxContainer/LoginText
@onready var status_label = $VBoxContainer/HBoxContainer2/StatusLabel
@onready var nickname_field = $VBoxContainer/Nickname
@onready var password_field = $VBoxContainer/Password
@onready var enter_button = $VBoxContainer/EnterButton
@onready var support_button = $VBoxContainer/HBoxContainer2/MailReserv

const MASTER_URL = "https://ms-bustle.reservdev.ru"
const SUPPORT_EMAIL = "dev@reservdev.ru"

var is_connecting = false
var connecting_position = 0
var connecting_timer = 0.0

func _ready():
	enter_button.pressed.connect(_on_enter_pressed)
	password_field.text_submitted.connect(_on_password_submitted)
	nickname_field.text_submitted.connect(_on_nickname_submitted)
	support_button.pressed.connect(_on_support_pressed)
	support_button.visible = false
	
	status_label.text = ""
	
	if PlayerData.is_logged_in:
		await get_tree().process_frame
		_go_to_next_screen()
		return
	
	if PlayerData.nickname != "":
		nickname_field.text = PlayerData.nickname

func _process(delta):
	if not is_connecting:
		return
	
	connecting_timer += delta
	if connecting_timer >= 0.3:
		connecting_timer = 0.0
		connecting_position = (connecting_position + 1) % 3
		
		var dots = ""
		for i in range(3):
			if i == connecting_position:
				dots += "."
			else:
				dots += " "
		
		status_label.text = "Connecting" + dots

func _on_nickname_submitted(_text):
	if is_connecting:
		return
	password_field.grab_focus()

func _on_password_submitted(_text):
	if is_connecting:
		return
	_on_enter_pressed()

func _on_enter_pressed():
	if is_connecting:
		return
	
	var nickname = nickname_field.text.strip_edges()
	var password = password_field.text
	
	if nickname.length() < 1 or nickname.length() > 20:
		_show_error("Nickname must be 1-20 characters")
		return
	
	if password.length() < 4 or password.length() > 20:
		_show_error("Password must be 4-20 characters")
		return
	
	is_connecting = true
	connecting_position = 0
	connecting_timer = 0.0
	status_label.text = "Connecting.  "
	status_label.modulate = Color(1, 1, 1)
	support_button.visible = false
	nickname_field.editable = false
	password_field.editable = false
	enter_button.disabled = true
	
	PlayerData.set_nickname(nickname)
	PlayerData.set_password(password)
	
	_send_auth_request(nickname, password)

func _send_auth_request(nickname: String, password: String):
	var http = HTTPRequest.new()
	http.timeout = 5.0
	add_child(http)
	http.request_completed.connect(_on_auth_completed.bind(http))
	
	var data = {
		"nickname": nickname,
		"password": password
	}
	
	var headers = ["Content-Type: application/json"]
	var body = JSON.stringify(data)
	
	var error = http.request(MASTER_URL + "/player/auth", headers, HTTPClient.METHOD_POST, body)
	if error != OK:
		_show_error("Server not responding")
		http.queue_free()

func _on_auth_completed(_result, response_code, _headers, body, http):
	http.queue_free()
	_unlock_input()
	is_connecting = false
	
	var response = JSON.parse_string(body.get_string_from_utf8())
	
	if response_code == 400:
		var msg = "Invalid data"
		if response and response.has("error"):
			msg = response["error"]
		_show_error(msg)
		return
	
	if response_code == 401:
		var msg = "User already exists. Wrong password."
		if response and response.has("error"):
			msg = response["error"]
		_show_error(msg)
		return
	
	if response_code == 429:
		var msg = "Too many registrations. Try again later."
		if response and response.has("error"):
			msg = response["error"]
		_show_error(msg)
		return
	
	if response_code != 200:
		_show_error("Server not responding. Reserv might have forgotten to turn it on.")
		support_button.visible = true
		return
	
	if response == null or response.get("status") != "ok":
		_show_error("Server error. Please try again later.")
		support_button.visible = true
		return
	
	PlayerData.set_logged_in(true)
	
	if response.has("total_kills"):
		PlayerData.update_stats(
			response.get("total_kills", 0),
			response.get("total_moneys", 0),
			response.get("sessions_played", 0)
		)
	
	var action = response.get("action", "login")
	if action == "register":
		_show_success("Welcome, " + response["nickname"] + "!")
	else:
		_show_success("Welcome back, " + response["nickname"] + "!")
	
	await get_tree().create_timer(1.5).timeout
	_go_to_next_screen()

func _on_support_pressed():
	var subject = "Bustle: server not responding"
	var body = "Hi Reserv, the master server is not responding. Please check it."
	var url = "https://mail.google.com/mail/?view=cm&fs=1"
	url += "&to=" + SUPPORT_EMAIL.uri_encode()
	url += "&su=" + subject.uri_encode()
	url += "&body=" + body.uri_encode()
	OS.shell_open(url)

func _unlock_input():
	nickname_field.editable = true
	password_field.editable = true
	enter_button.disabled = false

func _show_error(text: String):
	is_connecting = false
	_unlock_input()
	status_label.text = text
	status_label.modulate = Color(1, 0.3, 0.3)

func _show_success(text: String):
	is_connecting = false
	_unlock_input()
	status_label.text = text
	status_label.modulate = Color(0.3, 1, 0.3)

func _go_to_next_screen():
	get_tree().change_scene_to_file("res://scenes/levels/main_menu.tscn")
