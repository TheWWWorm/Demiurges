class_name ELLadder
extends RefCounted
## This player's line to the server of rated games: the account, finding an
## opponent, reporting results, and the table of ratings (ladder.js on the
## website's server). Playing happens elsewhere: the server only names a room
## for ELNetworkDuel or ELRoundTable.
##
## The account is a nickname and a secret key made here; there is no password
## or address. Whoever has the key has the account, so it can be copied to
## another device.

## The account has changed: `account` is {} when this key has none yet.
signal account_changed
signal state_changed
signal rating_changed(kind: String, before: int, after: int)
## Both players accepted: {"match", "mode", "room", "role", "name"}.
signal match_ready(info: Dictionary)
## {"table", "room", "seat", "names", "levels", "pot"}
signal table_ready(info: Dictionary)
signal table_moved(info: Dictionary)
signal table_closed(id: int)
## The match does not count; `played` is false when this player had said that
## it never began.
signal match_void(played: bool)
signal ranking_received(kind: String, rows: Array)
signal failed(text: String)

enum State { OFFLINE, CONNECTING, NEW, IDLE, QUEUED, FOUND, ACCEPTED }

const URL := "wss://demiurges.wwworm.com/ladder"
const VERSION := 1
const PATH := "user://ladder.cfg"
const MODES := {"duel": "duel", "same": "sealed", "separate": "sealed", "table": "table", "first_duel": "first_duel"}
const RETRY_MSEC := 4000
const CONNECT_MSEC := 15000
## A line that died without a word is noticed within two of these (seconds).
const HEARTBEAT := 10.0
const ERRORS := {
	"version": "Update Demiurges to play rated games.",
	"name": "A nickname is 3 to 16 letters and digits of one alphabet; spaces, dots, - and _ may stand inside.",
	"taken": "This nickname is taken.",
	"names": "Too many nicknames were made from this connection today.",
	"busy": "Your last rated game is still being settled.",
	"elsewhere": "This account is now in use on another device.",
}

var state := State.OFFLINE
## {"name", "rating", "level", "ratings": {kind: {"rating", "level", "wins",
## "losses", "draws", "place"}}}
var account := {}
var mode := ""
## The offered opponent: {"match", "mode", "name", "level", "until"}.
var offer := {}
var queued_at := 0
var _socket: WebSocketPeer
var _key := ""
var _wanted := false
var _hello_sent := false
var _retry_at := 0
var _connect_until := 0
var _queue_again := {}
## Attempts in a row that did not reach the server.
var failures := 0
## Reports not yet sent, as the line may be down when a game ends.
var _owed: Array[Dictionary] = []
## Results the server has not confirmed, {match: result}. They are sent again
## after every reconnection, as a dead line takes a message without a word;
## the server counts the first only.
var _unconfirmed := {}

static func ladder_url() -> String:
	var custom := OS.get_environment("DEMIURGES_LADDER")
	return custom if not custom.is_empty() else URL

func _init(key := "") -> void:
	_key = key if valid_key(key) else _saved("key")
	if not valid_key(_key): _key = ""

static func valid_key(value: String) -> bool:
	return value.length() == 64 and value.is_valid_hex_number() and value == value.to_lower()

static func _saved(name: String) -> String:
	var file := ConfigFile.new()
	return str(file.get_value("ladder", name, "")) if file.load(PATH) == OK else ""

static func _save(name: String, value: String) -> void:
	var file := ConfigFile.new()
	file.load(PATH)
	file.set_value("ladder", name, value)
	file.save(PATH)

## The name used at private tables, which need no account.
static func table_name() -> String:
	return _saved("table_name")

static func keep_table_name(value: String) -> void:
	if value != table_name(): _save("table_name", value)

func key() -> String:
	return _key

## Changes to the account of a key copied from another device.
func use_key(value: String) -> bool:
	var cleaned := value.strip_edges().to_lower()
	if not valid_key(cleaned) or state in [State.QUEUED, State.FOUND, State.ACCEPTED] or not _owed.is_empty(): return false
	_key = cleaned
	_unconfirmed = {}
	_save("key", _key)
	account = {}
	close()
	connect_up()
	return true

