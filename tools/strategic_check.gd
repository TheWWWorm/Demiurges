extends SceneTree
## Etherlords I strategic games between several people: one host and one to
## seven guests in this process, each a whole ELStrategicSession, without the
## map's graphics. Needs the first game's files:
##   godot --headless --path game --script ../tools/strategic_check.gd -- [--el1=<folder>] [--only=<part>] [--relay=<ws url>]
## Parts: PARTS below.
## They don't depend on each other and can run at the same time. With --relay
## the sessions meet by room code on that server instead of directly.

const PARTS := ["room", "day", "battles", "leaves", "planning", "clock", "silent", "bad", "saves", "full", "defeat", "last", "night", "emotes", "random", "readiness"]
const MAP := "mmission07"
const BIG_MAP := "mmission06"
const RANDOM_OPTIONS := {"size": 64, "players": 3, "seed": "network-check", "faction": "Blue"}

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

func _connect_guests(host: ELStrategicSession, count: int, installed: ELProfile = null) -> bool:
	if not host.link.relay_room.is_empty():
		await _until(func(): return host.link._peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED, 15.0)
	for index in count:
		var guest := _session()
		if installed != null: guest.profile = installed
		guest.link.player_name = "Guest %d" % (index + 1)
		guest.link.relay_room = host.link.relay_room
		if guest.link.join(guest.profile, "127.0.0.1", _port()) != OK: return false
		# One after another, so the seats are known.
		var wait := ELNetworkStrategy.GENERATION_TIMEOUT / 1000.0 if host.link.generated_map != null else 20.0
		if not await _until(func(): return closed.has(guest) or (guest.link.in_room() and host.link.roster.size() == index + 2), wait): return false
		if closed.has(guest): return false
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

## Exercise the same button signal and synchronous roster change as a click.
## The room must keep the emitter alive until the signal has returned (#513).
func _press_castle(room: ELStrategicRoom, seat: int) -> void:
	var button := room._castles.get_node("Castle%d" % seat) as Button
	if button == null or button.disabled:
		check(false, "the host can act on castle %d" % seat)
		return
	button.pressed.emit()
	var updated := room._castles.get_node_or_null("Castle%d" % seat) as Button
	check(is_instance_valid(button) and room._castles.get_child_count() == room.link.seats.size() * 3
		and updated != null and updated.disabled == (room.link.local_player == seat),
		"castle %d survives its pressed signal and the room updates every row" % seat)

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
	var room := ELStrategicRoom.new()
	root.add_child(room)
	room.build(profile, host.link, host.begin)
	_press_castle(room, seats[2])
	check(await _until(func(): return closed.has(guests[1]) and host.link.roster.size() == 3, 5.0) and closed.get(guests[1]) == ELNetworkStrategy.REJECTIONS.kicked, "the host removes a guest, who is told why (%s)" % closed.get(guests[1], ""))
	# The relay can deliver the dismissal before the others' new roster.
	check(await _until(func(): return guests[2].link.seat_of(seats[2]).is_empty(), 5.0) and guests[2].link.take_seat(seats[2]), "a guest sees and takes the newly vacated castle")
	check(await _until(func(): return guests[2].link.local_player == seats[2] and guests[0].link.seat_of(seats[2]).get("name") == "Guest 3", 5.0), "a guest moves to the free castle")
	_press_castle(room, seats[3])
	check(await _until(func(): return guests[0].link.host_player == seats[3], 5.0), "the host moves too")
	room.queue_free()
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

func _load_save(owner: Node, path: String, results: Array) -> void:
	results.append(await ELStrategicLobby.read_save(owner, path, profile))

func _build_map(config: Dictionary, results: Array) -> void:
	results.append(await ELFirstRandomMap.new().generate_async(profile, config))

