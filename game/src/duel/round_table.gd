class_name ELRoundTable
extends RefCounted
## A round table (ELTableDraft) over an online room: the host deals the packs,
## counts the choices and runs the knockout; each duel of the knockout is an
## ordinary network duel (ELNetworkDuel) in a room of its own between its two
## players. A player only ever receives the pack in hand. After the draft
## everybody learns all pools, which the duels need on both machines.
##
## Computer players fill the empty seats of a private table. They draft, and
## fight whoever meets them on that player's own machine.
##
## At a rated table (ELLadder) the server draws the knockout and judges the
## results; then this session is only needed until the draft is over.

## The people here, the pack or the choices have changed.
signal changed
## The draft is over: `pools` and `skills` hold what everybody took.
signal dealt
## This player has a match: `pair` says against whom, {} for none now.
signal paired
signal message(text: String)
signal closed(reason: String)

enum Stage { LOBBY, DRAFT, DUELS, OVER }

const VERSION := 1
const MAX_PACKET := 65536
const CODE_MARK := "T-"
const BUILD_SECONDS := 300
const BETWEEN_SECONDS := 120
## A player who dropped out of the knockout forfeits after this long.
const ABSENT_MSEC := 150000
## A lone claim to have won waits this long for the other player's word.
const CLAIM_MSEC := 60000
## How long a guest keeps trying to come back to a started table.
const RETURN_MSEC := 90000
const RETRY_MSEC := 3000
## Slack for a choice on its way when the time is up.
const GRACE_MSEC := 1500
const MAX_NAME := 16

var profile: ELProfile
var room := ""
var is_host := true
var rated := false
var stage := Stage.LOBBY
var seat := 0
## Rows by seat: {"name", "peer" (0 for a computer), "token", "gone" (since
## when the player is away, 0 if here)}. A guest has the names only.
var seats: Array[Dictionary] = []
## Seats the host has set out, 4 or 8.
var size := 8
## The pack in hand, what was taken so far, and the choice made in it.
var pack: Array[String] = []
var taken: Array[String] = []
var choice := -1
var step := 0
var deadline := 0
## Which seats have chosen.
var decided: Array[bool] = []
var pools: Array[Dictionary] = []
var skills: Array[Dictionary] = []
var bracket: Array = []
## {"round", "slot", "other" (seat), "room", "role" ("host", "guest" or
## "computer")}
var pair := {}
var _draft: ELTableDraft
var _peer: ELRelayPeer
var _token := ""
var _name := ""
var _joining := false
var _hello_sent := false
var _join_deadline := 0
var _return_until := 0
var _retry_at := 0
var _closed := false
## Rated: tokens the server's seats were given, as nobody else may sit down.
var _expected: Array = []
## Room codes and reports by "round:slot": {"room", "said": {seat: result}, "at"}.
var _matches := {}
var _random := RandomNumberGenerator.new()

## Opens a private table others join with the code.
func host(data: ELProfile, name: String, code := "") -> Error:
	profile = data
	is_host = true
	room = code if not code.is_empty() else ELRelayPeer.new_code()
	_random.seed = _secret()
	seats = [{"name": "", "peer": 1, "token": ELNetworkDuel.player_token(), "gone": 0}]
	_rename(0, name)
	return _open()

func join(data: ELProfile, code: String, name: String) -> Error:
	profile = data
	is_host = false
	room = ELRelayPeer.clean_code(code)
	if room.is_empty(): return ERR_INVALID_PARAMETER
	_name = clean_name(name)
	_token = ELNetworkDuel.player_token()
	return _open()

## Sits down at a rated table: the server has given out the seats, the first
## one hosts. The draft starts when everybody is there, or after a while
## without those who are not.
func sit(data: ELProfile, code: String, own_seat: int, names: Array) -> Error:
	rated = true
	size = names.size()
	seat = own_seat
	var result := host(data, names[0], code) if own_seat == 0 else join(data, code, names[own_seat])
	if own_seat == 0:
		_expected = names
		_join_deadline = Time.get_ticks_msec() + 30000
	return result

