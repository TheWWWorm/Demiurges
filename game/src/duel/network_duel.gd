class_name ELNetworkDuel
extends RefCounted
## Two peers play the same edition and resolve the same ordered duel commands.
## The host chooses the arena, resource cap and seed.
signal message(text: String)
signal offer_received(resource_level: int, arena: String, rounds: int, turn_seconds: int, deck_seconds: int)
signal started(battle: ELDuel)
## A sealed duel (ELSealed) has dealt its cards: `sealed_deck` is this player's
## to change until confirm_sealed, which also happens when the time runs out.
signal sealed_dealt()
signal sealed_confirmed()
signal round_ready()
signal chat_opened()
signal chat_posted(side: int, text: String)
## The other player's hero makes a remark (an ELDuelEmotes id). `side` is that
## player's; what this player sends with send_emote is not announced here.
signal emote_received(side: int, id: String)
signal closed(reason: String)
## Shown over a running duel: a player dropped, or came back.
signal connection_notice(text: String)

const PORT := 27184
const VERSION := 13
const MAX_PACKET := 4096
## A rejoining guest receives the whole match in one message.
const MAX_RESUME := 512 * 1024
const REJOIN_SECONDS := 120
## How long this side tries to get back into a room of the relay by itself
## when its own line breaks. The other side waits REJOIN_SECONDS for it.
const RETURN_SECONDS := 110
const RETURN_PAUSE_MSEC := 2000
## An attempt that has not led back into the duel by then is given up.
const RETURN_ATTEMPT_MSEC := 15000
## At shutdown give a pending reliable send at most this long to arrive.
const EXIT_GRACE_MSEC := 250
const TOKEN_PATH := "user://network_token.txt"
const MAX_PENDING := 128
const MAX_CHAT_LENGTH := 240
const MAX_CHAT_HISTORY := 50
const MIN_TURN_SECONDS := 10
const MAX_TURN_SECONDS := 3600
## The host ends a guest's timed-out phase itself this long after the
## deadline, when the guest has not ended it (a slow or modified client).
const CLOCK_GRACE_MSEC := 3000
## How long past the end of the other player's time to build a sealed deck
## their choice may still take to arrive.
const SEALED_GRACE_SECONDS := 20
## What this version can do beyond VERSION, told after the connection in a form
## that games without it ignore (see _enable_chat).
const EMOTES := "emotes"
const RESULT_ACK := "result_ack"
const CUSTOM_FIELDS := ["faction", "resource_level", "level", "specialization", "skills", "cards", "runes", "reserve", "artifacts"]
const FIELDS := {
	"cast": ["hand_index", "target", "grave", "power", "card"],
	"artifact": ["index", "target", "choice"],
	"attack": ["id"],
	"retreat": ["id"],
	"block": ["id", "target"],
	"ability": ["id", "ability", "target", "enchantment", "amount"],
	"end_phase": [],
	"surrender": [],
}

## How often a player may make a remark: a few at once, then one at a time.
class EmoteBudget:
	var most: int
	var refill_msec: int
	var left: float
	var at := Time.get_ticks_msec()

	func _init(burst: int, refill: int) -> void:
		most = burst
		refill_msec = refill
		left = burst

	## The sender's own limit.
	static func sending() -> EmoteBudget:
		return EmoteBudget.new(2, 2500)

	## The receiver's is looser, as a slow connection delivers in bunches.
	static func hearing() -> EmoteBudget:
		return EmoteBudget.new(4, 2000)

	func take() -> bool:
		var now := Time.get_ticks_msec()
		left = minf(most, left + float(now - at) / refill_msec)
		at = now
		if left < 1.0: return false
		left -= 1.0
		return true

var profile: ELProfile
var duel: ELDuel
var match_state: ELDuelMatch
var recording: ELDuelRecording
var local_side := 0
var live := false
var chat_history: Array[Dictionary] = []
var _chat_enabled := false
## Features the game at the other end of this connection supports.
var _remote_emotes := false
var _remote_result_ack := false
var _emotes_sent := EmoteBudget.sending()
var _emotes_heard := EmoteBudget.hearing()
var _peer: MultiplayerPeer
## A room code: play through the online relay instead of a direct address.
var relay_room := ""
var _remote := 0
var _selection: Variant
## The sealed mode (ELSealed.OFF for an ordinary duel), the seed of its cards,
## what was dealt, and this player's deck.
var sealed := ELSealed.OFF
var sealed_deck: ELSealedDeck
var _sealed_seed := 0
var _pools: Array[Dictionary] = []
var _skills: Array[Dictionary] = []
## A round table's match (ELSealed.TABLE), set on both machines before the
## connection: {"pools", "skills": what each side drafted, "build": seconds to
## build the deck, "choice": this player's deck of the match before, or null}.
var table := {}
## Above zero, an ordinary duel ends as soon as somebody won this many rounds.
var first_to := 0
## The players' names by side, when they are known.
var names: Array[String] = []
## How the duel ended before its result: "left" (the other player's doing),
## "lost" (the connection) or "failed" (anything else).
var ending := ""
## The guest's sealed choice, while the host is still building.
var _guest_choice: Variant
var _arena := ""
var _resource_level := 0
var _rounds := 1
var _turn_seconds := 0
var _deck_seconds := 0
var _deck_deadline := 0
var _next_presets: Array[Dictionary] = [{}, {}]
var _clock_phase := Vector2i(-1, -1)
var _clock_deadline := 0
## When poll last ran, for holding a guest's phase clock while it is away.
var _clock_polled := 0
var _round_index := 0
var _first_attacker := 0
var _local_ready := false
var _remote_ready := false
var _awaiting_pick := false
var _joining := false
var _ready_deadline := 0
var _sequence := 0
## A guest can play several commands and finish a round before noticing
## a silent connection. Keep the contiguous run and each starting digest.
var _before_action := ""
var _guest_moves: Array[Dictionary] = []
var _result_packet := []
## A guest may have finished locally just as the host ended the same
## phase on its clock. A receipt or a matching host snapshot settles it.
var _verdict_deadline := 0
## The player has left the result screen. Only delivery may continue.
var _finish_deadline := 0
var _applying := false
## The side a command applied by this machine for someone else acts for.
var _applying_side := -1
## The host's last forced phase end: guest commands numbered up to it crossed
## it on the way and are dropped.
var _timeout_fence := 0
## Ordered as received, including a returning guest's copy of the match.
var _pending: Array[Array] = []
var _failure := ""
var _departure := ""
var _discovery: ELNetworkDiscovery
var _guest_token := ""
## While above zero the host keeps the duel for a guest whose connection dropped.
var _rejoin_deadline := 0
## While above zero this side's own line is broken and it is on its way back.
var _return_deadline := 0
var _return_at := 0
## It looked for the way back all that time, in vain.
var gave_up := false
## This player's secret in the relay's room (ELRelayPeer.new_seat).
var _seat := ""
## Connections of ended duels whose goodbye is still on its way.
static var _parting: Array[ENetMultiplayerPeer] = []
## Rooms still delivering a verdict after the player returned to the menu.
static var _delivering: Array[ELNetworkDuel] = []
var _host_port := 0
## The peer whose connection ended in this poll, until its last packets are read.
var _lost := 0
var _resume_due := false
var _resuming := false
var _resume_digest := ""
var _turning_away := false
static var _token := ""

## Identifies this player to a host across a dropped connection or a restart.
static func player_token() -> String:
	if not _token.is_empty(): return _token
	if FileAccess.file_exists(TOKEN_PATH):
		var saved := FileAccess.get_file_as_string(TOKEN_PATH).strip_edges()
		if saved.length() == 32 and saved.is_valid_hex_number(): _token = saved
	if _token.is_empty():
		_token = Crypto.new().generate_random_bytes(16).hex_encode()
		ELSafeFile.write_text(TOKEN_PATH, _token)
	return _token