func connect_up() -> void:
	_wanted = true
	if _socket != null: return
	_socket = WebSocketPeer.new()
	_socket.heartbeat_interval = HEARTBEAT
	_hello_sent = false
	_connect_until = Time.get_ticks_msec() + CONNECT_MSEC
	if _socket.connect_to_url(ladder_url()) != OK: return _dropped()
	_become(State.CONNECTING)

func close() -> void:
	_wanted = false
	_queue_again = {}
	if _socket != null: _socket.close()
	_socket = null
	_become(State.OFFLINE)

func _become(next: State) -> void:
	if next not in [State.FOUND, State.ACCEPTED]: offer = {}
	if state == next: return
	state = next
	state_changed.emit()

func _dropped() -> void:
	if state == State.QUEUED: _queue_again = {"mode": mode, "rules": _queue_again.get("rules", "")}
	if state in [State.OFFLINE, State.CONNECTING]: failures += 1
	_socket = null
	_retry_at = Time.get_ticks_msec() + RETRY_MSEC
	_become(State.OFFLINE)

func send(packet: Dictionary) -> bool:
	return _socket != null and _socket.get_ready_state() == WebSocketPeer.STATE_OPEN and _socket.send_text(JSON.stringify(packet)) == OK

func poll() -> void:
	if _socket == null:
		if _wanted and Time.get_ticks_msec() > _retry_at: connect_up()
		return
	_socket.poll()
	var ready := _socket.get_ready_state()
	if ready == WebSocketPeer.STATE_OPEN and not _hello_sent:
		_hello_sent = true
		# The Expedition may have made the account meanwhile.
		if _key.is_empty(): _key = own_key()
		send({"t": "hello", "v": VERSION, "key": _key})
	while _socket != null and _socket.get_available_packet_count() > 0:
		var value: Variant = JSON.parse_string(_socket.get_packet().get_string_from_utf8())
		if value is Dictionary: _receive(value)
	if _socket == null: return
	if ready == WebSocketPeer.STATE_CLOSED or (state == State.CONNECTING and Time.get_ticks_msec() > _connect_until): _dropped()

func _receive(packet: Dictionary) -> void:
	match packet.get("t"):
		"new":
			failures = 0
			account = {}
			if _saved("name_waits").is_empty(): _save("name", "")
			_become(State.NEW)
			account_changed.emit()
		"account":
			if packet.get("name") is not String or packet.get("ratings") is not Dictionary: return
			account = packet
			failures = 0
			if _saved("name") != packet.name: keep_name(packet.name)
			if state in [State.CONNECTING, State.NEW]:
				_become(State.IDLE)
				for packet_owed: Dictionary in _owed: send(packet_owed)
				_owed.clear()
				for id: int in _unconfirmed: send({"t": "report", "match": id, "result": _unconfirmed[id]})
				if not _queue_again.is_empty(): find_opponent(_queue_again.mode, _queue_again.rules)
			account_changed.emit()
		"queued":
			# The search was given up before the server had answered.
			if _queue_again.is_empty(): return
			queued_at = Time.get_ticks_msec()
			_become(State.QUEUED)
		"found":
			offer = {"match": int(packet.get("match", 0)), "mode": str(packet.get("mode", "")), "name": str(packet.get("name", "")), "level": int(packet.get("level", 1)), "until": Time.get_ticks_msec() + int(packet.get("seconds", 20)) * 1000}
			_become(State.FOUND)
		"off":
			if packet.get("again") == true: _become(State.QUEUED)
			else:
				_queue_again = {}
				_become(State.IDLE)
				if packet.has("match"): failed.emit("The match was not accepted.")
		"go":
			_unconfirmed = {}
			_queue_again = {}
			_become(State.IDLE)
			if ELRelayPeer.clean_code(str(packet.get("room", ""))) == str(packet.get("room", "")) and packet.get("role") in ["host", "guest"] and MODES.has(packet.get("mode")):
				match_ready.emit({"match": int(packet.get("match", 0)), "mode": packet.mode, "room": packet.room, "role": packet.role, "name": str(packet.get("name", ""))})
		"table":
			_unconfirmed = {}
			_queue_again = {}
			_become(State.IDLE)
			if packet.get("names") is Array and packet.names.size() in ELTableDraft.SEATS: table_ready.emit(packet)
		"bracket": table_moved.emit(packet)
		"closed": table_closed.emit(int(packet.get("table", 0)))
		"rated":
			_unconfirmed = {}
			rating_changed.emit(str(packet.get("kind", "")), int(packet.get("before", 0)), int(packet.get("after", 0)))
		"void":
			var played: bool = _unconfirmed.get(int(packet.get("match", 0))) != 2
			_unconfirmed = {}
			match_void.emit(played)
		"top":
			if packet.get("rows") is Array: ranking_received.emit(str(packet.get("kind", "")), packet.rows)
		"error":
			var code := str(packet.get("code", ""))
			if code in ["version", "elsewhere"]: close()
			# Not queued after all.
			elif code == "busy" and state == State.IDLE and searching():
				_queue_again = {}
				state_changed.emit()
			failed.emit(ERRORS.get(code, "The server of rated games refused this."))