static func _secret() -> int:
	return Crypto.new().generate_random_bytes(8).decode_s64(0)

static func clean_name(value: String) -> String:
	return ELNetworkDuel._clean_chat(value.left(MAX_NAME * 2)).left(MAX_NAME).strip_edges()

## The room a typed code means: a table's is written T-ABC234.
static func code_of(text: String) -> String:
	var code := text.strip_edges().to_upper().replace(" ", "")
	return ELRelayPeer.clean_code(code.trim_prefix(CODE_MARK)) if code.begins_with(CODE_MARK) else ""

func _open() -> Error:
	_closed = false
	_peer = ELRelayPeer.new()
	_peer.peer_disconnected.connect(_disconnected)
	var result := _peer.host_room(room, ELTableDraft.SEATS[-1] - 1) if is_host else _peer.join_room(room)
	if result != OK:
		_peer = null
		return result
	_joining = not is_host
	_hello_sent = false
	if not is_host: _join_deadline = Time.get_ticks_msec() + (15000 if not rated else 30000)
	return OK

func close() -> void:
	if _peer != null:
		if not is_host and _peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
			_send(1, ["leave"])
			_peer.flush()
		_peer.close()
	_peer = null
	_closed = true

func _fail(reason: String) -> void:
	if _closed: return
	close()
	closed.emit(reason)

func _send(target: int, packet: Array) -> void:
	if _peer == null or target == 0: return
	_peer.set_target_peer(target)
	_peer.put_packet(JSON.stringify(packet).to_utf8_buffer())

func _tell_all(packet: Array) -> void:
	for row in seats:
		if int(row.peer) > 1: _send(int(row.peer), packet)

func human(index: int) -> bool:
	return index >= 0 and index < seats.size() and not bool(seats[index].get("computer", false))

func seat_name(index: int) -> String:
	return String(seats[index].name) if index >= 0 and index < seats.size() else ""

func seconds_left() -> int:
	return maxi(0, ceili((deadline - Time.get_ticks_msec()) / 1000.0)) if deadline > 0 else -1

func poll() -> void:
	if _peer == null:
		if _return_until > 0: _come_back()
		return
	_peer.poll()
	if _peer == null: return
	if _peer.get_connection_status() == MultiplayerPeer.CONNECTION_DISCONNECTED: return _lost(_peer.close_reason)
	if _joining and not _hello_sent and _peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
		_hello_sent = true
		_send(1, ["hello", VERSION, "%d/%s" % [ELNetworkDuel.VERSION, _rules()], _name, _token, seat])
	if _joining and Time.get_ticks_msec() > _join_deadline: return _lost("")
	for i in mini(128, _peer.get_available_packet_count()):
		var sender := _peer.get_packet_peer()
		var bytes := _peer.get_packet()
		var value: Variant = JSON.parse_string(bytes.get_string_from_utf8()) if bytes.size() <= MAX_PACKET else null
		if value is not Array or value.is_empty() or value[0] is not String: continue
		if is_host: _host_receive(sender, value)
		elif sender == 1: _guest_receive(value)
		if _peer == null: return
	if is_host: _host_step(Time.get_ticks_msec())

## The connection to the room is gone. A guest of a started table tries again.
func _lost(reason: String) -> void:
	_peer.close()
	_peer = null
	# A rated knockout goes on through the server.
	if rated and stage >= Stage.DUELS: return
	if not is_host and (stage != Stage.LOBBY or rated):
		if _return_until == 0:
			_return_until = Time.get_ticks_msec() + RETURN_MSEC
			message.emit("The connection was lost. Trying to return to the table…")
		if Time.get_ticks_msec() < _return_until:
			_retry_at = Time.get_ticks_msec() + RETRY_MSEC
			return
	_return_until = 0
	_fail(reason if not reason.is_empty() else "The connection to the table was lost.")