func host(data: ELProfile, port: int, deck: String, arena: String, resource_level: int, rounds: int, advertise := false, turn_seconds := 0, deck_seconds := 0, sealed_mode := ELSealed.OFF) -> Error:
	if _peer != null: return ERR_ALREADY_IN_USE
	if port < 1024 or port > 65535: return ERR_INVALID_PARAMETER
	if (sealed_mode == ELSealed.TABLE) != (not table.is_empty()): return ERR_INVALID_PARAMETER
	if sealed_mode != ELSealed.TABLE and not ELSealed.valid_mode(sealed_mode): return ERR_INVALID_PARAMETER
	if sealed_mode != ELSealed.OFF and data.id != "el2": return ERR_INVALID_PARAMETER
	if sealed_mode != ELSealed.OFF:
		# These duels have rules of their own, the same for everybody.
		resource_level = ELDuelCosts.EL2_UNLIMITED_LEVEL
		rounds = ELSealed.ROUNDS
		turn_seconds = ELSealed.TURN_SECONDS if sealed_mode != ELSealed.TABLE else ELTableDraft.TURN_SECONDS
		deck_seconds = ELSealed.DECK_SECONDS
	if not ELDuelMatch.arenas(data).has(arena) or not _valid_level(data, resource_level): return ERR_INVALID_PARAMETER
	if not ELLuaSave._integer(rounds, 1, ELDuelMatch.MAX_ROUNDS): return ERR_INVALID_PARAMETER
	if not valid_time_limit(data, turn_seconds) or not valid_time_limit(data, deck_seconds): return ERR_INVALID_PARAMETER
	var selection: Variant = _preset_selection(data, deck, resource_level) if sealed_mode == ELSealed.OFF else null
	if selection == null and sealed_mode == ELSealed.OFF: return ERR_INVALID_PARAMETER
	if relay_room.is_empty():
		# A new LAN duel takes precedence over a verdict on this port.
		for link: ELNetworkDuel in _delivering:
			if link._host_port == port:
				link.close()
				break
	_open(data, 0)
	if sealed_mode != ELSealed.OFF and not _deal(sealed_mode, randi() & 0x7fffffff):
		close()
		return ERR_INVALID_DATA
	_selection = selection
	_arena = arena
	_resource_level = resource_level
	_rounds = rounds
	_turn_seconds = turn_seconds
	_deck_seconds = deck_seconds
	var result := (_peer as ELRelayPeer).host_room(relay_room, 1, _seat) if _peer is ELRelayPeer else (_peer as ENetMultiplayerPeer).create_server(port, 1)
	if result != OK:
		close()
		return result
	if _peer is ENetMultiplayerPeer: _host_port = port
	var status := "Room code: %s. Waiting for a player." % relay_room if _peer is ELRelayPeer else "Waiting for a player on UDP port %d." % port
	if advertise and _peer is not ELRelayPeer:
		_discovery = ELNetworkDiscovery.new()
		if _discovery.listen(VERSION, data.id, port, arena, resource_level if sealed == ELSealed.OFF else lan_detail(data, sealed)) != OK:
			_discovery = null
			status += " LAN discovery unavailable. Players can join by address."
	message.emit(status)
	return result

func join(data: ELProfile, address: String, port: int) -> Error:
	if _peer != null: return ERR_ALREADY_IN_USE
	if not relay_room.is_empty():
		if ELRelayPeer.clean_code(relay_room) != relay_room: return ERR_INVALID_PARAMETER
	elif address.is_empty() or address.length() > 253 or port < 1024 or port > 65535: return ERR_INVALID_PARAMETER
	_open(data, 1)
	var result := (_peer as ELRelayPeer).join_room(relay_room, _seat) if _peer is ELRelayPeer else (_peer as ENetMultiplayerPeer).create_client(address, port)
	if result != OK: close()
	else:
		_remote = MultiplayerPeer.TARGET_PEER_SERVER
		_joining = true
		_resuming = true
		_ready_deadline = Time.get_ticks_msec() + 15000
		message.emit("Connecting to the host…")
	return result

func confirm_preset(deck: String) -> Error:
	if local_side != 1 or not _awaiting_pick: return ERR_UNCONFIGURED
	var selection: Variant = _preset_selection(profile, deck, _resource_level)
	if selection == null: return ERR_INVALID_PARAMETER
	_selection = selection
	_awaiting_pick = false
	_ready_deadline = Time.get_ticks_msec() + 15000
	_send(["pick", _selection])
	return OK

## A sealed duel's place in the LAN list's number, above the resource levels.
static func lan_detail(data: ELProfile, mode: int) -> int:
	return ELDuelCosts.resource_levels(data).y + mode

## Deals both players' cards. False when this game's data cannot.
func _deal(mode: int, seed: int) -> bool:
	if mode == ELSealed.TABLE:
		if table.is_empty(): return false
		_pools.assign(table.pools)
		_skills.assign(table.skills)
	else:
		_pools = ELSealed.pools(profile, seed, mode)
		var learned := ELSealed.skills(profile, seed)
		_skills.assign([learned, learned])
	if _pools.size() != 2 or _pools.any(func(pool: Dictionary) -> bool: return ELSealed.colours(profile, pool).is_empty()): return false
	sealed = mode
	_sealed_seed = seed
	sealed_deck = ELSealedDeck.new(profile, _pools[local_side], _skills[local_side])
	if table.get("choice") != null: sealed_deck.take(table.choice)
	return true

## Whether this player is choosing the deck for the first round.
func building_sealed() -> bool:
	return sealed_deck != null and _awaiting_pick and _selection == null

func _begin_sealed() -> void:
	sealed_deck.deadline = Time.get_ticks_msec() + int(table.get("build", ELSealed.BUILD_SECONDS)) * 1000
	_ready_deadline = sealed_deck.deadline + SEALED_GRACE_SECONDS * 1000
	sealed_dealt.emit()

func confirm_sealed() -> bool:
	if not building_sealed() or not _departure.is_empty(): return false
	_selection = sealed_deck.choice()
	sealed_deck.deadline = 0
	if local_side == 1:
		_awaiting_pick = false
		_send(["pick", _selection])
	sealed_confirmed.emit()
	if local_side == 0 and _guest_choice != null: _set_up(_guest_choice)
	return true

static func _preset_selection(data: ELProfile, deck: String, resource_level: int) -> Variant:
	var custom_deck := deck.begins_with("user:")
	var choices := ELDuelPresets.load_user(data) if custom_deck else ELDuelPresets.shipped(data)
	var preset := ELDuelPresets.find(choices, deck)
	if preset.is_empty() or not ELDuelMatch.side_valid(choices, preset, resource_level): return null
	var selection: Variant = deck
	if custom_deck:
		var custom := {}
		for key: String in CUSTOM_FIELDS: custom[key] = preset[key]
		selection = custom
	return selection if JSON.stringify(selection).to_utf8_buffer().size() <= MAX_PACKET - 512 else null

static func _valid_level(data: ELProfile, level: Variant) -> bool:
	var limits := ELDuelCosts.resource_levels(data)
	return ELLuaSave._integer(level, limits.x, limits.y)

static func valid_time_limit(data: ELProfile, seconds: Variant) -> bool:
	return ELLuaSave._integer(seconds, 0, 0) or (data != null and ELLuaSave._integer(seconds, MIN_TURN_SECONDS, MAX_TURN_SECONDS))

func _open(data: ELProfile, side: int) -> void:
	_end_partings()
	set_block_signals(false)
	profile = data
	ending = ""
	match_state = null
	local_side = side
	recording = ELDuelRecording.new() if data.id == "el2" else null
	if recording != null: recording.local_side = side
	_seat = ELRelayPeer.new_seat() if not relay_room.is_empty() else ""
	_make_peer()

func _make_peer() -> void:
	_peer = ELRelayPeer.new() if not relay_room.is_empty() else ENetMultiplayerPeer.new()
	_peer.transfer_mode = MultiplayerPeer.TRANSFER_MODE_RELIABLE
	_peer.peer_connected.connect(_connected)
	_peer.peer_disconnected.connect(_disconnected)

