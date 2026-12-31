class_name ELNetworkStrategy
extends RefCounted
## The strategic game's connection: one authoritative host and up to seven
## guests, one for each castle of the map. They meet in a room, where everyone
## chooses a castle and agrees to the match, and the host starts it. Map state
## and battle messages use separate reliable channels.
##
## A guest who leaves, falls silent or sends nonsense is replaced by the
## computer; only the host's own departure ends the match for everybody.
signal message(text: String)
## The room changed: somebody came, left, moved to another castle or agreed.
signal roster_changed
signal chat_received(seat: int, text: String)
signal started(setup: Dictionary)
signal plan_received(player: int, day: int, plan: Array)
signal command_received(player: int, day: int, request: int, command: Array)
signal command_replied(day: int, request: int, accepted: bool, error: String)
signal readiness_changed(player: int, day: int, ready: bool)
signal clock_event(player: int, kind: String, day: int)
signal snapshot_received(day: int, document: Dictionary)
signal battle_received(player: int, battle_id: int, payload: Array)
## A remark in a battle. At the host `side` is -1, as `player` says whose it is.
signal emote_received(player: int, battle_id: int, side: int, id: String)
signal closed(reason: String)
## `voluntary`: the guest left; otherwise the connection was lost.
signal guest_departed(player: int, voluntary: bool)

const PORT := 27186
const DISCOVERY_PORT := 27187
# v13: a room with a seat for every castle, and several guests.
const VERSION := 13
const MAX_TURN_SECONDS := 3600
const EDITION := "el1"
const PROTOCOL := "DemiurgesStrategy"
const CONTROL := 1
const BATTLE := 2
const MAX_CONTROL := 16 * 1024
const MAX_SNAPSHOT := 4 * 1024 * 1024
const SNAPSHOT_MARKER := 0x53
## Marker followed by four little-endian u32 values: revision, day, size of the
## shared world unpacked, and size of the commander's own part before it.
const SNAPSHOT_HEADER := 17
const MAX_DAY := 0x7fffffff
const MAX_SEED := 0xffffffff
const MAX_SEATS := 8
const MAX_CHAT := 200
const CONNECT_TIMEOUT := 15000
## Building a large world on a guest can take minutes. Keep polling while
## it works. The normal connection deadline resumes after verification.
const GENERATION_TIMEOUT := 600000
const STARTUP_TRANSPORT_TIMEOUT := 60000
## A refused guest reads why before the connection closes.
const FAREWELL_MSEC := 1000
const PACKETS_PER_POLL := 32
const MAX_QUEUED := 128
const MAX_REQUESTS := 16
const MAX_COMMAND_FIELDS := 32
const MAX_COMMAND_KIND := 48
const MAX_COMMAND_TEXT := 96
const MAX_COMMAND_ERROR := 256
## Said by a guest once the match runs, when nothing said is shown any more: its
## version knows emotes. A host that knows them too answers with who else does;
## nobody else is ever sent any, as other versions would refuse the message.
## No player can type it: chat goes out without control characters.
const EMOTES := "\u0001emotes"
const VISIT_ORDERS := ["visit_buy_runes", "visit_buy_spells", "visit_close"]
const REJECTIONS := {
	"version": "Use the same Demiurges version and Etherlords I edition, with the same Etherlords II card balance option.",
	"map": "The installed original strategic map differs from the host.",
	"random": "The random map differs from the host. Check the game data and generator version.",
	"full": "Every castle of this match is taken.",
	"started": "This match has already started.",
	"kicked": "The host removed you from the match.",
}

enum State { CLOSED, WAIT_SETUP, BUILDING, ROOM, LIVE, REJECTED }
enum Stage { HELLO, MAP, SEATED, REFUSED }
enum Departure { NONE, LEFT, LOST }
## What the match does about a guest who is gone: the computer takes over now,
## later (the map is busy), or the match is over.
enum Takeover { NOW, LATER, END }

## The host's record of one guest.
class Guest:
	var peer := 0
	var stage := Stage.HELLO
	var seat := 0
	var name := ""
	var agreed := false
	var ready := false
	var revision := 0
	var request_sequence := 0
	## Request ID to the day it was made, until it is answered.
	var pending: Dictionary[int, int] = {}
	var deadline := 0
	var transport_until := 0
	var departure := Departure.NONE
	var connected := true
	var emotes := false

var is_host := false
var live := false
var local_authority := false
## Host: func(player: int) -> Takeover, asked about a guest who is gone.
var can_replace_guest: Callable
var local_player := 0
var host_player := 0
## The human commanders of a running match, the host's first. Those taken over
## by the computer stay listed here and in `computers`.
var players: Array[int] = []
var computers: Array[int] = []
## The castles people may take, the host's first.
var seats: Array[int] = []
## The room: {seat, name, agreed, host} for everyone in it.
var roster: Array[Dictionary] = []
## The host may not move: a saved match belongs to its commander.
var seat_fixed := false
var player_name := ""
var current_day := 1
var snapshot_revision := 0
var _profile: ELProfile
var _peer: MultiplayerPeer
## A room code: play through the online relay instead of a direct address.
var relay_room := ""
var _state := State.CLOSED
var _guests: Dictionary[int, Guest] = {}
var _setup: Dictionary = {}
## The verified map while the room is open. The host starts this exact world.
var generated_map: ELAdventureMap
var _bounds := Vector2i.ZERO
## Commanders who ended this day; irrevocable until the host starts the next.
var _ready: Array[int] = []
var _request_sequence := 0
var _pending_commands: Dictionary[int, int] = {}
var _hello_sent := false
var _early_battle: Array[Array] = []
## Guest: the commanders whose players' versions know emotes.
var _emoters: Array[int] = []
var _deadline := 0
var _startup_transport_until := 0
var _failure := ""
var _rejection := ""
var _host_gone := false
var _discovery: ELNetworkDiscovery

