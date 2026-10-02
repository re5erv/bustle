extends Node2D

@onready var webrtc = preload("res://serverres/Sscripts/webrtc_client.gd").new()

var is_host := false
var room_name := "test_room"

func _ready():
	add_child(webrtc)
	webrtc.signaling_ready.connect(_on_signaling_ready)
	webrtc.peer_joined.connect(_on_peer_joined)
	webrtc.webrtc_ready.connect(_on_webrtc_ready)
	webrtc.webrtc_failed.connect(_on_webrtc_failed)
	
	var args = OS.get_cmdline_user_args()
	if args.size() > 0 and args[0] == "host":
		is_host = true
		print("[TEST] Starting as HOST")
	else:
		print("[TEST] Starting as CLIENT")
	
	webrtc.connect_signaling(room_name, is_host)
	
	if is_host:
		webrtc.start_webrtc_host()

func _on_signaling_ready():
	print("[TEST] Signaling ready")

func _on_peer_joined(peer_id):
	print("[TEST] Peer joined: ", peer_id)

func _on_webrtc_ready():
	print("[TEST] ===== WebRTC CONNECTED! =====")

func _on_webrtc_failed(reason):
	print("[TEST] WebRTC FAILED: ", reason)