func _connected(id: int) -> void:
	if local_side != 0: return
	_stop_discovery()
	# The guest is back before anybody noticed that they were gone.
	if live and _remote != 0 and _remote != id: _lost = _remote
	_settle_loss()
	_remote = id
	_resume_digest = ""
	_ready_deadline = Time.get_ticks_msec() + 15000
	message.emit("Player connected. Checking game data…")

## A goodbye may arrive together with the end of the connection, so what the
## end means is decided after the packets are read.
func _disconnected(id: int) -> void:
	if id == _remote: _lost = id

func _settle_loss() -> void:
	var id := _lost
	_lost = 0
	if id == 0 or id != _remote or not _departure.is_empty(): return
	_remote_emotes = false
	if local_side == 0 and _rejoin_deadline > 0:
		# A rejoin attempt that dropped before finishing; keep waiting.
		_remote = 0
		_ready_deadline = 0
		_resume_due = false
		_turning_away = false
	elif local_side == 0 and live and not _guest_token.is_empty():
		# The guest might still be missing the last action of the match.
		_remote = 0
		_rejoin_deadline = Time.get_ticks_msec() + REJOIN_SECONDS * 1000
		if not match_state.finished():
			connection_notice.emit("The other player lost the connection. Waiting up to %d minutes for them to rejoin." % (REJOIN_SECONDS / 60))
	else:
		_departure = "The other player disconnected."
		ending = "left" if local_side == 0 else "lost"

## Whether the duel outlives this side's own connection.
func _can_return() -> bool:
	return live and _peer is ELRelayPeer and _failure.is_empty() and _departure.is_empty() and match_state != null and (
		not match_state.finished() or local_side == 0 or not _result_packet.is_empty())

## Whether this side's own line is broken and being mended.
func returning() -> bool: return _return_deadline > 0

## Seconds left to get back into the room, or to wait for the other player.
func rejoin_time_remaining() -> int:
	var deadline := _return_deadline if returning() else _rejoin_deadline
	if waiting_for_result() and (deadline == 0 or _verdict_deadline < deadline): deadline = _verdict_deadline
	if deadline == 0: return -1
	return maxi(0, ceili(float(deadline - Time.get_ticks_msec()) / 1000.0))

func _begin_return() -> void:
	var now := Time.get_ticks_msec()
	_lost = 0
	_remote = 0
	_remote_emotes = false
	_joining = false
	_resuming = false
	_resume_due = false
	# A second break before the first return finished. The old snapshot
	# and the commands that depend on it will be replaced together.
	for i in _pending.size():
		if _pending[i][0] == "resume":
			_pending.resize(i)
			break
	_turning_away = false
	_ready_deadline = 0
	_peer.close()
	_return_at = now + RETURN_PAUSE_MSEC
	if _return_deadline == 0:
		_return_deadline = now + RETURN_SECONDS * 1000
		_return_at = now
	# Whoever hosts keeps the duel for the guest, who has lost the room too.
	if local_side == 0: _rejoin_deadline = maxi(_rejoin_deadline, now + REJOIN_SECONDS * 1000)
	connection_notice.emit("The connection was lost. Trying to return to the duel…")

## The next step on the way back into the room.
func _step_return() -> void:
	var now := Time.get_ticks_msec()
	if now > _return_deadline:
		_return_deadline = 0
		gave_up = true
		_departure = "The connection to the other player closed."
		ending = "lost"
		return
	match _peer.get_connection_status():
		MultiplayerPeer.CONNECTION_DISCONNECTED:
			if _remote != 0 or _joining: return _begin_return()
			if now < _return_at: return
			_return_at = now + RETURN_PAUSE_MSEC
			_ready_deadline = now + RETURN_ATTEMPT_MSEC
			_make_peer()
			if local_side == 0: (_peer as ELRelayPeer).host_room(relay_room, 1, _seat)
			else:
				_remote = MultiplayerPeer.TARGET_PEER_SERVER
				_joining = true
				_resuming = true
				(_peer as ELRelayPeer).join_room(relay_room, _seat)
		MultiplayerPeer.CONNECTION_CONNECTED:
			if local_side != 0: return
			_return_deadline = 0
			_rejoin_deadline = now + REJOIN_SECONDS * 1000
			if _remote == 0: _ready_deadline = 0
			connection_notice.emit("The connection is back. Waiting for the other player.")

func poll(allow_action: bool, advance_phase := Callable()) -> void:
	if _peer == null: return
	_peer.poll()
	if _discovery != null: _discovery.poll()
	var now := Time.get_ticks_msec()
	if _guest_clock_held(): _clock_deadline += now - _clock_polled
	_clock_polled = now
	var connection := _peer.get_connection_status()
	if _joining and connection == MultiplayerPeer.CONNECTION_CONNECTED:
		_joining = false
		_send(["hello", VERSION, rules_id(profile), player_token()])
	var broken := connection == MultiplayerPeer.CONNECTION_DISCONNECTED and _can_return()
	if connection == MultiplayerPeer.CONNECTION_DISCONNECTED and _departure.is_empty() and not broken:
		var reason: String = (_peer as ELRelayPeer).close_reason if _peer is ELRelayPeer else ""
		if local_side == 1 and live: reason = "The connection to the other player closed. Join the host again to continue the duel."
		_departure = reason if not reason.is_empty() else "The connection to the other player closed."
		ending = "lost"
	for packet in mini(64, _peer.get_available_packet_count()):
		var sender := _peer.get_packet_peer()
		var bytes := _peer.get_packet()
		if sender != _remote: continue
		var limit := MAX_RESUME if _resuming else MAX_PACKET
		var value: Variant = JSON.parse_string(bytes.get_string_from_utf8()) if bytes.size() <= limit else null
		if value is Array and not value.is_empty(): _receive(value)
		elif _rejoin_deadline > 0: _drop_rejoiner()
		else: _failure = "Invalid network message."
		if not _failure.is_empty() or _peer == null: break
	# A goodbye read just now ends the duel; a line that only broke does not.
	if broken and _return_deadline == 0 and _can_return(): _begin_return()
	if _return_deadline > 0 and _failure.is_empty() and _departure.is_empty(): _step_return()
	_settle_loss()
	if _ready_deadline > 0 and Time.get_ticks_msec() > _ready_deadline:
		if _return_deadline > 0: _begin_return()
		elif _rejoin_deadline > 0: _drop_rejoiner()
		else: _failure = "The other player did not finish connecting."
	if _failure.is_empty() and _departure.is_empty() and building_sealed() and sealed_deck.closed(): confirm_sealed()
	if _rejoin_deadline > 0 and _return_deadline == 0 and _failure.is_empty():
		if _resume_due and _pending.is_empty(): _send_resume()
		elif Time.get_ticks_msec() > _rejoin_deadline:
			_failure = "The other player did not rejoin."
			ending = "left"
	if _failure.is_empty() and live and allow_action:
		if not _pending.is_empty():
			var command: Array = _pending.pop_front()
			if command[0] == "resume": _take_resume(command[1])
			elif command[0] == "next": _receive_round_ready(command)
			elif command[0] == "timeout": _apply_timeout(command)
			else: _apply_remote(command)
		elif _departure.is_empty() and (local_side == 0 or _return_deadline == 0): _tick_turn_clock(advance_phase)
		if _failure.is_empty() and _deck_deadline > 0 and Time.get_ticks_msec() >= _deck_deadline:
			continue_round()
		if _failure.is_empty() and _departure.is_empty() and _local_ready and _remote_ready:
			# The host's "next" confirms both choices. Otherwise a lost
			# guest choice could start a round on the guest alone.
			if local_side == 0: _send_round_ready()
			for side in 2:
				if not _next_presets[side].is_empty(): match_state.presets[side] = _next_presets[side]
			var seed := ELDuelMatch._mix(match_state.seed_value + match_state.played) & 0x7fffffff
			if _prepare_round(seed): _start()
			else: _failure = "Could not start the next round."
	if _failure.is_empty() and not _departure.is_empty() and _pending.is_empty():
		_failure = _departure
	if _failure.is_empty() and waiting_for_result() and Time.get_ticks_msec() >= _verdict_deadline:
		_failure = "The duel went out of sync."
	if not _failure.is_empty():
		var reason := _failure
		if waiting_for_result(): ending = "unconfirmed"
		if ending.is_empty(): ending = "failed"
		close()
		closed.emit(reason)

