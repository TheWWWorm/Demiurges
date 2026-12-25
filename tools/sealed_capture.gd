extends SceneTree
## Plays a sealed duel (ELSealed) through the game's own screens against a
## second player in this process, and saves a frame of each screen: the lobby,
## the deck building, the battle and the change of deck between rounds. Not
## headless: it renders. Settings may change.
##
##   godot --path game --resolution 1440x900 --script ../tools/sealed_capture.gd -- --shots=<folder> --no-movies [--mode=1|2]

## Two ports of its own, so that several runs can go at once.
var port := 27300 + (OS.get_process_id() / 4 % 1000) * 2

var view: Node
var guest: ELNetworkDuel
var shots := ""
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func want(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: failures += 1

func frames(count: int) -> void:
	for i in count:
		if guest != null: guest.poll(true)
		await process_frame

func until(condition: Callable, seconds := 15.0) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < end:
		if condition.call(): return true
		await frames(1)
	return false

func shot(name: String) -> void:
	# The launch prompt about sharper art would cover the screens.
	for prompt: Node in root.find_children("*", "ELSharperArtScreen", true, false): prompt.queue_free()
	await frames(12)
	if shots.is_empty(): return
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(shots.path_join(name + ".png"))

func click(screen: ELRoundEndDuelView, at: Vector2) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = at
		screen._edit_input(event)

## The same duel from the other chair: found in the LAN list, joined without
## a single hero preset.
func _join_side(mode: int) -> void:
	await frames(5)
	var host := ELNetworkDuel.new()
	want(host.host(view.profiles.el2, port + 1, "", ELDuelMatch.arenas(view.profiles.el2)[0], 1, 1, true, 0, 0, mode) == OK, "a sealed duel is offered on the LAN")
	view._open_network_lobby(true)
	var lobby: ELNetworkLobby = view._network_lobby
	lobby._presets.clear()
	lobby._filter_presets()
	var row := [-1]
	var listed := func() -> bool:
		host.poll(true)
		for index in lobby._sessions.item_count:
			if lobby._sessions.get_item_text(index).ends_with(":%d" % (port + 1)): row[0] = index
		return row[0] >= 0
	want(await until(listed) and ELSealed.title(view.profiles.el2, mode) in lobby._sessions.get_item_text(row[0]), "the LAN list names the mode")
	if row[0] < 0:
		host.close()
		return
	print("  ", lobby._sessions.get_item_text(row[0]))
	lobby._sessions.select(row[0])
	lobby._select_session(row[0])
	await shot("10-lan-list")
	want(not lobby._join.disabled, "Join is offered without a hero preset")
	lobby._join.pressed.emit()
	want(view.network_duel != null and view.network_duel.local_side == 1, "the button joins")
	# From here the frames drive the host, as they did the guest.
	guest = host
	want(await until(func() -> bool: return view._round_deck != null and host.building_sealed()), "the guest's deck screen opens")
	if view._round_deck == null: return
	var link: ELNetworkDuel = view.network_duel
	want(link.sealed_deck.pool == host._pools[1] and (host._pools[0] == host._pools[1]) == (mode == ELSealed.SAME), "with the guest's own cards")
	await shot("11-guest-build")
	view._round_deck.accept()
	await shot("12-guest-waiting")
	want(lobby.visible and lobby._join.disabled and lobby._host.disabled and lobby._decks.disabled, "the guest waits with nothing left to press")
	host.confirm_sealed()
	want(await until(func() -> bool: return host.live and link.live), "the battle starts for the guest")
	await frames(40)
	for i in 6:
		if host.duel.active_side() == 0: break
		link.duel.end_phase()
		await until(func() -> bool: return host._sequence == link._sequence, 5.0)
	host.surrender()
	want(await until(func() -> bool: return view.match_result_shown, 40.0), "the guest sees the round's result")
	await shot("13-guest-round")
	view.front_menu.duel_round_closed.emit(true)
	await frames(5)
	want(view._round_deck != null and view._round_deck._sealed == link.sealed_deck, "the guest changes the deck between rounds")
	await shot("14-guest-between-rounds")
	if view._round_deck != null: view._round_deck.accept()
	host.begin_round_selection()
	host.continue_round()
	want(await until(func() -> bool: return host._round_index == 1 and link._round_index == 1, 20.0), "the guest's second round starts")
	host.close()
	await until(func() -> bool: return view.network_duel == null)
	view.front_menu.duel_ui.close_message()
	# And a guest who leaves while building.
	host = ELNetworkDuel.new()
	guest = host
	host.host(view.profiles.el2, port, "", ELDuelMatch.arenas(view.profiles.el2)[0], 1, 1, false, 0, 0, mode)
	view._open_network_lobby()
	view._network_lobby._address.text = "127.0.0.1"
	view._network_lobby._port.value = port
	view._network_lobby._join.pressed.emit()
	want(await until(func() -> bool: return view._round_deck != null and host.building_sealed()), "a guest joins by address")
	if view._round_deck != null:
		view._round_deck.surrendered.emit()
		view._round_deck.surrendered.emit()
		want(view._round_deck == null and view._network_lobby == null and view.network_duel == null, "two presses leave the guest's side too")
		want(await until(func() -> bool: return not host.building_sealed()), "and the host is told")
	host.close()

func _run() -> void:
	var mode := ELSealed.SEPARATE
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="): shots = arg.trim_prefix("--shots=")
		if arg.begins_with("--mode="): mode = int(arg.trim_prefix("--mode="))
	if not shots.is_empty(): DirAccess.make_dir_recursive_absolute(shots)
	view = load("res://scenes/duel.tscn").instantiate()
	view.launch_as_game = true
	root.add_child(view)
	await until(func() -> bool: return view.front_menu != null and view.front_menu.is_visible_in_tree(), 20.0)
	if view.front_menu == null or not view.profiles.has("el2"):
		print("FAIL: the menu did not open with Etherlords II mounted")
		return quit(1)
	view.front_menu._choice._chosen("el2")
	await frames(5)
	view.front_menu.show_screen("mp_start")
	view._open_network_lobby()
	var lobby: ELNetworkLobby = view._network_lobby
	await shot("1-lobby")
	lobby._modes.select(mode)
	lobby._modes.item_selected.emit(mode)
	want(lobby._levels.disabled and not lobby._rounds.editable and int(lobby._rounds.value) == ELSealed.ROUNDS, "the lobby fixes the rules of a sealed duel")
	lobby._port.value = port
	await shot("2-lobby-sealed")
	lobby._host.pressed.emit()
	if view.network_duel == null: lobby._request(&"host")
	want(view.network_duel != null and view.network_duel.sealed == mode, "the lobby hosts the sealed duel")
	guest = ELNetworkDuel.new()
	guest.join(view.profiles.el2, "127.0.0.1", port)
	await until(func() -> bool: return view._round_deck != null and guest.building_sealed())
	var screen: ELRoundEndDuelView = view._round_deck
	want(screen != null and not lobby.visible, "the deck screen opens in place of the lobby")
	if screen == null: return quit(1)
	await shot("3-build")
	want(screen.deck.size() == 16 and not screen.bag.is_empty(), "a full deck and a reserve are shown")
	var deck: ELSealedDeck = view.network_duel.sealed_deck
	var before := deck.faction
	# The one with the most cards: a race with just 16 has none to change.
	var other := ""
	for race in deck.races():
		if race != before and (other.is_empty() or ELSealed.playable(deck.profile, deck.pool, race) > ELSealed.playable(deck.profile, deck.pool, other)): other = race
	if not other.is_empty(): click(screen, screen.cell_rect("race", ELSealed.COLOURS.find(other)).get_center())
	want(deck.races().size() < 2 or deck.faction != before, "a click on a race changes the hero")
	var first := screen.deck[0]
	for index in screen.bag.size():
		click(screen, screen.cell_rect("bag", index).get_center())
		click(screen, screen.cell_rect("deck", 0).get_center())
		if screen.deck[0] != first: break
	print("  %s, reserve %s, first card %s -> %s, message \"%s\"" % [deck.faction, screen.bag, first, screen.deck[0], screen._message.text])
	want(screen.deck[0] != first and deck.choice().cards == Array(screen.deck), "two clicks change a card")
	screen.buttons.RED_DropBtn.pressed.emit()
	await shot("4-specialisations")
	screen._spec_list.chosen.emit(1)
	want(deck.choice().specialization != "NONE" and not screen._spec_list.visible, "the list chooses the specialisation")
	screen.surrendered.emit()
	await shot("5-build-changed")
	want(view._round_deck == screen, "one press on the flag does not leave")
	screen.accept()
	await shot("6-waiting")
	want(view._round_deck == null and lobby.visible, "the lobby waits for the other player")
	guest.confirm_sealed()
	want(await until(func() -> bool: return guest.live and view.network_duel.live), "the battle starts")
	await frames(60)
	await shot("7-battle")
	want(view.duel == view.network_duel.duel and view.duel.heroes[0].faction == deck.faction, "with the hero that was built")
	var host: ELNetworkDuel = view.network_duel
	for i in 6:
		if guest.duel.active_side() == 1: break
		host.duel.end_phase()
		await until(func() -> bool: return guest._sequence == host._sequence, 5.0)
	guest.surrender()
	want(await until(func() -> bool: return view.match_result_shown, 40.0), "the round's result is shown")
	await shot("8-round")
	view.front_menu.duel_round_closed.emit(true)
	await frames(5)
	want(view._round_deck != null and view._round_deck._sealed == deck, "OK opens the pool again between rounds")
	await shot("9-between-rounds")
	if view._round_deck != null: view._round_deck.accept()
	guest.begin_round_selection()
	guest.continue_round()
	want(await until(func() -> bool: return host._round_index == 1 and guest._round_index == 1, 20.0), "the second round starts")
	# The other player goes in the middle of the match, then of the building.
	guest.close()
	want(await until(func() -> bool: return view.network_duel == null and view.front_menu.is_visible_in_tree()), "the menu returns when the other player leaves")
	view.front_menu.duel_ui.close_message()
	view.front_menu.show_screen("mp_start")
	for leaver: String in ["guest", "host"]:
		view._open_network_lobby()
		lobby = view._network_lobby
		lobby._modes.select(mode)
		lobby._modes.item_selected.emit(mode)
		lobby._port.value = port + 1
		lobby._request(&"host")
		guest = ELNetworkDuel.new()
		guest.join(view.profiles.el2, "127.0.0.1", port + 1)
		await until(func() -> bool: return view._round_deck != null and guest.building_sealed())
		want(view._round_deck != null, "a second sealed duel opens the deck screen")
		if view._round_deck == null: break
		if leaver == "guest":
			guest.close()
			want(await until(func() -> bool: return view.network_duel == null), "the host notices that the other player left")
			want(view._round_deck == null and lobby.visible and not lobby._host.disabled, "and is back in the lobby, ready to host again")
			view._close_network_lobby()
		else:
			view._round_deck.surrendered.emit()
			view._round_deck.surrendered.emit()
			want(view._round_deck == null and view._network_lobby == null and view.network_duel == null, "two presses on the flag leave the duel")
			want(await until(func() -> bool: return not guest.building_sealed()), "and the other player is told")
		await frames(5)
	guest.close()
	await _join_side(mode)
	print("SEALED SCREENS: %d failures" % failures)
	quit(1 if failures > 0 else 0)
