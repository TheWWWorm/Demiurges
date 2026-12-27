extends SceneTree
## Etherlords I strategic games between several people: one host and two to
## seven guests in this process, each a whole ELStrategicSession, without the
## map's graphics. Needs the first game's files:
##   godot --headless --path game --script ../tools/strategic_check.gd -- [--el1=<folder>] [--only=<part>] [--relay=<ws url>]
## Parts: PARTS below.
## They don't depend on each other and can run at the same time. With --relay
## the sessions meet by room code on that server instead of directly.

const PARTS := ["room", "day", "battles", "leaves", "planning", "clock", "silent", "bad", "saves", "full", "defeat", "last", "night", "emotes"]
const MAP := "mmission07"
const BIG_MAP := "mmission06"

var failures: Array[String] = []
var profile: ELProfile
var sessions: Array[ELStrategicSession] = []
var closed := {}
var notices := {}
var opened := {}
var _part := ""
## Commanders whose battle is given up at once, by player.
var _surrender: Array[int] = []
var _frozen: Array[ELStrategicSession] = []
var _winners: Array[int] = []

func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + _part + ": " + what)
	if not ok: failures.append(what)

func _initialize() -> void:
	_run.call_deferred()

func _arg(name: String, fallback: String) -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--" + name + "="): return arg.trim_prefix("--" + name + "=")
	return fallback

func _run() -> void:
	var folder := _arg("el1", "")
	if folder.is_empty() and FileAccess.file_exists("user://profiles.json"):
		var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json"))
		if saved is Dictionary: folder = String(saved.get("el1", ""))
	profile = ELProfile.new()
	if folder.is_empty() or not profile.mount("el1", folder):
		print("SKIP: no Etherlords I files")
		quit()
		return
	if not _arg("relay", "").is_empty(): OS.set_environment("DEMIURGES_RELAY", _arg("relay", ""))
	for part: String in PARTS:
		if _arg("only", part) != part: continue
		_part = part
		var began := Time.get_ticks_msec()
		await call("_part_" + part)
		await _drop_all()
		print("  %s took %.1f s" % [part, (Time.get_ticks_msec() - began) / 1000.0])
	print("strategic check: %d failures" % failures.size())
	quit(1 if not failures.is_empty() else 0)

# --- Harness ----------------------------------------------------------------
func _session() -> ELStrategicSession:
	var session := ELStrategicSession.new()
	session.profile = profile
	root.add_child(session)
	sessions.append(session)
	session.closed.connect(func(reason: String): closed[session] = reason)
	session.takeover_notice.connect(func(text: String): notices[session] = notices.get(session, []) + [text])
	session.world_ready.connect(func(_restored: Dictionary):
		opened[session] = int(opened.get(session, 0)) + 1
		if session.link.is_host and not session.director.presentation.is_connected(_host_event):
			session.director.presentation.connect(_host_event.bind(session))
		session.view_opened())
	return session

func _host_event(data: Dictionary, session: ELStrategicSession) -> void:
	if data.kind == "encounter":
		print("  battle %d: commander %d attacks %d" % [session._battle_id, session.director.state.object(session.director.encounter.hero_id).owner, session.director.state.object(session.director.encounter.opponent_id).owner])
		session.view_opened.call_deferred()

func _drop_all() -> void:
	for session: ELStrategicSession in sessions:
		if is_instance_valid(session): session.queue_free()
	sessions.clear()
	closed.clear()
	notices.clear()
	opened.clear()
	_surrender.clear()
	_frozen.clear()
	_winners.clear()
	for i in 3: await process_frame

## Runs every session until `cond`, playing battles and closing shops.
func _until(cond: Callable, seconds := 20.0) -> bool:
	var deadline := Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < deadline:
		if cond.call(): return true
		for session: ELStrategicSession in sessions:
			if is_instance_valid(session) and session.link.live and session.director != null and not _frozen.has(session): _play(session)
		await process_frame
	return cond.call()

func _play(session: ELStrategicSession) -> void:
	var director := session.director
	if session.link.is_host:
		if not director.dialogue.is_empty(): director.acknowledge()
		director.advance(0.25)
	var visit := session.local_shop_visit()
	if not visit.is_empty() and session._management.is_empty(): session.manage_hero(["visit_close"] + visit, func(_reason: String): pass)
	var relay := session.relay
	if not session.battle_started or relay.duel == null: return
	if relay.can_play():
		if _surrender.has(session.link.local_player): relay.surrender()
		else: ELPracticeAI.step(relay.duel)
	if session.link.is_host and relay.duel.phase == ELDuel.Phase.FINISHED and session._finished:
		_winners.append(relay.duel.winner)
		if not session.observes_battle(): session.finish_battle()

func _entry(map_id: String) -> Dictionary:
	for entry: Dictionary in ELStrategicLobby.catalogue(profile):
		if entry.id == map_id: return entry
	return {}

func _open_seats(map_id: String) -> Array[int]:
	var open: Array[int] = []
	open.assign(_entry(map_id).seats.map(func(seat: Dictionary): return seat.id))
	return open

func _port() -> int:
	return 27400 + PARTS.find(_part) * 4