func _receive(packet: Array) -> void:
	# Until a returning guest has the duel again, it may only say who it is.
	if local_side == 0 and _rejoin_deadline > 0 and packet[0] not in ["hello", "resumed"]: return _drop_rejoiner()
	match packet[0]:
		"hello":
			if local_side != 0 or packet.size() < 3: return _invalid()
			if _rejoin_deadline > 0:
				# Only the player who dropped may take the seat back.
				if _turning_away: return
				if packet.size() == 4 and packet[1] == VERSION and packet[2] == rules_id(profile) and packet[3] == _guest_token:
					_ready_deadline = Time.get_ticks_msec() + 15000
					_resume_due = true
				else:
					# Give the reason a moment to arrive before the connection is dropped.
					_send(["reject", "busy"])
					_turning_away = true
					_ready_deadline = Time.get_ticks_msec() + 1000
				return
			if duel != null or _awaiting_pick or _guest_choice != null: return _invalid()
			if packet[1] != VERSION or packet[2] != rules_id(profile):
				_send(["reject", "version"])
				_ready_deadline = Time.get_ticks_msec() + 1000
				return
			if packet.size() != 4 or not packet[3] is String or packet[3].length() != 32: return _invalid()
			_guest_token = packet[3]
			_awaiting_pick = true
			_ready_deadline = 0
			_send(["offer", _resource_level, _arena, _rounds, _turn_seconds, _deck_seconds, sealed, _sealed_seed, _sealed_digest(), first_to])
			message.emit("Waiting for the other player to choose a hero." if sealed == ELSealed.OFF else "Waiting for the other player to build a deck.")
			_enable_chat()
			if sealed != ELSealed.OFF: _begin_sealed()
		"offer":
			if local_side != 1 or _resource_level != 0 or packet.size() != 10 or not _valid_level(profile, packet[1]):
				return _invalid()
			if not packet[2] is String or not ELDuelMatch.arenas(profile).has(packet[2]): return _invalid()
			if not ELLuaSave._integer(packet[3], 1, ELDuelMatch.MAX_ROUNDS): return _invalid()
			if not valid_time_limit(profile, packet[4]) or not valid_time_limit(profile, packet[5]): return _invalid()
			if not _valid_sealed(packet[6], packet[7]) or not ELLuaSave._integer(packet[9], 0, ELDuelMatch.MAX_ROUNDS): return _invalid()
			first_to = int(packet[9])
			_resource_level = int(packet[1])
			_arena = packet[2]
			_rounds = int(packet[3])
			_turn_seconds = int(packet[4])
			_deck_seconds = int(packet[5])
			_awaiting_pick = true
			_resuming = false
			_ready_deadline = 0
			if int(packet[6]) != ELSealed.OFF:
				if not _deal(int(packet[6]), int(packet[7])) or packet[8] != _sealed_digest():
					_failure = "The installed game data differs from the host."
					return
				_enable_chat()
				_begin_sealed()
				return
			offer_received.emit(_resource_level, _arena, _rounds, _turn_seconds, _deck_seconds)
			_enable_chat()
		"resume":
			if local_side != 1 or not _resuming or (duel != null and _return_deadline == 0) or packet.size() != 2 or not packet[1] is Dictionary: return _invalid()
			_resuming = false
			if _return_deadline > 0:
				# Finish showing earlier commands, then take the snapshot
				# before anything sent after it, especially the next round.
				_ready_deadline = Time.get_ticks_msec() + RETURN_ATTEMPT_MSEC
				_pending.append(packet)
				return
			if not _restore(packet[1]):
				_failure = "Could not continue the duel. Use the same Demiurges version and game edition."
				return
			_send(["resumed", _digest()])
			_enable_chat()
			_start()
		"resumed":
			if local_side != 0 or _rejoin_deadline == 0: return _invalid()
			if _resume_digest.is_empty() or _resume_due or packet.size() != 2 or packet[1] != _resume_digest: return _drop_rejoiner()
			# The snapshot can itself have carried the decisive move.
			_confirm_result(_sequence, _resume_digest)
			_rejoin_deadline = 0
			_ready_deadline = 0
			_enable_chat()
			connection_notice.emit("The other player rejoined.")
		"pick":
			if local_side != 0 or not _awaiting_pick or _guest_choice != null or packet.size() != 2: return _invalid()
			if building_sealed():
				# The host still builds, and is on its own clock.
				if packet[1] is not Dictionary: return _invalid()
				_guest_choice = packet[1]
				_ready_deadline = 0
			else: _set_up(packet[1])
		"setup":
			if local_side != 1 or duel != null or _selection == null or packet.size() != 4: return _invalid()
			if not ELLuaSave._integer(packet[2], 0, 0x7fffffff): return _invalid()
			if not _prepare(packet[1], _selection, int(packet[2])) or packet[3] != _digest():
				_failure = "The installed game data differs from the host."
				return
			_send(["ready", _digest()])
		"ready":
			if local_side != 0 or live or duel == null or packet.size() != 2 or packet[1] != _digest(): return _invalid()
			_send(["start"])
			_start()
		"start":
			if local_side != 1 or live or duel == null or packet.size() != 1: return _invalid()
			_start()
		"action":
			if not live or packet.size() != 6 or _pending.size() >= MAX_PENDING: return _invalid()
			_pending.append(packet)
		"next":
			if not live or packet.size() != 5 or _pending.size() >= MAX_PENDING: return _invalid()
			_pending.append(packet)
		"timeout":
			if local_side != 1 or not live or packet.size() != 5 or _pending.size() >= MAX_PENDING: return _invalid()
			_pending.append(packet)
		"chat":
			if can_chat() and packet.size() == 3 and packet[2] is Array:
				_remote_emotes = packet[2].has(EMOTES)
				_remote_result_ack = packet[2].has(RESULT_ACK)
			elif can_chat() and packet.size() == 2 and packet[1] is String and packet[1].length() <= MAX_CHAT_LENGTH:
				_post_chat(1 - local_side, _clean_chat(packet[1]))
		RESULT_ACK:
			if packet.size() == 3: _confirm_result(packet[1], packet[2])
		"emote":
			# Only for show: whatever is wrong with one, it is left out and the
			# duel goes on. Later versions may know more of them.
			if can_emote() and packet.size() == 2 and ELDuelEmotes.valid(packet[1]) and _emotes_heard.take():
				emote_received.emit(1 - local_side, packet[1])
		"reject":
			var code: Variant = packet[1] if packet.size() == 2 else ""
			if code == "preset": _failure = "A hero preset does not meet the match rules."
			elif code == "busy": _failure = "This duel is waiting for its own player to return."
			else: _failure = "Use the same Demiurges version and game edition, with the same Etherlords II card balance option."
		"leave":
			_departure = "The other player left the duel."
			ending = "left"
		_:
			_invalid()

## The host has both choices: prepares the first round and sends it.
func _set_up(guest_pick: Variant) -> void:
	_awaiting_pick = false
	var seed := randi() & 0x7fffffff
	if not _prepare(_selection, guest_pick, seed):
		_send(["reject", "preset"])
		_ready_deadline = Time.get_ticks_msec() + 1000
		return
	_ready_deadline = Time.get_ticks_msec() + 15000
	_send(["setup", _selection, seed, _digest()])

func _sealed_digest() -> String:
	if sealed == ELSealed.TABLE: return JSON.stringify([_pools, _skills], "", true).sha256_text()
	return ELSealed.digest(profile, _sealed_seed, sealed) if sealed != ELSealed.OFF else ""

func _valid_sealed(mode: Variant, seed: Variant) -> bool:
	if not table.is_empty(): return ELLuaSave._integer(mode, ELSealed.TABLE, ELSealed.TABLE) and ELLuaSave._integer(seed, 0, 0x7fffffff)
	return ELSealed.valid_mode(mode) and (int(mode) == ELSealed.OFF or profile.id == "el2") and ELLuaSave._integer(seed, 0, 0x7fffffff)

