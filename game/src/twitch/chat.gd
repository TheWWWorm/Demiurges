extends Node
## Session-only public client. Neither the OAuth credentials nor chat are saved.
signal changed

const AUTH := "https://id.twitch.tv/oauth2/"
const EVENTS := "https://api.twitch.tv/helix/eventsub/subscriptions"
const SOCKET := "wss://eventsub.wss.twitch.tv/ws"
const CHATTERS := "https://api.twitch.tv/helix/chat/chatters"
## Reading chat, and the channel's chatter list to tell who is still watching.
const SCOPES := ["user:read:chat", "moderator:read:chatters"]
const POLL_SECONDS := 60

const NOTE_SECONDS := 6.0

var roster := preload("res://src/twitch/adoptions.gd").new()
## Localizes the on-screen answer to !deaths.
var translate := func(text: String) -> String: return text
var note: Label
var _note_timer: Timer
var client_id := OS.get_environment("DEMIURGES_TWITCH_CLIENT_ID").strip_edges()
var status := "Offline"
var channel := ""
var active := false
var activation := ""
var _http: HTTPRequest
var _peer: WebSocketPeer
var _handover: WebSocketPeer
var _device := ""
var _access := ""
var _refresh := ""
var _user := ""
var _interval := 5
var _expires := 0
var _validate_at := 0
var _refresh_at := 0
var _next := 0
var _deadline := 0
var _timeout := 15
var _retry := 1
var _recent := {}
var _poller: HTTPRequest
var _poll_at := 0
var _found := {}

func _init() -> void:
	if client_id.is_empty(): client_id = ProjectSettings.get_setting("twitch/client_id", "")
	process_mode = Node.PROCESS_MODE_ALWAYS
	roster.deaths_asked.connect(show_deaths)

func _ready() -> void:
	set_process(active)

func _now() -> int:
	return Time.get_ticks_msec() / 1000

func _status(text: String) -> void:
	status = text
	changed.emit()

## The game only reads chat, so !deaths is answered on the screen.
func show_deaths(login: String, count: int) -> void:
	if note == null:
		var layer := CanvasLayer.new()
		layer.layer = 90
		add_child(layer)
		note = Label.new()
		note.mouse_filter = Control.MOUSE_FILTER_IGNORE
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		note.add_theme_color_override("font_color", Color("ffe3a1"))
		note.add_theme_color_override("font_outline_color", Color.BLACK)
		layer.add_child(note)
		_note_timer = Timer.new()
		_note_timer.one_shot = true
		_note_timer.timeout.connect(note.hide)
		add_child(_note_timer)
	var height := note.get_viewport_rect().size.y
	note.add_theme_font_size_override("font_size", roundi(height / 36.0))
	note.add_theme_constant_override("outline_size", roundi(height / 120.0))
	note.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	note.offset_top = height * 0.24
	note.text = translate.call("@%s · Deaths: %d") % [login, count]
	note.show()
	_note_timer.start(NOTE_SECONDS)

func start() -> void:
	if active or client_id.is_empty(): return
	roster.clear()
	active = true
	set_process(true)
	_status("Connecting to Twitch…")
	_request("device", {"client_id": client_id, "scopes": " ".join(SCOPES)})

func stop(reason := "Offline") -> void:
	active = false
	set_process(false)
	_close_sockets()
	if _http:
		_http.cancel_request()
		_http.queue_free()
		_http = null
	_stop_poll()
	_access = ""
	_refresh = ""
	_device = ""
	_user = ""
	channel = ""
	activation = ""
	_recent.clear()
	_next = 0
	_retry = 1
	roster.clear()
	_status(reason)

func _request(kind: String, data := {}) -> void:
	var url := AUTH + kind
	var headers := PackedStringArray()
	var method := HTTPClient.METHOD_POST
	var body := ""
	match kind:
		"validate":
			method = HTTPClient.METHOD_GET
			headers.append("Authorization: OAuth " + _access)
		"subscribe":
			url = EVENTS
			headers.append("Authorization: Bearer " + _access)
			headers.append("Client-Id: " + client_id)
			headers.append("Content-Type: application/json")
			body = JSON.stringify(data)
		_:
			headers.append("Content-Type: application/x-www-form-urlencoded")
			body = HTTPClient.new().query_string_from_dict(data)
	_http = HTTPRequest.new()
	add_child(_http)
	_http.timeout = 12
	_http.max_redirects = 0
	_http.request_completed.connect(_completed.bind(kind, _http), CONNECT_ONE_SHOT)
	if _http.request(url, headers, method, body) != OK: stop("Twitch request failed")