## `open_seats`: the castles people may take, the host's first.
func host(profile: ELProfile, map_id: String, port: int, open_seats: Array[int], difficulty: int, seed: int, day := 1, turn_seconds := 0, combat_seconds := 0, advertise := false, generated: ELAdventureMap = null) -> Error:
	if _peer != null or live: return ERR_ALREADY_IN_USE
	if (not _valid_profile(profile, port) or not _valid_map_id(map_id)
		or difficulty < 0 or difficulty > 4 or seed < 0 or seed > MAX_SEED or day < 1 or day > MAX_DAY
		or turn_seconds < 0 or turn_seconds > MAX_TURN_SECONDS or combat_seconds < 0 or combat_seconds > MAX_TURN_SECONDS):
		return ERR_INVALID_PARAMETER
	var map := generated
	var map_hash := ""
	if generated != null:
		var config := random_config(generated.get_meta("random_map", {}))
		if config.is_empty() or generated.profile != profile or generated.id != map_id or ELFirstRandomMap.id_for_config(config) != map_id:
			return ERR_INVALID_PARAMETER
		map_hash = ELFirstRandomMap.network_hash(map)
	else:
		map = ELAdventureMap.new()
		if ELFirstRandomMap.is_random_id(map_id) or not map.load_map(profile, map_id): return ERR_INVALID_PARAMETER
		map_hash = _map_hash(profile, map_id)
	if not _valid_players(map, open_seats): return ERR_INVALID_PARAMETER
	if not _valid_hash(map_hash): return ERR_INVALID_DATA
	var peer: MultiplayerPeer
	var result: Error
	if not relay_room.is_empty():
		peer = ELRelayPeer.new()
		result = (peer as ELRelayPeer).host_room(relay_room, open_seats.size() - 1)
	else:
		peer = ENetMultiplayerPeer.new()
		result = (peer as ENetMultiplayerPeer).create_server(port, open_seats.size() - 1, BATTLE)
	if result != OK: return result
	_open(profile, peer, true, State.ROOM)
	generated_map = generated
	_bounds = Vector2i(map.width, map.height)
	seats = open_seats.duplicate()
	local_player = seats[0]
	host_player = local_player
	_setup = {"map": map_id, "map_hash": map_hash, "difficulty": difficulty, "seed": seed, "day": day,
		"turn_seconds": turn_seconds, "combat_seconds": combat_seconds}
	var status := "Room code: %s. Waiting for a strategic player." % relay_room if not relay_room.is_empty() else "Waiting for a strategic player on UDP port %d." % port
	if advertise and relay_room.is_empty():
		_discovery = ELNetworkDiscovery.new(DISCOVERY_PORT, PROTOCOL)
		if _discovery.listen(VERSION, EDITION, port, map_id, day) != OK:
			_stop_discovery()
			status += " " + ELRemakeText.t("LAN discovery unavailable. You can join by address.", profile)
	_refresh_roster()
	message.emit(status)
	return OK

func join(profile: ELProfile, address: String, port: int) -> Error:
	if _peer != null or live: return ERR_ALREADY_IN_USE
	if not _valid_profile(profile, port): return ERR_INVALID_PARAMETER
	var peer: MultiplayerPeer
	var result: Error
	if not relay_room.is_empty():
		if ELRelayPeer.clean_code(relay_room) != relay_room: return ERR_INVALID_PARAMETER
		peer = ELRelayPeer.new()
		result = (peer as ELRelayPeer).join_room(relay_room)
	else:
		if address.is_empty() or address.length() > 253 or address != address.strip_edges(): return ERR_INVALID_PARAMETER
		peer = ENetMultiplayerPeer.new()
		result = (peer as ENetMultiplayerPeer).create_client(address, port, BATTLE)
	if result != OK: return result
	_open(profile, peer, false, State.WAIT_SETUP)
	_deadline = Time.get_ticks_msec() + CONNECT_TIMEOUT
	message.emit("Connecting to the strategic host…")
	return OK

func _open(profile: ELProfile, peer: MultiplayerPeer, host_side: bool, state: State) -> void:
	_profile = profile
	_peer = peer
	is_host = host_side
	_state = state
	_peer.transfer_mode = MultiplayerPeer.TRANSFER_MODE_RELIABLE
	_peer.peer_connected.connect(_connected)
	_peer.peer_disconnected.connect(_disconnected)

func _connected(id: int) -> void:
	# The first map builds synchronously on each peer. It can suspend ENet
	# polling while the other peer already has a live connection.
	_transport_timeout(id, STARTUP_TRANSPORT_TIMEOUT, STARTUP_TRANSPORT_TIMEOUT)
	if not is_host: return
	var guest := Guest.new()
	guest.peer = id
	guest.deadline = Time.get_ticks_msec() + CONNECT_TIMEOUT
	_guests[id] = guest
	if _state != State.ROOM: _reject(guest, "started")

func _transport_timeout(id: int, least: int, most: int) -> void:
	var transport := (_peer as ENetMultiplayerPeer).get_peer(id) if _peer is ENetMultiplayerPeer else null
	if transport != null: transport.set_timeout(32, least, most)

func _disconnected(id: int) -> void:
	if not is_host:
		if id == MultiplayerPeer.TARGET_PEER_SERVER: _host_gone = true
	elif _guests.has(id):
		_guests[id].connected = false
		_drop(_guests[id])

# --- The room -------------------------------------------------------------
func in_room() -> bool:
	return _state == State.ROOM

func waiting_for_map() -> bool:
	if generated_map == null or not in_room(): return false
	for guest: Guest in _guests.values():
		if guest.stage == Stage.MAP and guest.departure == Departure.NONE: return true
	return false

func seat_of(peer_seat: int) -> Dictionary:
	for row: Dictionary in roster:
		if row.seat == peer_seat: return row
	return {}

## The name a commander goes by, or "" when the player gave none.
func name_of(player: int) -> String:
	return String(seat_of(player).get("name", ""))

func _seated() -> Array[Guest]:
	var found: Array[Guest] = []
	for guest: Guest in _guests.values():
		if guest.stage == Stage.SEATED and guest.departure == Departure.NONE: found.append(guest)
	found.sort_custom(func(a: Guest, b: Guest): return seats.find(a.seat) < seats.find(b.seat))
	return found

func _guest_at(seat: int) -> Guest:
	for guest: Guest in _guests.values():
		if guest.stage == Stage.SEATED and guest.seat == seat: return guest
	return null

## Commanders played by a connected guest (the host's list).
func guest_players() -> Array[int]:
	var found: Array[int] = []
	for guest: Guest in _seated(): found.append(guest.seat)
	return found

func _free_seat() -> int:
	for seat: int in seats:
		if seat != local_player and _guest_at(seat) == null: return seat
	return 0

func _refresh_roster() -> void:
	roster = [{"seat": local_player, "name": player_name, "agreed": true, "host": true}]
	for guest: Guest in _seated(): roster.append({"seat": guest.seat, "name": guest.name, "agreed": guest.agreed, "host": false})
	if not live:
		var rows := roster.map(func(row: Dictionary): return [row.seat, row.name, row.agreed, row.host])
		for guest: Guest in _seated(): _send_to(guest, ["roster", guest.seat, rows])
	roster_changed.emit()

## Takes another free castle. Whoever moves has to agree again.
func take_seat(seat: int) -> bool:
	if _state != State.ROOM or seat == local_player or not seats.has(seat) or not seat_of(seat).is_empty(): return false
	if not is_host: return _send(["seat", seat])
	if seat_fixed: return false
	seats.erase(seat)
	seats.push_front(seat)
	local_player = seat
	host_player = seat
	for guest: Guest in _seated(): guest.agreed = false
	_refresh_roster()
	return true

