class_name ELThronesOnline
extends ELAutochessOnline
## A war of Four Thrones for two to four people, in the rooms of online
## Autochess. Nobody sends the war itself: the host stamps each order with the
## step it belongs to and tells how far the war has gone, and every machine
## plays those steps with the same computers in the seats nobody took. So a
## person who lost the connection gets all orders again and plays up to now.

signal war_started(table: ELThronesGame)
## Who is not ready yet, or that the war begins.
signal waiting_changed
## Somebody paused the war or changed its pace.
signal paced(seat: int)

const SIDES := 4
## The castles in the order in which people come: two sit across from each other.
const SEATS := [3, 1, 0, 2]
const PROTOCOL := 3
const SPEEDS := [1.0, 2.0, 3.0]
## Orders a guest may send in a second; more are not read.
var orders_a_second := 20
const ORDERS_AT_ONCE := 2000

var table: ELThronesGame
## This player's line in the lobby.
var mine := 0
## The war stands still until every person is ready, however long that takes. Who
## leaves is not waited for.
var holding := true
## Seats the war waits for, and which of them have still to load.
var waiting: Array[int] = []
var loading: Array[int] = []
var paused := false
var speed := 1.0
var _loaded := {}
## Seat by guest who is back but still loading.
var _coming := {}
var _told_orders := 0
var _told_step := -1
var _told_wait := ""
var _past: Array = []
var _asked := {}
var _asked_at := 0

func _init() -> void:
	words = {"full": "All four castles are taken.", "twice": "This player has already joined the war."}

func running() -> bool: return table != null

func _most_guests() -> int: return SIDES - 1

## Everything the war depends on: what Autochess's fights depend on, the rules
## of this mode, and how a short war between computers goes on this machine.
func _mark() -> String:
	var constants := {}
	for script: Script in [preload("res://src/autochess/thrones_rules.gd"), ELThronesBot, ELThronesGame]:
		var all := script.get_script_constant_map()
		for key: String in all:
			if typeof(all[key]) in [TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_STRING, TYPE_ARRAY, TYPE_DICTIONARY, TYPE_RECT2]: constants[key] = var_to_str(all[key])
	var trial := ELThronesGame.new()
	var rows := []
	for index in SIDES: rows.append({"color": ELThronesRules.COLORS[index], "hero": "", "person": "", "manner": index})
	trial.begin_table(profile, 4242, rows, 0)
	for n in 300: trial._step()
	return WAR + JSON.stringify([PROTOCOL, signature(profile), constants, trial.fingerprint()], "", true, true).sha256_text()

## ------------------------------------------------------------------ the lobby

func _color(hero: String) -> String: return ELAutochessCharacters.color(profile, hero)

func _taken(color: String, but := -1) -> bool:
	for index in lobby.size():
		if index != but and _color(String(lobby[index].character)) == color: return true
	return false

## Each race has one castle: whoever comes later gets a race that is free.
func _hero_for(wanted: String) -> String:
	var hero := ELAutochessCharacters.valid(profile, wanted)
	if not _taken(_color(hero)): return hero
	for other: String in ELAutochessCharacters.choices(profile):
		if not _taken(_color(other)): return other
	return hero

## Whether this player may choose a hero of this color now.
func may_lead(color: String) -> bool: return not _taken(color, mine)

func choose_hero(hero: String) -> void:
	if running(): return
	if is_host:
		var error := _choose(0, hero)
		if not error.is_empty(): message.emit(ELAutochessText.t(profile, error))
	elif _peer != null: _send(1, ["hero", hero])

func _choose(row: int, wanted: String) -> String:
	var hero := ELAutochessCharacters.valid(profile, wanted)
	if _taken(_color(hero), row): return "Another player leads this race. Choose a hero of another."
	lobby[row].character = hero
	_broadcast_lobby()
	return ""

func _broadcast_lobby() -> void:
	var rows := []
	for row in lobby: rows.append([String(row.name), String(row.character)])
	for index in range(1, lobby.size()): _send(int(lobby[index].peer), ["lobby", rows, index])
	lobby_changed.emit()

## ------------------------------------------------------------------ the host

