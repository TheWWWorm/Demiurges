extends "strategic_check.gd"
## Plays an Etherlords I strategic game of three through the running client,
## with the two others driven here, and saves a picture of every screen:
##   godot --path game --script ../tools/strategic_capture.gd -- --part=host --shots=DIR
## Parts: host (the client hosts, others fight, then the client does), guest
## (the client joins, watches a battle and is defeated), room (a full room of
## eight on the largest map), random (select and host a generated world),
## random_guest (join and verify a newly generated world).

var view: Node
var shots := ""
var _client: ELStrategicSession

func _run() -> void:
	_part = "host"
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="): shots = arg.trim_prefix("--shots=")
		if arg.begins_with("--part="): _part = arg.trim_prefix("--part=")
	if not shots.is_empty(): DirAccess.make_dir_recursive_absolute(shots)
	view = load("res://scenes/duel.tscn").instantiate()
	view.launch_as_game = true
	root.add_child(view)
	await _until(func(): return view.front_menu != null and view.front_menu.is_visible_in_tree(), 25.0)
	if view.front_menu == null or not view.profiles.has("el1"):
		print("FAIL: the menu did not open with Etherlords I mounted")
		return quit(1)
	# A scripted scene misses the game's normal startup shader pass. Do it
	# before opening any connections, as the real client does.
	await view._prepare_shaders()
	profile = view.profiles.el1
	view.front_menu._choice._chosen("el1")
	await _frames(5)
	view.front_menu.show_screen("mp_start_strategy")
	view._open_strategic_lobby()
	await _until(func(): return view._strategic_lobby.visible, 5.0)
	view._strategic_lobby._name.text = "Demiurge"
	await _shot("1-lobby")
	await call("_client_" + _part)
	print("strategic capture: %d failures" % failures.size())
	quit(1 if not failures.is_empty() else 0)

func _port() -> int:
	return int(_arg("port", str(27460 + OS.get_process_id() % 500)))

func _frames(count: int) -> void:
	for i in count: await process_frame

func _shot(name: String) -> void:
	for part: Node in view.get_children():
		if part is ELSharperArtScreen: part.visible = false
	await _frames(12)
	if shots.is_empty(): return
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(shots.path_join(name + ".png"))

## The client drives its own map; only its battles are played for it.
func _play(session: ELStrategicSession) -> void:
	if session != _client: return super(session)
	if not session.battle_started or session.relay.duel == null: return
	if _surrender.has(session.link.local_player) and session.relay.can_play(): session.relay.surrender()
	if session.relay.duel.phase == ELDuel.Phase.FINISHED and not session.observes_battle() and view.duel == session.relay.duel: view._return_from_encounter()

func _use_client() -> void:
	_client = view.strategic_session
	_client.closed.connect(func(reason: String): closed[_client] = reason)
	_client.takeover_notice.connect(func(text: String): notices[_client] = notices.get(_client, []) + [text])
	_client.world_ready.connect(func(_restored: Dictionary): opened[_client] = int(opened.get(_client, 0)) + 1)

func _pick_map(map_id: String) -> void:
	var maps: OptionButton = view._strategic_lobby._maps
	for index in maps.item_count:
		if maps.get_item_metadata(index).id == map_id:
			maps.select(index)
			view._strategic_lobby._select_map(index)

func _map_open(session: ELStrategicSession = null) -> bool:
	return await _until(func(): return view.campaign_view != null and view.campaign_view.visible and _client.can_plan() and (session == null or session.can_plan()), 40.0)

func _host_client(map_id: String, count: int) -> bool:
	_pick_map(map_id)
	view._strategic_lobby._port.text = str(_port())
	if not OS.get_environment("DEMIURGES_RELAY").is_empty():
		# By room code, through the server named there.
		view._strategic_lobby._way.select(1)
		view._strategic_lobby._way.item_selected.emit(1)
	await _shot("2-map-chosen")
	view._strategic_lobby._request(&"host")
	await _until(func(): return view._strategic_room != null, 5.0)
	if view._strategic_room == null: return false
	_use_client()
	sessions = [_client]
	await _shot("3-room-empty")
	return await _connect_guests(_client, count)