func _connect_guests(host: ELStrategicSession, count: int) -> bool:
	if not host.link.relay_room.is_empty():
		await _until(func(): return host.link._peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED, 15.0)
	for index in count:
		var guest := _session()
		guest.link.player_name = "Guest %d" % (index + 1)
		guest.link.relay_room = host.link.relay_room
		if guest.link.join(profile, "127.0.0.1", _port()) != OK: return false
		# One after another, so the seats are known.
		if not await _until(func(): return guest.link.in_room() and host.link.roster.size() == index + 2, 20.0): return false
	return true

## A match with `count` guests, all in the first castles of the map.
func _match(count: int, map_id := MAP, turn_seconds := 0, combat_seconds := 0) -> bool:
	var host := _session()
	host.link.player_name = "Host"
	if not _arg("relay", "").is_empty(): host.link.relay_room = ELRelayPeer.new_code()
	if host.link.host(profile, map_id, _port(), _open_seats(map_id), 1, 4242, 1, turn_seconds, combat_seconds) != OK: return false
	if not await _connect_guests(host, count): return false
	return await _begin()

func _begin() -> bool:
	var host := sessions[0]
	for guest: ELStrategicSession in sessions.slice(1): guest.link.agree(true)
	if not await _until(host.link.can_begin, 10.0) or not host.begin(): return false
	return await _until(func(): return sessions.all(func(s): return s.director != null and s._world_open and s.can_plan()), 30.0)

func _hero(owner: int, at: Vector2i) -> int:
	var director := sessions[0].director
	var state := director.state
	var colour := str(state.players[owner].get("color", ""))
	var rows: Dictionary = profile.table("HeroTemplates")
	for key: String in rows:
		if str(rows[key].get("Quest", "")) == "Yes" or int(rows[key].get("Level", 1)) != 1 or str(rows[key].get("Color", "")) != colour: continue
		var id := ELAdditionalBuildings.spawn_hero(state, key, owner, at.x, at.y)
		var hero := state.object(id)
		hero.ap = int(hero.get("strategy_capacity", 10))
		director.grid.update_actor(hero)
		return id
	return -1

## Everybody at war with everybody: some maps begin with alliances.
func _make_enemies() -> void:
	var state := sessions[0].director.state
	for first: int in state.players:
		for second: int in state.players:
			if first != second: state.players[first].relations[second] = 0

## Free pairs of neighbouring tiles near the middle of the map, far apart.
func _pairs(count: int) -> Array[Vector2i]:
	var grid := sessions[0].director.grid
	var map := sessions[0].director.state.map
	var found: Array[Vector2i] = []
	for y in range(8, map.height - 8):
		for x in range(8, map.width - 8):
			var at := Vector2i(x, y)
			var clear := true
			for dy in range(-1, 2):
				for dx in range(-1, 3): clear = clear and grid.passability(at + Vector2i(dx, dy)) >= 0
			if clear and found.all(func(other: Vector2i): return Vector2(other - at).length() > 12.0): found.append(at)
			if found.size() == count: return found
	return found

func _republish() -> bool:
	var before := opened.duplicate()
	sessions[0].director.interception.rebuild(sessions[0].director.state, sessions[0].director.grid)
	sessions[0]._send_world = true
	return await _until(func(): return sessions.slice(1).all(func(s): return int(opened.get(s, 0)) > int(before.get(s, 0)) and s.can_plan()), 20.0)

## Two neighbouring heroes, the first ordered to attack the second.
func _duel_order(attacker: ELStrategicSession, defender: int, at: Vector2i) -> Array:
	var first := _hero(attacker.link.local_player, at)
	var second := _hero(defender, at + Vector2i.RIGHT)
	return [attacker, first, second, at + Vector2i.RIGHT]

func _order(order: Array) -> bool:
	return order[0].move(order[1], order[3], order[2])

func _end_all() -> bool:
	var fine := true
	for session: ELStrategicSession in sessions:
		if session.can_plan(): fine = session.end_turn() and fine
	return fine

func _day(day: int, seconds := 60.0, watch := Callable()) -> bool:
	return await _until(func():
		if watch.is_valid(): watch.call()
		return sessions.all(func(s): return not is_instance_valid(s) or not s.link.live or (s.link.current_day == day and s.director.state.day == day and s._world_open and s.director.strategy.is_empty() and s.relay.duel == null))
		, seconds)

## The parts of a guest's world that differ from the host's.
func _differences(guest: ELStrategicSession) -> Array[String]:
	var worlds: Array[Dictionary] = []
	for session: ELStrategicSession in [sessions[0], guest]:
		var codec := ELAdventureSave.new()
		var document: Variant = JSON.parse_string(JSON.stringify(codec.encode(session.director), "", true, true))
		if session == sessions[0]:
			# A guest's world went through a checkpoint, which fills in defaults.
			var restored := codec.decode(document, {"el1": profile})
			document = JSON.parse_string(JSON.stringify(codec.encode(restored.director), "", true, true))
			restored.state.close()
		# What each player has for itself: the view, and the running client's
		# choice of computer players, which only the host's game uses.
		for key: String in ["current_player", "main_hero", "outcome", "camera_rotation", "camera_zoom", "ai"]: document.world.erase(key)
		document.erase("camera")
		document.director.erase("clock")
		worlds.append(document)
	var found: Array[String] = []
	_compare(worlds[0], worlds[1], "", found)
	return found

