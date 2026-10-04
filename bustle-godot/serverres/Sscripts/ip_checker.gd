extends Panel

@onready var ipch_label: Label = $MarginContainer/VBoxContainer/Ipch
@onready var wan_label: Label = $MarginContainer/VBoxContainer/Wan
@onready var upnp_label: Label = $MarginContainer/VBoxContainer/Upnp
@onready var final_label: Label = $MarginContainer/VBoxContainer/Final

const PORT := 42069
const LOADING_CHARS := ["Loading.", "Loading .", "Loading  ."]

# --- Состояние ---
var _has_scanned: bool = false          # КЭШ: уже проверяли?
var _is_loading: bool = false
var _loading_frame: int = 0
var _loading_timer: float = 0.0
var _thread: Thread = null
var _scan_result: Dictionary = {}
var _exiting: bool = false

# --- Что сейчас в Loading? ---
var _loading_ipch: bool = false
var _loading_wan: bool = false
var _loading_upnp: bool = false
var _loading_final: bool = false

# --- Базовые префиксы ---
var _prefix_ipch := "Public IP: "
var _prefix_wan := "WAN IP: "
var _prefix_upnp := "Port " + str(PORT) + ": "
var _prefix_final := "Result: "

func _ready():
	if not _has_scanned:
		_reset_labels()

func _reset_labels():
	ipch_label.text = _prefix_ipch + "—"
	wan_label.text = _prefix_wan + "—"
	upnp_label.text = _prefix_upnp + "—"
	final_label.text = _prefix_final + "waiting..."
	final_label.modulate = Color(1, 1, 1)

func _process(delta):
	if not _is_loading:
		return
	
	_loading_timer += delta
	if _loading_timer >= 0.3:
		_loading_timer = 0.0
		_loading_frame = (_loading_frame + 1) % LOADING_CHARS.size()
		var loading_text = LOADING_CHARS[_loading_frame]
		
		# Обновляем ТОЛЬКО те лейблы, что ещё в Loading
		if _loading_ipch:
			ipch_label.text = _prefix_ipch + loading_text
		if _loading_wan:
			wan_label.text = _prefix_wan + loading_text
		if _loading_upnp:
			upnp_label.text = _prefix_upnp + loading_text
		if _loading_final:
			final_label.text = _prefix_final + loading_text

func _notification(what):
	if what == NOTIFICATION_PREDELETE or what == NOTIFICATION_EXIT_TREE:
		_exiting = true
		# Ждём завершения потока (важно!)
		if _thread and _thread.is_started():
			_thread.wait_to_finish()
			_thread = null

func start_scan():
	# КЭШ: уже сканировали — не повторяем
	if _has_scanned:
		return
	if _is_loading:
		return
	
	_is_loading = true
	_loading_frame = 0
	_loading_timer = 0.0
	
	# Всё в Loading
	_loading_ipch = true
	_loading_wan = true
	_loading_upnp = true
	_loading_final = true
	final_label.modulate = Color(1, 1, 1)
	
	_fetch_public_ip()

func _fetch_public_ip():
	var http = HTTPRequest.new()
	add_child(http)
	http.request_completed.connect(_on_public_ip_received.bind(http))
	http.request("https://api.ipify.org")

func _on_public_ip_received(_result, response_code, _headers, body, http):
	http.queue_free()
	
	if response_code != 200:
		_loading_ipch = false
		_loading_wan = false
		_loading_upnp = false
		_loading_final = false
		_is_loading = false
		_has_scanned = true
		
		ipch_label.text = _prefix_ipch + "❌ error"
		wan_label.text = _prefix_wan + "—"
		upnp_label.text = _prefix_upnp + "—"
		final_label.text = _prefix_final + "❌ No internet"
		final_label.modulate = Color(1, 0.3, 0.3)
		return
	
	var external_ip = body.get_string_from_utf8().strip_edges()
	# Public IP готов — застывает. Остальные продолжают Loading.
	_loading_ipch = false
	ipch_label.text = _prefix_ipch + external_ip
	
	# UPnP — в отдельном потоке
	_start_upnp_thread(external_ip)

func _start_upnp_thread(external_ip: String):
	_thread = Thread.new()
	_thread.start(_upnp_thread_func.bind(external_ip))

func _upnp_thread_func(external_ip: String):
	var upnp = UPNP.new()
	var discover_result = upnp.discover(2000, 2, "InternetGatewayDevice")
	
	var upnp_ok = false
	var wan_ip = ""
	
	if discover_result == UPNP.UPNP_RESULT_SUCCESS:
		if upnp.get_gateway() and upnp.get_gateway().is_valid_gateway():
			upnp_ok = true
			wan_ip = upnp.get_gateway().query_external_address()
	
	_scan_result = {
		"external_ip": external_ip,
		"wan_ip": wan_ip,
		"upnp_ok": upnp_ok
	}
	if is_instance_valid(self) and not _exiting:
		call_deferred("_on_scan_complete")

func _on_scan_complete():
	if _thread and _thread.is_started():
		_thread.wait_to_finish()
		_thread = null
	
	_is_loading = false
	_has_scanned = true   # КЭШ установлен
	
	var external_ip = _scan_result.get("external_ip", "")
	var wan_ip = _scan_result.get("wan_ip", "")
	var upnp_ok = _scan_result.get("upnp_ok", false)
	
	# Застывшие значения
	_loading_wan = false
	_loading_upnp = false
	_loading_final = false
	
	ipch_label.text = _prefix_ipch + external_ip
	wan_label.text = _prefix_wan + (wan_ip if wan_ip != "" else "unknown")
	upnp_label.text = _prefix_upnp + ("✅ UPnP available" if upnp_ok else "❌ UPnP not available")
	
	var is_cgnat = false
	if wan_ip != "" and wan_ip != external_ip:
		is_cgnat = true
	elif wan_ip == "" and not upnp_ok:
		is_cgnat = true
	
	if is_cgnat:
		final_label.text = _prefix_final + "❌ CGNAT likely. ENet host not possible."
		final_label.modulate = Color(1, 0.4, 0.4)
	elif not upnp_ok:
		final_label.text = _prefix_final + "⚠️ Port " + str(PORT) + " must be opened manually."
		final_label.modulate = Color(1, 0.8, 0.3)
	else:
		final_label.text = _prefix_final + "✅ ENet host is possible!"
		final_label.modulate = Color(0.4, 1, 0.4)