## The account's nickname as last known here, or one still to be registered
## (`waits`), as the server could not be asked.
static func own_name() -> String: return _saved("name")

static func name_waits() -> bool: return not _saved("name_waits").is_empty()

static func keep_name(value: String, waits := false) -> void:
	_save("name", value)
	_save("name_waits", "1" if waits else "")

## This player's key, for what else belongs to the account; made when asked.
static func own_key(make := false) -> String:
	var key := _saved("key")
	if valid_key(key): return key
	if not make: return ""
	key = Crypto.new().generate_random_bytes(32).hex_encode()
	_save("key", key)
	return key

func register(name: String) -> void:
	if _key.is_empty(): _key = own_key(true)
	send({"t": "register", "v": VERSION, "key": _key, "name": name.strip_edges()})

## Deletes the nickname and its ratings on the server.
func forget() -> void:
	send({"t": "forget"})

## `rules` is what both games must have in common.
func find_opponent(wanted: String, rules: String) -> void:
	if state != State.IDLE or not MODES.has(wanted): return
	mode = wanted
	_queue_again = {"mode": wanted, "rules": rules}
	send({"t": "queue", "mode": wanted, "rules": rules})

## Whether an opponent is looked for, also while the line is down: the search
## then goes on by itself once it is back.
func searching() -> bool:
	return state == State.QUEUED or (not _queue_again.is_empty() and state in [State.OFFLINE, State.CONNECTING, State.IDLE])

func stop_looking() -> void:
	if not searching(): return
	_queue_again = {}
	if state in [State.IDLE, State.QUEUED]: send({"t": "leave"})
	if state == State.QUEUED: _become(State.IDLE)
	else: state_changed.emit()

func answer(yes: bool) -> void:
	if state != State.FOUND: return
	send({"t": "accept" if yes else "decline", "match": offer.get("match", 0)})
	if yes: _become(State.ACCEPTED)
	else:
		_queue_again = {}
		_become(State.IDLE)

## 1 won, 0 drawn, -1 lost, 2 not played.
func report(match_id: int, result: int) -> void:
	_unconfirmed[match_id] = result
	if state in [State.OFFLINE, State.CONNECTING, State.NEW] or not send({"t": "report", "match": match_id, "result": result}): connect_up()

func leave_table(id: int, started: bool) -> void:
	_say({"t": "quit" if started else "abort", "table": id})

func _say(packet: Dictionary) -> void:
	if state in [State.OFFLINE, State.CONNECTING, State.NEW] or not send(packet):
		_owed.append(packet)
		connect_up()

func ask_ranking(kind: String, name := "") -> void:
	send({"t": "find" if not name.is_empty() else "top", "kind": kind, "name": name})

## The ratings kept for a game, and what can be queued for in it. The first
## game's duels have a rating of their own; the original had none.
static func kinds(data: ELProfile) -> Array[String]:
	if data.id == "el1": return ["first_duel"]
	return ["duel", "sealed", "table"]

static func modes(data: ELProfile) -> Array[String]:
	if data.id == "el1": return ["first_duel"]
	return ["duel", "same", "separate", "table"]

static func rules_of(data: ELProfile) -> String:
	return "%d/%s" % [ELNetworkDuel.VERSION, ELNetworkDuel.rules_id(data)]