func _compare(a: Variant, b: Variant, path: String, found: Array[String]) -> void:
	if found.size() > 6: return
	if a is Dictionary and b is Dictionary:
		for key: Variant in a.keys() + b.keys().filter(func(k): return not a.has(k)):
			if not a.has(key) or not b.has(key): found.append("%s.%s only on one side" % [path, key])
			else: _compare(a[key], b[key], "%s.%s" % [path, key], found)
	elif a is Array and b is Array and a.size() == b.size():
		for index in a.size(): _compare(a[index], b[index], "%s[%d]" % [path, index], found)
	elif typeof(a) != typeof(b) or a != b: found.append("%s: %s / %s" % [path, str(a).left(40), str(b).left(40)])

func _same_worlds(when: String) -> void:
	for index in range(1, sessions.size()):
		if not is_instance_valid(sessions[index]) or not sessions[index].link.live: continue
		var found := _differences(sessions[index])
		check(found.is_empty(), "guest %d has the host's world %s%s" % [index, when, "" if found.is_empty() else ": " + str(found)])

func _nobody_closed() -> bool:
	return closed.is_empty()

# --- Parts --------------------------------------------------------------------
func _part_room() -> void:
	var host := _session()
	host.link.player_name = "Host"
	if not _arg("relay", "").is_empty(): host.link.relay_room = ELRelayPeer.new_code()
	check(host.link.host(profile, MAP, _port(), _open_seats(MAP), 1, 4242) == OK, "the host opens a room")
	check(await _connect_guests(host, 3), "three guests sit down")
	if sessions.size() < 4: return
	var seats := host.link.seats.duplicate()
	var guests := sessions.slice(1)
	check(guests.map(func(s): return s.link.local_player) == seats.slice(1), "each has a castle of its own (%s)" % str(guests.map(func(s): return s.link.local_player)))
	check(guests.all(func(s): return s.link.roster.size() == 4 and s.link.name_of(seats[0]) == "Host"), "everyone sees everyone's name")
	check(not host.link.can_begin(), "the match waits for agreement")
	guests[0].link.agree(true)
	check(await _until(func(): return host.link.seat_of(seats[1]).get("agreed", false), 5.0), "a guest agrees")
	guests[0].link.take_seat(seats[2])
	await _until(func(): return false, 0.5)
	check(guests[0].link.local_player == seats[1], "a taken castle stays taken")
	var heard := []
	guests[2].link.chat_received.connect(func(seat: int, text: String): heard.append([seat, text]))
	guests[1].link.say("  Hello \n everyone ")
	host.link.say("Hi")
	check(await _until(func(): return heard.size() == 2, 5.0) and heard.has([seats[2], "Hello   everyone"]) and heard.has([seats[0], "Hi"]), "chat reaches the others (%s)" % str(heard))
	host.link.kick(seats[2])
	check(await _until(func(): return closed.has(guests[1]) and host.link.roster.size() == 3, 5.0) and closed.get(guests[1]) == ELNetworkStrategy.REJECTIONS.kicked, "the host removes a guest, who is told why (%s)" % closed.get(guests[1], ""))
	guests[2].link.take_seat(seats[2])
	check(await _until(func(): return guests[2].link.local_player == seats[2] and guests[0].link.seat_of(seats[2]).get("name") == "Guest 3", 5.0), "a guest moves to the free castle")
	check(host.link.take_seat(seats[3]) and await _until(func(): return guests[0].link.host_player == seats[3], 5.0), "the host moves too")
	check(not host.link.seat_of(seats[1]).get("agreed", true), "the host's move asks everyone to agree again")
	guests[0].link.agree(true)
	guests[2].link.agree(true)
	check(await _until(host.link.can_begin, 5.0) and host.begin(), "the match starts once everyone agrees")
	sessions.erase(guests[1])
	guests[1].queue_free()
	check(await _until(func(): return sessions.all(func(s): return s.can_plan()), 30.0), "all three have the map")
	check(sessions.all(func(s): return s.link.players == ([seats[3], seats[1], seats[2]] as Array[int])), "with the same commanders (%s)" % str(host.link.players))
	check(host.director.strategy_commanders() == ([seats[3], seats[1], seats[2]] as Array[int]) and not host.director.is_strategy_human(seats[0]), "the computer leads the castle nobody took")
	_same_worlds("at the start")
	var late := _session()
	late.link.relay_room = host.link.relay_room
	late.link.join(profile, "127.0.0.1", _port())
	check(await _until(func(): return closed.has(late), 25.0) and closed.size() == 1 + 1, "nobody joins a running match (%s)" % closed.get(late, ""))