func _client_host() -> void:
	check(await _host_client(MAP, 2), "two guests come into the client's room")
	if sessions.size() < 3: return
	sessions[1].link.say("Привет! Hello!")
	sessions[1].link.agree(true)
	view._strategic_room._line.text = "Hi"
	view._strategic_room._line.text_submitted.emit("Hi")
	await _until(func(): return false, 0.5)
	await _shot("4-room")
	sessions[2].link.agree(true)
	await _until(func(): return not view._strategic_room._start.disabled, 5.0)
	view._strategic_room._start.pressed.emit()
	check(await _map_open() and await _until(func(): return sessions.all(func(s): return s.can_plan()), 30.0), "the map opens for all three")
	await _until(func(): return false, 2.0)
	await _shot("5-map")
	_make_enemies()
	var spots := _pairs(2)
	var watched := _duel_order(sessions[1], sessions[2].link.local_player, spots[0])
	var fought := _duel_order(sessions[2], _client.link.local_player, spots[1])
	await _republish()
	check(_order(watched) and _order(fought) and sessions[1].end_turn() and sessions[2].end_turn(), "both guests attack and end the day")
	view.campaign_view._end_day()
	await _shot("6-day-ended")
	# The two battles come in either order.
	for battle in 2:
		if not await _until(func(): return _client.battle_started and _client._battle_id == battle + 1, 60.0): break
		if _client.observes_battle():
			await _shot("7-others-fight")
			check(true, "the client watches the others' battle")
		else:
			await _until(func(): return false, 2.0)
			await _shot("8-own-battle")
			check(view.duel == _client.relay.duel, "the client's own battle opens")
			_surrender.append(_client.link.local_player)
	check(_client._battle_id == 2, "both battles came")
	check(await _day(2, 60.0), "the next day comes for all")
	await _map_open()
	await _shot("9-next-day")
	_same_worlds("on day 2")
	sessions[1].leave_guest()
	var gone := sessions[1]
	sessions.erase(gone)
	check(await _until(func(): return notices.has(_client), 10.0), "a guest leaves")
	await _shot("10-guest-left")
	gone.queue_free()
	check(view.campaign_view.building_message != null, "the client is told who gave up")
	if view.campaign_view.building_message != null: view.campaign_view.building_message.first_box.answered.emit(true)
	await _frames(10)
	check(await _map_open(sessions[1]) and sessions[1].end_turn(), "the rest play on")
	view.campaign_view._end_day()
	check(await _day(3, 40.0), "to the next day")
	check(closed.is_empty(), "nobody else was dropped (%s)" % str(closed.values()))

func _client_random() -> void:
	var lobby: ELStrategicLobby = view._strategic_lobby
	lobby._random.pressed.emit()
	var dialog := lobby.get_node_or_null("StrategicRandomSetup") as ELFirstRandomMapScreen
	if dialog == null or not dialog.visible:
		check(false, "the host can configure a random map")
		return
	dialog.configuration = ELFirstRandomMap.normalize(RANDOM_OPTIONS)
	dialog._sync_fields()
	if not await dialog.generate_preview():
		check(false, "the host generates a map")
		return
	await _shot("2-preview")
	var tabs := dialog.find_child("RandomMapOptions", true, false) as TabContainer
	tabs.current_tab = 1
	await _shot("3-rules")
	dialog._play.pressed.emit()
	var map := lobby.generated_map()
	if map == null:
		check(false, "the lobby selects the previewed map")
		return
	lobby._port.text = str(_port())
	await _shot("4-selected")
	lobby._request(&"host")
	if not await _until(func(): return view._strategic_room != null, 5.0):
		check(false, "the host opens the room")
		return
	_use_client()
	sessions = [_client]
	var room: ELStrategicRoom = view._strategic_room
	_press_castle(room, 3)
	if not await _connect_guests(_client, 1):
		check(false, "a guest joins the generated map")
		return
	sessions[1].link.agree(true)
	check(await _until(func(): return not room._start.disabled, 5.0), "the guest agrees")
	await _shot("5-room")
	room._start.pressed.emit()
	await _play_random_day(sessions[1], map)