## The guest has a verified world in the two-entry cache. One different
## preview is still running and a cold save was queued, then canceled.
## Building that save anyway would evict the world the guest just joined
## and make the first checkpoint generate it synchronously.
func _cancel_queued_save(path: String) -> void:
	# Two small legacy recipes keep the queue distinct from the current save.
	var recipe := ELFirstRandomMap.normalize({"version": 1, "seed": "steam-compatibility", "size": 64, "players": 2})
	var map := await ELFirstRandomMap.new().generate_async(profile, recipe)
	var host := _session()
	if map == null or host.link.host(profile, map.id, _port(), ELNetworkStrategy.authored_seats(map),
		1, ELFirstRandomMap.seed_for_config(recipe), 1, 0, 0, false, map) != OK:
		check(false, "the cached guest room opens")
		await _drop_all()
		return
	var other := []
	_build_map(recipe.merged({"version": 2, "layout": "archipelago", "naval": true}, true), other)
	var cancelled := []
	_load_save(root, path, cancelled)
	var wait := root.get_node_or_null("StrategicMapLoad") as AcceptDialog
	check(wait != null and wait.visible and other.is_empty() and cancelled.is_empty(), "a different cold save is queued")
	if wait != null: wait.get_ok_button().pressed.emit()
	var joined := await _connect_guests(host, 1)
	var idle := await _until(func(): return not ELFirstRandomMap.Build.active.has(profile.generation), 60.0)
	check(idle and other.size() == 1 and other[0] != null and cancelled == [{}]
		and ELFirstRandomMap.new()._lookup(profile, ELFirstRandomMap.normalize(RANDOM_OPTIONS)) == null,
		"Back prevents the queued save from generating after the running preview")
	check(joined and ELFirstRandomMap.new()._lookup(profile, recipe) != null and await _begin(),
		"the verified map stays cached through the first guest checkpoint")
	await _drop_all()