func _day_check(host: ELStrategicSession) -> void:
	var a := sessions[1]
	var b := sessions[2]
	var first := a.link.local_player
	var second := b.link.local_player
	# Diplomacy between two guests goes through the host.
	var terms := ELDiplomacy.mask(ELDiplomacy.next_relation(a.director.state, first, second))
	var aspect := -1
	for index in ELDiplomacy.ASPECTS:
		if aspect < 0 and ELDiplomacy.changeable(ELDiplomacy.next_relation(a.director.state, first, second), index) and not terms & (1 << index): aspect = index
	if aspect < 0:
		print("  no alliance term is open between %d and %d" % [first, second])
		return
	var replies := []
	check(a.manage_hero(["peace_offer", second, terms | (1 << aspect), ""], func(reason: String): replies.append(reason)), "a guest offers another guest an alliance")
	check(await _until(func(): return replies.size() == 1 and not ELDiplomacy.received(b.director.state, second, first).is_empty(), 15.0) and replies == [""], "the other guest gets the offer (%s)" % str(replies))
	var offer := ELDiplomacy.received(b.director.state, second, first)
	check(await _until(b.can_plan, 10.0) and b.manage_hero(["peace_accept", first, ELDiplomacy.offer_key(offer)], func(reason: String): replies.append(reason)), "and accepts it")
	check(await _until(func(): return replies.size() == 2 and ELDiplomacy.received(host.director.state, second, first).is_empty(), 15.0) and replies == ["", ""], "the host records the agreement (%s)" % str(replies))

func _day_moves() -> int:
	var spots := _pairs(3)
	var heroes := {}
	for index in 3: heroes[sessions[index]] = _hero(sessions[index].link.local_player, spots[index])
	await _republish()
	var ordered := 0
	for session: ELStrategicSession in heroes:
		if session.move(heroes[session], Vector2i(session.director.state.object(heroes[session]).x, session.director.state.object(heroes[session]).y) + Vector2i(1, 1), -1): ordered += 1
	return ordered

func _day_run(day: int) -> void:
	check(_end_all(), "everyone ends day %d" % day)
	check(await _day(day + 1), "day %d comes for everyone (%s)" % [day + 1, str(sessions.map(func(s): return s.link.current_day))])
	_same_worlds("on day %d" % (day + 1))

func _part_day() -> void:
	check(await _match(2), "a match of three starts")
	if not _nobody_closed() or sessions.size() < 3: return
	await _day_check(sessions[0])
	check(await _day_moves() == 3, "each of the three moves a hero")
	var waits := []
	sessions[1].message.connect(func(text: String): waits.append(text))
	check(sessions[1].end_turn() and await _until(func(): return sessions[2].link.is_ready(sessions[1].link.local_player), 5.0), "the others hear that a guest ended the day")
	check(waits.size() == 1 and waits[0].contains("Host") and waits[0].contains("Guest 2"), "the guest reads whom the night waits for (%s)" % str(waits))
	await _day_run(1)
	await _day_run(2)
	check(_nobody_closed(), "nobody was dropped (%s)" % str(closed.values()))

func _part_battles() -> void:
	check(await _match(2), "a match of three starts")
	if sessions.size() < 3: return
	var players := sessions.map(func(s): return s.link.local_player)
	var spots := _pairs(3)
	check(spots.size() == 3, "there is room for three battles")
	_make_enemies()
	var orders := [_duel_order(sessions[1], players[2], spots[0]), _duel_order(sessions[2], players[0], spots[1]), _duel_order(sessions[0], players[1], spots[2])]
	await _republish()
	var seen := {}
	var watch := func():
		for session: ELStrategicSession in sessions:
			if session.battle_started: seen["%d:%d" % [session.relay.battle_id, session.link.local_player]] = session.relay.local_side
	for order: Array in orders: check(_order(order), "player %d attacks" % order[0].link.local_player)
	check(_end_all(), "everyone ends the day")
	check(await _day(2, 90.0, watch), "three battles are fought and the next day comes (day %d, battle %d)" % [sessions[0].link.current_day, sessions[0]._battle_id])
	check(sessions[0]._battle_id == 3, "all three battles were duels (%d)" % sessions[0]._battle_id)
	for battle in range(1, 4):
		var sides := players.map(func(player): return seen.get("%d:%d" % [battle, player]))
		check(sides.has(0) and sides.has(1) and sides.has(-1), "battle %d has two commanders and one who watches (%s)" % [battle, str(sides)])
	_same_worlds("after the battles")
	check(_nobody_closed() and notices.is_empty(), "nobody was dropped (%s)" % str(closed.values()))

## A guest leaves in the middle of a battle against another guest; then the
## other one goes too, and the host plays on alone.
func _part_leaves() -> void:
	check(await _match(2), "a match of three starts")
	if sessions.size() < 3: return
	var host := sessions[0]
	var a := sessions[1]
	var b := sessions[2]
	var first := a.link.local_player
	var second := b.link.local_player
	var order := _duel_order(a, second, _pairs(1)[0])
	await _republish()
	check(_order(order) and _end_all(), "one guest attacks the other")
	check(await _until(func(): return a.battle_started and b.battle_started and a.relay.sequence >= 2, 40.0), "their battle is under way")
	a.queue_free()
	sessions.erase(a)
	check(await _until(func(): return notices.has(b) and notices.has(host), 20.0), "the others hear that the computer takes over (%s)" % str(notices.get(b, [])))
	check(await _day(2), "the battle ends and the next day comes")
	check(host.director.state.object(order[2]).get("alive", false) and not host.director.state.object(order[1]).get("alive", true), "the one who stayed won the battle")
	check(host.director.strategy_commanders() == ([host.link.local_player, second] as Array[int]) and b.link.computers == ([first] as Array[int]), "the computer leads the empty castle")
	_same_worlds("without the guest who left")
	await _day_run(2)
	check(host.can_save(), "the host can save a match with an empty seat (%s)" % host.save_problem())
	# The second guest says goodbye during planning.
	check(await _until(b.can_plan, 5.0) and host.can_plan() and host.end_turn(), "the host ends the day first")
	b.leave_guest()
	check(await _until(func(): return host.link.local_authority, 10.0), "the last guest leaves")
	sessions.erase(b)
	b.queue_free()
	check(await _day(4), "the host's day goes on alone (day %d)" % host.link.current_day)
	check(not closed.has(host) and host.can_save(), "the host can play and save alone (%s)" % closed.get(host, host.save_problem()))
	var name := "strategic check leaves"
	check(host.save(name, {}) == "", "it is saved")
	var back := ELSaveSlots.read_strategy(ELSaveSlots.save_path("el1", name, ELSaveSlots.KIND_STRATEGIC), profile)
	check(not back.has("error") and back.local_authority and back.computers.size() == 2, "and opens as a match for one (%s)" % back.get("error", ""))
	if not back.has("error"):
		var again := _session()
		again.resume_local(back)
		sessions = [again]
		check(await _until(again.can_plan, 10.0) and again.end_turn() and await _day(5), "which goes on from there")
	DirAccess.remove_absolute(ELSaveSlots.save_path("el1", name, ELSaveSlots.KIND_STRATEGIC))