func agree(on: bool) -> bool:
	if _state != State.ROOM or is_host: return false
	if ELFirstRandomMap.is_random_id(_setup.map):
		return _send(["agree", on, host_player, local_player])
	return _send(["agree", on])

func rename(value: String) -> void:
	player_name = ELRoundTable.clean_name(value)
	if is_host and _state == State.ROOM: _refresh_roster()

func say(text: String) -> bool:
	text = clean_chat(text)
	if text.is_empty() or _state != State.ROOM: return false
	if not is_host: return _send(["say", text])
	_tell(local_player, text)
	return true

static func clean_chat(text: String) -> String:
	return ELNetworkDuel._clean_chat(text.left(MAX_CHAT * 2)).left(MAX_CHAT).strip_edges()

func _tell(seat: int, text: String) -> void:
	_broadcast(["chat", seat, text])
	chat_received.emit(seat, text)

func kick(seat: int) -> void:
	var guest := _guest_at(seat)
	if not is_host or _state != State.ROOM or guest == null: return
	_reject(guest, "kicked")
	_refresh_roster()

func can_begin() -> bool:
	# A guest building the map has no seat yet, so _seated cannot count them.
	if not is_host or _state != State.ROOM or waiting_for_map(): return false
	var joined := _seated()
	return not joined.is_empty() and joined.all(func(guest: Guest): return guest.agreed)

## Starts the match with the people in the room. `takeover` lists commanders
## of a saved match that the computer leads from now on.
func begin(saved_players: Array[int] = []) -> bool:
	if not can_begin(): return false
	_stop_discovery()
	_peer.refuse_new_connections = true
	for guest: Guest in _guests.values():
		if guest.stage in [Stage.HELLO, Stage.MAP]: _reject(guest, "started")
	var people: Array[int] = [local_player]
	people.append_array(guest_players())
	players = saved_players.duplicate() if not saved_players.is_empty() else people
	computers.assign(players.filter(func(player: int): return not people.has(player)))
	_setup.players = players.duplicate()
	_setup.computers = computers.duplicate()
	for guest: Guest in _seated():
		guest.transport_until = Time.get_ticks_msec() + STARTUP_TRANSPORT_TIMEOUT
		_transport_timeout(guest.peer, STARTUP_TRANSPORT_TIMEOUT, STARTUP_TRANSPORT_TIMEOUT)
	_broadcast(["start", players, computers])
	_start()
	return true

func _start() -> void:
	_deadline = 0
	_startup_transport_until = Time.get_ticks_msec() + STARTUP_TRANSPORT_TIMEOUT
	_state = State.LIVE
	current_day = _setup.day
	live = true
	if not is_host: _send(["say", EMOTES])
	started.emit(_setup.duplicate(true))
	generated_map = null
	while live and _failure.is_empty() and not _early_battle.is_empty():
		var packet: Array = _early_battle.pop_front()
		battle_received.emit(host_player, int(packet[1]), packet[2])

# --- Polling --------------------------------------------------------------
func poll() -> void:
	if _peer == null: return
	var peer := _peer
	peer.poll()
	if peer != _peer: return
	# A room without a free castle is not offered to the network.
	if _discovery != null and _free_seat() != 0: _discovery.poll()
	if is_host: _poll_host(peer)
	else: _poll_guest(peer)
	if peer != _peer or _failure.is_empty(): return
	var reason := _failure
	close()
	closed.emit(reason)

func _lost_connection(peer: MultiplayerPeer) -> void:
	var reason: String = (peer as ELRelayPeer).close_reason if peer is ELRelayPeer else ""
	_failure = reason if not reason.is_empty() else "The strategic connection closed."

func _poll_guest(peer: MultiplayerPeer) -> void:
	var connection := peer.get_connection_status()
	var now := Time.get_ticks_msec()
	if not _host_gone and connection == MultiplayerPeer.CONNECTION_CONNECTED and _startup_transport_until > 0 and now >= _startup_transport_until:
		_startup_transport_until = 0
		_transport_timeout(MultiplayerPeer.TARGET_PEER_SERVER, 5000, CONNECT_TIMEOUT)
	if _state == State.WAIT_SETUP and not _hello_sent and connection == MultiplayerPeer.CONNECTION_CONNECTED:
		_hello_sent = _send(["hello", PROTOCOL, VERSION, _rules_id()])
	if peer.get_available_packet_count() > MAX_QUEUED: _invalid()
	for index in mini(PACKETS_PER_POLL, peer.get_available_packet_count()):
		if not _failure.is_empty(): break
		var sender := peer.get_packet_peer()
		var channel := peer.get_packet_channel()
		var mode := peer.get_packet_mode()
		var bytes := peer.get_packet()
		if sender != MultiplayerPeer.TARGET_PEER_SERVER or mode != MultiplayerPeer.TRANSFER_MODE_RELIABLE or channel not in [CONTROL, BATTLE]:
			_invalid()
			break
		_receive_from_host(bytes, channel)
		if peer != _peer: return
	if not _failure.is_empty(): return
	if _host_gone or connection == MultiplayerPeer.CONNECTION_DISCONNECTED:
		if not _rejection.is_empty(): _failure = _rejection
		elif _host_gone and peer is ENetMultiplayerPeer: _failure = "The host disconnected."
		else: _lost_connection(peer)
	elif _deadline > 0 and now >= _deadline:
		_failure = _rejection if not _rejection.is_empty() else "The host did not finish connecting."

func _poll_host(peer: MultiplayerPeer) -> void:
	var now := Time.get_ticks_msec()
	if peer.get_available_packet_count() > MAX_QUEUED * maxi(1, _guests.size()): _drop_flood(peer)
	for index in mini(PACKETS_PER_POLL * maxi(1, _guests.size()), peer.get_available_packet_count()):
		var sender := peer.get_packet_peer()
		var channel := peer.get_packet_channel()
		var mode := peer.get_packet_mode()
		var bytes := peer.get_packet()
		var guest: Guest = _guests.get(sender)
		# What a guest sent before it was dropped may still be queued.
		if guest == null or guest.stage == Stage.REFUSED or guest.departure == Departure.LEFT: continue
		if mode != MultiplayerPeer.TRANSFER_MODE_RELIABLE or channel not in [CONTROL, BATTLE]: _drop(guest)
		else: _receive_from_guest(guest, bytes, channel)
		if peer != _peer or not _failure.is_empty(): return
	if peer.get_connection_status() == MultiplayerPeer.CONNECTION_DISCONNECTED:
		_lost_connection(peer)
		return
	for guest: Guest in _guests.values():
		if guest.departure != Departure.NONE: _settle_departure(guest)
		elif guest.deadline > 0 and now >= guest.deadline:
			_forget(guest)
			if guest.stage != Stage.REFUSED: message.emit("The other player did not finish connecting.")
		elif guest.transport_until > 0 and now >= guest.transport_until:
			guest.transport_until = 0
			_transport_timeout(guest.peer, 5000, CONNECT_TIMEOUT)
		if peer != _peer or not _failure.is_empty(): return