func _invalid() -> void:
	_failure = "Invalid or out-of-order network message."

## Sends the returning guest everything needed to continue: both presets,
## the round, the duel itself and the shared command count.
func _send_resume() -> void:
	_resume_due = false
	# Only the guest's choice may have been sent already. The host
	# announces its choice when starting the round, after this snapshot.
	var next := [null, _next_choice(1)]
	_resume_digest = _digest()
	var state := {"match": match_state.snapshot(), "duel": duel.snapshot(), "sequence": _sequence, "round_index": _round_index,
		"first_attacker": _first_attacker, "settings": [_resource_level, _arena, _rounds, _turn_seconds, _deck_seconds, sealed, _sealed_seed, first_to],
		"ready": [false, _remote_ready], "next": next, "digest": _resume_digest, "clock": _clock_left()}
	var bytes := JSON.stringify(["resume", state]).to_utf8_buffer()
	if bytes.size() > MAX_RESUME:
		_failure = "The duel is too large to send to the returning player."
		return
	_peer.set_target_peer(_remote)
	if _peer.put_packet(bytes) != OK: _drop_rejoiner()

## The host is authoritative. Only replay a missing suffix ending in our
## verdict, and only from the exact position the host still has.
func _lost_result_start(state: Dictionary) -> int:
	if _result_packet.is_empty() or _guest_moves.is_empty() or duel.phase != ELDuel.Phase.FINISHED: return -1
	if state.get("digest") is not String: return -1
	if not ELLuaSave._integer(state.get("round_index"), _round_index, _round_index): return -1
	if not ELLuaSave._integer(state.get("sequence"), _sequence - _guest_moves.size(), _sequence - 1): return -1
	var start := _guest_moves.size() - (_sequence - int(state.sequence))
	return start if state.get("digest") == _guest_moves[start].before else -1

## Back in the room after this side's line broke. The duel on the screen goes
## on where nothing was missed; otherwise the host's state takes its place.
func _take_resume(state: Dictionary) -> void:
	var same_round: bool = state.get("round_index") == _round_index
	var same: bool = same_round and state.get("sequence") == _sequence and state.get("digest") == _digest()
	var replay_from := _lost_result_start(state)
	if same:
		_clear_result()
		var clock: Variant = state.get("clock")
		if clock is Array and clock.size() == 3 and ELLuaSave._integer(clock[2], 0, MAX_TURN_SECONDS * 1000) and clock[0] == duel.turn_serial and clock[1] == duel.phase:
			_clock_phase = Vector2i(duel.turn_serial, duel.phase)
			_clock_deadline = Time.get_ticks_msec() + int(clock[2])
		var next: Variant = state.get("next")
		if state.get("ready") is Array and state.ready.size() == 2 and state.ready[0] == true and next is Array and next.size() == 2:
			_remote_ready = true
			if next[0] != null: _next_presets[0] = _next_preset(0, next[0])
	elif replay_from < 0:
		if duel.gate == self: duel.gate = null
		if not _restore(state):
			_failure = "Could not continue the duel. Use the same Demiurges version and game edition."
			return
	_return_deadline = 0
	_ready_deadline = 0
	_send(["resumed", state.digest])
	_enable_chat()
	if replay_from >= 0:
		for i in range(replay_from, _guest_moves.size()): _send(_guest_moves[i].packet)
	elif not same: _start()
	if (same or replay_from >= 0) and _local_ready and state.get("ready") is Array and state.ready.size() == 2 and state.ready[1] == false:
		# This player's choice was lost, or made while reconnecting.
		_send_round_ready()
	connection_notice.emit("The connection is back.")

func _restore(state: Dictionary) -> bool:
	for key in ["match", "duel", "sequence", "round_index", "first_attacker", "settings", "ready", "next", "digest"]:
		if not state.has(key): return false
	var settings: Variant = state.settings
	if not settings is Array or settings.size() != 8 or not _valid_level(profile, settings[0]) or not settings[1] is String or not ELDuelMatch.arenas(profile).has(settings[1]): return false
	if not ELLuaSave._integer(settings[2], 1, ELDuelMatch.MAX_ROUNDS) or not valid_time_limit(profile, settings[3]) or not valid_time_limit(profile, settings[4]): return false
	if not _valid_sealed(settings[5], settings[6]) or not ELLuaSave._integer(settings[7], 0, ELDuelMatch.MAX_ROUNDS): return false
	if not ELLuaSave._integer(state.sequence, 0, 0x7fffffff) or not ELLuaSave._integer(state.first_attacker, 0, 1) or not ELLuaSave._integer(state.round_index, 0, ELDuelMatch.MAX_ROUNDS): return false
	if not state.ready is Array or state.ready.size() != 2 or not state.ready[0] is bool or not state.ready[1] is bool: return false
	if not state.next is Array or state.next.size() != 2 or not state.match is Dictionary or not state.duel is Dictionary: return false
	var restored_match := ELDuelMatch.new()
	if not restored_match.restore(profile, state.match): return false
	var battle := ELDuel.new()
	if not battle.restore(profile, {"format": "etherlords-duel", "version": 1, "state": state.duel}): return false
	match_state = restored_match
	duel = battle
	duel.gate = self
	# A recording needs the duel from its first command.
	recording = null
	_resource_level = int(settings[0])
	_arena = settings[1]
	_rounds = int(settings[2])
	_turn_seconds = int(settings[3])
	_deck_seconds = int(settings[4])
	first_to = int(settings[7])
	_sequence = int(state.sequence)
	_round_index = int(state.round_index)
	_first_attacker = int(state.first_attacker)
	_remote_ready = state.ready[0]
	_local_ready = state.ready[1]
	if int(settings[5]) != ELSealed.OFF:
		if not _deal(int(settings[5]), int(settings[6])) or match_state.wins_needed != ELSealed.WINS: return false
		for side in 2:
			var played := ELSealed.preset(profile, _pools[side], _skills[side], ELSealed.choice_of(match_state.presets[side]))
			if played.is_empty(): return false
			match_state.presets[side] = played
		sealed_deck.take(ELSealed.choice_of(match_state.presets[local_side]))
	_next_presets.assign([{}, {}])
	for side in 2:
		if state.next[side] == null: continue
		var preset := _next_preset(side, state.next[side])
		if preset.is_empty(): return false
		_next_presets[side] = preset
	if sealed_deck != null and not _next_presets[local_side].is_empty(): sealed_deck.take(ELSealed.choice_of(_next_presets[local_side]))
	_clock_phase = Vector2i(-1, -1)
	_clock_deadline = 0
	_deck_deadline = 0
	# The host's time left in the current phase (an older host does not send
	# it, and the phase then starts a full clock here).
	var clock: Variant = state.get("clock")
	if clock is Array and clock.size() == 3 and ELLuaSave._integer(clock[2], 0, MAX_TURN_SECONDS * 1000) and clock[0] == duel.turn_serial and clock[1] == duel.phase:
		_clock_phase = Vector2i(duel.turn_serial, duel.phase)
		_clock_deadline = Time.get_ticks_msec() + int(clock[2])
	_awaiting_pick = false
	if _digest() != state.digest: return false
	_clear_result()
	return true

## Turns away a connection that is not the guest who dropped, or that failed
## while rejoining, and keeps waiting for the right one.
func _drop_rejoiner() -> void:
	if _peer != null and _remote != 0: _peer.disconnect_peer(_remote)
	_remote = 0
	_ready_deadline = 0
	_resume_due = false
	_turning_away = false

## Also tells the other game what this one can do. Games that don't know the
## longer chat message skip it, and are sent nothing they would refuse.
func _enable_chat() -> void:
	_chat_enabled = true
	_remote_emotes = false
	# A returning guest is still talking to the same host, even before
	# its new greeting arrives. The host may be welcoming a new client.
	if local_side == 0: _remote_result_ack = false
	_send(["chat", "", [EMOTES, RESULT_ACK]])
	chat_opened.emit()