## A generated world through the real setup controls. The guest has a
## separately mounted profile and cannot borrow the host's cached preview.
func _part_random() -> void:
	var guest_profile := ELProfile.new()
	if not guest_profile.mount("el1", profile.root):
		check(false, "the guest mounts its own game data")
		return
	var lobby := ELStrategicLobby.new()
	root.add_child(lobby)
	lobby.build(profile)
	lobby.popup_centered(lobby.min_size)
	lobby._random.pressed.emit()
	var dialog := lobby.get_node_or_null("StrategicRandomSetup") as ELFirstRandomMapScreen
	if dialog == null or not dialog.visible:
		check(false, "the random setup opens from strategic multiplayer")
		lobby.queue_free()
		return
	check(dialog.find_child("WeeklyEvents", true, false) == null and not dialog._fields.has("world_ai"),
		"only rules used in a network game are offered")
	var config := ELFirstRandomMap.normalize(RANDOM_OPTIONS)
	dialog.configuration = config
	dialog._sync_fields()
	dialog._difficulty.select(3)
	await dialog._start()
	var map := lobby.generated_map()
	if map == null:
		check(false, "the lobby selects the generated map")
		lobby.queue_free()
		return
	var seats := lobby.open_seats()
	check(seats == [1, 2, 3] and lobby._difficulty.selected == 3 and ELFirstRandomMap.configuration(map) == config,
		"the selected map keeps its recipe, difficulty and all three seats")
	await process_frame
	lobby._random.pressed.emit()
	dialog = lobby.get_node_or_null("StrategicRandomSetup") as ELFirstRandomMapScreen
	if dialog == null or dialog.preview_map != map or dialog.options() != config:
		check(false, "editing restores the selected preview")
		lobby.queue_free()
		return
	dialog._seed.text = "discard this edit"
	dialog.hide()
	check(lobby.generated_map() == map and ELFirstRandomMap.configuration(map) == config,
		"cancelling an edit leaves the selected world intact")
	if lobby._random_index > 0:
		lobby._maps.select(0)
		lobby._maps.item_selected.emit(0)
		check(lobby.generated_map() == null, "an installed mission never carries over the random map")
		lobby._maps.select(lobby._random_index)
		lobby._maps.item_selected.emit(lobby._random_index)
		check(lobby.generated_map() == map, "the preview remains available in the mission list")
	var host := _session()
	if not _arg("relay", "").is_empty(): host.link.relay_room = ELRelayPeer.new_code()
	var seed_value := ELFirstRandomMap.seed_for_config(config)
	var opened_room := host.link.host(profile, map.id, _port(), seats, lobby._difficulty.selected, seed_value, 1, 0, 60, false, map)
	lobby.queue_free()
	check(opened_room == OK and host.link.take_seat(3), "the host chooses castle 3")
	if opened_room == OK and host.link.relay_room.is_empty():
		# Cancel before the guest owns a worker. A stale connection must
		# not start a build after the earlier preview finishes.
		var pending := ELFirstRandomMap.Build.new()
		ELFirstRandomMap.Build.active[guest_profile.generation] = pending
		var waiting := _session()
		waiting.profile = guest_profile
		check(waiting.link.join(guest_profile, "127.0.0.1", _port()) == OK
			and await _until(func(): return waiting.link._state == ELNetworkStrategy.State.BUILDING),
			"the guest waits for an earlier preview")
		waiting.link.close()
		ELFirstRandomMap.Build.active.erase(guest_profile.generation)
		pending.finished.emit()
		pending.free()
		check(not ELFirstRandomMap.Build.active.has(guest_profile.generation)
			and await _until(func(): return not host.link.waiting_for_map()), "a closed guest cannot launch a queued build")
		sessions.erase(waiting)
		waiting.queue_free()
		if ELFirstRandomMap.Build.active.has(guest_profile.generation):
			await ELFirstRandomMap.Build.active[guest_profile.generation].finished
			ELFirstRandomMap._reused.clear()
		# Close a connection mid-build, then reconnect on the same guest
		# installation. A late result must not claim a seat for the old peer.
		var cancelled := _session()
		cancelled.profile = guest_profile
		check(cancelled.link.join(guest_profile, "127.0.0.1", _port()) == OK
			and await _until(func(): return cancelled.link._state == ELNetworkStrategy.State.BUILDING)
			and host.link.waiting_for_map(), "the host can see a guest generating the map")
		cancelled.link.close()
		sessions.erase(cancelled)
		cancelled.queue_free()
		check(await _until(func(): return not host.link.waiting_for_map()) and host.link.roster.size() == 1,
			"cancelling generation clears the waiting notice without occupying a castle")
	if opened_room != OK or not await _connect_guests(host, 1, guest_profile):
		check(false, "an independent guest verifies the map (%s)" % str(closed.values()))
		return
	var guest := sessions[1]
	check(guest.link.generated_map != null and guest.link.generated_map.profile == guest_profile
		and guest.link._setup.map_hash == ELFirstRandomMap.network_hash(map), "the guest reproduces the preview from the recipe")
	# Both actions happen before the next network poll. The chat echo on
	# the same reliable channel confirms the host processed the agreement.
	var heard := []
	guest.link.chat_received.connect(func(_seat: int, text: String): heard.append(text))
	check(guest.link.agree(true) and host.link.take_seat(2) and guest.link.say("host moved")
		and await _until(func(): return heard.has("host moved")) and guest.link.host_player == 2
		and not host.link.can_begin(), "agreement in transit cannot confirm a different host castle")
	check(host.link.take_seat(3) and await _until(func(): return guest.link.host_player == 3), "the host returns to castle 3")
	check(guest.link.take_seat(2) and guest.link.agree(true) and guest.link.say("guest moved")
		and await _until(func(): return heard.has("guest moved")) and guest.link.local_player == 2
		and not host.link.can_begin(), "agreement before the seat reply cannot confirm a different guest castle")
	check(guest.link.agree(true) and await _until(host.link.can_begin) and guest.link.agree(false)
		and await _until(func(): return not host.link.can_begin()), "the guest can confirm the current castles and withdraw")
	if not await _begin():
		check(false, "both clients can plan on the generated map (%s)" % str(closed.values()))
		return
	check(host.link.players == [3, 2] and host.director.state.difficulty == 3 and not host.director.is_strategy_human(1),
		"the two commanders keep their castles and the computer plays the third")
	_same_worlds("on the generated map")
	check(_end_all() and await _day(2), "the generated map reaches the next day")
	_same_worlds("on day 2")
	var name := "strategic random map check"
	var path := ELSaveSlots.save_path("el1", name, ELSaveSlots.KIND_STRATEGIC)
	var problem := host.save(name, {})
	check(problem.is_empty(), "the host saves the generated map (%s)" % problem)
	if not problem.is_empty(): return
	await _drop_all()
	# Rehost as after a restart. Neither peer can rely on the preview cache.
	ELFirstRandomMap._reused.clear()
	if _arg("relay", "").is_empty():
		await _cancel_queued_save(path)
		ELFirstRandomMap._reused.clear()
	check(ELSaveSlots.list(profile, ELSaveSlots.KIND_STRATEGIC).any(func(row): return row.path == path and row.players == 3),
		"the save list recognizes generated maps without an installed map file")
	var document: Dictionary = ELAdventureSave.new().read_document(path)
	document.world.random_map.config.erase("seed")
	check(ELSaveSlots._strategy_header(document, profile).is_empty(), "a partial generated recipe cannot replace the saved world")
	# Load from a cold cache. Back and leaving the save list must both
	# discard late results, even if the player immediately tries again.
	var cancelled_loads := []
	var owner := Control.new()
	root.add_child(owner)
	_load_save(owner, path, cancelled_loads)
	await process_frame
	var waiting := owner.get_node_or_null("StrategicMapLoad") as AcceptDialog
	check(waiting != null and waiting.visible and cancelled_loads.is_empty(), "the cold save keeps drawing frames while the map builds")
	if waiting != null: waiting.get_ok_button().pressed.emit()
	await process_frame
	_load_save(owner, path, cancelled_loads)
	owner.queue_free()
	await process_frame
	var restored := await ELStrategicLobby.read_save(root, path, profile)
	check(cancelled_loads == [{}, {}], "Back and leaving the save list both discard a pending load")
	DirAccess.remove_absolute(path)
	if restored.is_empty() or restored.has("error"):
		check(false, "the generated map reloads (%s)" % restored.get("error", "cancelled"))
		return
	var saved_lobby := ELStrategicLobby.new()
	root.add_child(saved_lobby)
	var details := ELSaveSlots.current_row(restored.state)
	details.name = name
	details.title = ELSaveSlots.random_title(profile, config)
	saved_lobby.build(profile, path, ELSaveSlots.info(profile, details))
	saved_lobby.popup_centered(saved_lobby.min_size)
	await process_frame
	check(saved_lobby.size.y <= 480 and saved_lobby._host.is_visible_in_tree() and not saved_lobby._host.disabled
		and saved_lobby._host.get_global_rect().end.y <= saved_lobby.size.y, "saved details leave the Host button on screen")
	saved_lobby.queue_free()
	host = _session()
	if not _arg("relay", "").is_empty(): host.link.relay_room = ELRelayPeer.new_code()
	if host.host_saved(restored, _port()) != OK or not await _connect_guests(host, 1, guest_profile) or not await _begin():
		check(false, "the saved random match resumes (%s)" % str(closed.values()))
		return
	check(host.link.current_day == 2 and sessions[1].link.local_player == 2 and host.link.players == [3, 2]
		and host._setup.combat_seconds == 60, "the resumed match keeps its day, players and time limit")
	_same_worlds("after restarting the room")
	check(_end_all() and await _day(3) and closed.is_empty(), "the resumed players can finish another day")
	await _drop_all()
	# A different fingerprint must stop the guest before it takes a seat.
	host = _session()
	if not _arg("relay", "").is_empty(): host.link.relay_room = ELRelayPeer.new_code()
	var altered := ELFirstRandomMap.copy_map(map)
	altered.relief.append(1)
	check(ELFirstRandomMap.content_hash(altered) == ELFirstRandomMap.content_hash(map)
		and ELFirstRandomMap.network_hash(altered) != ELFirstRandomMap.network_hash(map), "the room checks relief as well as the save fingerprint")
	if host.link.host(profile, map.id, _port(), seats, 1, seed_value, 1, 0, 0, false, altered) != OK:
		check(false, "the verification room opens")
		return
	check(not await _connect_guests(host, 1, guest_profile) and closed.values().has(ELNetworkStrategy.REJECTIONS.random)
		and host.link.roster.size() == 1, "a different world is refused before joining")