func _come_back() -> void:
	if Time.get_ticks_msec() < _retry_at: return
	if _open() != OK: _fail("The connection to the table was lost.")

func _rules() -> String:
	return "el2+second_balance" if ELSecondBalance.active(profile) else profile.id

# --- Host -------------------------------------------------------------------------

func _seat_of(peer: int) -> int:
	for i in seats.size():
		if int(seats[i].peer) == peer: return i
	return -1

func _host_receive(sender: int, packet: Array) -> void:
	var who := _seat_of(sender)
	match packet[0]:
		"hello":
			if who >= 0: return
			if packet.size() != 6 or packet[3] is not String or packet[4] is not String or packet[4].length() != 32: return _refuse(sender, "Invalid network message.")
			if packet[1] != VERSION or packet[2] != "%d/%s" % [ELNetworkDuel.VERSION, _rules()]:
				return _refuse(sender, "Use the same Demiurges version and game edition, with the same Etherlords II card balance option.")
			_welcome(sender, packet[3], packet[4], int(packet[5]) if ELLuaSave._integer(packet[5], 0, 7) else 0)
		"name":
			if who > 0 and stage == Stage.LOBBY and not rated and packet.size() == 2 and packet[1] is String: _rename(who, packet[1])
		"pick":
			if who > 0 and stage == Stage.DRAFT and packet.size() == 3 and packet[1] == step and ELLuaSave._integer(packet[2], 0, ELTableDraft.STEPS): _take(who, int(packet[2]))
		"result":
			if who > 0 and packet.size() == 4 and ELLuaSave._integer(packet[1], 0, 2) and ELLuaSave._integer(packet[2], 0, 3) and ELLuaSave._integer(packet[3], -1, 2): _report(who, int(packet[1]), int(packet[2]), int(packet[3]))
		"leave":
			if who > 0: _leave(who)

func _refuse(peer: int, reason: String) -> void:
	_send(peer, ["refused", reason])

func _welcome(peer: int, name: String, token: String, wanted: int) -> void:
	if token == String(seats[0].token): return _refuse(peer, "This player has already joined the tournament.")
	for i in range(1, seats.size()):
		if String(seats[i].token) != token: continue
		if stage == Stage.LOBBY and not rated: return _refuse(peer, "This player has already joined the tournament.")
		var before := int(seats[i].peer)
		seats[i].peer = peer
		seats[i].gone = 0
		if before > 1: _peer.disconnect_peer(before)
		_seat_down(i)
		return
	if stage != Stage.LOBBY: return _refuse(peer, "The game has already started.")
	if rated:
		# The seats are the server's; a guest says which one is its own.
		while seats.size() < size: seats.append({"name": _expected[seats.size()], "peer": 0, "token": "", "gone": 0})
		if wanted < 1 or wanted >= size or not String(seats[wanted].token).is_empty(): return _refuse(peer, "The tournament is full.")
		seats[wanted].merge({"peer": peer, "token": token}, true)
	else:
		if seats.size() >= size: return _refuse(peer, "The tournament is full.")
		seats.append({"name": "", "peer": peer, "token": token, "gone": 0})
		_rename(seats.size() - 1, name)
		return
	_show_lobby()

func _rename(index: int, value: String) -> void:
	var name := clean_name(value)
	var wanted := name if not name.is_empty() else ELRemakeText.t("Player %d", profile) % (index + 1)
	var number := 2
	name = wanted
	while range(seats.size()).any(func(i: int) -> bool: return i != index and String(seats[i].name) == name):
		name = "%s %d" % [wanted, number]
		number += 1
	seats[index].name = name
	_show_lobby()

func rename(value: String) -> void:
	if stage != Stage.LOBBY or rated: return
	_name = clean_name(value)
	if is_host: _rename(0, value)
	else: _send(1, ["name", _name])