## A guest leaves while planning, after the two others ended the day.
func _part_planning() -> void:
	check(await _match(2), "a match of three starts")
	if sessions.size() < 3: return
	var host := sessions[0]
	var b := sessions[2]
	check(host.end_turn() and sessions[1].end_turn(), "two of three end the day")
	await _until(func(): return host.link.is_ready(sessions[1].link.local_player), 5.0)
	await _until(func(): return false, 0.5)
	check(host.link.current_day == 1, "the night waits for the third")
	b.leave_guest()
	sessions.erase(b)
	check(await _day(2), "the night comes when the third leaves")
	b.queue_free()
	_same_worlds("after that night")
	await _day_run(2)
	check(_nobody_closed(), "nobody else was dropped (%s)" % str(closed.values()))
	# The host's end is everyone's end.
	var guest := sessions[1]
	sessions.erase(host)
	host.queue_free()
	check(await _until(func(): return closed.has(guest), 10.0), "the host's leaving ends the match (%s)" % closed.get(guest, ""))

func _part_clock() -> void:
	check(await _match(2, MAP, 3), "a match of three with a time limit starts")
	if sessions.size() < 3: return
	check(await _until(func(): return sessions.all(func(s): return s.clock_remaining() > 0), 10.0), "everyone's clock runs")
	check(sessions[1].end_turn(), "one guest ends the day early")
	check(await _day(2, 20.0), "time ends the day for the others")
	check(await _day(3, 25.0), "and the next one for all")
	_same_worlds("after two timed days")
	check(_nobody_closed() and notices.is_empty(), "nobody was dropped (%s)" % str(closed.values()))

## A guest whose game stands still holds the others up only for a while.
func _part_silent() -> void:
	check(await _match(2, MAP, 3), "a match of three with a time limit starts")
	if sessions.size() < 3: return
	await _until(func(): return sessions.all(func(s): return s.clock_remaining() > 0), 10.0)
	var silent := sessions[2]
	_frozen.append(silent)
	silent.process_mode = Node.PROCESS_MODE_DISABLED
	sessions.erase(silent)
	check(await _until(func(): return notices.has(sessions[0]) and notices.has(sessions[1]), 40.0), "the computer replaces a guest who doesn't answer (%s)" % str(notices.get(sessions[1], [])))
	check(await _day(2, 20.0) or sessions[0].link.current_day > 1, "the match goes on")
	check(not closed.has(sessions[0]) and not closed.has(sessions[1]), "for the two others")
	silent.queue_free()

## A guest who sends nonsense is dropped, the others play on.
func _part_bad() -> void:
	check(await _match(2), "a match of three starts")
	if sessions.size() < 3: return
	var host := sessions[0]
	var bad := sessions[2]
	bad.link._send(["plan", 77, "nonsense"])
	check(await _until(func(): return notices.has(host) and notices.has(sessions[1]), 15.0), "a guest who breaks the rules is replaced")
	sessions.erase(bad)
	check(await _until(func(): return closed.has(bad), 15.0), "and leaves the match (%s)" % closed.get(bad, ""))
	var other := sessions[1]
	_make_enemies()
	var order := _duel_order(other, host.link.local_player, _pairs(1)[0])
	await _republish()
	check(_order(order) and _end_all(), "the remaining guest attacks the host")
	check(await _until(func(): return host.battle_started and other.battle_started, 30.0), "their battle starts")
	# A command for the other side, from the guest's own connection.
	other.link.send_battle(host.relay.battle_id, ["intent", host.relay.sequence + 1, "end_phase", other.relay.local_side ^ 1, [], "0".repeat(64)])
	check(await _until(func(): return host.link.local_authority, 15.0), "a forged battle command costs the guest the match")
	check(await _day(2) and not closed.has(host), "the host's day comes (%s)" % closed.get(host, ""))
	check(host.director.state.object(order[2]).get("alive", false), "the host won the battle by default")