func can_chat() -> bool:
	return _chat_enabled and _failure.is_empty() and _departure.is_empty() and _return_deadline == 0

func send_chat(value: String) -> bool:
	if not can_chat() or value.length() > MAX_CHAT_LENGTH: return false
	var line := _clean_chat(value)
	if line.is_empty(): return false
	_send(["chat", line])
	if not _failure.is_empty(): return false
	_post_chat(local_side, line)
	return true

## Whether there is somebody to send emotes to: the duel is on, the other player
## is connected and has a version that shows them. The short wait between two
## emotes doesn't count here; send_emote refuses during it.
func can_emote() -> bool:
	return live and _remote_emotes and _remote != 0 and _rejoin_deadline == 0 and can_chat()

## Sends a remark (an ELDuelEmotes id) to the other player. False when it was
## not sent: too soon after the last ones, or see can_emote. Emotes are not
## part of the duel: no command, no recording, no clock.
func send_emote(id: String) -> bool:
	if not can_emote() or not ELDuelEmotes.valid(id) or not _emotes_sent.take(): return false
	_send(["emote", id])
	return _failure.is_empty()

static func _clean_chat(value: String) -> String:
	var line := ""
	for index in value.length():
		var code := value.unicode_at(index)
		if code < 32 or (code >= 127 and code <= 159) or code in [0x2028, 0x2029]:
			line += " "
		elif code not in [0x202a, 0x202b, 0x202c, 0x202d, 0x202e, 0x2066, 0x2067, 0x2068, 0x2069]:
			line += value[index]
	return line.strip_edges()

func _post_chat(side: int, line: String) -> void:
	if line.is_empty(): return
	if chat_history.size() == MAX_CHAT_HISTORY: chat_history.pop_front()
	chat_history.append({"side": side, "text": line})
	chat_posted.emit(side, line)

func _read_preset(selection: Variant, shipped: Array[Dictionary]) -> Dictionary:
	if selection is String: return ELDuelPresets.find(shipped, selection)
	if selection is not Dictionary or selection.size() != CUSTOM_FIELDS.size() or not selection.has_all(CUSTOM_FIELDS):
		return {}
	var preset := ELDuelPresets.normalize(selection)
	if preset.is_empty() or not ELDuelCosts.errors(profile, preset).is_empty(): return {}
	return preset

func _prepare(host_pick: Variant, guest_pick: Variant, seed: int) -> bool:
	var shipped := ELDuelPresets.shipped(profile)
	var host_preset := _read_preset(host_pick, shipped) if sealed == ELSealed.OFF else ELSealed.preset(profile, _pools[0], _skills[0], host_pick)
	var guest_preset := _read_preset(guest_pick, shipped) if sealed == ELSealed.OFF else ELSealed.preset(profile, _pools[1], _skills[1], guest_pick)
	if host_preset.is_empty() or guest_preset.is_empty(): return false
	var next_match := ELDuelMatch.new()
	if not next_match.begin(profile, shipped, [host_preset, guest_preset], _resource_level, _rounds, _arena, seed).is_empty():
		return false
	next_match.wins_needed = first_to if sealed == ELSealed.OFF else ELSealed.WINS
	match_state = next_match
	_first_attacker = seed & 1
	if profile.id == "el1" and host_preset.level != guest_preset.level:
		_first_attacker = 0 if host_preset.level > guest_preset.level else 1
	return _prepare_round(seed)

func _prepare_round(seed: int) -> bool:
	var options := match_state.round_options(profile)
	# The original network seed advances by an odd amount between rounds.
	options.first_side = _first_attacker ^ (match_state.played & 1)
	var battle := ELDuel.new()
	if not battle.start(profile, seed, options): return false
	if duel != null and duel.gate == self: duel.gate = null
	duel = battle
	duel.gate = self
	if recording != null:
		recording.track(duel, seed, self)
		if match_state.played == 0:
			recording.label_heroes(duel, match_state.presets.map(func(preset: Dictionary): return preset.name))
	_round_index = match_state.played
	_clear_result()
	_local_ready = false
	_remote_ready = false
	_clock_phase = Vector2i(-1, -1)
	_clock_deadline = 0
	_deck_deadline = 0
	_next_presets.assign([{}, {}])
	return true

func clock_remaining() -> int:
	if not live or duel == null or duel.phase == ELDuel.Phase.FINISHED or _clock_deadline == 0: return -1
	if _clock_phase != Vector2i(duel.turn_serial, duel.phase): return -1
	return maxi(0, ceili(float(_clock_deadline - Time.get_ticks_msec()) / 1000.0))

## The host's clock of a guest phase stands still while the guest is away
## and rejoining, so a returning guest gets the time it had left.
func _guest_clock_held() -> bool:
	if local_side != 0 or not live or duel == null or _rejoin_deadline == 0 or _clock_deadline == 0: return false
	return duel.phase != ELDuel.Phase.FINISHED and duel.active_side() == 1 and _clock_phase == Vector2i(duel.turn_serial, duel.phase)

## [turn, phase, milliseconds left] of the running phase clock, or null.
func _clock_left() -> Variant:
	if _turn_seconds == 0 or duel == null or _clock_deadline == 0 or _clock_phase != Vector2i(duel.turn_serial, duel.phase): return null
	return [duel.turn_serial, duel.phase, maxi(0, _clock_deadline - Time.get_ticks_msec())]

func _tick_turn_clock(advance_phase: Callable) -> void:
	if _turn_seconds == 0 or duel == null or duel.phase == ELDuel.Phase.FINISHED: return
	var phase := Vector2i(duel.turn_serial, duel.phase)
	var now := Time.get_ticks_msec()
	if _clock_phase != phase:
		_clock_phase = phase
		_clock_deadline = now + _turn_seconds * 1000
	if now >= _clock_deadline and duel.active_side() == local_side:
		if advance_phase.is_valid(): advance_phase.call()
		else: duel.end_phase()
	elif local_side == 0 and duel.active_side() == 1 and now >= _clock_deadline + CLOCK_GRACE_MSEC and _rejoin_deadline == 0 and _remote != 0:
		_force_phase_end()

## The host owns the clock: a guest phase past its deadline (and the grace
## for the guest's own end to arrive) ends here, and the guest is told.
func _force_phase_end() -> void:
	var serial := duel.turn_serial
	var phase := duel.phase
	_applying = true
	_applying_side = 1
	var ok := ELDuelReplayPlayer.apply_command(duel, {"kind": "end_phase", "side": 1})
	_applying = false
	_applying_side = -1
	if not ok:
		_failure = "The duel went out of sync."
		return
	_sequence += 1
	_timeout_fence = _sequence
	if recording != null: recording.gate_done(duel, {"kind": "end_phase", "side": 1}, true)
	var packet := ["timeout", _sequence, serial, phase, _digest()]
	_send(packet)
	_record_round(packet)

## The guest's side of a phase the host ended on the clock. When the
## guest's own end of that phase crossed it, both already agree.
func _apply_timeout(packet: Array) -> void:
	if not ELLuaSave._integer(packet[1], 1, 0x7fffffff) or not packet[4] is String: return _invalid()
	if int(packet[1]) == _sequence and packet[4] == _digest():
		_confirm_result(packet[1], packet[4])
		return
	if int(packet[1]) <= _sequence and waiting_for_result() and _can_return():
		# The host ended the phase before our final move arrived. Recover
		# from its snapshot, including anything already queued after that.
		_pending.clear()
		return _begin_return()
	if int(packet[1]) != _sequence + 1 or packet[2] != duel.turn_serial or packet[3] != duel.phase or duel.active_side() != local_side:
		_failure = "The duel went out of sync."
		return
	_applying = true
	_applying_side = local_side
	var ok := ELDuelReplayPlayer.apply_command(duel, {"kind": "end_phase", "side": local_side})
	_applying = false
	_applying_side = -1
	if not ok or packet[4] != _digest():
		_failure = "The duel went out of sync."
		return
	_sequence += 1
	if recording != null: recording.gate_done(duel, {"kind": "end_phase", "side": local_side}, true)
	_record_round()