## Hold the last guest between hello and verification. None of the ways out
## of that state should need a seated player to toggle their agreement.
func _unfinished_join(host: ELNetworkStrategy, room: ELStrategicRoom, reason: String) -> void:
	var guest := ELNetworkStrategy.new()
	guest.relay_room = host.relay_room
	if guest.join(profile, "127.0.0.1", _port()) != OK or not await _until(func():
		guest.poll()
		return guest._hello_sent):
		check(false, "the guest connects before " + reason)
		guest.close()
		return
	guest._flush()
	check(await _until(host.waiting_for_map) and not host.can_begin() and room._start.disabled,
		"the host waits for verification before " + reason)
	match reason:
		"cancel": guest.close()
		"disconnect": guest._peer.close()
		"mismatch":
			guest._reject_map(ELNetworkStrategy.REJECTIONS.random)
			guest._flush()
		"timeout":
			for pending: ELNetworkStrategy.Guest in host._guests.values():
				if pending.stage == ELNetworkStrategy.Stage.MAP: pending.deadline = Time.get_ticks_msec() - 1
	check(await _until(func(): return not host.waiting_for_map()) and host.can_begin()
		and not room._start.disabled and host.roster.size() == 2, "Start recovers after " + reason)
	if reason == "mismatch":
		check(room._status.text == room.t(ELNetworkStrategy.REJECTIONS.random), "the host sees why verification failed")
	elif reason == "timeout":
		check(room._status.text == room.t("The other player did not finish connecting."), "the host sees the timeout")
	guest.close()