## Begins the war with everyone who joined; computers lead the other castles.
func start_war(seed_value: int) -> ELThronesGame:
	if not is_host or running(): return table
	var lot := RandomNumberGenerator.new()
	lot.seed = seed_value
	var rows := [{}, {}, {}, {}]
	for index in mini(lobby.size(), SIDES):
		rows[SEATS[index]] = {"color": _color(String(lobby[index].character)), "hero": String(lobby[index].character), "person": String(lobby[index].name), "manner": 0}
	var free: Array = ELThronesRules.COLORS.filter(func(color: String) -> bool: return not _taken(color))
	for index in SIDES:
		if rows[index].is_empty(): rows[index] = {"color": free.pop_at(lot.randi_range(0, free.size() - 1)), "hero": "", "person": "", "manner": lot.randi_range(0, ELThronesBot.MANNERS.size() - 1)}
	table = ELThronesGame.new()
	table.link = self
	seat = SEATS[0]
	table.begin_table(profile, seed_value, rows, seat)
	_setup = {"seed": seed_value, "rows": rows}
	_told_step = 0
	for index in range(1, mini(lobby.size(), SIDES)):
		_seats[int(lobby[index].peer)] = SEATS[index]
		_send(int(lobby[index].peer), ["start", SEATS[index], _setup, 0, 0])
	war_started.emit(table)
	return table
var _setup := {}

## This machine is ready to show the war.
func loaded() -> void:
	if is_host: _loaded[seat] = true
	else: _send(1, ["loaded"])

func _host_step(_delta: float) -> void:
	if holding: _hold()
	_tell()

## Before the war: everybody loads, takes a gift, buys and says that they are ready.
func _hold() -> void:
	waiting = table.late()
	holding = not waiting.is_empty()
	loading.assign(waiting.filter(func(index: int) -> bool: return not _loaded.has(index)))
	var word := "%s %s %s" % [waiting, loading, holding]
	if word == _told_wait: return
	_told_wait = word
	for peer: int in _seats: _send(peer, _wait_word())
	waiting_changed.emit()

func _wait_word() -> Array: return ["wait", waiting, loading, holding]

## Tells the guests how far the war has gone and what was ordered.
func _tell() -> void:
	if table.orders.size() == _told_orders and table.steps == _told_step: return
	var word := ["go", table.steps, table.orders.slice(_told_orders)]
	_told_orders = table.orders.size()
	_told_step = table.steps
	for peer: int in _seats: _send(peer, word)

func tell_mark(step: int, mark: String) -> void:
	for peer: int in _seats: _send(peer, ["mark", step, mark])

func _host_receive(sender: int, packet: Array) -> void:
	match String(packet[0]):
		"cmd":
			if not running() or not _seats.has(sender) or packet.size() < 3 or not packet[1] is String or not packet[2] is Array: return
			var who := int(_seats[sender])
			# While the computer still leads the side, its person only watches.
			if table.people[who].is_empty() or not _may_ask(sender): return
			var tidy: Variant = ELThronesGame.tidied(packet[1], packet[2])
			if tidy == null: return
			var error := table.enact(who, packet[1], tidy)
			if not error.is_empty(): _send(sender, ["error", error])
		"hero":
			if running() or packet.size() < 2: return
			for index in range(1, lobby.size()):
				if int(lobby[index].peer) != sender: continue
				var error := _choose(index, String(packet[1]))
				if not error.is_empty():
					_broadcast_lobby()
					_send(sender, ["error", error])
				return
		"loaded":
			if not running() or not _seats.has(sender): return
			var who := int(_seats[sender])
			_loaded[who] = true
			if _coming.has(sender):
				table.take_back(who, String(_coming[sender]))
				_coming.erase(sender)
		"pace":
			if running() and _seats.has(sender) and packet.size() >= 3 and (packet[2] is float or packet[2] is int): _set_pace(bool(packet[1]), float(packet[2]), int(_seats[sender]))
		_: super(sender, packet)

func _may_ask(sender: int) -> bool:
	var second := Time.get_ticks_msec() / 1000
	if second != _asked_at:
		_asked_at = second
		_asked.clear()
	_asked[sender] = int(_asked.get(sender, 0)) + 1
	return int(_asked[sender]) <= orders_a_second