## Too much is waiting: whoever sent the most of it goes.
func _drop_flood(peer: MultiplayerPeer) -> void:
	var sent := {}
	while peer.get_available_packet_count() > 0:
		var sender := peer.get_packet_peer()
		peer.get_packet()
		sent[sender] = int(sent.get(sender, 0)) + 1
	# The others' packets went with it, so nobody can go on in step.
	for sender: int in sent:
		if _guests.has(sender): _drop(_guests[sender])

func _forget(guest: Guest) -> void:
	_guests.erase(guest.peer)
	if guest.connected and _peer != null and _peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED: _peer.disconnect_peer(guest.peer)
	if guest.stage == Stage.MAP and generated_map != null and in_room(): roster_changed.emit()

## A guest who broke the rules of the connection leaves the match.
func _drop(guest: Guest) -> void:
	if guest.departure == Departure.NONE: guest.departure = Departure.LOST

## The match can go on without this commander's player: see Takeover.
func drop_player(player: int) -> void:
	var guest := _guest_at(player)
	if is_host and guest != null: _drop(guest)

func _settle_departure(guest: Guest) -> void:
	if not live or guest.stage != Stage.SEATED:
		var was_seated := guest.stage == Stage.SEATED
		_forget(guest)
		if was_seated:
			message.emit("A player left the room.")
			_refresh_roster()
		return
	var answer: Takeover = can_replace_guest.call(guest.seat) if can_replace_guest.is_valid() else Takeover.END
	if answer == Takeover.LATER: return
	var voluntary := guest.departure == Departure.LEFT
	if answer == Takeover.END:
		_failure = "The other player left the strategic game." if voluntary else "The other player disconnected."
		return
	_forget(guest)
	_ready.erase(guest.seat)
	if not computers.has(guest.seat): computers.append(guest.seat)
	_broadcast(["departed", guest.seat, voluntary])
	if not _guests.values().any(func(other: Guest): return other.stage == Stage.SEATED):
		# The host plays on alone, with nobody left to wait for.
		_peer.close()
		_peer = null
		_guests.clear()
		local_authority = true
	guest_departed.emit(guest.seat, voluntary)

# --- Receiving ------------------------------------------------------------
func _packet(bytes: PackedByteArray) -> Array:
	if bytes.is_empty() or bytes.size() > MAX_CONTROL: return []
	var packet: Variant = JSON.parse_string(bytes.get_string_from_utf8())
	return packet if packet is Array and not packet.is_empty() and packet[0] is String else []

func _receive_from_guest(guest: Guest, bytes: PackedByteArray, channel: int) -> void:
	var packet := _packet(bytes)
	var good := false
	if packet.is_empty(): pass
	elif channel == BATTLE: good = guest.stage == Stage.SEATED and _receive_battle(guest.seat, packet)
	else:
		match packet[0]:
			"hello": good = _receive_hello(guest, packet)
			"map": good = _receive_map(guest, packet)
			"reject":
				# The guest could not verify the map.
				good = guest.stage == Stage.MAP and packet == ["reject", "map"]
				if good:
					_forget(guest)
					message.emit(REJECTIONS.random if generated_map != null else REJECTIONS.map)
			"leave":
				good = packet.size() == 1
				if good: guest.departure = Departure.LEFT
			"seat": good = _receive_seat(guest, packet)
			"agree": good = _receive_agree(guest, packet)
			"say": good = _receive_say(guest, packet)
			"plan": good = _receive_plan(guest, packet)
			"command": good = _receive_command(guest, packet)
			"day_ready": good = _receive_guest_ready(guest, packet)
			"emote": good = guest.stage == Stage.SEATED and _receive_guest_emote(guest, packet)
			"clock_open": good = guest.stage == Stage.SEATED and _receive_clock(guest.seat, packet)
	if not good: _drop(guest)

func _receive_from_host(bytes: PackedByteArray, channel: int) -> void:
	if _state == State.REJECTED: return
	if not bytes.is_empty() and bytes[0] == SNAPSHOT_MARKER and channel == CONTROL:
		_receive_snapshot(bytes)
		return
	var packet := _packet(bytes)
	var good := false
	if packet.is_empty(): pass
	elif channel == BATTLE: good = _receive_battle(host_player, packet)
	else:
		match packet[0]:
			"setup": good = _receive_setup(packet)
			"roster": good = _receive_roster(packet)
			"start": good = _receive_start(packet)
			"chat": good = _receive_chat(packet)
			"command_reply": good = _receive_command_reply(packet)
			"day_ready": good = _receive_day_ready(packet)
			"departed": good = _receive_departed(packet)
			"emoters":
				_emoters = _seat_list(packet[1]) if packet.size() > 1 else [] as Array[int]
				good = true
			"emote": good = _receive_emote(packet)
			"clock_start", "clock_expire": good = _receive_clock(host_player, packet)
			"reject":
				good = not live and packet.size() == 2 and packet[1] is String and REJECTIONS.has(packet[1])
				if good: _failure = REJECTIONS[packet[1]]
			"leave":
				good = packet.size() == 1
				if good: _failure = "The host left the strategic game." if live else "The host closed the room."
	if not good: _invalid()

func _receive_hello(guest: Guest, packet: Array) -> bool:
	if guest.stage != Stage.HELLO or packet.size() != 4: return false
	if not _compatible(packet, _rules_id()):
		_reject(guest, "version")
		return true
	guest.stage = Stage.MAP
	# Keep the original setup packet for installed maps. For random maps,
	# send the complete versioned recipe in place of the file name. Earlier
	# clients see incompatible rules before attempting to open a file.
	var source: Variant = _setup.map
	if generated_map != null:
		guest.deadline = Time.get_ticks_msec() + GENERATION_TIMEOUT
		source = generated_map.get_meta("random_map")
		roster_changed.emit()
	return _send_to(guest, ["setup", PROTOCOL, VERSION, _rules_id(generated_map != null), source, _setup.map_hash, seats, _setup.difficulty,
		_setup.seed, _setup.day, _setup.turn_seconds, _setup.combat_seconds])