func _part_readiness() -> void:
	var map := await ELFirstRandomMap.new().generate_async(profile, RANDOM_OPTIONS)
	var installed := ELProfile.new()
	var host := _session()
	if not _arg("relay", "").is_empty(): host.link.relay_room = ELRelayPeer.new_code()
	if map == null or not installed.mount("el1", profile.root) or host.link.host(profile, map.id, _port(),
		ELNetworkStrategy.authored_seats(map), 1, ELFirstRandomMap.seed_for_config(ELFirstRandomMap.configuration(map)),
		1, 0, 0, false, map) != OK or not await _connect_guests(host, 1):
		check(false, "the first guest joins with a cached map")
		return
	var room := ELStrategicRoom.new()
	root.add_child(room)
	room.build(profile, host.link, host.begin)
	host.link.message.connect(room.say)
	room.popup_centered(room.min_size)
	check(sessions[1].link.agree(true) and await _until(host.link.can_begin) and not room._start.disabled,
		"the host and first guest can start before another joins")
	for reason: String in ["cancel", "disconnect", "mismatch", "timeout"]:
		await _unfinished_join(host.link, room, reason)
	var slow := _session()
	slow.profile = installed
	slow.link.relay_room = host.link.relay_room
	slow.link.player_name = "Guest 2"
	check(slow.link.join(installed, "127.0.0.1", _port()) == OK
		and await _until(func(): return slow.link._state == ELNetworkStrategy.State.BUILDING)
		and host.link.waiting_for_map() and room._start.disabled and not host.link.can_begin() and not host.begin(),
		"the host cannot start the match while the last guest generates the map")
	check(await _until(func(): return slow.link.in_room() or closed.has(slow), ELNetworkStrategy.GENERATION_TIMEOUT / 1000.0)
		and host.link.roster.size() == 3 and not host.link.waiting_for_map() and room._start.disabled,
		"the new guest must agree after generation")
	var ready := slow.link.agree(true) and await _until(host.link.can_begin) and not room._start.disabled
	room.queue_free()
	if not ready or not host.begin() or not await _until(func(): return sessions.all(func(s): return s.can_plan()), 30.0):
		check(false, "all three players can start and plan (%s)" % str(closed.values()))
		return
	_same_worlds("after the slow guest agreed")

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