func set_size(value: int) -> void:
	if not is_host or stage != Stage.LOBBY or value not in ELTableDraft.SEATS or value < seats.size(): return
	size = value
	_show_lobby()

func _show_lobby() -> void:
	var names := seats.map(func(row: Dictionary) -> String: return row.name)
	for i in range(1, seats.size()): _send(int(seats[i].peer), ["lobby", i, names, size])
	changed.emit()

## A player who came back gets everything the table has so far.
func _seat_down(index: int) -> void:
	var peer := int(seats[index].peer)
	if stage == Stage.LOBBY: return _show_lobby()
	_send(peer, ["seats", index, seats.map(func(row: Dictionary) -> Array: return [row.name, not human(seats.find(row))])])
	if stage == Stage.DRAFT: _hand(index)
	else:
		_send(peer, ["dealt", pools, skills])
		if not rated: _send_bracket(index)
	changed.emit()

## Starts the draft with whoever is here; computer players take the rest.
func start() -> bool:
	if not is_host or stage != Stage.LOBBY: return false
	_draft = ELTableDraft.new()
	if not _draft.begin(profile, size, _secret()): return false
	while seats.size() < size:
		if rated: seats.append({"name": _expected[seats.size()], "peer": 0, "token": "", "gone": Time.get_ticks_msec()})
		else: seats.append({"name": ELRemakeText.t("Computer %d", profile) % (seats.size() + 1), "peer": 0, "token": "", "gone": 0, "computer": true})
	stage = Stage.DRAFT
	if not rated:
		var order: Array = range(size)
		for i in range(size - 1, 0, -1):
			var j := _random.randi_range(0, i)
			var kept: Variant = order[i]
			order[i] = order[j]
			order[j] = kept
		bracket = ELTableDraft.new_bracket(order)
	var rows := []
	for i in size: rows.append([seats[i].name, not human(i)])
	for i in range(1, size): _send(int(seats[i].peer), ["seats", i, rows])
	_next_step()
	return true

func _next_step() -> void:
	step = _draft.step
	deadline = Time.get_ticks_msec() + ELTableDraft.seconds(step) * 1000
	for i in size:
		if not _here(i): _draft.choose(i, _draft.suggestion(i))
	for i in range(1, size): _hand(i)
	pack = _draft.pack(0)
	taken.assign(_draft.picks[0])
	choice = -1
	_count()

func _here(index: int) -> bool:
	return index == 0 or int(seats[index].peer) > 1

func _hand(index: int) -> void:
	_send(int(seats[index].peer), ["pack", step, maxi(0, deadline - Time.get_ticks_msec()), _draft.pack(index), _draft.picks[index], _draft.chosen[index]])

func _count() -> void:
	decided.assign(_draft.chosen.map(func(index: int) -> bool: return index >= 0))
	_tell_all(["decided", step, decided])
	changed.emit()

func _take(index: int, at: int) -> void:
	if not _draft.choose(index, at): return
	if index == 0: choice = at
	_count()

## This player's choice from the pack in hand.
func pick(index: int) -> void:
	if stage != Stage.DRAFT or index < 0 or index >= pack.size(): return
	if is_host: return _take(0, index)
	choice = index
	_send(1, ["pick", step, index])
	changed.emit()

func _host_step(now: int) -> void:
	match stage:
		Stage.LOBBY:
			if rated and ((seats.size() == size and seats.all(func(row: Dictionary) -> bool: return int(row.peer) > 0)) or now > _join_deadline): start()
		Stage.DRAFT:
			if not _draft.ready() and now < deadline + GRACE_MSEC: return
			_draft.advance()
			if _draft.finished(): _finish_draft()
			else: _next_step()
		Stage.DUELS:
			if not rated: _run_knockout(now)

