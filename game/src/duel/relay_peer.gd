class_name ELRelayPeer
extends MultiplayerPeerExtension
## Online play through the Demiurges relay (a WebSocket room on the website),
## so nobody has to open a port and the browser build can play too. It stands
## in for ENetMultiplayerPeer: the host is peer 1, guests get ids from the
## relay, and every packet is delivered reliably and in order. Frames are
## [u32 peer][u8 channel][u8 flags][data]; large packets travel as several
## frames with flag 1 on all but the last.

const URL := "wss://demiurges.wwworm.com/relay"
const VERSION := 1
const CODE_LETTERS := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
const CODE_LENGTH := 6
const FRAME := 256 * 1024
const BUFFER := 8 * 1024 * 1024
const MAX_PACKET := 16 * 1024 * 1024
const HEADER := 6
## Channels the games use (0 for autochess and duels; 1 and 2, control and
## battle, for the strategic game); frames on any other are dropped. The
## relay passes the channel byte through, and one socket keeps every
## channel in order.
const CHANNELS := [0, 1, 2]
## What the other side may leave waiting here: completed packets per peer
## and in all, and bytes of completed and unfinished packets in all. A
## sender beyond them is removed (a guest) or the room left (the host), as
## dropping part of a reliable stream would break the game anyway.
const MAX_QUEUED_PER_PEER := 512
const MAX_QUEUED := 2048
const MAX_BUFFERED := 48 * 1024 * 1024
## An unfinished packet with no new frame for this long is dropped.
const PARTIAL_MSEC := 60000
## Frames read per poll; the rest wait for the next one.
const FRAMES_PER_POLL := 512
## A line on which nobody says anything is ended on the way after a minute or
## two, and a player may well think that long. So this word goes out now and
## then, and the relay answers it. (WebSocketPeer has a heartbeat of its own,
## but not in a browser, and it takes a long loading screen for a dead line.)
const PING := "ping"
const PONG := "pong"
const PING_MSEC := 20000
## A relay that has answered before and is not heard for this long is gone.
const SILENCE_MSEC := 50000
## Time in which the game did not look at the line does not count as silence.
const STALL_MSEC := 1000

var close_reason := ""
var _socket := WebSocketPeer.new()
var _id := 0
var _server := false
var _status := CONNECTION_DISCONNECTED
var _target := 0
var _channel := 0
var _mode := TRANSFER_MODE_RELIABLE
var _refuse := false
var _peers := {}
var _incoming: Array[Array] = []
## Players who left; the next poll drops them.
var _left: Array[int] = []
## Unfinished packets by peer and channel: {"data", "at"}.
var _partial := {}
var _buffered := 0
var _queued_by := {}
var _ping_at := 0
var _heard_at := 0
var _polled_at := 0
## Older relays do not answer.
var _answers := false

## The relay address; DEMIURGES_RELAY overrides it for a local test server.
static func relay_url() -> String:
	var custom := OS.get_environment("DEMIURGES_RELAY")
	return custom if not custom.is_empty() else URL

static func new_code() -> String:
	var code := ""
	var bytes := Crypto.new().generate_random_bytes(CODE_LENGTH)
	for value in bytes: code += CODE_LETTERS[value % CODE_LETTERS.length()]
	return code

## Room codes are typed by players: spaces and case do not matter.
static func clean_code(text: String) -> String:
	var code := text.strip_edges().to_upper().replace(" ", "").replace("-", "")
	if code.length() != CODE_LENGTH: return ""
	for letter in code:
		if not CODE_LETTERS.contains(letter): return ""
	return code

## `seat` is this player's secret for the room (new_seat), the same each time
## they come back to it: a new connection then takes the place of an old one
## that the relay still believes to be alive.
func host_room(code: String, max_guests: int, seat := "") -> Error:
	_server = true
	return _connect("%s?room=%s&role=host&max=%d&v=%d%s" % [relay_url(), code, max_guests, VERSION, "" if seat.is_empty() else "&seat=" + seat])

func join_room(code: String, seat := "") -> Error:
	_server = false
	return _connect("%s?room=%s&role=guest&v=%d%s" % [relay_url(), code, VERSION, "" if seat.is_empty() else "&seat=" + seat])

static func new_seat() -> String: return Crypto.new().generate_random_bytes(16).hex_encode()