func _client_random_guest() -> void:
	var host := _session()
	host.profile = ELProfile.new()
	if not host.profile.mount("el1", profile.root):
		check(false, "the host mounts its own game data")
		return
	var map := await ELFirstRandomMap.new().generate_async(host.profile, RANDOM_OPTIONS)
	host.link.player_name = "Host"
	var seed_value := ELFirstRandomMap.seed_for_config(RANDOM_OPTIONS)
	if map == null or host.link.host(host.profile, map.id, _port(), [1, 2, 3], 2, seed_value, 1, 0, 0, false, map) != OK:
		check(false, "the host opens the generated game")
		return
	view._strategic_lobby._address.text = "127.0.0.1"
	view._strategic_lobby._port.text = str(_port())
	await _shot("2-address")
	view._strategic_lobby._request(&"join")
	if view.strategic_session == null:
		check(false, "the client connects")
		return
	_use_client()
	sessions = [host, _client]
	if await _until(func(): return _client.link._state == ELNetworkStrategy.State.BUILDING or view._strategic_room != null, 15.0):
		await _shot("3-generating")
	if not await _until(func(): return view._strategic_room != null or not closed.is_empty(), ELNetworkStrategy.GENERATION_TIMEOUT / 1000.0) or view._strategic_room == null:
		check(false, "the guest enters the generated room (%s)" % str(closed.values()))
		return
	var room: ELStrategicRoom = view._strategic_room
	await _shot("4-room")
	(room._castles.get_node("Castle3") as Button).pressed.emit()
	check(await _until(func(): return _client.link.local_player == 3), "the guest takes castle 3")
	room._agree.button_pressed = true
	check(await _until(host.link.can_begin), "the guest agrees")
	await _shot("5-agreed")
	if not host.begin():
		check(false, "the host starts the game")
		return
	await _play_random_day(host, map)

func _play_random_day(other: ELStrategicSession, map: ELAdventureMap) -> void:
	if not await _map_open(other):
		check(false, "both clients can plan on the generated map")
		return
	check(view.campaign_view.state.map.id == map.id and _client.link.local_player == 3, "the client plays the selected castle on the previewed map")
	await _shot("6-map")
	check(other.end_turn(), "the other player ends the day")
	view.campaign_view._end_day()
	check(await _day(2) and await _map_open(other), "both players reach day two")
	_same_worlds("after a day on the generated map")
	await _shot("7-next-day")

func _client_guest() -> void:
	var host := _session()
	host.link.player_name = "Host"
	check(host.link.host(profile, MAP, _port(), _open_seats(MAP), 1, 4242, 1, 600, 60) == OK, "a host waits")
	check(await _connect_guests(host, 1), "with one guest")
	view._strategic_lobby._address.text = "127.0.0.1"
	view._strategic_lobby._port.text = str(_port())
	view._strategic_lobby._request(&"join")
	check(await _until(func(): return view._strategic_room != null, 15.0), "the client enters the room")
	if view._strategic_room == null: return
	_use_client()
	sessions = [host, sessions[1], _client]
	host.link.say("Welcome")
	await _until(func(): return false, 0.5)
	await _shot("2-room")
	view._strategic_room._agree.button_pressed = true
	sessions[1].link.agree(true)
	check(await _until(host.link.can_begin, 5.0), "the client agrees")
	await _shot("3-agreed")
	check(host.begin() and await _map_open(host), "the map opens")
	await _until(func(): return false, 2.0)
	await _shot("4-map")
	_make_enemies()
	var order := _duel_order(sessions[1], host.link.local_player, _pairs(1)[0])
	await _republish()
	await _map_open()
	check(_order(order) and sessions[1].end_turn() and host.end_turn(), "the two others fight")
	view.campaign_view._end_day()
	check(await _until(func(): return _client.battle_started and _client.observes_battle(), 40.0), "the client watches")
	await _shot("5-others-fight")
	check(await _day(2, 60.0) and await _map_open(), "the next day comes")
	_same_worlds("on day 2")
	ELFirstScenario.eliminate(host.director, _client.link.local_player)
	host._send_world = true
	check(await _until(func(): return host.link.is_ready(_client.link.local_player), 15.0), "the client is defeated")
	await _until(func(): return false, 1.5)
	await _shot("6-defeated")
	check(host.end_turn() and sessions[1].end_turn() and await _day(3, 60.0), "the others play on")
	await _until(func(): return false, 1.5)
	await _shot("7-still-watching")
	check(closed.is_empty(), "nobody was dropped (%s)" % str(closed.values()))
	ELFirstScenario.eliminate(host.director, sessions[1].link.local_player)
	for player: int in host.director.state.players:
		if player != host.link.local_player: ELFirstScenario.eliminate(host.director, player)
	ELFirstScenario.evaluate(host.director)
	host._send_world = true
	check(await _until(func(): return not _client.director.state.outcome.is_empty(), 15.0), "the match ends")
	await _until(func(): return false, 2.0)
	await _shot("8-over")

func _client_room() -> void:
	check(await _host_client(BIG_MAP, 7), "seven guests come into the client's room")
	for index in range(1, sessions.size()):
		sessions[index].link.say("Guest %d is here" % index)
		if index % 2 == 1: sessions[index].link.agree(true)
	await _until(func(): return false, 0.5)
	await _shot("4-room")