func _finish_draft() -> void:
	stage = Stage.DUELS
	deadline = 0
	pools.assign(_draft.picks.map(func(entries: Array) -> Dictionary: return ELTableDraft.pool(entries)))
	skills.assign(_draft.picks.map(func(entries: Array) -> Dictionary: return ELTableDraft.skills(entries)))
	taken.assign(_draft.picks[0])
	_tell_all(["dealt", pools, skills])
	dealt.emit()
	if not rated: _show_bracket()

## Somebody whose choices cannot make a deck is out, as at the original table.
func can_play(index: int) -> bool:
	return index >= 0 and index < pools.size() and not ELSealed.colours(profile, pools[index]).is_empty()

func _run_knockout(now: int) -> void:
	var moved := false
	for round_index in bracket.size():
		for slot in bracket[round_index].size():
			var pairing: Array = bracket[round_index][slot]
			if pairing[2] != null or pairing[0] == null or pairing[1] == null: continue
			var winner: Variant = _judge(round_index, slot, pairing, now)
			if winner == null: continue
			ELTableDraft.settle(bracket, round_index, slot, int(winner))
			moved = true
	if not moved: return
	if ELTableDraft.champion(bracket) != null: stage = Stage.OVER
	_show_bracket()

## Who goes on from a pairing, -1 for nobody, null while it is not known.
func _judge(round_index: int, slot: int, pairing: Array, now: int) -> Variant:
	var a := int(pairing[0])
	var b := int(pairing[1])
	if a < 0 or b < 0: return maxi(a, b)
	var able := [can_play(a), can_play(b)]
	if not able[0] or not able[1]: return a if able[0] else (b if able[1] else -1)
	if not human(a) and not human(b): return a if _random.randf() < 0.5 else b
	var entry := _match(round_index, slot)
	var said: Dictionary = entry.said
	if not human(a) or not human(b):
		var person := a if human(a) else b
		if said.has(person): return person if said[person] == 1 else (-1 if said[person] == 0 else a + b - person)
		return a + b - person if _absent(person, now) else null
	if said.get(a) == -1 and said.get(b) != -1: return b
	if said.get(b) == -1 and said.get(a) != -1: return a
	if said.size() == 2:
		if said[a] == 1 and said[b] != 1: return a
		if said[b] == 1 and said[a] != 1: return b
		return -1
	if said.size() == 1:
		var claimant: int = said.keys()[0]
		if _gone(a + b - claimant) or now - int(entry.at) > CLAIM_MSEC: return claimant if said[claimant] != 0 else -1
		return null
	if _absent(a, now) and _absent(b, now): return -1
	# Who left the table for good will not play.
	if _left(a) != _left(b): return b if _left(a) else a
	return null

func _gone(index: int) -> bool:
	return index != 0 and int(seats[index].peer) <= 1

func _left(index: int) -> bool:
	return _gone(index) and int(seats[index].gone) < 0

func _absent(index: int, now: int) -> bool:
	return _gone(index) and now - int(seats[index].gone) > ABSENT_MSEC

func _match(round_index: int, slot: int) -> Dictionary:
	var key := "%d:%d" % [round_index, slot]
	if not _matches.has(key): _matches[key] = {"room": ELRelayPeer.new_code(), "said": {}, "at": 0}
	return _matches[key]

func _report(index: int, round_index: int, slot: int, result: int) -> void:
	if rated or round_index >= bracket.size() or slot >= bracket[round_index].size(): return
	var pairing: Array = bracket[round_index][slot]
	if pairing[2] != null or pairing[0] == null or pairing[1] == null or index not in [pairing[0], pairing[1]]: return
	var entry := _match(round_index, slot)
	if entry.said.has(index): return
	entry.said[index] = result
	entry.at = Time.get_ticks_msec()

func _show_bracket() -> void:
	for i in range(1, size): _send_bracket(i)
	pair = _pair_for(0)
	changed.emit()
	paired.emit()

func _send_bracket(index: int) -> void:
	if human(index): _send(int(seats[index].peer), ["bracket", bracket, _pair_for(index)])