func _part_saves() -> void:
	check(await _match(2), "a match of three starts")
	if sessions.size() < 3: return
	var host := sessions[0]
	var players := host.link.players.duplicate()
	check(host.can_save(), "the host can save while everyone plans (%s)" % host.save_problem())
	check(not sessions[1].can_save(), "a guest cannot")
	var name := "strategic check saves"
	var path := ELSaveSlots.save_path("el1", name, ELSaveSlots.KIND_STRATEGIC)
	check(host.save(name, {}) == "", "the match is saved")
	await _drop_all()
	var back := ELSaveSlots.read_strategy(path, profile)
	check(not back.has("error") and back.players == players and back.computers.is_empty() and not back.local_authority, "it opens with its three commanders (%s)" % back.get("error", ""))
	if back.has("error"): return
	# Only one of the two guests comes back, and takes the other's castle.
	host = _session()
	if not _arg("relay", "").is_empty(): host.link.relay_room = ELRelayPeer.new_code()
	check(host.host_saved(back, _port()) == OK, "the saved match is hosted")
	check(await _connect_guests(host, 1), "one guest comes back")
	check(not host.link.take_seat(players[2]), "the host keeps the saved commander")
	sessions[1].link.take_seat(players[2])
	await _until(func(): return sessions[1].link.local_player == players[2], 5.0)
	check(await _begin(), "the match goes on with two")
	check(host.director.strategy_commanders() == ([players[0], players[2]] as Array[int]), "the computer leads the missing player's castle")
	_same_worlds("from the save")
	await _day_run(1)
	DirAccess.remove_absolute(path)
	# Two-player saves of earlier versions.
	await _drop_all()
	check(await _match(1), "a match of two starts")
	host = sessions[0]
	check(host.save(name, {}) == "", "a match of two is saved")
	var codec := ELAdventureSave.new()
	var document: Dictionary = codec.read_document(path)
	check(int(document.version) == 1, "in the form earlier versions read")
	for old: Dictionary in [{"version": 2, "turn_seconds": 60}, {"version": 3, "turn_seconds": 0, "combat_seconds": 30}, {"version": 4, "turn_seconds": 0, "combat_seconds": 0, "local_authority": true}]:
		var copy := document.duplicate(true)
		copy.merge(old, true)
		check(codec.write_document(path, copy), "an earlier save, version %d" % old.version)
		var read := ELSaveSlots.read_strategy(path, profile)
		check(not read.has("error") and read.local_authority == (old.version == 4) and read.computers.size() == (1 if old.version == 4 else 0), "version %d opens (%s)" % [old.version, read.get("error", "")])
		if not read.has("error"): read.state.close()
	DirAccess.remove_absolute(path)

## A defeated commander watches the others play on, whoever it is.
func _part_defeat() -> void:
	check(await _match(2), "a match of three starts")
	if sessions.size() < 3: return
	_make_enemies()
	var host := sessions[0]
	ELFirstScenario.eliminate(host.director, sessions[2].link.local_player)
	host._send_world = true
	check(await _until(func(): return sessions[2].link.is_ready(sessions[2].link.local_player) and host.link.is_ready(sessions[2].link.local_player), 15.0), "a defeated guest ends the day without orders")
	check(host.director.state.outcome.is_empty() and not sessions[2].can_plan(), "the match goes on without the guest's orders")
	await _until(func(): return host.can_save(), 10.0)
	var name := "strategic check defeat"
	check(host.save(name, {}) == "", "it can still be saved (%s)" % host.save_problem())
	var back := ELSaveSlots.read_strategy(ELSaveSlots.save_path("el1", name, ELSaveSlots.KIND_STRATEGIC), profile)
	check(not back.has("error") and back.computers == [sessions[2].link.local_player], "and opens without the defeated commander (%s)" % back.get("error", ""))
	if not back.has("error"): back.state.close()
	DirAccess.remove_absolute(ELSaveSlots.save_path("el1", name, ELSaveSlots.KIND_STRATEGIC))
	await _day_run(1)
	# The host loses as well: its game still runs the match for the last guest.
	ELFirstScenario.eliminate(host.director, host.link.local_player)
	host._send_world = true
	await _until(func(): return host.link.is_ready(host.link.local_player), 10.0)
	check(host.director.state.outcome.is_empty(), "the host's defeat doesn't end the match")
	check(await _until(sessions[1].can_plan, 10.0) and sessions[1].end_turn() and await _day(3), "the last guest plays on")
	sessions[2].leave_guest()
	check(await _until(func(): return notices.has(sessions[1]), 10.0), "the defeated guest can go")
	var gone := sessions[2]
	sessions.erase(gone)
	gone.queue_free()
	check(await _until(sessions[1].can_plan, 10.0) and sessions[1].end_turn() and await _day(4), "which changes nothing for the last guest")
	check(_nobody_closed(), "nobody was dropped (%s)" % str(closed.values()))