func _remember_guest_move(packet: Array) -> void:
	if not _guest_moves.is_empty():
		var last: Array = _guest_moves.back().packet
		if last[1] != _sequence - 1 or last.back() != _before_action: _guest_moves.clear()
	# Leave room for a deck choice sent with the replayed commands.
	if _guest_moves.size() >= MAX_PENDING - 1: _guest_moves.pop_front()
	_guest_moves.append({"before": _before_action, "packet": packet})

func _record_round(sent := []) -> void:
	if sent.is_empty(): _guest_moves.clear()
	if duel.phase == ELDuel.Phase.FINISHED and match_state.played == _round_index:
		match_state.record(duel.winner)
		if recording != null: recording.finish_round(duel)
		if not sent.is_empty():
			# A guest can replay missed moves. A host sends the finished
			# state on return. Both keep the result until the peer has it.
			if local_side == 1 or match_state.finished(): _result_packet = sent
			# Older hosts never send receipts. A current host normally
			# confirms while the last animation is still playing.
			if local_side == 1 and match_state.finished() and _remote_result_ack:
				_verdict_deadline = Time.get_ticks_msec() + REJOIN_SECONDS * 1000
		elif match_state.finished() and _remote_result_ack:
			var receipt := [RESULT_ACK, _sequence, _digest()]
			# Leaving the relay as host closes the guest's socket too. Keep
			# the verdict available until the guest has seen our receipt.
			if local_side == 0 and _peer is ELRelayPeer: _result_packet = receipt
			_send(receipt)

## Both a receipt and a matching clock-forced phase end can confirm a
## result. Earlier packets must not cancel delivery of the final move.
func _confirm_result(sequence: Variant, digest: Variant) -> void:
	if _result_packet.is_empty() or not match_state.finished(): return
	if not ELLuaSave._integer(sequence, 1, 0x7fffffff) or digest is not String: return
	if int(sequence) != _sequence or digest != _result_packet.back(): return
	if waiting_for_result() and _peer is ELRelayPeer: _send([RESULT_ACK, _sequence, digest])
	_clear_result()

func _clear_result() -> void:
	_before_action = ""
	_guest_moves.clear()
	_result_packet = []
	_verdict_deadline = 0

func waiting_for_result() -> bool:
	return _verdict_deadline > 0

func can_continue_round() -> bool:
	return live and match_state.played == _round_index + 1 and not match_state.finished()

## A returning player may already have confirmed the deck before leaving.
func waiting_for_round() -> bool:
	return can_continue_round() and _local_ready

func begin_round_selection() -> void:
	if can_continue_round() and not _local_ready and _deck_seconds > 0 and _deck_deadline == 0:
		_deck_deadline = Time.get_ticks_msec() + _deck_seconds * 1000
		if sealed_deck != null: sealed_deck.deadline = _deck_deadline

func deck_time_remaining() -> int:
	if _deck_deadline == 0: return -1
	return maxi(0, ceili(float(_deck_deadline - Time.get_ticks_msec()) / 1000.0))

func round_preset() -> Dictionary:
	var draft := _next_presets[local_side]
	return (match_state.presets[local_side] if draft.is_empty() else draft).duplicate(true)

func _can_edit_round_deck() -> bool:
	return can_continue_round() and profile.id == "el2" and not _local_ready and _departure.is_empty() and deck_time_remaining() != 0

func swap_round_spell(slot: int, code: String) -> bool:
	if not _can_edit_round_deck(): return false
	var draft := round_preset()
	if slot < 0 or slot >= draft.cards.size() or int(draft.reserve.get(code, 0)) <= 0: return false
	draft.cards[slot] = code
	return _stage_round_deck(draft.cards)

func reorder_round_spells(from: int, to: int) -> bool:
	if not _can_edit_round_deck(): return false
	var draft := round_preset()
	return ELSpellInventory.swap_slots(draft.cards, from, to) and _stage_round_deck(draft.cards)

func _stage_round_deck(cards: Array) -> bool:
	var validated := ELDuelPresets.with_reserve_deck(match_state.presets[local_side], cards)
	if validated.is_empty(): return false
	_next_presets[local_side] = validated
	return true

func continue_round() -> bool:
	if not can_continue_round() or _local_ready or not _departure.is_empty(): return false
	_local_ready = true
	_deck_deadline = 0
	if sealed_deck != null:
		_next_presets[local_side] = ELSealed.preset(profile, sealed_deck.pool, sealed_deck.skills, sealed_deck.choice())
		sealed_deck.deadline = 0
	# During a return the host accepts only the handshake. _take_resume
	# sends this choice once the guest has acknowledged the snapshot.
	if local_side == 1 and not returning(): _send_round_ready()
	round_ready.emit()
	return true

func _send_round_ready() -> void:
	_send(["next", match_state.played, _sequence, _digest(), _next_choice(local_side)])

func _receive_round_ready(packet: Array) -> void:
	if not can_continue_round() or _remote_ready or packet[1] != match_state.played or packet[2] != _sequence or packet[3] != _digest():
		return _invalid()
	if packet[4] != null:
		var remote_side := 1 - local_side
		var preset := _next_preset(remote_side, packet[4])
		if preset.is_empty(): return _invalid()
		_next_presets[remote_side] = preset
	_remote_ready = true

## What a player takes to the next round, as it is sent: null for no change,
## the deck, or in a sealed duel the whole choice.
func _next_choice(side: int) -> Variant:
	var preset := _next_presets[side]
	if preset.is_empty(): return null
	return Array(preset.cards) if sealed == ELSealed.OFF else ELSealed.choice_of(preset)

func _next_preset(side: int, choice: Variant) -> Dictionary:
	if sealed != ELSealed.OFF: return ELSealed.preset(profile, _pools[side], _skills[side], choice)
	if profile.id != "el2" or choice is not Array: return {}
	return ELDuelPresets.with_reserve_deck(match_state.presets[side], choice)

func _start() -> void:
	_ready_deadline = 0
	live = true
	started.emit(duel)

## The edition and its card balance (ELSecondBalance), which both players must share.
static func rules_id(data: ELProfile) -> String:
	return data.id + ("+second_balance" if ELSecondBalance.active(data) else "")

func _digest() -> String:
	var state := duel.snapshot()
	for hero: Dictionary in state.heroes:
		hero.erase("title")
		hero.erase("name")
	return JSON.stringify(state).sha256_text()

func _send(packet: Array) -> void:
	if _peer == null or _remote == 0: return
	# Don't send moves ahead of the snapshot that already includes them.
	if local_side == 0 and _rejoin_deadline > 0 and _resume_digest.is_empty() and packet[0] not in ["reject", "leave"]: return
	_peer.set_target_peer(_remote)
	if _peer.put_packet(JSON.stringify(packet).to_utf8_buffer()) != OK:
		# The next poll finds the line closed and mends it.
		if _can_return(): _peer.close()
		else: _failure = "The network message could not be sent."

## Rule calls from the UI use the same gate as commands received from the
## other peer. Neither peer can apply a command on behalf of the other.
func gate_check(target: ELDuel, action: Dictionary) -> bool:
	var side := (_applying_side if _applying_side >= 0 else 1 - local_side) if _applying else local_side
	# What a guest does without a line would be lost: the host's state counts.
	if not _applying and local_side == 1 and _return_deadline > 0: return false
	var allowed: bool = live and (_applying or _departure.is_empty()) and target == duel and action.get("side") == side and FIELDS.has(action.get("kind")) and duel.active_side() == side
	if allowed and not _applying and local_side == 1 and _peer is ELRelayPeer and duel.phase != ELDuel.Phase.FINISHED:
		_before_action = _digest()
	return allowed

func gate_done(target: ELDuel, action: Dictionary, ok: bool) -> void:
	if target != duel or not ok or _applying: return
	var values: Array = []
	for key: String in FIELDS[action.kind]: values.append(action[key])
	_sequence += 1
	var packet := ["action", _sequence, action.kind, local_side, values, _digest()]
	if local_side == 1 and _peer is ELRelayPeer: _remember_guest_move(packet)
	_send(packet)
	if recording != null: recording.gate_done(duel, action, true)
	_record_round(packet)

