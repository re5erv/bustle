extends Node

const SAVE_PATH = "user://player_data.cfg"

var nickname: String = ""
var password: String = ""
var is_logged_in: bool = false
var total_kills: int = 0
var total_moneys: int = 0
var sessions_played: int = 0

func _ready():
	var peer = WebRTCPeerConnection.new()
	print("WebRTC OK: ", peer)

	var mp = WebRTCMultiplayerPeer.new()
	print("Multiplayer OK: ", mp)
	load_data()

func load_data():
	var config = ConfigFile.new()
	var err = config.load(SAVE_PATH)
	
	if err == OK:
		nickname = config.get_value("player", "nickname", "")
		password = config.get_value("player", "password", "")
		is_logged_in = config.get_value("player", "is_logged_in", false)
		total_kills = config.get_value("stats", "total_kills", 0)
		total_moneys = config.get_value("stats", "total_moneys", 0)
		sessions_played = config.get_value("stats", "sessions_played", 0)

func save_data():
	var config = ConfigFile.new()
	config.set_value("player", "nickname", nickname)
	config.set_value("player", "password", password)
	config.set_value("player", "is_logged_in", is_logged_in)
	config.set_value("stats", "total_kills", total_kills)
	config.set_value("stats", "total_moneys", total_moneys)
	config.set_value("stats", "sessions_played", sessions_played)
	config.save(SAVE_PATH)

func set_logged_in(value: bool):
	is_logged_in = value
	save_data()

func set_nickname(value: String):
	nickname = value
	save_data()

func set_password(value: String):
	password = value
	save_data()

func update_stats(kills: int, moneys: int, sessions: int):
	total_kills = kills
	total_moneys = moneys
	sessions_played = sessions
	save_data()

func logout():
	is_logged_in = false
	password = ""
	save_data()