func _completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray, kind: String, request: HTTPRequest) -> void:
	if request != _http: return
	_http.queue_free()
	_http = null
	var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
	var data: Dictionary = parsed if parsed is Dictionary else {}
	if kind == "token" and not _device.is_empty() and data.get("message") in ["authorization_pending", "slow_down"]:
		if data.message == "slow_down": _interval += 5
		_next = _now() + _interval
		return
	if result != HTTPRequest.RESULT_SUCCESS or code >= 500 or code == 429:
		if kind in ["subscribe", "validate"]:
			_reconnect()
			_validate_at = _next
		else: stop("Twitch request failed")
		return
	if code == 401 and kind in ["subscribe", "validate"] and not _refresh.is_empty():
		renew()
		return
	if code < 200 or code >= 300:
		stop("Twitch authorization failed")
		return
	match kind:
		"device":
			_device = data.get("device_code", "")
			activation = data.get("verification_uri", "")
			if _device.is_empty() or not activation.begins_with("https://www.twitch.tv/activate"):
				stop("Twitch request failed")
				return
			_interval = maxi(1, int(data.get("interval", 5)))
			_expires = _now() + int(data.get("expires_in", 0))
			_next = _now() + _interval
			_status("Approve in your browser")
			open_browser()
		"token":
			_device = ""
			activation = ""
			_access = data.get("access_token", "")
			_refresh = data.get("refresh_token", "")
			if _access.is_empty():
				stop("Twitch authorization failed")
				return
			_refresh_at = _now() + maxi(30, int(data.get("expires_in", 14400)) - 120)
			_status("Connecting to Twitch…")
			_request("validate")
		"validate":
			_user = data.get("user_id", "")
			channel = data.get("login", "")
			var granted: Array = data.get("scopes", [])
			if _user.is_empty() or data.get("client_id") != client_id or SCOPES.any(func(s: String) -> bool: return s not in granted):
				stop("Twitch authorization failed")
				return
			_validate_at = _now() + 3540
			if not _peer: _open()
		"subscribe":
			_retry = 1
			_status("Connected")

func open_browser() -> void:
	if not activation.is_empty(): OS.shell_open(activation)

func _close_sockets() -> void:
	if _peer: _peer.close()
	if _handover: _handover.close()
	_peer = null
	_handover = null

func renew() -> void:
	if _refresh.is_empty():
		stop("Twitch authorization failed")
		return
	_close_sockets()
	_request("token", {"client_id": client_id, "grant_type": "refresh_token", "refresh_token": _refresh})

func _open() -> void:
	_peer = WebSocketPeer.new()
	_peer.heartbeat_interval = 0
	_deadline = _now() + 20
	if _peer.connect_to_url(SOCKET) != OK: _reconnect()

func _reconnect() -> void:
	_close_sockets()
	_next = _now() + _retry
	_retry = mini(60, _retry * 2)
	_status("Reconnecting…")

func _stop_poll() -> void:
	if _poller:
		_poller.cancel_request()
		_poller.queue_free()
		_poller = null
	_found.clear()
	_poll_at = 0

## Asks for one page of the chatter list beside the main request, so the chat
## socket keeps being read.
func _poll_chatters(after := "") -> void:
	var query := {"broadcaster_id": _user, "moderator_id": _user, "first": 1000}
	if not after.is_empty(): query.after = after
	_poller = HTTPRequest.new()
	add_child(_poller)
	_poller.timeout = 12
	_poller.max_redirects = 0
	_poller.request_completed.connect(_chatters_page.bind(_poller), CONNECT_ONE_SHOT)
	var headers := PackedStringArray(["Authorization: Bearer " + _access, "Client-Id: " + client_id])
	if _poller.request(CHATTERS + "?" + HTTPClient.new().query_string_from_dict(query), headers) != OK:
		_chatters_page(HTTPRequest.RESULT_CANT_CONNECT, 0, [], PackedByteArray(), _poller)