## The last commanders standing win; the others have lost.
func _part_last() -> void:
	check(await _match(3), "a match of four starts")
	if sessions.size() < 4: return
	_make_enemies()
	var host := sessions[0]
	# One guest is left with an ally.
	var winners: Array[int] = [sessions[1].link.local_player, sessions[2].link.local_player]
	host.director.state.players[winners[0]].relations[winners[1]] = 0xff
	host.director.state.players[winners[1]].relations[winners[0]] = 0xff
	ELFirstScenario.eliminate(host.director, sessions[3].link.local_player)
	ELFirstScenario.eliminate(host.director, host.link.local_player)
	ELFirstScenario.evaluate(host.director)
	check(await _until(func(): return sessions.all(func(s): return not s.director.state.outcome.is_empty()), 15.0), "the match ends for everyone")
	check(sessions.map(func(s): return s.director.state.outcome) == ["lose", "win", "win", "lose"], "allies win together (%s)" % str(sessions.map(func(s): return s.director.state.outcome)))
	sessions[3].leave_guest()
	await _until(func(): return host.link.guest_players().size() == 2, 10.0)
	check(notices.is_empty() and not closed.has(host) and not closed.has(sessions[1]), "leaving afterwards disturbs nobody")

## A guest fights a creature while the others wait, and one leaves with a
## night shop open.
func _part_night() -> void:
	check(await _match(2), "a match of three starts")
	if sessions.size() < 3: return
	var host := sessions[0]
	var a := sessions[1]
	var b := sessions[2]
	var state := host.director.state
	var grid := host.director.grid
	var near := func(kind: String) -> Array:
		for item: Dictionary in state.objects.values():
			if item.get("type") != kind or not item.get("alive", false) or not item.get("visible", false): continue
			var size: Vector2i = grid.footprints.get(int(item.uid), {}).get("size", Vector2i.ONE)
			for y in range(-1, size.y + 1):
				for x in range(-1, size.x + 1):
					var at := Vector2i(int(item.x) + x, int(item.y) + y)
					if not Rect2i(Vector2i.ZERO, size).has_point(Vector2i(x, y)) and grid.passability(at) >= 0: return [int(item.uid), at, Vector2i(int(item.x), int(item.y))]
		return []
	var creature: Array = near.call("monster")
	var shop: Array = near.call("rune_shop")
	if shop.is_empty(): shop = near.call("el1_spell_shop")
	check(not creature.is_empty() and not shop.is_empty(), "the map has a creature and a shop to walk to")
	if creature.is_empty() or shop.is_empty(): return
	var fighter := _hero(a.link.local_player, creature[1])
	var buyer := _hero(b.link.local_player, shop[1])
	await _republish()
	check(a.move(fighter, creature[2], creature[0]), "one guest attacks a creature")
	check(b.move(buyer, shop[2], shop[0]), "the other goes to a shop")
	# Holds the shop open, and gives the fight up.
	_frozen.append(b)
	_surrender.append(a.link.local_player)
	var sides := {}
	var watch := func():
		for session: ELStrategicSession in sessions:
			if session.battle_started: sides[session.link.local_player] = session.relay.local_side
	check(_end_all(), "everyone ends the day")
	var waiting := func() -> bool:
		watch.call()
		return not b.local_shop_visit().is_empty()
	check(await _until(waiting, 40.0), "the shop opens for its visitor")
	check(host.local_shop_visit().is_empty() and a.local_shop_visit().is_empty(), "and for nobody else")
	check(sides.get(a.link.local_player) in [0, 1] and sides.get(host.link.local_player) == -1 and sides.get(b.link.local_player) == -1, "the fight was the guest's alone (%s)" % str(sides))
	b.leave_guest()
	sessions.erase(b)
	check(await _day(2), "the night goes on when the visitor leaves")
	b.queue_free()
	_same_worlds("after the night")
	check(_nobody_closed(), "nobody else was dropped (%s)" % str(closed.values()))

