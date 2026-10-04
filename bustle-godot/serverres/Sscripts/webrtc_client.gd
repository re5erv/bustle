extends Node

signal signaling_ready()
signal peer_joined(peer_id: int)
signal peer_left(peer_id: int)
signal webrtc_ready()
signal webrtc_failed(reason: String)

const SIGNALING_URL := "wss://signaling.reservdev.ru"
const ICE_SERVERS := [
	{"urls": "stun:stun.l.google.com:19302"},
	{"urls": "stun:free.expressturn.com:3478"},
	{
		"urls": "turn:free.expressturn.com:3478",
		"username": "000000002106332194",
		"credential": "Mr5sddDh1lLaZqlr56bBQemo+3E="
	}
]

var ws := WebSocketPeer.new()
var mp_peer := WebRTCMultiplayerPeer.new()
var rtc_connections: Dictionary = {}

var my_signaling_id: int = 0
var my_room: String = ""
var is_host: bool = false
var signaling_connected: bool = false
var webrtc_started: bool = false
var _webrtc_ready_emitted: bool = false

func connect_signaling(room: String, host: bool) -> void:
	my_room = room
	is_host = host
	var err = ws.connect_to_url(SIGNALING_URL)
	if err != OK:
		webrtc_failed.emit("WebSocket connect failed: " + str(err))
		return
	print("[RTC] Connecting to signaling: ", SIGNALING_URL, " room=", room, " host=", host)

func _process(_delta):
	ws.poll()
	
	var state = ws.get_ready_state()
	
	if state == WebSocketPeer.STATE_OPEN and not signaling_connected:
		signaling_connected = true
		print("[RTC] Signaling connected")
		signaling_ready.emit()
		ws.send_text(JSON.stringify({
			"type": "join",
			"room": my_room,
			"host": is_host
		}))
	
	while ws.get_available_packet_count() > 0:
		var text = ws.get_packet().get_string_from_utf8()
		_handle_signaling_message(text)
	
	for peer_id in rtc_connections.keys():
		rtc_connections[peer_id].poll()
	
	if webrtc_started:
		mp_peer.poll()
		
		if not _webrtc_ready_emitted:
			for peer_id in rtc_connections.keys():
				var rtc: WebRTCPeerConnection = rtc_connections[peer_id]
				if rtc.get_connection_state() == WebRTCPeerConnection.STATE_CONNECTED:
					_webrtc_ready_emitted = true
					webrtc_ready.emit()
					print("[RTC] WebRTC ready! Peer ", peer_id, " connected")
					break

func _handle_signaling_message(text: String) -> void:
	var msg = JSON.parse_string(text)
	if msg == null:
		return
	
	match msg.get("type", ""):
		"welcome":
			my_signaling_id = int(msg.get("id", 0))
			print("[RTC] My signaling ID: ", my_signaling_id)
			if not is_host:
				start_webrtc_client(my_signaling_id)
		"peer_joined":
			var peer_id = int(msg.get("id", 0))
			print("[RTC] Peer joined: ", peer_id)
			peer_joined.emit(peer_id)
			if is_host:
				_create_offer_for(peer_id)
		"peer_left":
			var peer_id = int(msg.get("id", 0))
			print("[RTC] Peer left: ", peer_id)
			_remove_peer(peer_id)
			peer_left.emit(peer_id)
		"offer":
			_handle_offer(int(msg.get("from", 0)), msg.get("data", {}))
		"answer":
			_handle_answer(int(msg.get("from", 0)), msg.get("data", {}))
		"candidate":
			_handle_candidate(int(msg.get("from", 0)), msg.get("data", {}))

func _create_offer_for(peer_id: int) -> void:
	var rtc = WebRTCPeerConnection.new()
	if rtc.initialize({"iceServers": ICE_SERVERS}) != OK:
		webrtc_failed.emit("RTC init failed")
		return
	
	rtc_connections[peer_id] = rtc
	_setup_rtc_signals(rtc, peer_id)
	
	rtc.create_data_channel("game", {"negotiated": false})
	rtc.create_offer()

func _handle_offer(from_id: int, data: Dictionary) -> void:
	var rtc = WebRTCPeerConnection.new()
	if rtc.initialize({"iceServers": ICE_SERVERS}) != OK:
		return
	
	rtc_connections[from_id] = rtc
	_setup_rtc_signals(rtc, from_id)
	rtc.set_remote_description("offer", data.get("sdp", ""))

func _handle_answer(from_id: int, data: Dictionary) -> void:
	if not rtc_connections.has(from_id):
		return
	var rtc: WebRTCPeerConnection = rtc_connections[from_id]
	rtc.set_remote_description("answer", data.get("sdp", ""))

func _handle_candidate(from_id: int, data: Dictionary) -> void:
	if not rtc_connections.has(from_id):
		return
	var rtc: WebRTCPeerConnection = rtc_connections[from_id]
	rtc.add_ice_candidate(
		data.get("sdp_mid", ""),
		int(data.get("sdp_mline_index", 0)),
		data.get("candidate", "")
	)

func _setup_rtc_signals(rtc: WebRTCPeerConnection, peer_id: int) -> void:
	rtc.session_description_created.connect(func(type, sdp):
		print("[RTC] session_description_created: ", type)
		_send_signaling({
			"type": type,
			"target": peer_id,
			"data": {"sdp": sdp}
		})
	)
	rtc.ice_candidate_created.connect(func(mid, index, sdp):
		print("[RTC] ice_candidate_created: ", mid)
		_send_signaling({
			"type": "candidate",
			"target": peer_id,
			"data": {"sdp_mid": mid, "sdp_mline_index": index, "candidate": sdp}
		})
	)
	rtc.data_channel_received.connect(func(_channel):
		print("[RTC] data_channel_received — adding peer to mp_peer")
		mp_peer.add_peer(rtc, peer_id)
	)

func _send_signaling(msg: Dictionary) -> void:
	if ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return
	ws.send_text(JSON.stringify(msg))

func start_webrtc_host() -> void:
	mp_peer.create_server([])
	multiplayer.multiplayer_peer = mp_peer
	webrtc_started = true
	print("[RTC] WebRTCMultiplayerPeer: server (id=1)")

func start_webrtc_client(client_id: int) -> void:
	if client_id == 1:
		client_id = 2
	mp_peer.create_client(client_id)
	multiplayer.multiplayer_peer = mp_peer
	webrtc_started = true
	print("[RTC] WebRTCMultiplayerPeer: client (id=", client_id, ")")

func _remove_peer(peer_id: int) -> void:
	rtc_connections.erase(peer_id)