func _pair_for(index: int) -> Dictionary:
	var at := ELTableDraft.pairing_of(bracket, index)
	if at.is_empty(): return {}
	var pairing: Array = bracket[at[0]][at[1]]
	if pairing[0] == null or pairing[1] == null or not can_play(index): return {}
	var first: bool = pairing[0] == index
	var other: int = pairing[1] if first else pairing[0]
	if other < 0 or not can_play(other) or _match(at[0], at[1]).said.has(index): return {}
	return {"round": at[0], "slot": at[1], "other": other, "room": _match(at[0], at[1]).room, "role": "computer" if not human(other) else ("host" if first else "guest")}

func _disconnected(peer: int) -> void:
	if not is_host: return
	var who := _seat_of(peer)
	if who < 1: return
	if stage == Stage.LOBBY and not rated:
		seats.remove_at(who)
		return _show_lobby()
	seats[who].peer = 0
	seats[who].gone = Time.get_ticks_msec()
	if stage == Stage.DRAFT and _draft.chosen[who] < 0:
		_draft.choose(who, _draft.suggestion(who))
		_count()
	changed.emit()

## Said goodbye: there is nobody to wait for.
func _leave(who: int) -> void:
	var peer := int(seats[who].peer)
	_disconnected(peer)
	if stage != Stage.LOBBY or rated: seats[who].gone = -ABSENT_MSEC
	_peer.disconnect_peer(peer)

# --- Guest ------------------------------------------------------------------------

func _guest_receive(packet: Array) -> void:
	if packet[0] != "refused":
		_joining = false
		_return_until = 0
	match packet[0]:
		"refused": _fail(packet[1] if packet.size() == 2 and packet[1] is String else "Could not connect.")
		"lobby":
			if packet.size() != 4 or not ELLuaSave._integer(packet[1], 1, 7) or packet[2] is not Array or packet[3] not in ELTableDraft.SEATS: return
			seat = int(packet[1])
			size = int(packet[3])
			_read_seats(packet[2].map(func(name: Variant) -> Array: return [name, false]))
		"seats":
			if packet.size() != 3 or not ELLuaSave._integer(packet[1], 1, 7) or packet[2] is not Array: return
			seat = int(packet[1])
			_read_seats(packet[2])
			size = seats.size()
		"pack":
			if packet.size() != 6 or not ELLuaSave._integer(packet[1], 0, ELTableDraft.STEPS - 1) or not ELLuaSave._integer(packet[2], 0, 60000): return
			if not _entries(packet[3]) or not _entries(packet[4]) or not ELLuaSave._integer(packet[5], -1, ELTableDraft.STEPS): return
			stage = Stage.DRAFT
			step = int(packet[1])
			deadline = Time.get_ticks_msec() + int(packet[2])
			pack.assign(packet[3])
			taken.assign(packet[4])
			choice = int(packet[5])
			changed.emit()
		"decided":
			if packet.size() != 3 or packet[1] != step or packet[2] is not Array or packet[2].any(func(value: Variant) -> bool: return value is not bool): return
			decided.assign(packet[2])
			changed.emit()
		"dealt":
			if packet.size() == 3 and stage < Stage.DUELS and _read_dealt(packet[1], packet[2]): dealt.emit()
		"bracket":
			if packet.size() != 3 or stage < Stage.DUELS: return
			var next := ELTableDraft.checked_bracket(packet[1], size)
			if next.is_empty(): return
			bracket = next
			pair = _checked_pair(packet[2])
			if ELTableDraft.champion(bracket) != null: stage = Stage.OVER
			changed.emit()
			paired.emit()

func _read_seats(rows: Array) -> void:
	if rows.size() > ELTableDraft.SEATS[-1]: return
	seats.clear()
	for row: Variant in rows:
		if row is Array and row.size() == 2 and row[0] is String: seats.append({"name": clean_name(row[0]), "computer": row[1] == true})
	changed.emit()