func _connect(url: String) -> Error:
	_socket.inbound_buffer_size = BUFFER
	_socket.outbound_buffer_size = BUFFER
	_socket.max_queued_packets = 8192
	var result := _socket.connect_to_url(url)
	if result == OK: _status = CONNECTION_CONNECTING
	return result

## Sends what is queued now (before closing, for a last goodbye message).
func flush() -> void:
	_socket.poll()

func _poll() -> void:
	if _status == CONNECTION_DISCONNECTED: return
	_drop_left()
	_socket.poll()
	# Frames that arrived just before the room closed (such as the reason a
	# host turned this player away) are still read.
	var read := 0
	while _socket.get_available_packet_count() > 0 and read < FRAMES_PER_POLL and _status != CONNECTION_DISCONNECTED:
		read += 1
		var bytes := _socket.get_packet()
		_heard_at = Time.get_ticks_msec()
		if _socket.was_string_packet(): _control(bytes.get_string_from_utf8())
		else: _frame(bytes)
	_expire(Time.get_ticks_msec())
	_keep_alive(Time.get_ticks_msec())
	if _socket.get_available_packet_count() > 0 and _status != CONNECTION_DISCONNECTED: return
	if _socket.get_ready_state() == WebSocketPeer.STATE_CLOSED and _status != CONNECTION_DISCONNECTED:
		close_reason = _socket.get_close_reason()
		if close_reason.is_empty() and _id == 0: close_reason = "Could not reach the room. Check the code."
		_drop_all()

func _keep_alive(now: int) -> void:
	var stalled := now - _polled_at
	_polled_at = now
	if _status != CONNECTION_CONNECTED or _socket.get_ready_state() != WebSocketPeer.STATE_OPEN: return
	if stalled > STALL_MSEC: _heard_at += stalled
	if now >= _ping_at:
		_ping_at = now + PING_MSEC
		_socket.send_text(PING)
	if not _answers or now - _heard_at < SILENCE_MSEC: return
	_socket.close()
	_drop_all()

func _drop_left() -> void:
	var gone := _left
	_left = []
	for id in gone:
		if not _peers.erase(id): continue
		_forget(id)
		peer_disconnected.emit(id)

func _control(text: String) -> void:
	if text == PONG:
		_answers = true
		return
	var message: Variant = JSON.parse_string(text)
	if not message is Dictionary: return
	var id := int(message.get("id", 0))
	match String(message.get("t", "")):
		"welcome":
			_id = id
			_status = CONNECTION_CONNECTED
			_heard_at = Time.get_ticks_msec()
			if not _server:
				_peers[1] = true
				peer_connected.emit(1)
		"join":
			if _server and id > 1 and not _peers.has(id):
				_peers[id] = true
				peer_connected.emit(id)
		"leave":
			# Its last messages, such as a goodbye, are read first.
			if _peers.has(id): _left.append(id)

func _frame(bytes: PackedByteArray) -> void:
	if bytes.size() < HEADER: return
	var from := bytes.decode_u32(0)
	if not _peers.has(from) or (not _server and from != 1): return
	if bytes[4] not in CHANNELS or bytes[5] > 1: return
	var key := from * 256 + bytes[4]
	var entry: Dictionary = _partial.get(key, {"data": PackedByteArray(), "at": 0})
	var data: PackedByteArray = entry.data
	var piece := bytes.size() - HEADER
	if data.size() + piece > MAX_PACKET or _buffered + piece > MAX_BUFFERED:
		return _overflow(from)
	data.append_array(bytes.slice(HEADER))
	_buffered += piece
	if bytes[5] & 1:
		_partial[key] = {"data": data, "at": Time.get_ticks_msec()}
		return
	_partial.erase(key)
	if _incoming.size() >= MAX_QUEUED or int(_queued_by.get(from, 0)) >= MAX_QUEUED_PER_PEER:
		_buffered -= data.size()
		return _overflow(from)
	_queued_by[from] = int(_queued_by.get(from, 0)) + 1
	_incoming.append([from, bytes[4], data])

## A sender that exceeded what may wait here: a guest is removed from the
## room, the host's room is left.
func _overflow(from: int) -> void:
	if _server and from != 1:
		_disconnect_peer(from, true)
		return
	close_reason = "The other player sent more data than the game can take."
	_drop_all()
	_close()