func _receive_setup(packet: Array) -> bool:
	if _state != State.WAIT_SETUP or not _hello_sent or _setup.has("map") or packet.size() != 12: return false
	var generated := packet[4] is Dictionary
	if not _compatible(packet, _rules_id(generated)):
		_failure = REJECTIONS.version
		return true
	if (not _valid_hash(packet[5]) or not ELLuaSave._integer(packet[7], 0, 4)
		or not ELLuaSave._integer(packet[8], 0, MAX_SEED) or not ELLuaSave._integer(packet[9], 1, MAX_DAY)
		or not ELLuaSave._integer(packet[10], 0, MAX_TURN_SECONDS) or not ELLuaSave._integer(packet[11], 0, MAX_TURN_SECONDS)):
		return false
	var offered := _seat_list(packet[6])
	if offered.size() < 2: return false
	if generated:
		var config := random_config(packet[4])
		if config.is_empty() or offered.max() > config.players:
			_reject_map(REJECTIONS.random)
			return true
		_state = State.BUILDING
		_deadline = Time.get_ticks_msec() + GENERATION_TIMEOUT
		message.emit("Generating and checking routes…")
		_generate_setup(packet, offered, config)
		return true
	if not _valid_map_id(packet[4]) or ELFirstRandomMap.is_random_id(packet[4]): return false
	var map := ELAdventureMap.new()
	if _map_hash(_profile, packet[4]) != packet[5] or not map.load_map(_profile, packet[4]) or not _valid_players(map, offered):
		_reject_map(REJECTIONS.map)
		return true
	return _accept_map(map, packet, offered)

## The same strict recipe used for checkpoints. Restored story missions use
## a separate set of rules and cannot be selected as random skirmishes.
static func random_config(value: Variant) -> Dictionary:
	var payload := ELAdventureSave.new()._random_map_payload(value)
	return {} if payload.is_empty() or payload.config.has("scenario") else payload.config

func _generate_setup(packet: Array, offered: Array[int], config: Dictionary) -> void:
	var peer := _peer
	var current := func() -> bool: return peer == _peer and _state == State.BUILDING
	var generator := ELFirstRandomMap.new()
	var map := await generator.generate_async(_profile, config, current)
	if not current.call(): return
	if map == null or ELFirstRandomMap.network_hash(map) != packet[5] or not _valid_players(map, offered):
		_reject_map(REJECTIONS.random)
		return
	generated_map = map
	_state = State.WAIT_SETUP
	_deadline = Time.get_ticks_msec() + CONNECT_TIMEOUT
	if not _accept_map(map, packet, offered): _invalid()

func _reject_map(reason: String) -> void:
	_send(["reject", "map"])
	_state = State.REJECTED
	_rejection = reason
	_deadline = Time.get_ticks_msec() + FAREWELL_MSEC

func _accept_map(map: ELAdventureMap, packet: Array, offered: Array[int]) -> bool:
	_bounds = Vector2i(map.width, map.height)
	seats = offered
	_setup = {"map": map.id, "map_hash": packet[5], "difficulty": int(packet[7]), "seed": int(packet[8]),
		"day": int(packet[9]), "turn_seconds": int(packet[10]), "combat_seconds": int(packet[11])}
	return _send(["map", _setup.map_hash, player_name])

func _receive_map(guest: Guest, packet: Array) -> bool:
	if guest.stage != Stage.MAP or packet.size() != 3 or not packet[1] is String or packet[1] != _setup.map_hash or not packet[2] is String: return false
	guest.name = ELRoundTable.clean_name(packet[2])
	guest.seat = _free_seat()
	if guest.seat == 0 or _state != State.ROOM:
		_reject(guest, "full" if _state == State.ROOM else "started")
		if generated_map != null and in_room(): roster_changed.emit()
		return true
	guest.stage = Stage.SEATED
	guest.deadline = 0
	message.emit("A player joined the room.")
	_refresh_roster()
	return true

func _receive_roster(packet: Array) -> bool:
	if live or not _setup.has("map") or packet.size() != 3 or not packet[2] is Array or packet[2].size() > MAX_SEATS: return false
	var rows: Array[Dictionary] = []
	var taken := {}
	for row: Variant in packet[2]:
		if (not row is Array or row.size() != 4 or not ELLuaSave._integer(row[0], 1, MAX_DAY) or not seats.has(int(row[0])) or taken.has(int(row[0]))
			or not row[1] is String or not row[2] is bool or not row[3] is bool): return false
		taken[int(row[0])] = true
		rows.append({"seat": int(row[0]), "name": ELRoundTable.clean_name(row[1]), "agreed": row[2], "host": row[3]})
	if not ELLuaSave._integer(packet[1], 1, MAX_DAY) or not taken.has(int(packet[1])) or rows.is_empty() or not rows[0].host: return false
	roster = rows
	local_player = int(packet[1])
	host_player = rows[0].seat
	_state = State.ROOM
	_deadline = 0
	roster_changed.emit()
	return true

func _receive_seat(guest: Guest, packet: Array) -> bool:
	if guest.stage != Stage.SEATED or packet.size() != 2 or not ELLuaSave._integer(packet[1], 1, MAX_DAY): return false
	var seat := int(packet[1])
	# Two people may reach for the same castle, or for one after the start.
	if _state != State.ROOM or not seats.has(seat) or seat == local_player or _guest_at(seat) != null: return true
	guest.seat = seat
	guest.agreed = false
	_refresh_roster()
	return true

func _receive_agree(guest: Guest, packet: Array) -> bool:
	if guest.stage != Stage.SEATED or packet.size() < 2 or not packet[1] is bool: return false
	if ELFirstRandomMap.is_random_id(_setup.map):
		# Either player may have moved before this reply arrived. Only a
		# positive agreement needs to match both castles the guest saw.
		var castles := _seat_list(packet.slice(2))
		if castles.size() != 2: return false
		if packet[1] and (castles[0] != host_player or castles[1] != guest.seat): return true
	elif packet.size() != 2: return false
	if _state == State.ROOM and guest.agreed != packet[1]:
		guest.agreed = packet[1]
		_refresh_roster()
	return true

func _receive_say(guest: Guest, packet: Array) -> bool:
	if guest.stage != Stage.SEATED or packet.size() != 2 or not packet[1] is String: return false
	var text := clean_chat(packet[1])
	if live and packet[1] == EMOTES and not guest.emotes: _hears_emotes(guest)
	# The match may have started while it was on its way.
	if not text.is_empty() and _state == State.ROOM: _tell(guest.seat, text)
	return true

func _receive_chat(packet: Array) -> bool:
	if packet.size() != 3 or not ELLuaSave._integer(packet[1], 1, MAX_DAY) or not packet[2] is String: return false
	var text := clean_chat(packet[2])
	if not text.is_empty(): chat_received.emit(int(packet[1]), text)
	return true

func _receive_start(packet: Array) -> bool:
	if _state != State.ROOM or live or packet.size() != 3: return false
	var people := _seat_list(packet[1])
	var taken_over := _seat_list(packet[2])
	if people.size() < 2 or people[0] != host_player or not people.has(local_player) or taken_over.has(local_player): return false
	for player: int in taken_over:
		if not people.has(player): return false
	players = people
	computers = taken_over
	_setup.players = players.duplicate()
	_setup.computers = computers.duplicate()
	_start()
	return true