## A person left: a computer leads on until they return.
func _seat_lost(lost: int, token: String) -> void:
	if not running(): return
	_loaded.erase(lost)
	if not token.is_empty(): _departed[token] = {"seat": lost, "name": _name_at(lost)}
	if table.people[lost].is_empty(): return
	table.hand_over(lost, lost % ELThronesBot.MANNERS.size())

func _name_at(index: int) -> String:
	return String(_setup.rows[index].person)

func _disconnected(id: int) -> void:
	if not is_host and id == 1:
		_fail("The host has left, or the connection was lost.")
		return
	_coming.erase(id)
	super(id)

func _rejoin(sender: int, token: String) -> void:
	# The old connection may not have been missed yet.
	for index in range(lobby.size() - 1, 0, -1):
		var old := int(lobby[index].peer)
		if token.is_empty() or String(lobby[index].get("token", "")) != token or not _seats.has(old): continue
		_send(old, ["refused", "This player has joined again from another connection."])
		_disconnected(old)
		if _peer != null and _peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED: _peer.disconnect_peer(old)
	if token.is_empty() or not _departed.has(token):
		_send(sender, ["refused", "The war has already begun."])
		return
	var back: Dictionary = _departed[token]
	_departed.erase(token)
	_tell()
	_seats[sender] = int(back.seat)
	_coming[sender] = String(back.name)
	lobby.append({"peer": sender, "name": String(back.name), "character": "", "token": token})
	# All the orders of a long war are more than one message may hold.
	for from in range(0, table.orders.size(), ORDERS_AT_ONCE): _send(sender, ["past", table.orders.slice(from, from + ORDERS_AT_ONCE)])
	_send(sender, ["start", int(back.seat), _setup, table.steps, table.orders.size()])
	_send(sender, _wait_word())
	_send(sender, ["pace", paused, speed, -1])

## ------------------------------------------------------------------ both

## Pause and pace are the whole table's, and anyone may change them.
func ask_pace(stop: bool, pace: float) -> void:
	if is_host: _set_pace(stop, pace, seat)
	else: _send(1, ["pace", stop, pace])

func _set_pace(stop: bool, pace: float, who: int) -> void:
	paused = stop
	speed = pace if pace in SPEEDS else 1.0
	for peer: int in _seats: _send(peer, ["pace", paused, speed, who])
	paced.emit(who)

func ask(op: String, args: Array) -> void: _send(1, ["cmd", op, args])

func _guest_receive(packet: Array) -> void:
	match String(packet[0]):
		"lobby":
			if packet.size() > 2: mine = int(packet[2])
			super(packet)
		"start":
			if packet.size() < 5 or running() or not packet[2] is Dictionary: return
			if int(packet[4]) != _past.size():
				_fail("Could not connect.")
				return
			_joining = false
			seat = clampi(int(packet[1]), 0, SIDES - 1)
			table = ELThronesGame.new()
			table.link = self
			table.begin_table(profile, int(packet[2].seed), packet[2].rows, seat)
			table.heed(int(packet[3]), _past)
			_past = []
			war_started.emit(table)
		"past":
			if packet.size() > 1 and packet[1] is Array and not running(): _past.append_array(packet[1])
		"go":
			if running() and packet.size() >= 3 and packet[2] is Array: table.heed(int(packet[1]), packet[2])
		"mark":
			if running() and packet.size() >= 3: table.heed_mark(int(packet[1]), String(packet[2]))
		"wait":
			if packet.size() < 4 or not packet[1] is Array or not packet[2] is Array: return
			waiting.assign((packet[1] as Array).map(func(v: Variant) -> int: return int(v)))
			loading.assign((packet[2] as Array).map(func(v: Variant) -> int: return int(v)))
			holding = bool(packet[3])
			waiting_changed.emit()
		"pace":
			if packet.size() < 4: return
			paused = bool(packet[1])
			speed = float(packet[2]) if float(packet[2]) in SPEEDS else 1.0
			paced.emit(int(packet[3]))
		"refused", "error": super(packet)

## The war here is not the host's any more: better none than a wrong one.
func give_up() -> void:
	_fail("This machine's war went another way than the host's. The computer leads your side on.")