## Unfinished packets that stopped arriving are dropped.
func _expire(now: int) -> void:
	for key: int in _partial.keys():
		var entry: Dictionary = _partial[key]
		if now - int(entry.at) < PARTIAL_MSEC: continue
		_buffered -= entry.data.size()
		_partial.erase(key)

## Everything a departed peer left here: its unfinished and queued packets.
func _forget(id: int) -> void:
	for key: int in _partial.keys():
		if key / 256 != id: continue
		_buffered -= _partial[key].data.size()
		_partial.erase(key)
	var kept: Array[Array] = []
	for packet: Array in _incoming:
		if int(packet[0]) == id: _buffered -= packet[2].size()
		else: kept.append(packet)
	_incoming = kept
	_queued_by.erase(id)

func _drop_all() -> void:
	_status = CONNECTION_DISCONNECTED
	var lost := _peers.keys()
	_peers.clear()
	# Completed packets stay readable (a host's last reason); unfinished ones go.
	for key: int in _partial.keys(): _buffered -= _partial[key].data.size()
	_partial.clear()
	for id: int in lost: peer_disconnected.emit(id)

func _get_available_packet_count() -> int:
	return _incoming.size()

func _get_packet_script() -> PackedByteArray:
	if _incoming.is_empty(): return PackedByteArray()
	var packet: Array = _incoming.pop_front()
	_buffered -= packet[2].size()
	var from := int(packet[0])
	_queued_by[from] = int(_queued_by.get(from, 1)) - 1
	if int(_queued_by[from]) <= 0: _queued_by.erase(from)
	return packet[2]

func buffered_bytes() -> int:
	return _buffered

func _get_packet_peer() -> int:
	return _incoming[0][0] if not _incoming.is_empty() else 0

func _get_packet_channel() -> int:
	return _incoming[0][1] if not _incoming.is_empty() else 0

func _get_packet_mode() -> TransferMode:
	return TRANSFER_MODE_RELIABLE

func _put_packet_script(buffer: PackedByteArray) -> Error:
	if _status != CONNECTION_CONNECTED: return ERR_UNCONFIGURED
	if buffer.size() > MAX_PACKET: return ERR_OUT_OF_MEMORY
	var target := _target if _server else 1
	var offset := 0
	while true:
		var piece := buffer.slice(offset, offset + FRAME)
		offset += piece.size()
		var frame := PackedByteArray()
		frame.resize(HEADER)
		frame.encode_u32(0, maxi(target, 0))
		frame[4] = _channel & 0xff
		frame[5] = 1 if offset < buffer.size() else 0
		frame.append_array(piece)
		var result := _socket.put_packet(frame)
		if result != OK: return result
		if offset >= buffer.size(): return OK
	return OK

func _get_max_packet_size() -> int:
	return MAX_PACKET

func _set_target_peer(peer: int) -> void:
	_target = peer

func _get_unique_id() -> int:
	return _id

func _is_server() -> bool:
	return _server

func _get_connection_status() -> ConnectionStatus:
	return _status

func _close() -> void:
	if _socket.get_ready_state() in [WebSocketPeer.STATE_OPEN, WebSocketPeer.STATE_CONNECTING]: _socket.close()
	_status = CONNECTION_DISCONNECTED
	_peers.clear()
	_incoming.clear()
	_partial.clear()
	_queued_by.clear()
	_buffered = 0

func _disconnect_peer(peer: int, _force: bool) -> void:
	if not _server or not _peers.erase(peer): return
	_forget(peer)
	if _socket.get_ready_state() == WebSocketPeer.STATE_OPEN: _socket.send_text(JSON.stringify({"t": "kick", "id": peer}))
	peer_disconnected.emit(peer)

func _set_refuse_new_connections(enable: bool) -> void:
	_refuse = enable
	if _server and _status == CONNECTION_CONNECTED: _socket.send_text(JSON.stringify({"t": "refuse", "on": enable}))

func _is_refusing_new_connections() -> bool:
	return _refuse

func _is_server_relay_supported() -> bool:
	return false

func _set_transfer_channel(channel: int) -> void:
	_channel = channel

func _get_transfer_channel() -> int:
	return _channel

func _set_transfer_mode(mode: TransferMode) -> void:
	_mode = mode

func _get_transfer_mode() -> TransferMode:
	return _mode