## Distinct commander numbers, or nothing.
static func _seat_list(value: Variant) -> Array[int]:
	var list: Array[int] = []
	if not value is Array or value.size() > MAX_SEATS: return list
	for seat: Variant in value:
		if not ELLuaSave._integer(seat, 1, MAX_DAY) or list.has(int(seat)): return [] as Array[int]
		list.append(int(seat))
	return list

func _reject(guest: Guest, code: String) -> void:
	_send_to(guest, ["reject", code])
	guest.stage = Stage.REFUSED
	guest.deadline = Time.get_ticks_msec() + FAREWELL_MSEC

func _receive_departed(packet: Array) -> bool:
	if not live or packet.size() != 3 or not ELLuaSave._integer(packet[1], 1, MAX_DAY) or not packet[2] is bool: return false
	var player := int(packet[1])
	if not players.has(player) or player in [local_player, host_player] or computers.has(player): return false
	computers.append(player)
	_ready.erase(player)
	guest_departed.emit(player, packet[2])
	return true

# --- Orders ---------------------------------------------------------------
func submit_plan(day: int, plan: Array) -> bool:
	if not live or day != current_day or is_ready(local_player) or not _valid_plan(plan): return false
	if is_host:
		plan_received.emit(local_player, day, _normalized_plan(plan))
		return live and _failure.is_empty()
	return _send(["plan", day, plan])

func _receive_plan(guest: Guest, packet: Array) -> bool:
	if not live or guest.stage != Stage.SEATED or guest.ready or packet.size() != 3 or not ELLuaSave._integer(packet[1], current_day, current_day) or not _valid_plan(packet[2]):
		return false
	plan_received.emit(guest.seat, current_day, _normalized_plan(packet[2]))
	return true

## The guest sends consecutive request IDs for this connection.
func submit_command(day: int, request: int, command: Array) -> bool:
	if (not live or is_host or day != current_day or not _next_request(request, _request_sequence, _pending_commands) or not _valid_command(command)
		or (is_ready(local_player) and command[0] not in VISIT_ORDERS)):
		return false
	if not _send(["command", day, request, command]): return false
	_request_sequence = request
	_pending_commands[request] = day
	return true

func _receive_command(guest: Guest, packet: Array) -> bool:
	if (not live or guest.stage != Stage.SEATED or packet.size() != 4
		or not ELLuaSave._integer(packet[1], current_day, current_day)
		or not _next_request(packet[2], guest.request_sequence, guest.pending) or not _valid_command(packet[3])
		or (guest.ready and packet[3][0] not in VISIT_ORDERS)):
		return false
	var request := int(packet[2])
	var command: Array = packet[3]
	for index in range(1, command.size()):
		if command[index] is float: command[index] = int(command[index])
	guest.request_sequence = request
	guest.pending[request] = current_day
	command_received.emit(guest.seat, current_day, request, command)
	return true

static func _next_request(request: Variant, sequence: int, pending: Dictionary) -> bool:
	var expected := sequence + 1
	return expected <= MAX_DAY and pending.size() < MAX_REQUESTS and ELLuaSave._integer(request, expected, expected)

## The authority responds to a guest request after applying the game rules.
func reply_command(player: int, day: int, request: int, accepted: bool, error: String) -> bool:
	var guest := _guest_at(player)
	if not live or not is_host or guest == null or day < 1 or guest.pending.get(request, 0) != day or not _valid_command_reply(accepted, error):
		return false
	guest.pending.erase(request)
	return _send_to(guest, ["command_reply", day, request, accepted, error])

func _receive_command_reply(packet: Array) -> bool:
	if (not live or packet.size() != 5
		or not ELLuaSave._integer(packet[1], 1, MAX_DAY) or not ELLuaSave._integer(packet[2], 1, MAX_DAY)
		or not _valid_command_reply(packet[3], packet[4])):
		return false
	var day := int(packet[1])
	var request := int(packet[2])
	if _pending_commands.get(request, 0) != day: return false
	_pending_commands.erase(request)
	command_replied.emit(day, request, packet[3], packet[4])
	return true

func can_checkpoint() -> bool:
	return live and is_host and _guests.values().all(func(guest: Guest): return guest.pending.is_empty() and guest.departure == Departure.NONE)

func is_ready(player: int) -> bool:
	return _ready.has(player)

## Commanders the night still waits for, as far as this side knows.
func unready_players() -> Array[int]:
	var waiting: Array[int] = []
	waiting.assign(players.filter(func(player: int): return not computers.has(player) and not _ready.has(player)))
	return waiting

## Readiness is irrevocable until the host starts the next day.
func set_ready(day: int, ready: bool) -> bool:
	if not live or day != current_day or not ready or is_ready(local_player): return false
	if is_host: _broadcast(["day_ready", day, local_player])
	elif not _send(["day_ready", day]): return false
	_ready.append(local_player)
	readiness_changed.emit(local_player, day, true)
	return live and _failure.is_empty()

func _receive_guest_ready(guest: Guest, packet: Array) -> bool:
	if not live or guest.stage != Stage.SEATED or guest.ready or packet.size() != 2 or not ELLuaSave._integer(packet[1], current_day, current_day): return false
	guest.ready = true
	_ready.append(guest.seat)
	for other: Guest in _seated():
		if other != guest: _send_to(other, ["day_ready", current_day, guest.seat])
	readiness_changed.emit(guest.seat, current_day, true)
	return true

func _receive_day_ready(packet: Array) -> bool:
	if not live or packet.size() != 3 or not ELLuaSave._integer(packet[1], current_day, current_day) or not ELLuaSave._integer(packet[2], 1, MAX_DAY): return false
	var player := int(packet[2])
	if player == local_player or not players.has(player) or _ready.has(player): return false
	_ready.append(player)
	readiness_changed.emit(player, current_day, true)
	return true

func send_leave() -> void:
	if live and not is_host and _send(["leave"]): _flush()

func open_local(map: ELAdventureMap, commanders: Array[int], day: int, taken_over: Array[int]) -> void:
	local_authority = true
	is_host = true
	live = true
	_state = State.LIVE
	players = commanders.duplicate()
	computers = taken_over.duplicate()
	local_player = players[0]
	host_player = local_player
	current_day = day
	_bounds = Vector2i(map.width, map.height)

## The host's own day moves on once every guest has the new one.
func advance_day(day: int) -> void:
	if is_host and day == current_day + 1: _apply_day(day)

func _apply_day(day: int) -> void:
	if day == current_day: return
	current_day = day
	_ready.clear()
	for guest: Guest in _guests.values(): guest.ready = false

## The host tells every guest; a guest tells the host.
func send_clock(kind: String, day: int) -> bool:
	if not live or _setup.turn_seconds <= 0 or day != current_day: return false
	if not is_host: return _send([kind, day])
	_broadcast([kind, day])
	return true