## Remarks in the battles: between two guests while the host watches, and
## between the host and a guest who then leaves.
func _part_emotes() -> void:
	check(await _match(2), "a match of three starts")
	if sessions.size() < 3: return
	var host := sessions[0]
	var a := sessions[1]
	var b := sessions[2]
	var heard := {}
	for session: ELStrategicSession in sessions:
		heard[session] = []
		session.relay.emote_received.connect(func(side: int, id: String): heard[session].append([side, id]))
	var fresh := func():
		for session: ELStrategicSession in sessions:
			heard[session].clear()
			session.relay._emotes_sent = ELNetworkDuel.EmoteBudget.sending()
			for side in 2: session.relay._emotes_heard[side] = ELNetworkDuel.EmoteBudget.hearing()
	var states := func() -> Array:
		return sessions.map(func(s): return [s.relay.digest(), s.relay.sequence, s.relay._queue.size(), s.relay._phase_deadline])
	check(sessions.all(func(s): return not s.relay.can_emote() and not s.relay.send_emote("wow")), "nobody to greet outside a battle")
	_make_enemies()
	var spots := _pairs(2)
	var order := _duel_order(a, b.link.local_player, spots[0])
	await _republish()
	# Nobody plays by itself: the battle stands still for the comparison.
	_frozen.append_array([a, b])
	check(_order(order) and _end_all(), "one guest attacks the other")
	check(await _until(func(): return host.observes_battle() and sessions.all(func(s): return s.battle_started), 40.0), "the guests' battle starts")
	var mine := a.relay.local_side
	check(a.relay.can_emote() and b.relay.can_emote() and not host.relay.can_emote() and not host.relay.send_emote("wow"), "both can greet each other, and who watches cannot")
	var before: Array = states.call()
	fresh.call()
	check(a.relay.send_emote("greetings") and b.relay.send_emote("threaten"), "both do")
	await _until(func(): return heard[host].size() == 2 and not heard[a].is_empty() and not heard[b].is_empty(), 5.0)
	check(heard[b] == [[mine, "greetings"]] and heard[a] == [[1 - mine, "threaten"]], "and hear each other (%s, %s)" % [heard[a], heard[b]])
	check(heard[host].size() == 2 and heard[host].has([mine, "greetings"]) and heard[host].has([1 - mine, "threaten"]), "who watches hears both (%s)" % str(heard[host]))
	fresh.call()
	check(range(4).map(func(_i): return a.relay.send_emote("wow")) == [true, true, false, false] and not a.relay.send_emote("hello"), "a third remark at once is refused")
	await _until(func(): return heard[b].size() == 2, 5.0)
	# A modified game: too many, malformed and unknown ones, for other battles
	# and for the other side.
	fresh.call()
	var id := host.relay.battle_id
	for i in 90: a.link._send(["emote", id, "wow"])
	await _until(func(): return false, 0.7)
	check(heard[b].size() in [4, 5] and heard[host].size() == heard[b].size(), "of 90 remarks at once %d are passed on" % heard[b].size())
	fresh.call()
	for bad: Array in [["emote"], ["emote", id], ["emote", id, 5], ["emote", id, null], ["emote", id, ["wow"]], ["emote", id, "x".repeat(3000)], ["emote", id, "a_later_version"],
		["emote", id + 1, "wow"], ["emote", -1, "wow"], ["emote", "wow", id], ["emote", id, 0, "wow"], ["say", ELNetworkStrategy.EMOTES]]: a.link._send(bad)
	var guest := host.link._guest_at(b.link.local_player)
	for bad: Array in [["emote"], ["emote", id, mine], ["emote", id, 7, "wow"], ["emote", id, mine, "a_later_version"], ["emote", id, mine, {}], ["emote", id + 1, mine, "wow"],
		["emote", id, 1 - mine, "wow"]]: host.link._send_to(guest, bad)
	await _until(func(): return false, 0.7)
	check(heard.values().all(func(list: Array): return list.is_empty()), "malformed and unknown ones are left out (%s)" % str(heard.values()))
	check(states.call() == before and _nobody_closed() and notices.is_empty(), "the battle is the same and nobody was dropped for them (%s)" % str(closed.values()))
	# A guest with an earlier version is sent nothing, and the others know.
	guest.emotes = false
	host.link._hears_emotes(host.link._guest_at(a.link.local_player))
	check(await _until(func(): return not a.relay.can_emote(), 5.0) and not a.relay.send_emote("wow"), "a player with an earlier version cannot be greeted")
	host.link.send_emote(id, mine, "wow", a.link.local_player)
	await _until(func(): return false, 0.3)
	check(heard[b].is_empty(), "and is sent nothing")
	b.link._send(["say", ELNetworkStrategy.EMOTES])
	check(await _until(a.relay.can_emote, 5.0), "a version that knows them says so")
	# The battle goes on, and the next day's is with the host.
	_frozen.clear()
	check(await _day(2), "the battle ends and the next day comes")
	order = _duel_order(b, host.link.local_player, spots[1])
	await _republish()
	check(_order(order) and _end_all(), "a guest attacks the host")
	check(await _until(func(): return sessions.all(func(s): return s.battle_started and s.relay.battle_id == id + 1), 60.0), "the next battle starts")
	_frozen.append_array(sessions)
	await _until(func(): return host.relay.can_emote() and b.relay.can_emote(), 5.0)
	check(host.relay.can_emote() and b.relay.can_emote() and not a.relay.can_emote(), "the host and a guest can greet each other")
	fresh.call()
	check(host.relay.send_emote("oops") and b.relay.send_emote("thanks"), "both do")
	await _until(func(): return heard[a].size() == 2 and not heard[host].is_empty() and not heard[b].is_empty(), 5.0)
	check(heard[b] == [[host.relay.local_side, "oops"]] and heard[host] == [[b.relay.local_side, "thanks"]] and heard[a].size() == 2, "and are heard by all three (%s)" % str(heard.values()))
	sessions.erase(b)
	b.queue_free()
	await _until(func(): return notices.has(host) and notices.has(a), 20.0)
	check(not host.relay.can_emote() and not host.relay.send_emote("wow"), "nobody to greet when the other player has left")
	_frozen.clear()
	check(await _day(3), "the day after comes")
	_same_worlds("after the battles")
	check(_nobody_closed(), "nobody else was dropped (%s)" % str(closed.values()))

## Eight people on the largest map, and what a checkpoint costs there.
func _part_full() -> void:
	check(await _match(7, BIG_MAP), "a match of eight starts")
	if sessions.size() < 8: return
	var host := sessions[0]
	var began := Time.get_ticks_usec()
	host._publish_world(host.link.guest_players())
	print("  one checkpoint for seven guests took %d ms" % ((Time.get_ticks_usec() - began) / 1000))
	var document := JSON.stringify(ELAdventureSave.new().encode(host.director), "", true, true).to_utf8_buffer()
	print("  a checkpoint has %d KB, %d KB on the wire" % [document.size() / 1024, document.compress(FileAccess.COMPRESSION_ZSTD).size() / 1024])
	await _until(func(): return false, 1.0)
	await _day_run(1)
	check(_nobody_closed() and notices.is_empty(), "nobody was dropped (%s)" % str(closed.values()))