func _entries(value: Variant) -> bool:
	if value is not Array or value.size() > ELTableDraft.STEPS: return false
	var spells := profile.table("CombatSpells")
	var offered := ELDuelCosts.duel_skills(profile)
	return value.all(func(entry: Variant) -> bool:
		if entry is not String: return false
		return spells.has(entry) if not ELTableDraft.is_skill(entry) else ELTableDraft.skill_code(entry) in offered)

func _read_dealt(all_pools: Variant, all_skills: Variant) -> bool:
	if all_pools is not Array or all_skills is not Array or all_pools.size() != size or all_skills.size() != size: return false
	pools.clear()
	skills.clear()
	for i in size:
		var learned: Variant = ELTableDraft.checked_skills(profile, all_skills[i])
		var pool := ELTableDraft.checked_pool(profile, all_pools[i])
		if learned == null or pool.is_empty():
			_fail("The installed game data differs from the host.")
			return false
		pools.append(pool)
		skills.append(learned)
	stage = Stage.DUELS
	deadline = 0
	return true

func _checked_pair(value: Variant) -> Dictionary:
	if value is not Dictionary or not value.has_all(["round", "slot", "other", "room", "role"]): return {}
	if not ELLuaSave._integer(value.round, 0, 2) or not ELLuaSave._integer(value.slot, 0, 3) or not ELLuaSave._integer(value.other, 0, size - 1): return {}
	if value.room is not String or ELRelayPeer.clean_code(value.room) != value.room or value.role not in ["host", "guest", "computer"]: return {}
	return {"round": int(value.round), "slot": int(value.slot), "other": int(value.other), "room": value.room, "role": value.role}

# --- Everybody --------------------------------------------------------------------

## The knockout as the server of a rated table sees it; `own` is this
## player's match there, or null.
func follow(rounds: Variant, own: Variant) -> void:
	var next := ELTableDraft.checked_bracket(rounds, size)
	if not rated or next.is_empty(): return
	bracket = next
	pair = {}
	if own is Dictionary:
		var at := ELTableDraft.pairing_of(bracket, seat)
		if not at.is_empty(): pair = _checked_pair(own.merged({"round": at[0], "slot": at[1]}, true))
		if not pair.is_empty() and ELLuaSave._integer(own.get("match"), 1, 0x7fffffffffff): pair.match = int(own.match)
	if stage >= Stage.DUELS and ELTableDraft.champion(bracket) != null: stage = Stage.OVER
	changed.emit()
	paired.emit()

## How this player's match ended: 1 won, 0 drawn, -1 lost, 2 not played. `at`
## (place_name of its pair) says which match: the table may have moved on by
## itself, as when the other player left.
func report(result: int, at := "") -> void:
	if pair.is_empty() or at not in ["", place_name(pair)]: return
	var played := pair
	pair = {}
	if not rated:
		if is_host: _report(0, played.round, played.slot, result)
		else: _send(1, ["result", played.round, played.slot, result])
	changed.emit()

static func place_name(of: Dictionary) -> String:
	return "%d:%d" % [of.round, of.slot]

## The two drafts of this player's match, by side of the duel (host first).
func duel_table(build_seconds: int, last_choice: Variant) -> Dictionary:
	var first := seat if pair.role != "guest" else int(pair.other)
	var second := int(pair.other) if pair.role != "guest" else seat
	return {"pools": [pools[first], pools[second]], "skills": [skills[first], skills[second]], "build": build_seconds, "choice": last_choice}

## The seat's best round so far, for the list of places.
func place_of(index: int) -> int:
	var best := 0
	for round_index in bracket.size():
		for pairing: Array in bracket[round_index]:
			if index in pairing.slice(0, 2): best = round_index
			if round_index == bracket.size() - 1 and pairing[2] == index: best = bracket.size()
	return best