func _receive_clock(from: int, packet: Array) -> bool:
	if not live or _setup.turn_seconds <= 0 or packet.size() != 2 or not ELLuaSave._integer(packet[1], current_day, current_day): return false
	clock_event.emit(from, packet[0], current_day)
	return true

# --- Checkpoints ----------------------------------------------------------
## Sends the world as the host has it to the commanders in `own`, each with
## what is that commander's alone. The large shared part is packed once for
## all. False only when a document cannot be sent; poll() settles lost guests.
func publish_snapshot(day: int, world: Dictionary, own: Dictionary[int, Dictionary]) -> bool:
	if not live or not is_host or not _valid_snapshot_day(day) or world.is_empty() or not _plain(world, 32, true): return false
	var data := JSON.stringify(world, "", true, true).to_utf8_buffer()
	if data.size() > MAX_SNAPSHOT: return false
	var compressed := data.compress(FileAccess.COMPRESSION_ZSTD)
	for player: int in own:
		if not _plain(own[player], 16, true): return false
		var personal := JSON.stringify(own[player], "", true, true).to_utf8_buffer()
		if compressed.is_empty() or SNAPSHOT_HEADER + personal.size() + compressed.size() > MAX_SNAPSHOT: return false
		var guest := _guest_at(player)
		if guest == null or guest.departure != Departure.NONE: continue
		if guest.revision == MAX_DAY: return false
		guest.revision += 1
		var packet := PackedByteArray()
		packet.resize(SNAPSHOT_HEADER)
		packet[0] = SNAPSHOT_MARKER
		packet.encode_u32(1, guest.revision)
		packet.encode_u32(5, day)
		packet.encode_u32(9, data.size())
		packet.encode_u32(13, personal.size())
		packet.append_array(personal)
		packet.append_array(compressed)
		_send_bytes_to(guest, packet, CONTROL)
	return true

func _receive_snapshot(packet: PackedByteArray) -> void:
	if not live or packet.size() <= SNAPSHOT_HEADER or packet.size() > MAX_SNAPSHOT:
		_invalid()
		return
	var revision := packet.decode_u32(1)
	var day := packet.decode_u32(5)
	var size := packet.decode_u32(9)
	var shared := SNAPSHOT_HEADER + packet.decode_u32(13)
	if revision != snapshot_revision + 1 or revision > MAX_DAY or not _valid_snapshot_day(day) or size < 2 or size > MAX_SNAPSHOT or shared >= packet.size():
		_invalid()
		return
	var data := packet.slice(shared).decompress(size, FileAccess.COMPRESSION_ZSTD)
	var world: Variant = JSON.parse_string(data.get_string_from_utf8()) if data.size() == size else null
	var document: Variant = JSON.parse_string(packet.slice(SNAPSHOT_HEADER, shared).get_string_from_utf8())
	if (not world is Dictionary or world.is_empty() or not _plain(world, 32)
		or not document is Dictionary or document.has("world") or not _plain(document, 16)):
		_invalid()
		return
	document.world = world
	snapshot_revision = revision
	_apply_day(day)
	snapshot_received.emit(current_day, document)

## The next day comes only after everybody ended this one.
func _valid_snapshot_day(day: int) -> bool:
	return day == current_day or (day == current_day + 1 and day <= MAX_DAY and unready_players().is_empty())

# --- Battles --------------------------------------------------------------
## The host sends to every guest, a guest to the host.
func send_battle(battle_id: int, payload: Array) -> bool:
	if not live or battle_id < 1 or battle_id > MAX_DAY or payload.is_empty() or not _plain(payload, 8): return false
	if not is_host: return _send(["battle", battle_id, payload], BATTLE)
	_broadcast(["battle", battle_id, payload], BATTLE)
	return true

func _receive_battle(from: int, packet: Array) -> bool:
	if packet.size() != 3 or packet[0] != "battle" or not ELLuaSave._integer(packet[1], 1, MAX_DAY) or not packet[2] is Array or packet[2].is_empty() or not _plain(packet[2], 8):
		return false
	if live:
		battle_received.emit(from, int(packet[1]), packet[2])
		return true
	if is_host or _state != State.ROOM or _early_battle.size() >= PACKETS_PER_POLL: return false
	# Reliable ordering is per channel. The first battle frame can beat
	# the control channel's start frame after the guest verified the map.
	_early_battle.append(packet)
	return true

# --- Emotes ---------------------------------------------------------------
func _hears_emotes(guest: Guest) -> void:
	guest.emotes = true
	var listeners := _seated().filter(func(other: Guest): return other.emotes)
	var known: Array = [local_player]
	known.append_array(listeners.map(func(other: Guest): return other.seat))
	for other: Guest in listeners: _send_to(other, ["emoters", known])

## Whether emotes reach the player of this commander.
func can_emote_to(player: int) -> bool:
	if not live or local_authority or player == local_player or computers.has(player): return false
	if not is_host: return _emoters.has(player)
	var guest := _guest_at(player)
	return guest != null and guest.emotes and guest.departure == Departure.NONE

## A guest tells the host; the host tells everybody who can show it, except
## the player it came `from`.
func send_emote(battle_id: int, side: int, id: String, from: int) -> void:
	if not live or local_authority: return
	if not is_host:
		if _emoters.has(host_player): _send(["emote", battle_id, id])
		return
	for guest: Guest in _seated():
		if guest.emotes and guest.seat != from: _send_to(guest, ["emote", battle_id, side, id])

## Emotes are only for show: a bad one is left out and nobody leaves for it.
func _receive_guest_emote(guest: Guest, packet: Array) -> bool:
	if live and packet.size() == 3 and ELLuaSave._integer(packet[1], 1, MAX_DAY) and packet[2] is String:
		emote_received.emit(guest.seat, int(packet[1]), -1, packet[2])
	return true

func _receive_emote(packet: Array) -> bool:
	if live and packet.size() == 4 and ELLuaSave._integer(packet[1], 1, MAX_DAY) and ELLuaSave._integer(packet[2], 0, 1) and packet[3] is String:
		emote_received.emit(host_player, int(packet[1]), int(packet[2]), packet[3])
	return true

# --- Sending --------------------------------------------------------------
func _bytes(packet: Array) -> PackedByteArray:
	return JSON.stringify(packet, "", true, true).to_utf8_buffer()

## A guest's packet to the host.
func _send(packet: Array, channel := CONTROL) -> bool:
	var bytes := _bytes(packet)
	if _peer == null or is_host or not _failure.is_empty() or bytes.size() > MAX_CONTROL: return false
	_peer.set_target_peer(MultiplayerPeer.TARGET_PEER_SERVER)
	_peer.transfer_channel = channel
	if _peer.put_packet(bytes) == OK: return true
	_failure = "The strategic network message could not be sent."
	return false