## A failed or partial list changes nothing: names stay as they were until a
## full list arrives. Paging stops once every viewer has been found.
func _chatters_page(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray, request: HTTPRequest) -> void:
	if request != _poller: return
	_poller.queue_free()
	_poller = null
	_poll_at = _now() + POLL_SECONDS
	var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
	if result != HTTPRequest.RESULT_SUCCESS or code < 200 or code >= 300 or parsed is not Dictionary:
		_found.clear()
		if code == 401 and not _http and not _refresh.is_empty(): renew()
		return
	for chatter: Variant in parsed.get("data", []):
		if chatter is Dictionary: _found[str(chatter.get("user_id", ""))] = true
	var cursor := str(parsed.get("pagination", {}).get("cursor", ""))
	if not cursor.is_empty() and roster.viewers.keys().any(func(id: String) -> bool: return not _found.has(id)):
		_poll_chatters(cursor)
		return
	roster.present(_found, _now())
	_found.clear()

func _process(_delta: float) -> void:
	var now := _now()
	if not active: return
	if not _poller and status == "Connected" and now >= _poll_at and not roster.viewers.is_empty(): _poll_chatters()
	if _http: return
	if not _device.is_empty():
		if now >= _expires: stop("Twitch authorization expired")
		elif now >= _next:
			_request("token", {"client_id": client_id, "scopes": " ".join(SCOPES), "device_code": _device,
				"grant_type": "urn:ietf:params:oauth:grant-type:device_code"})
		return
	if now >= _refresh_at: renew()
	elif now >= _validate_at: _request("validate")
	elif not _peer:
		if now >= _next: _open()
	else:
		# During Twitch maintenance the old socket keeps delivering chat
		# until the replacement welcomes us with subscriptions intact.
		if _handover:
			_handover.poll()
			if _handover.get_available_packet_count():
				var welcome: Variant = JSON.parse_string(_handover.get_packet().get_string_from_utf8())
				if welcome is Dictionary and welcome.get("metadata", {}).get("message_type") == "session_welcome":
					_peer.close()
					_peer = _handover
					_handover = null
					_deadline = now + _timeout
			elif _handover.get_ready_state() == WebSocketPeer.STATE_CLOSED:
				_reconnect()
				return
		_peer.poll()
		if _peer.get_ready_state() == WebSocketPeer.STATE_CLOSED or now > _deadline:
			_reconnect()
			return
		while _peer and not _http and _peer.get_available_packet_count():
			var packet: Variant = JSON.parse_string(_peer.get_packet().get_string_from_utf8())
			if packet is Dictionary: _receive(packet)

func _receive(packet: Dictionary) -> void:
	var meta: Dictionary = packet.get("metadata", {})
	var payload: Dictionary = packet.get("payload", {})
	_deadline = _now() + _timeout
	match meta.get("message_type"):
		"session_welcome":
			var session: Dictionary = payload.session
			_timeout = int(session.keepalive_timeout_seconds) + 5
			_deadline = _now() + _timeout
			_request("subscribe", {"type": "channel.chat.message", "version": "1",
				"condition": {"broadcaster_user_id": _user, "user_id": _user},
				"transport": {"method": "websocket", "session_id": session.id}})
		"session_reconnect":
			var url: String = payload.session.reconnect_url
			_handover = WebSocketPeer.new()
			if not url.begins_with("wss://") or _handover.connect_to_url(url) != OK: _reconnect()
		"revocation": stop("Twitch authorization failed")
		"notification":
			if meta.get("subscription_type") != "channel.chat.message": return
			var event: Dictionary = payload.get("event", {})
			if event.get("broadcaster_user_id") != _user: return
			if event.get("source_broadcaster_user_id", _user) not in [null, _user]: return
			var id: String = meta.get("message_id", "")
			if id.is_empty() or _recent.has(id): return
			_recent[id] = true
			if _recent.size() > 256: _recent.erase(_recent.keys()[0])
			roster.command(event.chatter_user_id, event.chatter_user_login, event.message.text, _now())