func _apply_remote(packet: Array) -> void:
	# A guest command sent before the guest heard of a forced phase end; the
	# guest notices the difference itself when the forced end reaches it.
	if local_side == 0 and ELLuaSave._integer(packet[1], 1, 0x7fffffff) and int(packet[1]) <= _timeout_fence and int(packet[1]) <= _sequence:
		_confirm_result(packet[1], packet[5])
		return
	if packet[1] != _sequence + 1 or not packet[2] is String or packet[3] != 1 - local_side or not packet[4] is Array or not packet[5] is String or packet[5].length() != 64:
		return _invalid()
	var kind: String = packet[2]
	var keys: Array = FIELDS.get(kind, [])
	var values: Array = packet[4]
	if not FIELDS.has(kind) or keys.size() != values.size(): return _invalid()
	var action := {"kind": kind, "side": 1 - local_side}
	for index in keys.size():
		var key: String = keys[index]
		var value: Variant = values[index]
		if key in ["card", "ability"]:
			if not value is String or value.length() > 64: return _invalid()
			action[key] = value
		else:
			if not ELLuaSave._integer(value, -1, 0x7fffffff): return _invalid()
			action[key] = int(value)
	_applying = true
	var ok := _surrender(action.side) if kind == "surrender" else ELDuelReplayPlayer.apply_command(duel, action)
	_applying = false
	if not ok or packet[5] != _digest():
		_failure = "The duel went out of sync."
		return
	_sequence += 1
	if recording != null: recording.gate_done(duel, action, true)
	_record_round()

func surrender() -> bool:
	return _surrender(local_side)

func _surrender(side: int) -> bool:
	var action := {"kind": "surrender", "side": side}
	if duel == null or duel.phase == ELDuel.Phase.FINISHED or not gate_check(duel, action): return false
	duel.heroes[side].health = 0
	duel._check_winner()
	duel.changed.emit()
	gate_done(duel, action, true)
	return true

## OK can precede the relay heartbeat that detects a lost final move.
## Return to the menu immediately. Keep an unconfirmed result available
## for at most one rejoin window, including for peers without receipts.
func leave() -> void:
	if _finish_deadline != 0: return
	if _result_packet.is_empty() or not match_state.finished(): return close()
	var lan_host := _host_port > 0 and live and not _guest_token.is_empty() and _failure.is_empty() and _departure.is_empty()
	if not lan_host and not _can_return(): return close()
	_finish_deadline = Time.get_ticks_msec() + REJOIN_SECONDS * 1000
	if _rejoin_deadline > 0: _finish_deadline = mini(_finish_deadline, _rejoin_deadline)
	# None of this room's notices or callbacks belong to the next duel.
	set_block_signals(true)
	_delivering.append(self)
	_deliver_result(Engine.get_main_loop(), self)

static func _deliver_result(tree: SceneTree, link: ELNetworkDuel) -> void:
	while not link._result_packet.is_empty() and Time.get_ticks_msec() < link._finish_deadline:
		await tree.process_frame
		if link._finish_deadline == 0: return
		link.poll(true)
	if link._finish_deadline != 0: link.close()

## There will be no next frame to poll a room left in the background.
static func close_deliveries() -> void:
	var until := Time.get_ticks_msec() + EXIT_GRACE_MSEC
	for link: ELNetworkDuel in _delivering.duplicate(): link.close(true, until)

func close(at_exit := false, exit_deadline := 0) -> void:
	if at_exit and exit_deadline == 0: exit_deadline = Time.get_ticks_msec() + EXIT_GRACE_MSEC
	_stop_discovery()
	_delivering.erase(self)
	_host_port = 0
	if duel != null and duel.gate == self: duel.gate = null
	duel = null
	if match_state == null or not match_state.finished() or waiting_for_result():
		match_state = null
		if recording != null: recording.untrack()
		recording = null
	live = false
	if _peer != null:
		if _failure.is_empty() and _remote != 0 and _peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
			_send(["leave"])
			_flush()
			if _peer is ENetMultiplayerPeer: _part(_peer, _remote, exit_deadline)
			else:
				if at_exit and local_side == 0 and not _result_packet.is_empty() and _remote_result_ack:
					_wait_for_receipt(exit_deadline)
				_peer.close()
		else: _peer.close()
	_peer = null
	_chat_enabled = false
	_remote_emotes = false
	_remote_result_ack = false
	chat_history.clear()
	_selection = null
	sealed = ELSealed.OFF
	sealed_deck = null
	_sealed_seed = 0
	_pools.clear()
	_skills.clear()
	_guest_choice = null
	_resource_level = 0
	_rounds = 1
	_turn_seconds = 0
	_deck_seconds = 0
	_deck_deadline = 0
	_next_presets.assign([{}, {}])
	_clock_deadline = 0
	_round_index = 0
	_local_ready = false
	_remote_ready = false
	_awaiting_pick = false
	_pending.clear()
	_ready_deadline = 0
	_remote = 0
	_lost = 0
	_sequence = 0
	_clear_result()
	_finish_deadline = 0
	_joining = false
	_failure = ""
	_departure = ""
	_guest_token = ""
	_rejoin_deadline = 0
	_return_deadline = 0
	_seat = ""
	_resume_due = false
	_resuming = false
	_resume_digest = ""
	_turning_away = false
	_timeout_fence = 0
	_applying_side = -1

## Closing the host socket also closes the guest's socket. Its last poll
## can lose unread frames if the room closes too soon. During shutdown
## listen only for delivery, without running game or menu callbacks.
func _wait_for_receipt(until: int) -> void:
	_peer.set_block_signals(true)
	while Time.get_ticks_msec() < until and _peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
		_peer.poll()
		for i in mini(64, _peer.get_available_packet_count()):
			var sender := _peer.get_packet_peer()
			var bytes := _peer.get_packet()
			if sender != _remote or bytes.size() > MAX_PACKET: continue
			var value: Variant = JSON.parse_string(bytes.get_string_from_utf8())
			if not value is Array: continue
			if value == ["leave"]: return
			if value.size() == 3 and value[0] == RESULT_ACK:
				_confirm_result(value[1], value[2])
				if _result_packet.is_empty(): return
		OS.delay_msec(5)

## Closes a direct connection once the goodbye has arrived: ended at once, the
## other machine would drop the unread goodbye and wait for a return. The game
## goes on meanwhile; when it is closing, this waits here for a moment.
func _part(peer: ENetMultiplayerPeer, id: int, exit_deadline: int) -> void:
	peer.peer_connected.disconnect(_connected)
	peer.peer_disconnected.disconnect(_disconnected)
	peer.refuse_new_connections = true
	var link := peer.get_peer(id)
	if link == null: return peer.close()
	link.peer_disconnect_later()
	if exit_deadline > 0:
		while link.is_active() and Time.get_ticks_msec() < exit_deadline:
			peer.poll()
			OS.delay_msec(5)
		return peer.close()
	_parting.append(peer)
	_see_off(Engine.get_main_loop(), peer, link)

static func _see_off(tree: SceneTree, peer: ENetMultiplayerPeer, link: ENetPacketPeer) -> void:
	var until := Time.get_ticks_msec() + 2000
	while _parting.has(peer) and link.is_active() and Time.get_ticks_msec() < until:
		peer.poll()
		await tree.process_frame
	peer.close()
	_parting.erase(peer)

## A new duel may need the port of one that is still saying goodbye.
static func _end_partings() -> void:
	for peer in _parting: peer.close()
	_parting.clear()

func _flush() -> void:
	if _peer is ENetMultiplayerPeer: (_peer as ENetMultiplayerPeer).get_host().flush()
	elif _peer is ELRelayPeer: (_peer as ELRelayPeer).flush()

func _stop_discovery() -> void:
	if _discovery == null: return
	_discovery.close()
	_discovery = null