func _send_to(guest: Guest, packet: Array, channel := CONTROL) -> bool:
	var bytes := _bytes(packet)
	return bytes.size() <= MAX_CONTROL and _send_bytes_to(guest, bytes, channel)

func _send_bytes_to(guest: Guest, bytes: PackedByteArray, channel: int) -> bool:
	if _peer == null or guest.departure != Departure.NONE: return false
	_peer.set_target_peer(guest.peer)
	_peer.transfer_channel = channel
	if _peer.put_packet(bytes) == OK: return true
	_drop(guest)
	return false

func _broadcast(packet: Array, channel := CONTROL) -> void:
	for guest: Guest in _seated(): _send_to(guest, packet, channel)

func abort(reason: String) -> void:
	if local_authority:
		close()
		closed.emit(reason)
		return
	if _peer != null and _failure.is_empty():
		_failure = reason if not reason.is_empty() else "The strategic session ended."

func _invalid() -> void:
	abort("Invalid or out-of-order strategic network message.")

func close() -> void:
	_stop_discovery()
	if _peer != null:
		if _peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
			if is_host: _broadcast(["leave"])
			elif _state != State.REJECTED and not _host_gone:
				_failure = ""
				_send(["leave"])
			_flush()
		_peer.close()
	_peer = null
	_profile = null
	_state = State.CLOSED
	_guests.clear()
	_deadline = 0
	_startup_transport_until = 0
	_failure = ""
	_rejection = ""
	_host_gone = false
	_hello_sent = false
	_early_battle.clear()
	_emoters.clear()
	_setup.clear()
	generated_map = null
	_bounds = Vector2i.ZERO
	_ready.clear()
	_request_sequence = 0
	_pending_commands.clear()
	is_host = false
	live = false
	local_authority = false
	local_player = 0
	host_player = 0
	players.clear()
	computers.clear()
	seats.clear()
	roster.clear()
	seat_fixed = false
	current_day = 1
	snapshot_revision = 0

func _flush() -> void:
	if _peer is ENetMultiplayerPeer: (_peer as ENetMultiplayerPeer).get_host().flush()
	elif _peer is ELRelayPeer: (_peer as ELRelayPeer).flush()

func _stop_discovery() -> void:
	if _discovery == null: return
	_discovery.close()
	_discovery = null

static func _compatible(packet: Array, rules := EDITION) -> bool:
	return packet[1] is String and packet[1] == PROTOCOL and ELLuaSave._integer(packet[2], VERSION, VERSION) and packet[3] is String and packet[3] == rules

## The edition and its card balance (ELSecondBalance), which every player must share.
func _rules_id(generated := false) -> String:
	return EDITION + ("+second_balance" if ELSecondBalance.active(_profile) else "") + ("+random" if generated else "")

static func _valid_profile(profile: ELProfile, port: int) -> bool:
	return profile != null and profile.id == EDITION and port >= 1024 and port <= 65535

static func _valid_map_id(value: Variant) -> bool:
	return value is String and value.length() <= 64 and value.is_valid_identifier() and value.to_utf8_buffer().size() == value.length()

static func _valid_hash(value: Variant) -> bool:
	return value is String and value.length() == 64 and value.is_valid_hex_number(false)

static func _map_hash(profile: ELProfile, map_id: String) -> String:
	var path := profile.file(ELSingleScenario.map_path(map_id) + ".map")
	return FileAccess.get_sha256(path) if not path.is_empty() else ""

## The distinct commanders `players` all have a seat on the map.
static func _valid_players(map: ELAdventureMap, players: Array[int]) -> bool:
	if players.size() < 2 or players.size() > MAX_SEATS: return false
	var authored := authored_seats(map)
	for index in players.size():
		if not authored.has(players[index]) or players.find(players[index]) != index: return false
	return true

## A commander can begin with a castle and use an authored summon spell to
## field the first hero. A starting hero also qualifies the authored seat.
static func authored_seats(map: ELAdventureMap) -> Array[int]:
	var seats: Array[int] = []
	if not ELXml.child(map.document, "campaign").is_empty(): return seats
	var owners := {}
	for item: Dictionary in map.objects:
		if item.group == "heroes" or ELFirstScenario.is_castle(item): owners[int(item.owner)] = true
	for player: Dictionary in map.players:
		var id := int(player.attrs.get("id", 0))
		if id > 0 and owners.has(id):
			seats.append(id)
			owners.erase(id)
	return seats

static func _plain(value: Variant, depth: int, save_keys := false) -> bool:
	if depth < 0: return false
	match typeof(value):
		TYPE_NIL, TYPE_BOOL, TYPE_INT: return true
		TYPE_FLOAT: return is_finite(value)
		TYPE_STRING: return value.length() <= 1024 * 1024
		TYPE_ARRAY:
			if value.size() > 100000: return false
			for child: Variant in value:
				if not _plain(child, depth - 1, save_keys): return false
			return true
		TYPE_DICTIONARY:
			if value.size() > 100000: return false
			for key: Variant in value:
				if not key is String and not (save_keys and (key is int or key is StringName)): return false
				if key is int and value.has(str(key)): return false
				if str(key).length() > 1024 or not _plain(value[key], depth - 1, save_keys): return false
			return true
		_: return false

func _valid_plan(value: Variant) -> bool:
	if not value is Array or value.size() != 1 or not value[0] is Array or value[0].size() != 4: return false
	var row: Array = value[0]
	if not ELLuaSave._integer(row[0], 0, MAX_DAY) or not ELLuaSave._integer(row[1], -1, _bounds.x - 1) or not ELLuaSave._integer(row[2], -1, _bounds.y - 1) or not ELLuaSave._integer(row[3], -1, MAX_DAY):
		return false
	return (row[1] >= 0 and row[2] >= 0) or (row[1] == -1 and row[2] == -1 and row[3] == -1)

static func _normalized_plan(plan: Array) -> Array:
	var row: Array = plan[0]
	return [[int(row[0]), int(row[1]), int(row[2]), int(row[3])]]

static func _valid_command(value: Variant) -> bool:
	if not value is Array or value.is_empty() or value.size() > MAX_COMMAND_FIELDS: return false
	var kind: Variant = value[0]
	if (not kind is String or kind.length() > MAX_COMMAND_KIND
		or not kind.is_valid_identifier() or kind.to_utf8_buffer().size() != kind.length()):
		return false
	for index in range(1, value.size()):
		var argument: Variant = value[index]
		if argument is String and argument.to_utf8_buffer().size() <= MAX_COMMAND_TEXT: continue
		if argument is bool or ELLuaSave._integer(argument, -0x80000000, MAX_DAY): continue
		return false
	return true

static func _valid_command_reply(accepted: Variant, error: Variant) -> bool:
	return (accepted is bool and error is String and error.to_utf8_buffer().size() <= MAX_COMMAND_ERROR
		and (not accepted or error.is_empty()))
